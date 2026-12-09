extends Control

const Cast = preload("res://agents/residents/catalog.gd")
const JOB = {"sari":"Mengangkat bibit","joko":"Memeriksa daun","wati":"Mengambil kemasan","budi":"Menyetel roda","dewi":"Mencatat persediaan","agus":"Memindahkan peti"}

signal command_requested(kind: String, speed: int)
signal agent_selected(id: String)

@onready var buttons := $Bar/Box/Controls
@onready var speeds: OptionButton = buttons.get_node("Speed")
@onready var people: OptionButton = buttons.get_node("People")
var state: Dictionary = {}
var selected_id := ""
var entries := PackedStringArray()
var online := false
var pending := false


func _ready() -> void:
	var icons := {"Play":"open","Pause":"pause","Step":"step","Reset":"refresh","Experiments":"experiment","JournalToggle":"journal"}
	for key in icons: preload("res://ui/components/icons.gd").decorate(buttons.get_node(key),icons[key],15)
	preload("res://ui/components/icons.gd").decorate($Inspector/Box/Follow,"follow",16)
	buttons.get_node("JournalToggle").toggled.connect(func(open):
		if open: buttons.get_node("Experiments").button_pressed = false
		$Journal.visible = open)
	buttons.get_node("Experiments").toggled.connect(func(open):
		if open: buttons.get_node("JournalToggle").button_pressed = false
		$Bar/Box/Experiment.visible = open)
	for field in ["Lokasi","Tujuan","Persediaan"]:
		var key := Label.new()
		key.text = field
		key.theme_type_variation = &"SecondaryText"
		$Inspector/Box/Summary.add_child(key)
		var value := Label.new()
		value.name = field
		value.custom_minimum_size.x = 170
		value.size.x = 170
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		value.add_theme_font_size_override("font_size",14)
		$Inspector/Box/Summary.add_child(value)
	$Inspector/Box/HistoryToggle.toggled.connect(func(_on): fit_inspector())
	$Inspector.minimum_size_changed.connect($Inspector.reset_size, CONNECT_DEFERRED)
	resized.connect(fit_inspector)
	fit_inspector()
	for kind: String in ["Play", "Pause", "Step", "Reset"]:
		buttons.get_node(kind).pressed.connect(func(): command_requested.emit(kind.to_lower(), 0))
	for speed in [1, 2, 4]:
		speeds.add_item("%d×" % speed, speed)
	speeds.item_selected.connect(func(i):
		var speed := speeds.get_item_id(i)
		speeds.select(speeds.get_item_index(int(state.speed)))
		command_requested.emit("speed", speed))
	people.add_item("Pilih warga")
	people.item_selected.connect(func(i): agent_selected.emit(str(people.get_item_metadata(i)) if i > 0 else ""))
	$Inspector/Box/Header/Close.pressed.connect(func(): agent_selected.emit(""))
	availability(false, false, "")


func availability(connected: bool, waiting: bool, message: String) -> void:
	online = connected
	pending = waiting
	$Bar/Box/Experiment.availability(online, pending)
	var locked: bool = not online or pending or state.is_empty() or $Bar/Box/Experiment.reviewing
	buttons.get_node("Play").disabled = locked or state.get("playing", false)
	buttons.get_node("Pause").disabled = locked or not state.get("playing", false)
	buttons.get_node("Step").disabled = locked or state.get("playing", false)
	buttons.get_node("Reset").disabled = locked
	speeds.disabled = locked
	people.disabled = state.is_empty()
	$Bar/Box/Notice.text = message
	$Bar/Box/Notice.visible = not message.is_empty()


func show_state(data: Dictionary, new_run: bool) -> void:
	state = data
	var world: Dictionary = data.world
	$Bar/Box/Experiment.show_state(data)
	if new_run:
		entries.clear()
		people.clear()
		people.add_item("Pilih warga")
		for a in world.agents:
			people.add_item(a.name)
			people.set_item_metadata(people.item_count - 1, a.agent_id)
	var minute := posmod(390+int(world.elapsed_minutes),1440)
	$Bar/Box/Status.text = "%s    ·    Tick %d    ·    %02d.%02d" % [
		("Replay" if data.mode == "replay" else ("Live · Berjalan" if data.playing else "Live · Dijeda")) + " · " + str(world.run_id).left(8), world.tick, floori(minute/60.0),minute%60]
	speeds.select(speeds.get_item_index(int(data.speed)))
	if data.mode == "replay":
		for event in data.audit_tail:
			entries.append("#%d   t%d   %s   %s" % [event.sequence, event.tick,
				event.agent_id if event.agent_id != null else "Desa", event.event_type])
	else:
		if data.gap:
			entries.append("Sebagian event lama di luar jendela sinkronisasi.")
		var origin_tick: int = $Bar/Box/Experiment.records[world.run_id].fork_tick
		for event in data.events:
			if event.tick > origin_tick:
				entries.append("#%d   t%d   %s   %s   ·   %s" % [event.sequence, event.tick,
					event.agent_id, event.action, event.location_id if event.accepted else event.reason])
	while entries.size() > 30:
		entries.remove_at(0)
	$Journal.visible = buttons.get_node("JournalToggle").button_pressed
	$Journal/Log.text = "\n".join(entries) if not entries.is_empty() else "Belum ada peristiwa pada jurnal."
	inspect(selected_id)
	availability(online, pending, $Bar/Box/Notice.text)


