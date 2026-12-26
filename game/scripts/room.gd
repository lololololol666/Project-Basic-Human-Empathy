extends Node3D

var window_light: OmniLight3D
var laptop: StaticBody3D
var door: StaticBody3D

func block(at: Vector3, size: Vector3, tint: String, solid := true, glow := false):
	var body := StaticBody3D.new()
	add_child(body)
	body.position = at
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	mat.emission_enabled = glow
	mat.emission = Color(tint)
	mesh.material_override = mat
	body.add_child(mesh)
	if solid:
		var hit := CollisionShape3D.new()
		hit.shape = BoxShape3D.new()
		hit.shape.size = size
		body.add_child(hit)
	return body

func lamp(at: Vector3, tint: String, energy: float, radius: float):
	var light := OmniLight3D.new()
	add_child(light)
	light.position = at
	light.light_color = Color(tint)
	light.light_energy = energy
	light.omni_range = radius
	return light

func _ready():
	var wood := "704939"
	var steel := "263039"
	block(Vector3(0,-0.1,0),Vector3(8,0.2,6),"43383a")
	block(Vector3(0,3.1,0),Vector3(8,0.2,6),"726963")
	for side in [-1,1]:
		block(Vector3(4*side,1.5,0),Vector3(0.2,3,6),"555764")
		block(Vector3(0,1.5,3*side),Vector3(8,3,0.2),"465059")
		block(Vector3(0,0.08,2.88*side),Vector3(8,0.16,0.04),steel)
		for z in [-2.75,-2.15]:
			block(Vector3(side,0.36,z),Vector3(0.09,0.72,0.09),steel)
	block(Vector3(0,0.76,-2.45),Vector3(2.25,0.1,0.88),wood)
	block(Vector3(0,0.84,-2.4),Vector3(0.66,0.06,0.41),steel)
	laptop = block(Vector3(0,1.08,-2.6),Vector3(0.66,0.44,0.05),steel)
	block(Vector3(0,1.08,-2.57),Vector3(0.59,0.37,0.01),"154558",false,true)
	for i in 4:
		block(Vector3(-0.13,1.2-i*0.04,-2.56),Vector3(0.22-i*0.04,0.012,0.01),"72ffc6",false,true)
	# Chair pulled aside, bed, pillow and chest.
	block(Vector3(1,0.25,-1.37),Vector3(0.55,0.5,0.5),steel)
	block(Vector3(1,0.73,-1.14),Vector3(0.55,0.5,0.08),wood)
	block(Vector3(-3,0.22,1.55),Vector3(1.5,0.44,2.5),wood)
	block(Vector3(-3,0.55,1.55),Vector3(1.46,0.22,2.46),"959596")
	block(Vector3(-3,0.69,1.25),Vector3(1.49,0.12,1.85),"384962")
	block(Vector3(-3,0.74,2.48),Vector3(0.95,0.16,0.41),"dacbb8")
	block(Vector3(3.42,0.59,-2.1),Vector3(0.85,1.18,1.25),wood)
	for i in 3:
		block(Vector3(2.98,0.23+i*0.36,-2.1),Vector3(0.07,0.06,0.35),steel)
	door = block(Vector3(1.8,1.12,2.84),Vector3(1.15,2.24,0.1),wood)
	block(Vector3(1.38,1,2.73),Vector3(0.15,0.08,0.13),"dda663")
	block(Vector3(-3.86,1.8,-1.45),Vector3(0.05,1.55,2.2),"173057",false,true)
	for i in 5:
		block(Vector3(-3.8,1.8,-2.55+i*0.55),Vector3(0.07,1.6,0.05),steel)
	block(Vector3(-3.75,1,-1.45),Vector3(0.28,0.09,2.4),wood)
	window_light = lamp(Vector3(-3.4,2,-1.4),"82afff",1,9)
	block(Vector3(-0.83,1.1,-2.49),Vector3(0.05,0.6,0.05),steel)
	block(Vector3(-0.83,1.45,-2.49),Vector3(0.34,0.25,0.3),"ffb266",false,true)
	lamp(Vector3(-0.77,1.33,-2.22),"ffad73",2,4)
	lamp(Vector3(0,2.55,1),"c5c6ff",0.65,7)
	lamp(Vector3(0,1.12,-2.28),"64ffdf",0.45,1.6)

func illuminate(seconds: float):
	var sun := clampf(0.5 - cos(seconds * TAU / 86400),0,1)
	window_light.light_energy = 0.8 + sun * 4
	window_light.light_color = Color("82afff").lerp(Color("fff3d7"),sun)
