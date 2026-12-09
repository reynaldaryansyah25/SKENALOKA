extends SceneTree

func _initialize() -> void:
	var out := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	if out == null:
		quit(1)
		return
	out.store_line(Engine.get_license_text())
	for component in Engine.get_copyright_info():
		out.store_line("\n"+str(component.name))
		for part in component.parts:
			out.store_line("\n".join(part.copyright))
			out.store_line(str(part.license))
	var licenses := Engine.get_license_info()
	for key in licenses:
		out.store_line("\n"+str(key)+"\n"+str(licenses[key]))
	out.close()
	quit(0)
