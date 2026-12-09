extends Node

const Icons := preload("res://ui/components/icons.gd")
const Village = preload("res://main/main.tscn")
@onready var layout := $Pages/Paper/Margin/Layout
@onready var studio := layout.get_node("Studio")
@onready var analytics := layout.get_node("Analytics")
@onready var menu := $Pages/Paper/Rail/Menu
var destination := "World"
var world
var project_id := ""


func _ready() -> void:
	for key in {"Studio":"studio","Analytics":"chart","World":"world","Archive":"archive"}:
		var entry: Button=menu.get_node(key)
		var icon: String={"Studio":"studio","Analytics":"chart","World":"world","Archive":"archive"}[key]
		Icons.decorate(entry,icon)
		if key != "Studio": entry.theme_type_variation = &"RailAction"
		entry.alignment=HORIZONTAL_ALIGNMENT_LEFT
		entry.add_theme_font_size_override("font_size",14)
	menu.get_node("Studio").pressed.connect(func():
		if world: show_studio()
		else: studio.refresh())
	for key: String in ["World","Archive","Analytics"]:
		menu.get_node(key).pressed.connect(func(): navigate(key))
	analytics.get_node("Tabs").tab_changed.connect(func(_index): highlight_page())
	studio.entered.connect(enter_project)
	analytics.historical_world.connect(review_event)


func navigate(target: String) -> void:
	if studio.visible and $Pages.visible:
		if studio.busy or studio.current.is_empty(): return
		destination=target
		await studio.open()
	elif world:
		if target=="World": show_world()
		else:
			show_analytics()
			analytics.get_node("Tabs").current_tab=3 if target=="Archive" else 0

func enter_project(pid: String) -> void:
	if world == null or pid != project_id:
		if world != null:
			remove_child(world)
			world.queue_free()
		project_id = pid
		world = Village.instantiate()
		add_child(world)
		world.get_node("Cameras").rooftops()
		var bar: HBoxContainer = world.get_node("HUD/Status")
		var spacer:=Control.new()
		spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		spacer.mouse_filter=Control.MOUSE_FILTER_IGNORE
		bar.add_child(spacer)
		for entry in [["Simulation Analytics",show_analytics,"chart"],["Project Studio",show_studio,"studio"]]:
			var button := Button.new()
			button.text = entry[0]
			Icons.decorate(button,entry[2],16)
			button.pressed.connect(entry[1])
			bar.add_child(button)
	else:
		world.get_node("API").return_live()
	menu.get_node("Project").text = str(studio.current.get("name", studio.details.text))
	menu.get_node("Project").tooltip_text = menu.get_node("Project").text
	show_world()
	if destination in ["Analytics","Archive"]:
		show_analytics()
		analytics.get_node("Tabs").current_tab=3 if destination=="Archive" else 0
	destination="World"

func display_page(page: Control) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	world.hide()
	world.get_node("HUD").hide()
	world.get_node("Cameras").process_mode = Node.PROCESS_MODE_DISABLED
	$Pages.show()
	studio.visible = page == studio
	analytics.visible = page == analytics
	highlight_page()


func highlight_page() -> void:
	var active := "Studio"
	if analytics.visible:
		active = "Archive" if analytics.get_node("Tabs").current_tab == 3 else "Analytics"
	for key in ["Studio","Analytics","Archive"]:
		menu.get_node(key).theme_type_variation = &"NavSelected" if key == active else &"RailAction"


func show_studio() -> void:
	if not world.get_node("API").pending.is_empty(): return
	display_page(studio)
	studio.refresh()


func show_analytics() -> void:
	if not world.get_node("API").pending.is_empty(): return
	display_page(analytics)
	analytics.refresh(world.run_id)


func show_world() -> void:
	$Pages.hide()
	world.show()
	world.get_node("HUD").show()
	world.get_node("Cameras").process_mode = Node.PROCESS_MODE_INHERIT


func review_event(rid: String, tick: int) -> void:
	var api = world.get_node("API")
	if api.state.is_empty() or not api.pending.is_empty():
		analytics.get_node("Status").text = "Tunggu sinkronisasi dunia sebelum membuka rekaman."
		return
	show_world()
	world.panel.get_node("Bar/Box/Controls/Experiments").button_pressed = true
	api.review(rid,tick,true)
