extends VBoxContainer

signal historical_world(rid: String, tick: int)

const MEASURES := {"hungry":["Warga lapar","orang"],"warehouse":["Stok gudang","unit pangan"],
	"consumed":["Pangan dikonsumsi","unit pangan"],"purchases":["Pembelian","transaksi"]}
@onready var api := $API
@onready var runs: OptionButton = $Heading/Runs
@onready var activity := $Tabs/Aktivitas
@onready var people: OptionButton = activity.get_node("Filters/Agents")
@onready var events: ItemList = activity.get_node("Split/Events")
@onready var comparison := $Tabs/Eksperimen
@onready var measure: OptionButton = comparison.get_node("ChartHeader/Measure")
var catalog: Array = []
var report := {}
var pair := {}
var page := {}
var selected_event := {}
var generation := 0
var timeline_token := 0
var comparison_token := 0
var detail_token := 0


const Icons := preload("res://ui/components/icons.gd")

func _ready() -> void:
	Icons.decorate($Heading/Refresh,"refresh",15)
	for index in 4:
		$Tabs.set_tab_icon(index,Icons.get_icon(["chart","person","experiment","archive"][index]))
	$Heading/Refresh.pressed.connect(func(): refresh(chosen(runs)))
	runs.item_selected.connect(func(_i): refresh(chosen(runs)))
	people.item_selected.connect(func(_i): load_events())
	events.item_selected.connect(event_selected)
	activity.get_node("Filters/Older").pressed.connect(func(): load_events(int(page.older_before)))
	activity.get_node("Filters/Latest").pressed.connect(load_events)
	activity.get_node("Filters/Replay").pressed.connect(func():
		if not selected_event.is_empty():
			historical_world.emit(selected_event.run_id,int(selected_event.tick)))
	comparison.get_node("Selectors/A").item_selected.connect(func(_i): populate_b())
	comparison.get_node("Selectors/B").item_selected.connect(func(_i): load_pair())
	for key in MEASURES:
		add_option(measure,MEASURES[key][0],key)
	measure.item_selected.connect(func(_i): draw_pair())


func chosen(menu: OptionButton) -> String:
	return "" if menu.selected < 0 else str(menu.get_item_metadata(menu.selected))


func add_option(menu: OptionButton, title: String, id: String) -> void:
	menu.add_item(title)
	menu.set_item_metadata(menu.item_count-1,id)


func short_run(r: Dictionary) -> String:
	return "%s · %s" % [r.label,str(r.run_id).left(8)]


func reset_event() -> void:
	detail_token += 1
	selected_event = {}
	activity.get_node("Filters/Replay").disabled = true
	activity.get_node("Split/Detail").text = "Pilih event untuk memeriksa rekamannya."


func refresh(preferred := "") -> void:
	generation += 1
	var token := generation
	timeline_token += 1
	comparison_token += 1
	report = {}
	page = {}
	pair = {}
	reset_event()
	$Tabs.hide()
	$Status.text = "Membaca arsip simulasi…"
	var live: Dictionary = await api.fetch("/state")
	if token != generation: return
	if not live.get("catalog") is Dictionary or not live.catalog.get("runs") is Array:
		$Status.text = live.get("failure","Katalog run tidak tersedia.")
		return
	catalog = live.catalog.runs
	runs.clear()
	var target: String = live.catalog.active_run_id if preferred.is_empty() else preferred
	var archive := PackedStringArray()
	for r in catalog:
		add_option(runs, short_run(r),r.run_id)
		if r.run_id == target: runs.select(runs.item_count-1)
		archive.append("%s   ·   t%d–%d   ·   induk %s   ·   checkpoint %s%s" % [short_run(r),
			r.fork_tick,r.head_tick,str(r.parent_run_id).left(8) if r.parent_run_id != null else "—",
			str(r.snapshot_id).left(8) if r.snapshot_id != null else "—","   ·   intervensi tercatat" if r.intervened else ""])
	archive.append("\nCheckpoint")
	for snap in live.catalog.snapshots:
		archive.append("t%d   ·   %s   ·   run %s   ·   %s" % [snap.tick,snap.snapshot_id,snap.run_id,snap.created_at])
	if live.catalog.snapshots.is_empty(): archive.append("Belum ada checkpoint.")
	$Tabs/Arsip/History.text = "\n".join(archive)
	var data: Dictionary = await api.fetch("/analytics/%s/overview" % chosen(runs))
	if token != generation: return
	if not data.get("metrics") is Dictionary or not data.get("history") is Array:
		$Status.text = data.get("failure","Ringkasan tidak tersedia.")
		return
	report = data
	$Status.text = "%s    /    Tick %d  ·  %d menit simulasi" % [data.project_name, data.tick, data.elapsed_minutes]
	$Status.tooltip_text = "Skenario %s  ·  Run aktif %s" % [data.scenario, data.active_run_id]
	var m: Dictionary = data.metrics
	var cards = $Tabs/Ringkasan/Metrics
	for old in cards.get_children():
		cards.remove_child(old)
		old.queue_free()
	for entry in [["Warga",m.agents],["Lapar ≥6/12",m.hungry],["Pangan fasilitas",m.food],["Pembelian",m.purchases]]:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation",1)
		var label := Label.new()
		label.text = entry[0]
		label.modulate = Color("#c3cdbb")
		var number := Label.new()
		number.text = str(int(entry[1]))
		number.add_theme_font_size_override("font_size",27)
		number.modulate = Color("#edca90")
		cards.add_child(card)
		card.add_child(box)
		box.add_child(label)
		box.add_child(number)
	$Tabs/Ringkasan/Stats.text = "Sejak awal run   ·   %d pangan dikonsumsi   ·   %d tindakan sah   ·   %d ditolak" % [
		m.consumed,m.accepted,m.rejected]
	var points := []
	for p in data.history:
		points.append({"label":int(p.tick),"value":p.warehouse})
	$Tabs/Ringkasan/Stock.plot("Stok gudang", "unit pangan", points, short_run(data.run))
	people.clear()
	add_option(people,"Semua warga dan event desa","")
	for a in data.agents:
		add_option(people,"%s · %s" % [a.name,a.agent_id],a.agent_id)
	var menu: OptionButton = comparison.get_node("Selectors/A")
	menu.clear()
	for r in catalog:
		if r.label == "A": add_option(menu, short_run(r),r.run_id)
	$Tabs.show()
	populate_b()
	load_events()


