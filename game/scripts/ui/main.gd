extends Node3D

const World = preload("../sim/world.gd")
const Room = preload("../room.gd")
const Outside = preload("../outside.gd")
var sim := World.new(0)
var room := Room.new()
var outside: Node3D
var outside_world: RefCounted
var actor := CharacterBody3D.new()
var eye := Camera3D.new()
var ray := RayCast3D.new()
var hud := CanvasLayer.new()
var mode := ""
var sensitivity := 0.0025
var prompt: Label
var clock_label: Label
var history := "Type help for local commands."
var folder := "/home/ash"
var settings_from_pause := false

func _ready():
	add_child(room)
	add_child(actor)
	var collider := CollisionShape3D.new()
	collider.shape = CapsuleShape3D.new()
	collider.shape.radius = 0.26
	collider.shape.height = 1.78
	collider.position.y = 0.89
	actor.add_child(collider)
	actor.add_child(eye)
	eye.position.y = 1.57
	eye.add_child(ray)
	ray.target_position = Vector3(0,0,-2.2)
	ray.add_exception(actor)
	add_child(hud)
	reset_pose()
	menu()

func reset_pose():
	show_area()
	face(0, -0.34 if sim.area == "residence" else 0.0)

func face(yaw: float, pitch: float):
	actor.position = sim.location
	actor.velocity = Vector3.ZERO
	actor.rotation.y = yaw
	eye.rotation.x = pitch
	actor.reset_physics_interpolation()
	ray.force_raycast_update()

## Only the space the player is in is in the scene tree.
func show_area():
	if outside and outside_world != sim:
		if outside.is_inside_tree():
			remove_child(outside)
		outside.free()
		outside = null
	if sim.area == "outside":
		if not outside:
			outside = Outside.new(sim.layout())
			outside_world = sim
		if room.is_inside_tree():
			remove_child(room)
		if not outside.is_inside_tree():
			add_child(outside)
		outside.illuminate(sim.seconds)
	else:
		if outside and outside.is_inside_tree():
			remove_child(outside)
		if not room.is_inside_tree():
			add_child(room)
		room.illuminate(sim.seconds)

func leave():
	sim.go_outside()
	show_area()
	# Look down the street rather than at the boundary wall.
	face(PI, 0.0)

func enter():
	sim.go_home()
	show_area()
	face(0, 0.0)

## What the player is looking at: "laptop", "exit", "home", "locked" or "".
func focus() -> String:
	var target := ray.get_collider()
	if target == null:
		return ""
	if sim.area == "residence":
		return "laptop" if target == room.laptop else ("exit" if target == room.door else "")
	if not target.has_meta("property_id"):
		return ""
	return "home" if target.get_meta("property_id") == sim.layout().home else "locked"

func prompt_text() -> String:
	match focus():
		"laptop": return "[E]   Tier 1 laptop"
		"exit": return "[E]   Go outside"
		"home": return "[E]   Go home"
		"locked":
			# A street address is public; who lives or works there is not.
			var id: String = ray.get_collider().get_meta("property_id")
			return sim.layout().buildings[id].address + "   -   Locked"
	return ""

func interact():
	match focus():
		"laptop": desktop()
		"exit": leave()
		"home": enter()

func _notification(what):
	# A space that is detached from the tree is not freed automatically.
	if what == NOTIFICATION_PREDELETE:
		for space in [room, outside]:
			if is_instance_valid(space) and not space.is_inside_tree():
				space.free()

func screen(next: String):
	for child in hud.get_children():
		hud.remove_child(child)
		child.queue_free()
	mode = next
	sim.paused = mode not in ["walk","desktop"]
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if mode == "walk" else Input.MOUSE_MODE_VISIBLE

func panel(at: Vector2, size: Vector2, tint := "101820") -> VBoxContainer:
	var bg := ColorRect.new()
	bg.position = at
	bg.size = size
	bg.color = Color(tint)
	hud.add_child(bg)
	var box := VBoxContainer.new()
	bg.add_child(box)
	box.position = Vector2(18,12)
	box.size = size - Vector2(36,24)
	box.add_theme_constant_override("separation",8)
	return box

func label(parent: Node, title: String, font := 18, tint := "ddedef") -> Label:
	var item := Label.new()
	item.text = title
	item.add_theme_font_size_override("font_size",font)
	item.add_theme_color_override("font_color",Color(tint))
	parent.add_child(item)
	return item

func button(parent: Node, title: String, action: Callable, enabled := true):
	var item := Button.new()
	item.text = title
	item.custom_minimum_size = Vector2(112,36)
	item.disabled = not enabled
	item.pressed.connect(action)
	parent.add_child(item)
	return item

func menu(pausing := false, message := ""):
	screen("pause" if pausing else "menu")
	var box := panel(Vector2(60,66),Vector2(440,516),"091217f4")
	label(box,"P B H E    /    02.1",16,"77e5c9")
	label(box,"Paused" if pausing else "Basic Human Empathy",31)
	if pausing:
		button(box,"Resume",walk)
		button(box,"Save Game",func(): menu(true,"Saved" if sim.save_slot() else "Save failed"))
		button(box,"Main Menu",menu)
		label(box,"Unsaved progress will be lost on return.",15)
	else:
		var available := World.new(0).load_slot()
		button(box,"New Game",func(): start(false))
		button(box,"Continue",func(): start(true),available)
		button(box,"Load Game",load_menu,available)
		if not available and FileAccess.file_exists(World.SLOT):
			message = "Save unreadable or incompatible."
	button(box,"Settings",func(): preferences(pausing))
	if not pausing:
		button(box,"Exit",get_tree().quit)
	label(box,message,16,"ffd091")

