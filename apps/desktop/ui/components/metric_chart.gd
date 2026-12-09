extends Control

var title := ""
var unit := ""
var points: Array = []
var overlay: Array = []
var bars := false
var run_label := ""


func plot(caption: String, units: String, series: Array, identity: String, comparison := false) -> void:
	title = caption
	unit = units
	overlay=[]
	points = series
	run_label = identity
	bars = comparison
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var ink := Color("#e9ede2")
	var muted := Color("#a1bbb2")
	var accent := Color("#9bc7a4")
	var gold := Color("#e8bc7c")
	draw_style_box(get_theme_stylebox("panel", "PanelContainer"), Rect2(Vector2.ZERO, size))
	draw_string(font,Vector2(16,28),title,HORIZONTAL_ALIGNMENT_LEFT,size.x-32,18,ink)
	draw_string(font,Vector2(16,49),run_label,HORIZONTAL_ALIGNMENT_LEFT,size.x-32,13,muted)
	if points.is_empty():
		draw_string(font,Vector2(20,85),"Belum ada data pada run ini.",HORIZONTAL_ALIGNMENT_LEFT,-1,15,muted)
		return
	var top := 87.0
	var bottom := size.y-45.0
	var left := 52.0
	var right := size.x-25.0
	var maximum := 1.0
	for p in points+overlay:
		maximum = maxf(maximum, float(p.value))
	draw_line(Vector2(left,top),Vector2(left,bottom),muted)
	draw_line(Vector2(left,bottom),Vector2(right,bottom),muted)
	draw_string(font,Vector2(4,top+4),str(int(maximum)),HORIZONTAL_ALIGNMENT_RIGHT,left-10,13,ink)
	draw_string(font,Vector2(4,bottom), "0",HORIZONTAL_ALIGNMENT_RIGHT,left-10,13,ink)
	draw_string(font,Vector2(left,top-4),unit,HORIZONTAL_ALIGNMENT_LEFT,-1,13,muted)
	for division in range(1,5):
		var level := lerpf(bottom,top,division/4.0)
		draw_line(Vector2(left,level),Vector2(right,level),Color(0.39,0.49,0.42,0.34))
		var value := maximum*division/4.0
		if division < 4 and is_equal_approx(value, roundf(value)):
			draw_string(font,Vector2(4,level+4),str(int(value)),HORIZONTAL_ALIGNMENT_RIGHT,left-10,12,muted)
	var previous := Vector2.ZERO
	for i in points.size():
		var fraction: float = (i+0.5)/points.size() if bars else float(i)/maxi(1,points.size()-1)
		var x := lerpf(left,right,fraction)
		var y := bottom-(bottom-top)*float(points[i].value)/maximum
		if bars:
			var wide := minf(64,(right-left)/5)
			draw_rect(Rect2(x-wide/2,y,wide,bottom-y),accent if i==0 else gold)
			draw_string(font,Vector2(x-22,y-3),str(int(points[i].value)),HORIZONTAL_ALIGNMENT_CENTER,44,14,ink)
		elif i>0:
			draw_line(previous,Vector2(x,y),accent,2,true)
		if not bars and (i==0 or i==points.size()-1):
			draw_circle(Vector2(x,y),3,accent)
		var stride := maxi(1, ceili(float(points.size()-1) / maxi(1, floori((right-left)/90.0))))
		if bars or i==0 or i==points.size()-1 or (i % stride == 0 and i+stride/2 < points.size()-1):
			draw_string(font,Vector2(x-25,bottom+16),str(points[i].label),HORIZONTAL_ALIGNMENT_CENTER,50,13,ink)
		previous = Vector2(x,y)
	if not overlay.is_empty():
		for i in overlay.size():
			var x:=lerpf(left,right,float(i)/maxi(1,overlay.size()-1))
			var y:=bottom-(bottom-top)*float(overlay[i].value)/maximum
			if i>0: draw_line(previous,Vector2(x,y),gold,2,true)
			if i==0 or i==overlay.size()-1: draw_circle(Vector2(x,y),3,gold)
			previous=Vector2(x,y)
	draw_string(font,Vector2(left,size.y-10),"Cabang" if bars else "Tick model",HORIZONTAL_ALIGNMENT_CENTER,right-left,13,muted)
