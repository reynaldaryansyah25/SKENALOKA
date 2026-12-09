extends VBoxContainer

signal entered(pid: String)
@onready var api := $API
@onready var projects: ItemList = $Body/Library/LibraryPanel/List/Projects
@onready var details: Label = $Body/Library/Card/Stack/Details
@onready var card := $Body/Library/Card/Stack
@onready var status: Label = $Heading/Status
@onready var form := $Body/Create/Form
var current := {}
var rows: Array = []
var library: Array = []
var filter := ""
var pending := {}
var busy := false
var preview_requested := "--lihat-budi" in OS.get_cmdline_user_args()


const Icons := preload("res://ui/components/icons.gd")
const Preview := preload("res://ui/project_studio/desa-lembah.webp")

func _ready() -> void:
	Icons.decorate($Heading/Refresh,"refresh",15)
	Icons.decorate($Body/Library/Open,"open")
	$Body/Library/Open.add_theme_color_override("icon_normal_color",Color("#243a2b"))
	Icons.decorate(form.get_node("CreateProject"),"create")
	projects.fixed_icon_size=Vector2i(54,40)
	projects.allow_reselect=true
	$Heading/Refresh.pressed.connect(refresh)
	$Body/Library/Open.pressed.connect(open)
	$Body/Library/LibraryPanel/List/Search.text_changed.connect(func(q):
		filter=q.strip_edges().to_lower()
		fill_library(current.get("project_id","")))
	projects.item_selected.connect(show_project)
	projects.item_activated.connect(func(_i): open())
	form.get_node("CreateProject").pressed.connect(create_project)
	form.get_node("Name").text_changed.connect(func(_t): controls())
	var heartbeat := Timer.new()
	add_child(heartbeat)
	heartbeat.wait_time = 5.0
	heartbeat.timeout.connect(func():
		if is_visible_in_tree() and not busy and pending.is_empty(): refresh(true))
	heartbeat.start()
	refresh.call_deferred()


func controls() -> void:
	$Body/Library/Open.disabled = busy or current.is_empty() or projects.get_selected_items().is_empty() or not pending.is_empty()
	form.get_node("CreateProject").disabled = busy or current.is_empty() or form.get_node("Name").text.strip_edges().is_empty() or not pending.is_empty()
	$Heading/Refresh.disabled = busy
	$Heading/Refresh.text = "Ulangi perintah" if not pending.is_empty() else "Segarkan"


func refresh(quiet := false) -> void:
	if busy:
		return
	if not pending.is_empty():
		await commit()
		return
	var selected := ""
	var indices := projects.get_selected_items()
	if not indices.is_empty(): selected = rows[indices[0]].project_id
	busy = true
	if not quiet:
		controls()
		status.text = "Membaca proyek lokal…"
	var data: Dictionary = await api.fetch("/projects")
	busy = false
	current = {}
	rows = []
	projects.clear()
	form.get_node("Template").clear()
	if not data.get("projects") is Array or not data.get("templates") is Array:
		status.text = data.get("failure", "Katalog proyek tidak valid.")
		clear_card("Proyek belum tersedia.")
		controls()
		return
	library = data.projects
	for template in data.templates:
		form.get_node("Template").add_item(template.name)
		form.get_node("Template").set_item_metadata(form.get_node("Template").item_count-1, template.id)
	for p in library:
		if p.project_id == data.active_project_id: current=p
	fill_library(selected if not selected.is_empty() else data.active_project_id)
	status.text = "Python terhubung   ·   SQLite lokal"
	if library.is_empty():
		clear_card("Belum ada proyek tersimpan.")
	controls()
	if preview_requested and not current.is_empty():
		preview_requested = false
		open.call_deferred()


