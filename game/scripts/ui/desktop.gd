extends Control

const Terminal = preload("terminal.gd")
const Documents = preload("documents.gd")
const WifiPanel = preload("wifi_panel.gd")
var tray: Button
var wifi_panel
const ICONS = {"Network":"▂▄▆","Terminal":">_", "Files":"▤", "Editor":"✎", "System":"◎"}
const MINT = Color("75e7c1")
var world
var pc
var windows := {}
var tasks := {}
var inputs := {}
var active := ""
var maximized := {}
var panel: HBoxContainer
var clock: Label
var launcher: VBoxContainer
var docs
var drag := ""
var resizing := false
var anchor_mouse: Vector2
var original: Rect2
var mono := SystemFont.new()
var confirm := ConfirmationDialog.new()

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("081521"))
	for i in 85:
		var line := PackedVector2Array()
		for x in range(0,1161,5):
			var y := 185.0 + i*4 + sin(x*0.006+i*0.019)*66 + cos(x*0.011-i*0.013)*23
			line.append(Vector2(x,y))
		draw_polyline(line,Color("1c4760").lerp(Color("40c9a9"),i/85.0)*Color(1,1,1,0.52),1.1,true)
	draw_string(ThemeDB.fallback_font,Vector2(888,121),"G E M O S   /   01",0,-1,25,MINT)