func load_menu():
	screen("load")
	var box := panel(Vector2(330,180),Vector2(492,250))
	var preview := World.new(0)
	label(box,"Load Game",26)
	if preview.load_slot():
		var place := "Residence" if preview.area == "residence" else "Outside"
		button(box,place + "    /    " + preview.clock(),func(): start(true))
	else:
		label(box,"Save unavailable")
	button(box,"Back",menu)

func start(restore: bool):
	var next := World.new(randi())
	if restore and not next.load_slot():
		menu(false,"Could not load save.")
		return
	if not next.ensure_world():
		menu(false,"Could not create the world.")
		return
	sim = next
	folder = sim.device.cwd
	history = "Type help for local commands."
	reset_pose()
	walk()

func preferences(pausing: bool):
	settings_from_pause = pausing
	screen("settings")
	var box := panel(Vector2(350,110),Vector2(452,428))
	label(box,"Settings",26)
	options(box)
	button(box,"Back",func(): menu(pausing))

func slider(box: Node, value: float, update: Callable):
	var bar := HSlider.new()
	bar.max_value = 100
	bar.value = value
	bar.value_changed.connect(update)
	box.add_child(bar)

func options(box: Node):
	label(box,"Mouse sensitivity")
	slider(box,sensitivity * 20000,func(v): sensitivity = maxf(v,1) / 20000)
	label(box,"Master volume")
	slider(box,AudioServer.get_bus_volume_linear(0)*100,func(v): AudioServer.set_bus_volume_linear(0,v/100.0))
	var full := CheckButton.new()
	full.text = "Fullscreen"
	full.button_pressed = get_window().mode == Window.MODE_FULLSCREEN
	full.toggled.connect(func(on): get_window().mode = Window.MODE_FULLSCREEN if on else Window.MODE_WINDOWED)
	box.add_child(full)

func walk():
	screen("walk")
	label(hud,"+",18).position = Vector2(570,311)
	prompt = label(hud,"",20,"88ffda")
	prompt.position = Vector2(470,370)

func _physics_process(delta):
	sim.advance(delta)
	if sim.paused:
		return
	if sim.area == "outside":
		outside.illuminate(sim.seconds)
	else:
		room.illuminate(sim.seconds)
	if mode == "desktop":
		clock_label.text = sim.clock()
		return
	var x := int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
	var z := int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	actor.velocity = actor.basis * Vector3(x,0,z).normalized() * 2.7
	actor.velocity.y = -1
	actor.move_and_slide()
	# Safety net: never let a fall become permanent.
	if actor.position.y < -5:
		sim.go_outside() if sim.area == "outside" else sim.go_home()
		face(actor.rotation.y, 0.0)
	sim.location = actor.position
	prompt.text = prompt_text()

func _input(event):
	if event is InputEventMouseMotion and mode == "walk":
		actor.rotate_y(-event.relative.x * sensitivity)
		eye.rotation.x = clampf(eye.rotation.x-event.relative.y*sensitivity,-1.45,1.45)
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		match mode:
			"walk": menu(true)
			"desktop","pause": walk()
			"settings": menu(settings_from_pause)
			"load": menu()
		get_viewport().set_input_as_handled()
	elif mode == "walk" and event.physical_keycode == KEY_E:
		interact()

func desktop(app := ""):
	screen("desktop")
	var desk := panel(Vector2.ZERO,Vector2(1152,648),"102731")
	label(desk,"REED   /   LOCAL",24,"89ffdc")
	label(desk,sim.device.hostname + "    •    Tier 1",16)
	label(desk,"Esc   Disconnect",16)
	var bar := HBoxContainer.new()
	panel(Vector2(0,584),Vector2(1152,64),"080f16").add_child(bar)
	button(bar,"Applications",func(): desktop("Launcher"))
	button(bar,">_   Terminal",func(): desktop("Terminal"))
	button(bar,"Files",func(): desktop("Files"))
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(space)
	clock_label = label(bar,sim.clock(),18,"89ffdc")
	if app == "":
		return
	var box := panel(Vector2(233,60),Vector2(826,472))
	var header := HBoxContainer.new()
	box.add_child(header)
	label(header,app,22,"89ffdc").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(header,"Close",desktop)
	match app:
		"Launcher":
			for title in ["Terminal","Files","Settings"]:
				button(box,title,desktop.bind(title))
		"Terminal":
			var output := RichTextLabel.new()
			output.size_flags_vertical = Control.SIZE_EXPAND_FILL
			output.scroll_following = true
			output.text = history
			box.add_child(output)
			var field := LineEdit.new()
			field.max_length = 256
			field.placeholder_text = sim.device.cwd + "  $"
			box.add_child(field)
			field.grab_focus()
			field.text_submitted.connect(func(line):
				var reply := sim.command(line)
				match line.strip_edges():
					"exit": desktop()
					"clear": history = ""
					_: history = (history + "\n$ " + line + "\n" + reply).right(8192)
				output.text = history
				field.clear()
				field.placeholder_text = sim.device.cwd + "  $"
			)
		"Files":
			label(box,folder)
			var preview := label(box,"")
			preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if folder != "/":
				button(box,"..",func():
					folder = folder.get_base_dir()
					desktop("Files")
				)
			for entry in sim.entries(folder):
				var path := folder.path_join(entry.trim_suffix("/"))
				button(box,entry,func():
					if entry.ends_with("/"):
						folder = path
						desktop("Files")
					else:
						preview.text = sim.command("cat " + path)
				)
		"Settings": options(box)
