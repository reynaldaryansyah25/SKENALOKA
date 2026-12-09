extends Node

# Tick 0 opens at 06:30. Elapsed minutes always come from the selected backend record.
const HOURS := [0.,4.75,6.5,9.,12.,15.,17.25,18.5,19.5,24.]
const ALT := [36.,7.,15.,45.,74.,49.,16.,4.,33.,36.]
const BEARING := [-48.,-86.,-80.,-67.,-20.,57.,80.,87.,-45.,-48.]
const ENERGY := [.15,.16,.92,1.06,1.22,1.10,.86,.30,.15,.15]
const SKY := ["445779","675e71","ffe8c4","faf6e9","ffffff","ffecd7","ffa967","bd8890","304263","445779"]
const AMBIENT := ["586f91","7c8495","b6b4a1","d5d7cb","e1e6e3","d7c8b5","c4a087","8f8290","586f91","586f91"]
const SUN := ["849dc5","d9aa99","ffde9f","fff0d3","fff7ea","ffe3b6","ffa95d","ff8864","91a7ce","849dc5"]
var sun: DirectionalLight3D
var env: Environment
var lamps: Array[OmniLight3D] = []
var hour := 6.5
var phase := "pagi"
var minute := -1
var ridges: Array[ShaderMaterial]=[]

func configure(world: Node3D) -> void:
	sun=world.get_node("MorningSun")
	ridges=world.get_node("Village/Landscape").distant_materials
	env=world.get_node("WorldEnvironment").environment.duplicate(true)
	world.get_node("WorldEnvironment").environment=env
	for house in world.get_node("Village/Buildings").get_children():
		var lamp := OmniLight3D.new()
		lamp.position=Vector3(1.05,2.24,2.96)
		lamp.light_color=Color("#ffb660")
		lamp.omni_range=6.25 if house.kind in [1,3] else 4.4
		lamp.omni_attenuation=1.14
		house.add_child(lamp)
		lamps.append(lamp)
		var bulb:=SphereMesh.new()
		bulb.radius=.055; bulb.height=.11
		var mat:=StandardMaterial3D.new()
		mat.emission_enabled=true
		mat.emission=Color("#ffd088")
		var fixture:=MeshInstance3D.new()
		fixture.mesh=bulb; fixture.material_override=mat
		lamp.add_child(fixture)
	apply_minutes(0)

func apply_minutes(elapsed: int) -> void:
	if elapsed==minute: return
	minute=elapsed
	hour=fposmod(390.+elapsed,1440.)/60.
	phase="malam" if hour<5. or hour>=18.5 else ("pagi" if hour<10. else ("siang" if hour<16. else "sore"))
	var i:=0
	while i<HOURS.size()-2 and hour>HOURS[i+1]: i+=1
	var t:=smoothstep(HOURS[i],HOURS[i+1],hour)
	var altitude:=deg_to_rad(lerpf(ALT[i],ALT[i+1],t))
	var azimuth:=deg_to_rad(lerpf(BEARING[i],BEARING[i+1],t))
	sun.rotation=Vector3(-altitude,azimuth,0)
	sun.light_energy=lerpf(ENERGY[i],ENERGY[i+1],t)
	sun.light_color=Color(SUN[i]).lerp(Color(SUN[i+1]),t)
	var night:=1.-smoothstep(4.8,6.25,hour) if hour<12 else smoothstep(17.75,19.25,hour)
	env.ambient_light_color=Color(AMBIENT[i]).lerp(Color(AMBIENT[i+1]),t)
	env.ambient_light_energy=lerpf(.60,.125,night)
	env.ambient_light_sky_contribution=.26
	env.fog_light_color=env.ambient_light_color
	env.fog_density=.00155+night*.0009
	env.sky.sky_material.set_shader_parameter("sky_tint",Color(SKY[i]).lerp(Color(SKY[i+1]),t))
	env.sky.sky_material.set_shader_parameter("night",night)
	for mat in ridges:
		mat.set_shader_parameter("night",night)
		mat.set_shader_parameter("sunlight",sun.global_basis.z.normalized())
	for lamp in lamps:
		lamp.visible=night>.015
		lamp.light_energy=3.75*night
