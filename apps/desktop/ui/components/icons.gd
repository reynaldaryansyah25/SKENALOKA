extends RefCounted

const STRIP := preload("res://ui/components/simbol.svg")
const NAMES := ["studio", "chart", "world", "archive", "open", "refresh", "create", "person", "clock", "experiment", "compass", "follow", "orbit", "camera", "leaf", "stock", "wallet", "grain", "step", "pause", "journal"]
static var cache := {}

static func get_icon(key: String) -> AtlasTexture:
	if not cache.has(key):
		var texture := AtlasTexture.new()
		texture.atlas=STRIP
		texture.region=Rect2(NAMES.find(key)*24,0,24,24)
		cache[key]=texture
	return cache[key]

static func decorate(button: Button,key: String,width:=18) -> void:
	button.icon=get_icon(key)
	button.add_theme_constant_override("icon_max_width",width)
	button.add_theme_color_override("icon_normal_color",Color("#d6c49d"))