func load_events(before := 0) -> void:
	if report.is_empty(): return
	timeline_token += 1
	var token := timeline_token
	reset_event()
	page = {}
	events.clear()
	activity.get_node("Filters/Older").disabled = true
	var params := "?tick=%d" % int(report.tick)
	if before>0: params += "&before=%d" % before
	if not chosen(people).is_empty(): params += "&agent=" + chosen(people).uri_encode()
	var result: Dictionary = await api.fetch("/analytics/%s/timeline%s" % [report.run.run_id,params])
	if timeline_token != token: return
	if not result.get("events") is Array:
		activity.get_node("Identity").text = result.get("failure","Riwayat tidak tersedia.")
		return
	page = result
	var a = page.agent
	activity.get_node("Identity").text = ("%s · %s · %s → %s\n" % [a.name,a.role,a.current_action,a.current_goal] if a is Dictionary else "") + "%d tindakan sah   ·   %d ditolak" % [page.accepted,page.rejected]
	for e in page.events:
		var who: String = e.agent_id if e.agent_id != null else "Desa"
		events.add_item("t%d   #%d    %s    %s" % [e.tick,e.sequence,who,e.event_type])
	activity.get_node("Filters/Older").disabled = page.older_before == null
	if page.events.is_empty(): activity.get_node("Split/Detail").text = "Belum ada tindakan tercatat."


func event_selected(index: int) -> void:
	reset_event()
	var token := detail_token
	var e: Dictionary = page.events[index]
	var data: Dictionary = await api.fetch("/analytics/%s/event?sequence=%d" % [e.run_id,e.sequence])
	if token != detail_token: return
	var detail: RichTextLabel = activity.get_node("Split/Detail")
	if not data.get("event") is Dictionary:
		detail.text = data.get("failure","Detail tidak tersedia.")
		return
	selected_event = data.event
	activity.get_node("Filters/Replay").disabled = false
	var lines := PackedStringArray([str(e.event_id), "Tick %d  ·  %s" % [e.tick,e.event_type]])
	var p: Dictionary = selected_event.payload
	if p.has("decision"):
		lines.append("Lapar %d → %d    Energi %d → %d" % [e.hunger_before,e.hunger_after,e.energy_before,e.energy_after])
		lines.append("%s  ·  %s  ·  %s" % [p.decision.policy_id,p.result.proposal.kind,p.result.reason])
		for c in p.decision.candidates:
			lines.append("%d   %s → %s" % [c.score,c.goal,c.destination])
	lines.append(JSON.stringify(p,"  "))
	detail.text = "\n".join(lines)


func populate_b() -> void:
	var a := chosen(comparison.get_node("Selectors/A"))
	var b: OptionButton = comparison.get_node("Selectors/B")
	b.clear()
	for baseline in catalog:
		if baseline.run_id == a:
			for r in catalog:
				if r.label=="B" and r.snapshot_id==baseline.snapshot_id:
					add_option(b,short_run(r),r.run_id)
	load_pair()