func fill_library(preferred: String) -> void:
	rows=[]
	projects.clear()
	for p in library:
		if not filter.is_empty() and not str(p.name).to_lower().contains(filter): continue
		rows.append(p)
		projects.add_item(str(p.name),Preview)
		projects.set_item_tooltip(rows.size()-1, "%s · Tick %d" % [p.name, p.tick])
		if p.project_id==preferred: projects.select(rows.size()-1)
	$Body/Library/Count.text="%d proyek lokal" % rows.size()
	if not rows.is_empty():
		if projects.get_selected_items().is_empty(): projects.select(0)
		show_project(projects.get_selected_items()[0])
	else:
		clear_card("Tidak ada proyek yang cocok.")
		controls()

func show_project(index: int) -> void:
	var p: Dictionary = rows[index]
	details.text = str(p.name)
	details.tooltip_text = details.text
	card.get_node("Photo").show()
	card.get_node("Scenario").show()
	card.get_node("Facts").show()
	card.get_node("Scenario").text = "Simulasi pangan desa" if p.scenario_id == "village_food" else str(p.scenario_id)
	card.get_node("Facts/Residents/Value").text = "%d orang" % p.agent_count
	card.get_node("Facts/Tick/Value").text = str(int(p.tick))
	var saved: Label = card.get_node("Facts/Saved/Value")
	saved.text = str(p.last_saved).left(16).replace("T", "  ") if p.last_saved != null else "Belum tercatat"
	saved.tooltip_text = str(p.last_saved) if p.last_saved != null else ""
	controls()


func clear_card(message: String) -> void:
	details.text = message
	details.tooltip_text = message
	card.get_node("Photo").hide()
	card.get_node("Scenario").hide()
	card.get_node("Facts").hide()


func create_project() -> void:
	var name_field: LineEdit = form.get_node("Name")
	var menu: OptionButton = form.get_node("Template")
	await submit("create_project", {"name": name_field.text.strip_edges(), "template": menu.get_item_metadata(menu.selected)})


func open() -> void:
	if busy or projects.get_selected_items().is_empty():
		return
	var pid: String = rows[projects.get_selected_items()[0]].project_id
	if pid == current.project_id:
		# Re-read at entry; a disconnected backend cannot open a stale project.
		busy = true
		controls()
		var check: Dictionary = await api.fetch("/state")
		busy = false
		var available = check.get("catalog",{}).get("runs",[])
		if not available.is_empty() and available[0].get("project_id") == pid:
			controls()
			entered.emit(pid)
		else:
			status.text = check.get("failure","Proyek aktif berubah. Segarkan katalog.")
			controls()
		return
	await submit("open_project", {"project_id": pid})


func submit(kind: String, fields: Dictionary) -> void:
	if busy or current.is_empty():
		return
	busy = true
	controls()
	var fresh: Dictionary = await api.fetch("/projects")
	busy = false
	if fresh.get("active_project_id") != current.project_id:
		status.text = fresh.get("failure","Proyek aktif berubah. Segarkan katalog.")
		controls()
		return
	for p in fresh.projects:
		if p.project_id == current.project_id:
			current = p
	pending = {"schema_version":1, "command":kind, "request_id":Crypto.new().generate_random_bytes(16).hex_encode(),
		"run_id":current.active_run, "expected_version":int(current.version)}
	pending.merge(fields)
	await commit()


func commit() -> void:
	busy = true
	controls()
	status.text = "Membuka proyek…"
	var data: Dictionary = await api.fetch("/commands",pending)
	busy = false
	if data.get("request_id") != pending.request_id or not data.get("details") is Dictionary or not data.details.has("project_id"):
		if data.has("failure") and not data.get("uncertain",false):
			pending = {}
		status.text = data.get("failure","Konfirmasi proyek tidak valid.")
		controls()
		return
	busy = true
	var target: String = data.details.project_id
	var catalog: Dictionary = await api.fetch("/projects")
	busy = false
	if catalog.get("active_project_id") != target:
		if not catalog.has("failure"):
			pending = {}
		status.text = catalog.get("failure","Proyek aktif berubah. Segarkan katalog.")
		controls()
		return
	for project in catalog.projects:
		if project.project_id == target:
			current = project
			break
	pending = {}
	form.get_node("Name").clear()
	controls()
	entered.emit(data.details.project_id)