const PLACES := {"ladang":"Ladang padi","kios":"Warung Sari","bengkel":"Bengkel","gudang":"Gudang pangan","simpang":"Simpang desa","timur":"Jalan timur","barat":"Jalan barat","utara":"Jalan utara","selatan":"Jalan selatan"}
const GOALS := {"orient":"Mengenali lingkungan","obtain_food":"Mendapatkan pangan","earn_credits":"Mendapatkan kredit","satisfy_hunger":"Mengatasi lapar","rest":"Beristirahat","recover_energy":"Memulihkan energi"}

func fit_inspector() -> void:
	var expanded: bool = $Inspector/Box/HistoryToggle.button_pressed and $Inspector/Box/HistoryToggle.visible
	if $Inspector/Box/HistoryToggle.visible:
		$Inspector/Box/Details.visible = expanded
		$Inspector/Box/Details.fit_content = false
		$Inspector/Box/Details.custom_minimum_size.y = clampf(size.y-530,72,240) if expanded else 0.0
	$Inspector.reset_size()


func inspect_place(title: String, description: String) -> void:
	$Inspector.show()
	$Inspector/Box/Header/Name.text = title
	for key in ["Profile","Summary","Needs","Follow","HistoryToggle"]:
		$Inspector/Box.get_node(key).hide()
	var detail: RichTextLabel = $Inspector/Box/Details
	detail.custom_minimum_size.y = 0
	detail.fit_content = true
	detail.text = description
	detail.show()
	$Inspector.reset_size()


func inspect(id: String) -> void:
	if id != selected_id:
		$Inspector/Box/HistoryToggle.set_pressed_no_signal(false)
	selected_id = id
	$Inspector.visible = false
	$Inspector/Box/Profile.hide()
	people.select(0)
	for a in state.get("world", {}).get("agents", []):
		if a.agent_id != id:
			continue
		for i in range(1, people.item_count):
			if people.get_item_metadata(i) == id:
				people.select(i)
		$Inspector.visible = true
		$Inspector/Box/Header/Name.text = a.name
		var profile: Dictionary = Cast.PROFILES[id]
		$Inspector/Box/Profile.show()
		$Inspector/Box/Summary.show()
		$Inspector/Box/HistoryToggle.show()
		var where: String = PLACES.get(a.location_id, str(a.location_id).capitalize())
		if a.destination_id != null and a.destination_id != a.location_id:
			where += " → " + str(PLACES.get(a.destination_id,str(a.destination_id).capitalize()))
		$Inspector/Box/Summary/Lokasi.text = where
		$Inspector/Box/Summary/Tujuan.text = GOALS.get(a.current_goal,str(a.current_goal).capitalize())
		$Inspector/Box/Summary/Persediaan.text = "%d pangan · %d kredit" % [a.food_inventory,a.credits]
		$Inspector/Box/Follow.show()
		$Inspector/Box/Needs.show()
		$Inspector/Box/Needs/Hunger.value=a.hunger
		$Inspector/Box/Needs/Energy.value=a.energy
		$Inspector/Box/Needs/HungerLabel.text="Lapar   %d / 12" % a.hunger
		$Inspector/Box/Needs/EnergyLabel.text="Energi   %d / 12" % a.energy
		$Inspector/Box/Profile/Photo.texture = Cast.PORTRAITS[profile.id]
		var handling: bool = a.current_action=="work" or (a.current_action=="buy_food" and profile.id=="wati") or (a.current_action=="collect_food" and profile.id in ["sari","joko","dewi","agus"])
		var working: bool = (handling and a.location_id == {"sari":"ladang","joko":"ladang","wati":"kios","budi":"bengkel","dewi":"gudang","agus":"gudang"}[profile.id])
		$Inspector/Box/Profile/Personality.text = "%s\n%s\n%s" % [profile.peran,profile.watak,JOB[profile.id] if working else {"wait":"Menunggu","idle":"Beristirahat","eat":"Makan","work":"Bekerja","collect_food":"Mengambil pangan","buy_food":"Membeli pangan","move":"Dalam perjalanan"}.get(a.current_action,a.current_action)]
		var lines := PackedStringArray([
			"%s · %s" % [a.agent_id, a.role],
			"Lokasi  %s   →   %s" % [a.location_id, a.destination_id if a.destination_id != null else "—"],
			"Tujuan  %s\nAktivitas  %s" % [a.current_goal, a.current_action],
			"Pangan  %d     Kredit  %d" % [a.food_inventory, a.credits], "\nMemori"])
		for sighting in a.memory.sightings:
			lines.append("t%d   %s · %d pangan" % [sighting.tick, sighting.location_id, sighting.food_stock])
		var event: Dictionary = state.latest.get(id, {})
		if event.is_empty():
			lines.append("Belum ada keputusan.")
		else:
			var obs = event.observation.local_facility
			lines.append("\nObservasi t%d   %s" % [event.observation.tick,
				"%s · %d pangan" % [obs.facility_id, obs.food_stock] if obs != null else "Simpul jalan"])
			lines.append("Keputusan t%d · %s" % [event.tick, event.decision.policy_id])
			lines.append("%s · %s · %s" % [event.result.proposal.kind,
				"Diterima" if event.result.accepted else "Ditolak", event.result.reason])
			lines.append("\nSkor kandidat")
			for c in event.decision.candidates:
				var factors := PackedStringArray()
				for f in c.factors:
					factors.append("%s %+d" % [f.name, f.points])
				lines.append("%d   %s → %s\n%s" % [c.score, c.proposal.kind, c.destination, ", ".join(factors)])
		$Inspector/Box/Details.text = "\n".join(lines)
		fit_inspector()
		return