func load_pair() -> void:
	comparison_token += 1
	var token := comparison_token
	pair = {}
	draw_pair()
	var a := chosen(comparison.get_node("Selectors/A"))
	var b := chosen(comparison.get_node("Selectors/B"))
	if a.is_empty() or b.is_empty(): return
	var data: Dictionary = await api.fetch("/analytics/%s/compare?other=%s" % [a,b])
	if token != comparison_token: return
	if not data.get("absolute_delta") is Dictionary:
		comparison.get_node("Identity").text = data.get("failure","Perbandingan tidak tersedia.")
		return
	var samples: Array=[]
	for rid in [a,b]:
		var overview: Dictionary=await api.fetch("/analytics/%s/overview" % rid)
		if token!=comparison_token: return
		var series: Array=[]
		for row in overview.get("history",[]):
			if row.tick>=data.start_tick and row.tick<=data.end_tick:
				series.append({"label":int(row.tick),"value":row.warehouse})
		samples.append(series)
	pair = data
	pair.series=samples
	draw_pair()


func draw_pair() -> void:
	var chart = comparison.get_node("Plots/Bars")
	var trend=comparison.get_node("Plots/Trend")
	var indicators=comparison.get_node("Indicators")
	for child in indicators.get_children():
		indicators.remove_child(child)
		child.queue_free()
	if pair.is_empty():
		comparison.get_node("Finding").text=""
		comparison.get_node("Identity").tooltip_text = ""
		trend.plot("Perkembangan stok gudang","unit pangan",[],"")
		comparison.get_node("Identity").text = "Pilih pasangan A/B dari satu checkpoint di panel Eksperimen."
		comparison.get_node("Values").text = ""
		chart.plot("Perbandingan cabang","",[],"",true)
		return
	var end_note: String = {"common_horizon":"Horizon dibatasi ke tick bersama","at_checkpoint":"Cabang berada di checkpoint","comparable":"Siap dibandingkan · horizon setara"}[pair.status]
	var treatment := "Tanpa intervensi" if pair.B.interventions.is_empty() else "Gudang +%d pada t%d" % [pair.B.interventions[0].delta,pair.B.interventions[0].tick]
	var identity: Label = comparison.get_node("Identity")
	identity.text = "Tick %d–%d    ·    %s    ·    %s" % [pair.start_tick,pair.end_tick,treatment,end_note]
	identity.tooltip_text = "Head A %d / B %d   ·   Induk %s   ·   Snapshot %s" % [pair.A.head_tick,pair.B.head_tick,pair.parent_run_id,pair.snapshot_id]
	for i in MEASURES.size():
		var id: String=MEASURES.keys()[i]
		var box:=PanelContainer.new()
		box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var stack:=VBoxContainer.new()
		stack.add_theme_constant_override("separation",3)
		var name_row:=HBoxContainer.new()
		var symbol:=TextureRect.new()
		symbol.texture=Icons.get_icon(["person","stock","grain","wallet"][i])
		symbol.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		symbol.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		symbol.custom_minimum_size=Vector2(17,17)
		symbol.modulate=Color("#e4c893")
		name_row.add_child(symbol)
		var title:=Label.new()
		title.text=MEASURES[id][0]
		title.add_theme_font_size_override("font_size",13)
		name_row.add_child(title)
		stack.add_child(name_row)
		var values:=Label.new()
		values.text="A %d    B %d     Δ %d" % [pair.A.metrics[id],pair.B.metrics[id],pair.absolute_delta[id]]
		values.add_theme_color_override("font_color",Color("#efdab6"))
		stack.add_child(values)
		box.add_child(stack)
		indicators.add_child(box)
	comparison.get_node("Values").hide()
	trend.plot("Perkembangan stok gudang","unit pangan",pair.series[0],"A · Acuan (hijau)     B · Intervensi (emas)")
	if pair.series[1].size()==pair.series[0].size(): trend.overlay=pair.series[1]
	trend.queue_redraw()
	comparison.get_node("Finding").text="Pada tick %d, selisih stok gudang kedua cabang adalah %d unit pangan." % [pair.end_tick,pair.absolute_delta.warehouse]
	var key := chosen(measure)
	chart.plot(MEASURES[key][0],MEASURES[key][1],[{"label":"A","value":pair.A.metrics[key]},
		{"label":"B","value":pair.B.metrics[key]}],"A %s   /   B %s" % [str(pair.A.run_id).left(8),str(pair.B.run_id).left(8)],true)
