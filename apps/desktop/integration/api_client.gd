extends HTTPRequest

signal state_received(data: Dictionary)
signal status_changed(online: bool, pending: bool, message: String)

const Wire := preload("res://integration/wire.gd")
const POLL_SECONDS := 0.22
var endpoint := "http://127.0.0.1:8765/v1"
var state: Dictionary = {}
var pending: Dictionary = {}
var online := false
var busy := false
var posting := false
var pause_target := ""
var pause_retries := 0
var review_target := {}
var requested_review := {}
var full_refresh := false
var requested_full := false
var notice := ""
var timer := Timer.new()
@onready var roads: Node3D = $"../Village/Roads"


func _ready() -> void:
	var port := OS.get_environment("SKENALOKA_PORT")
	if port.is_valid_int() and int(port) >= 1 and int(port) <= 65535:
		endpoint = "http://127.0.0.1:%d/v1" % int(port)
	timer.one_shot = true
	add_child(timer)
	timer.timeout.connect(exchange)
	request_completed.connect(complete)
	exchange.call_deferred()


func submit(kind: String, speed: int = 0, reference: String = "") -> void:
	if not online or state.is_empty() or not pending.is_empty() or not review_target.is_empty():
		return
	pause_retries = 3 if kind == "pause" else 0
	queue_command(kind, speed, reference)


func queue_command(kind: String, speed: int, reference: String) -> void:
	pending = {"schema_version": 1, "run_id": state.world.run_id, "expected_version": int(state.version),
		"request_id": Crypto.new().generate_random_bytes(16).hex_encode(), "command": kind}
	if kind == "speed":
		pending.speed = speed
	if kind in ["fork_ab", "restore"]:
		pending.snapshot_id = reference
	if kind == "switch_run":
		pending.target_run_id = reference
	notice = ""
	status_changed.emit(true, true, "Menunggu konfirmasi Python…")
	if not busy:
		exchange()


func review(rid: String, tick: int, from_timeline := false) -> void:
	if state.is_empty() or not pending.is_empty() or (state.playing and not from_timeline):
		return
	review_target = {"run_id": rid, "tick": tick}
	online = false
	status_changed.emit(false, false, "Membaca rekaman…")
	exchange()


func return_live() -> void:
	if review_target.is_empty():
		return
	review_target = {}
	full_refresh = true
	online = false
	notice = ""
	status_changed.emit(false, false, "Membaca run aktif…")
	exchange()


func exchange() -> void:
	if busy:
		return
	timer.stop()
	posting = not pending.is_empty()
	busy = true
	requested_review = review_target.duplicate()
	requested_full = full_refresh
	var error: Error
	if posting:
		error = request(endpoint + "/commands", ["Content-Type: application/json"],
			HTTPClient.METHOD_POST, JSON.stringify(pending))
	elif not requested_review.is_empty():
		error = request(endpoint + "/runs/%s/history?tick=%d" % [requested_review.run_id.uri_encode(), requested_review.tick])
	else:
		var url := endpoint + "/state"
		if not requested_full and not state.is_empty():
			url += "?run_id=%s&after=%d" % [str(state.world.run_id).uri_encode(), state.world.event_sequence]
		error = request(url)
	if error != OK:
		failed("Tidak dapat membuka koneksi lokal.")


func failed(message: String) -> void:
	busy = false
	online = false
	if not pending.is_empty():
		message += " Konfirmasi tertunda; mencoba ID perintah yang sama."
	status_changed.emit(false, not pending.is_empty(), message)
	timer.start(1.0)


func complete(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	busy = false
	if not posting and (review_target != requested_review or (full_refresh and not requested_full)):
		exchange.call_deferred()
		return
	if result != HTTPRequest.RESULT_SUCCESS:
		failed("Timeout dari Python." if result == HTTPRequest.RESULT_TIMEOUT else "Python terputus. Mencoba kembali…")
		return
	var parser := JSON.new()
	if parser.parse(body.get_string_from_utf8()) != OK or not parser.data is Dictionary:
		failed("Respons Python bukan JSON v1 yang valid.")
		return
	var data: Dictionary = parser.data
	if code != 200:
		if code >= 400 and code < 500 and data.get("schema_version") == 1 and Wire.texts(data.get("error"), ["code", "message"]):
			notice = data.error.message
			if posting and data.error.code == "version_conflict" and pending.command == "pause" and pause_retries > 0:
				pause_target = pending.run_id
				pause_retries -= 1
				notice = "Tick telah maju. Membaca head untuk menjeda run yang sama…"
			pending = {}
			online = false
			status_changed.emit(false, false, notice)
			if pause_target.is_empty():
				timer.start(POLL_SECONDS)
			else:
				exchange.call_deferred()
		else:
			failed("Backend mengembalikan HTTP %d." % code)
		return
	if posting:
		var changed: bool = pending.command in ["reset", "restore"] or (pending.command == "switch_run" and pending.target_run_id != pending.run_id)
		if (data.get("schema_version") != 1 or data.get("request_id") != pending.request_id
				or not Wire.texts(data, ["run_id"]) or not Wire.count_value(data.get("version"))
				or data.version != pending.expected_version + 1 or (data.run_id != pending.run_id) != changed or (pending.command == "switch_run" and data.run_id != pending.target_run_id)):
			failed("Konfirmasi perintah tidak sesuai.")
			return
		pending = {}
		online = false
		status_changed.emit(false, false, "Membaca hasil dari Python…")
		exchange.call_deferred()
		return
	var historical := not requested_review.is_empty()
	if historical and (data.get("mode") != "replay" or not data.get("world") is Dictionary
			or data.world.get("run_id") != requested_review.run_id or data.world.get("tick") != requested_review.tick):
		failed("Rekaman tidak sesuai pilihan.")
		return
	var previous := {} if historical or requested_full else state
	if not Wire.valid_state(data, roads, previous) or not Wire.valid_catalog(data):
		failed("State, koordinat, atau urutan event tidak sesuai kontrak.")
		return
	if not historical:
		if data.get("mode") != "live":
			failed("Respons live tidak sesuai.")
			return
		state = data
		full_refresh = false
	online = true
	state_received.emit(data)
	if not pause_target.is_empty():
		var intended := pause_target
		pause_target = ""
		if intended == data.world.run_id and data.playing:
			queue_command("pause", 0, "")
			return
		notice = "" if intended == data.world.run_id else "Run aktif berubah."
	status_changed.emit(true, not pending.is_empty(), data.get("storage_error", "") if notice.is_empty() else notice)
	if historical:
		return
	if pending.is_empty():
		timer.start(POLL_SECONDS)
	else:
		exchange.call_deferred()
