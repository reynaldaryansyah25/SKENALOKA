extends Node

const Contract := preload("res://integration/dashboard_wire.gd")

func fetch(path: String, body := {}) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 12.0
	http.max_redirects = 0
	http.use_threads = true
	add_child(http)
	var port := OS.get_environment("SKENALOKA_PORT")
	var base := "http://127.0.0.1:%d/v1" % (int(port) if port.is_valid_int() else 8765)
	var method := HTTPClient.METHOD_GET if body.is_empty() else HTTPClient.METHOD_POST
	var err := http.request(base + path, ["Content-Type: application/json"], method, "" if body.is_empty() else JSON.stringify(body))
	if err != OK:
		http.queue_free()
		return {"failure": "Koneksi lokal gagal dibuka."}
	var reply: Array = await http.request_completed
	http.queue_free()
	if reply[0] != HTTPRequest.RESULT_SUCCESS:
		return {"failure": "Backend Python tidak terjangkau. Periksa proses lokal dan coba lagi.", "uncertain": true}
	var parser := JSON.new()
	if parser.parse(reply[3].get_string_from_utf8()) != OK or not parser.data is Dictionary or parser.data.get("schema_version") != 1:
		return {"failure": "Respons Python tidak sesuai kontrak v1.", "uncertain": true}
	if reply[1] != 200:
		var problem = parser.data.get("error")
		return {"failure": str(problem.get("message", "Gagal membaca data.")) if problem is Dictionary else "Permintaan gagal.", "uncertain": reply[1] >= 500}
	if not Contract.valid(path,parser.data):
		return {"failure":"Isi respons Python tidak sesuai kontrak dashboard.", "uncertain":true}
	return parser.data
