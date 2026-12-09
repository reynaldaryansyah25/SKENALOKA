extends VBoxContainer

signal command_requested(kind: String, speed: int, reference: String)
signal review_requested(rid: String, tick: int)
signal live_requested

@onready var runs: OptionButton = $RunRow/Runs
@onready var snapshots: OptionButton = $CheckpointRow/Snapshots
@onready var tick: SpinBox = $HistoryRow/Tick
var state := {}
var records := {}
var reviewing := false
var online := false
var pending := false


func _ready() -> void:
	$CheckpointRow/Save.pressed.connect(func(): command_requested.emit("checkpoint", 0, ""))
	$BranchRow/Restore.pressed.connect(func(): command_requested.emit("restore", 0, selected(snapshots)))
	$BranchRow/Fork.pressed.connect(func(): command_requested.emit("fork_ab", 0, selected(snapshots)))
	$BranchRow/Food.pressed.connect(func(): command_requested.emit("add_food_12", 0, ""))
	$RunRow/Switch.pressed.connect(func(): command_requested.emit("switch_run", 0, selected(runs)))
	$HistoryRow/Review.pressed.connect(func():
		reviewing = true
		availability(online, pending)
		review_requested.emit(selected(runs), int(tick.value)))
	$HistoryRow/Live.pressed.connect(func(): live_requested.emit())
	runs.item_selected.connect(func(_i): update_range(); availability(online, pending))
	availability(false, false)


func selected(menu: OptionButton) -> String:
	return "" if menu.selected < 0 else str(menu.get_item_metadata(menu.selected))


func populate(menu: OptionButton, entries: Array, key: String, preferred: String) -> void:
	menu.clear()
	for item in entries:
		var id: String = item[key]
		var label: String
		if key == "run_id":
			label = "%s · %s · t%d" % [item.label, id.left(8), item.head_tick]
		else:
			label = "t%d · %s · %s" % [item.tick, records[item.run_id].label, id.left(8)]
		menu.add_item(label)
		menu.set_item_metadata(menu.item_count - 1, id)
		if preferred == id:
			menu.select(menu.item_count - 1)


func show_state(data: Dictionary) -> void:
	var old_run := selected(runs)
	var old_snap := selected(snapshots)
	var new_active: bool = state.is_empty() or data.world.run_id != state.world.run_id
	var changed: bool = state.is_empty() or state.catalog != data.catalog or new_active
	reviewing = data.mode == "replay"
	if changed:
		for r in data.catalog.runs:
			records[r.run_id] = r
		populate(runs, data.catalog.runs, "run_id", data.world.run_id if new_active else old_run)
		if data.catalog.snapshots.size() > snapshots.item_count:
			old_snap = data.catalog.snapshots.back().snapshot_id
		populate(snapshots, data.catalog.snapshots, "snapshot_id", old_snap)
	state = data
	update_range()
	var stock := 0
	for facility in data.world.facilities:
		if facility.facility_id == "gudang":
			stock = int(facility.food_stock)
	var context := "%s · Gudang %d pangan" % [records[data.world.run_id].label, stock]
	if reviewing:
		var active: Dictionary = records[data.catalog.active_run_id]
		context += "    |    Live %s · t%d" % [active.label, active.head_tick]
	$Context.text = context
	availability(online, pending)


func update_range() -> void:
	var r: Dictionary = records.get(selected(runs), {})
	if not r.is_empty():
		tick.min_value = r.fork_tick
		tick.max_value = r.head_tick


func availability(connected: bool, waiting: bool) -> void:
	online = connected
	pending = waiting
	var locked := not online or pending or state.is_empty()
	var frozen := locked or reviewing
	$CheckpointRow/Save.disabled = frozen
	$BranchRow/Fork.disabled = frozen or snapshots.item_count == 0
	$BranchRow/Restore.disabled = $BranchRow/Fork.disabled
	var active: Dictionary = {} if state.is_empty() else records.get(state.world.run_id, {})
	$BranchRow/Food.disabled = frozen or active.get("label") != "B" or active.get("intervened") == 1
	$RunRow/Switch.disabled = frozen or active.get("run_id") == selected(runs)
	$HistoryRow/Review.disabled = locked or state.get("playing", false)
	$HistoryRow/Review.tooltip_text = "Jeda simulasi untuk meninjau riwayat."
	$HistoryRow/Live.disabled = not reviewing