func style(tint: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = tint
	s.set_corner_radius_all(4)
	s.set_content_margin_all(5)
	return s

func label(parent, title, color := Color("d4e0ec")) -> Label:
	var l := Label.new()
	l.text = title
	l.modulate = color
	parent.add_child(l)
	return l

func button(parent,title,action) -> Button:
	var b := Button.new()
	b.text = title
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func setup(sim):
	world = sim
	pc = world.computer()
	size = Vector2(1152,648)
	theme = Theme.new()
	theme.default_font_size = 16
	mono.font_names = PackedStringArray(["DejaVu Sans Mono","Consolas","Liberation Mono","monospace"])
	theme.set_stylebox("normal","Button",style(Color("213042")))
	theme.set_stylebox("hover","Button",style(Color("34526a")))
	theme.set_stylebox("pressed","Button",style(Color("236759")))
	for kind in ["LineEdit","TextEdit","ItemList"]:
		theme.set_stylebox("normal",kind,style(Color("0a121c")))
		theme.set_color("font_color",kind,Color("e1eaf2"))
	docs = Documents.new(self)
	add_child(confirm)
	var icons := VBoxContainer.new()
	icons.position = Vector2(18,26)
	icons.add_theme_constant_override("separation",14)
	add_child(icons)
	launcher = VBoxContainer.new()
	launcher.position = Vector2(8,397)
	for app in ICONS:
		var icon := button(icons,ICONS[app]+"\n"+app,launch.bind(app))
		icon.custom_minimum_size = Vector2(94,77)
		icon.add_theme_stylebox_override("normal",style(Color("0a1724ca")))
		icon.modulate = MINT
		var item := button(launcher,ICONS[app]+"   "+app,launch.bind(app))
		item.custom_minimum_size = Vector2(190,35)
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
	add_child(launcher)
	launcher.hide()
	var bg := ColorRect.new()
	bg.position.y = 601
	bg.size = Vector2(1152,47)
	bg.color = Color("09101a")
	add_child(bg)
	panel = HBoxContainer.new()
	panel.position = Vector2(8,607)
	panel.size = Vector2(1136,35)
	add_child(panel)
	button(panel,"  ◈   GemOS  ",launch.bind("Launcher")).modulate = MINT
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.add_child(spacer)
	label(panel,pc.account.username+"  /  "+pc.device.hostname+"     Esc · leave     ",Color("97afc5"))
	tray = button(panel,"",launch.bind("Network"))
	clock = label(panel,world.clock(),MINT)
	tick()

func tick():
	clock.text = world.clock()
	var net = pc.network
	var state: String = net.wifi.status(net)
	tray.text = WifiPanel.icon(net)
	tray.tooltip_text = "Wi-Fi · "+state+" · Open Network Manager"
	tray.modulate = WifiPanel.color(state)
	pc.now = world.seconds

func launch(app: String):
	if app=="Launcher":
		launcher.move_to_front()
		launcher.visible = not launcher.visible
		return
	launcher.hide()
	if app=="Settings":
		app = "System"
	if windows.has(app):
		focus(app)
		return
	pc.start(app)
	var frame := PanelContainer.new()
	add_child(frame)
	windows[app] = frame
	frame.position = Vector2(125+windows.size()*58,12+windows.size()*28)
	frame.custom_minimum_size = Vector2(565,315)
	frame.size = Vector2(728,448)
	var stack := VBoxContainer.new()
	frame.add_child(stack)
	var header := HBoxContainer.new()
	stack.add_child(header)
	var title := label(header,"  "+ICONS[app]+"    "+app,MINT)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.mouse_filter = MOUSE_FILTER_STOP
	title.gui_input.connect(begin.bind(app,false))
	button(header,"  −  ",minimize.bind(app))
	button(header,"  □  ",maximize.bind(app))
	button(header,"  ×  ",close.bind(app))
	var body := VBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	stack.add_child(body)
	var grip := label(stack,"◢",Color("7796ab"))
	grip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	grip.mouse_filter = MOUSE_FILTER_STOP
	grip.mouse_default_cursor_shape = CURSOR_FDIAGSIZE
	grip.gui_input.connect(begin.bind(app,true))
	var task := button(panel,"  "+ICONS[app]+"   "+app+"  ",switch_task.bind(app))
	panel.move_child(task,1)
	tasks[app] = task
	match app:
		"Terminal":
			var controls := HBoxContainer.new()
			body.add_child(controls)
			var tabs := TabContainer.new()
			body.add_child(tabs)
			tabs.size_flags_vertical = SIZE_EXPAND_FILL
			var add_terminal := func():
				var terminal := Terminal.new()
				terminal.name = "Shell %d" % (tabs.get_tab_count()+1)
				tabs.add_child(terminal)
				terminal.setup(self)
				tabs.current_tab = tabs.get_tab_count()-1
			add_terminal.call()
			inputs[app] = tabs.get_current_tab_control().field
			tabs.tab_changed.connect(func(_index):
				var tools = pc.network.wifi.tools
				var previous = inputs.Terminal.get_meta("terminal")
				previous.parked_job = tools.foreground
				previous.cwd = world.device.cwd
				var current = tabs.get_current_tab_control()
				world.device.cwd = current.cwd
				tools.foreground = current.parked_job if tools.jobs.has(current.parked_job) else 0
				inputs.Terminal = current.field
				current.update_prompt()
				current.pulse()
				focus("Terminal"))
			button(controls,"+ New shell",add_terminal)
		"Files": docs.files(body)
		"Editor": docs.editor(body)
		"Network":
			var manager := WifiPanel.new()
			wifi_panel = manager
			body.add_child(manager)
			manager.size_flags_vertical = SIZE_EXPAND_FILL
			manager.setup(self)
		"System":
			var info := RichTextLabel.new()
			info.size_flags_vertical = SIZE_EXPAND_FILL
			body.add_child(info)
			info.add_theme_font_override("normal_font",mono)
			button(body,"Open Network Manager",launch.bind("Network"))
			var refresh := func():
				info.clear()
				for section in ["Computer","Hardware","Memory & storage","Network","Running processes"]:
					info.push_color(MINT)
					info.add_text(section+"\n")
					info.pop()
					match section:
						"Computer": info.add_text(pc.OS_NAME+"   "+pc.device.hostname+"   "+pc.account.username)
						"Hardware": info.add_text(pc.device.category+"   CPU rating "+str(pc.hardware.cpu))
						"Memory & storage": info.add_text(pc.shell.info(pc,world.device,"free",[],world.clock())+"   "+pc.shell.info(pc,world.device,"df",[],world.clock()))
						"Running processes": info.add_text(pc.shell.info(pc,world.device,"ps",[],world.clock()))
						"Network":
							var wifi = pc.network.wifi
							var status: String = wifi.status(pc.network)
							info.push_color(WifiPanel.color(status))
							info.add_text("Wi-Fi   "+status)
							if wifi.active(wifi.joined):
								info.add_text("   "+wifi.aps[wifi.joined].ssid+"   "+wifi.leases[wifi.zone()])
							info.pop()
					info.add_text("\n\n")
			refresh.call()
			var timer := Timer.new()
			body.add_child(timer)
			timer.timeout.connect(refresh)
			timer.start()
	focus(app)

func begin(event,app,resize):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		if event.double_click:
			maximize(app)
		elif not maximized.has(app):
			drag = app
			resizing = resize
			anchor_mouse = event.global_position
			original = windows[app].get_rect()

func _input(event):
	if confirm.visible:
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		drag = ""
		if event.pressed:
			var point: Vector2 = event.position
			if launcher.visible and launcher.get_rect().has_point(point):
				return
			if point.y<600:
				launcher.hide()
				var top := -1
				var selected := ""
				for app in windows:
					var frame = windows[app]
					if frame.visible and frame.get_rect().has_point(point) and frame.get_index()>top:
						top = frame.get_index()
						selected = app
				if selected!="":
					focus(selected)
	elif event is InputEventMouseMotion and drag!="":
		var delta: Vector2 = event.position-anchor_mouse
		var frame = windows[drag]
		if resizing:
			frame.size = (original.size+delta).clamp(frame.custom_minimum_size,Vector2(1152,600)-frame.position)
		else:
			frame.position = (original.position+delta).clamp(Vector2.ZERO,Vector2(1152,600)-frame.size)

func focus(app):
	active = app
	windows[app].show()
	windows[app].move_to_front()
	for key in tasks:
		tasks[key].modulate = MINT if key==app else Color.WHITE
		windows[key].add_theme_stylebox_override("panel",style(Color("172737") if key==app else Color("101b28")))
	if inputs.has(app):
		if app=="Terminal" and inputs[app].get_meta("terminal").live:
			inputs[app].get_meta("terminal").scan.grab_focus()
		else:
			inputs[app].grab_focus()
	else:
		get_viewport().gui_release_focus()

func switch_task(app):
	if active==app:
		minimize(app)
	else:
		focus(app)

func minimize(app):
	windows[app].hide()
	active = ""
	var top := -1
	for key in windows:
		if windows[key].visible and windows[key].get_index()>top:
			top = windows[key].get_index()
			active = key
	tasks[app].modulate = Color("8897a7")
	if active!="":
		focus(active)

func maximize(app):
	var frame = windows[app]
	var rect := Rect2(0,0,1152,600)
	if maximized.has(app):
		rect = maximized[app]
		maximized.erase(app)
	else:
		maximized[app] = frame.get_rect()
	frame.position = rect.position
	frame.size = rect.size

func ask(action: Callable):
	confirm.dialog_text = "Discard unsaved edits?"
	for link in confirm.confirmed.get_connections():
		confirm.confirmed.disconnect(link.callable)
	confirm.confirmed.connect(action,CONNECT_ONE_SHOT)
	confirm.popup_centered()

func close(app,force := false):
	if app=="Editor" and docs.has_unsaved() and not force:
		ask(close.bind(app,true))
		return
	if app=="Editor":
		docs.reset_editor()
	if app=="Terminal":
		pc.network.wifi.tools.stop_all()
	minimize(app)
	windows[app].queue_free()
	tasks[app].queue_free()
	for map in [windows,tasks,inputs,maximized,pc.processes]:
		map.erase(app)

func request_exit(action):
	if docs.has_unsaved():
		ask(action)
	else:
		action.call()

func shutdown():
	pc.network.wifi.tools.foreground = 0
	for app in windows:
		pc.processes.erase(app)
	docs = null
