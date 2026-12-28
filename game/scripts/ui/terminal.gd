extends VBoxContainer
## Kali-style console: one scrolling page with the prompt after the last output,
## plus a full-window view for live tools.

var desk
var output := RichTextLabel.new()
var field := LineEdit.new()
var scroll := ScrollContainer.new()
var banner := RichTextLabel.new()
var sign_label := Label.new()
var scan := RichTextLabel.new()
var live := 0
var parked_job := 0
var cwd := ""
var index := 0
var draft := ""
const View = preload("../sim/net_console.gd")
const Palette = preload("wifi_panel.gd")
const BACK := Color("0b0d12")
const TEXT := Color("e4e6eb")
const FRAME := Color("23c99a")
const USER := Color("4d8dff")

func setup(manager):
	desk = manager
	cwd = desk.world.device.cwd
	field.set_meta("terminal",self)
	index = desk.pc.history.size()
	var backing := PanelContainer.new()
	backing.size_flags_vertical = SIZE_EXPAND_FILL
	backing.add_theme_stylebox_override("panel",desk.style(BACK))
	add_child(backing)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	backing.add_child(scroll)
	var page := VBoxContainer.new()
	page.size_flags_horizontal = SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation",0)
	scroll.add_child(page)
	for text in [output,banner]:
		text.fit_content = true
		text.scroll_active = false
		text.selection_enabled = true
		dress(text,14)
		page.add_child(text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",0)
	page.add_child(row)
	sign_label.add_theme_font_override("font",desk.mono)
	sign_label.add_theme_font_size_override("font_size",14)
	sign_label.add_theme_color_override("font_color",FRAME)
	sign_label.text = "└─$ "
	row.add_child(sign_label)
	field.add_theme_font_override("font",desk.mono)
	field.add_theme_font_size_override("font_size",14)
	field.add_theme_color_override("font_color",TEXT)
	for state in ["normal","focus","read_only"]:
		field.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	field.caret_blink = true
	field.keep_editing_on_text_submit = true
	field.max_length = 1024
	row.add_child(field)
	field.text_submitted.connect(submit)
	scroll.get_v_scroll_bar().changed.connect(bottom,CONNECT_DEFERRED)
	backing.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed:
			field.grab_focus())
	dress(scan,12)
	scan.autowrap_mode = TextServer.AUTOWRAP_OFF
	scan.size_flags_vertical = SIZE_EXPAND_FILL
	scan.focus_mode = FOCUS_ALL
	scan.add_theme_stylebox_override("normal",desk.style(BACK))
	add_child(scan)
	scan.hide()
	var timer := Timer.new()
	add_child(timer)
	timer.timeout.connect(pulse)
	timer.start(0.45)
	update_prompt()

func dress(text: RichTextLabel, size: int):
	text.add_theme_font_override("normal_font",desk.mono)
	text.add_theme_font_size_override("normal_font_size",size)
	text.add_theme_color_override("default_color",TEXT)

func bottom():
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)

func put(value: String, tint := TEXT):
	output.push_color(tint)
	output.add_text(value)
	output.pop()

## The two-line prompt. Written into the banner and copied to scrollback.
func head(target: RichTextLabel):
	var pc = desk.pc
	var path: String = desk.world.device.cwd
	if pc.within(path,pc.home):
		path = "~"+path.substr(pc.home.length())
	var at := "㉿" if desk.mono.has_char(0x327F) else "@"
	for part in [["┌──(",FRAME],[pc.account.username+at+pc.device.hostname,USER],[")-[",FRAME],[path,TEXT],["]",FRAME]]:
		target.push_color(part[1])
		target.add_text(part[0])
		target.pop()

func update_prompt():
	banner.clear()
	head(banner)

func submit(line):
	var result: String = desk.world.command(line)
	index = desk.pc.history.size()
	draft = ""
	if line.strip_edges()=="exit":
		desk.close("Terminal")
		return
	if line.strip_edges()=="clear":
		output.clear()
	else:
		if output.get_total_character_count()>131072:
			output.clear()
		head(output)
		output.add_text("\n")
		put("└─$ ",FRAME)
		put(line+"\n")
		if result!="":
			for part in result.split("\n"):
				var command: String = line.get_slice(" ",0)
				var tint := TEXT
				if View.MANUAL.has(command) or View.ALIAS.has(command):
					tint = Palette.color(part)
				put(part+"\n",tint if desk.pc.shell.error=="" else Palette.RED)
	field.clear()
	update_prompt()
	if desk.pc.network.wifi.tools.foreground:
		open_live()
	else:
		field.grab_focus()

func _input(event):
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or desk.active!="Terminal":
		return
	if live:
		if event.keycode==KEY_ESCAPE:
			return
		get_viewport().set_input_as_handled()
		if event.ctrl_pressed and event.keycode==KEY_C:
			back()
		elif event.ctrl_pressed and event.keycode==KEY_Z:
			background()
		return
	if not field.has_focus():
		return
	var history: Array = desk.pc.history
	if event.ctrl_pressed:
		match event.keycode:
			KEY_L: output.clear()
			KEY_C:
				if field.has_selection() or output.get_selected_text()!="":
					return
				field.clear()
			KEY_A: field.caret_column = 0
			KEY_E: field.caret_column = field.text.length()
			_: return
	elif event.keycode in [KEY_UP,KEY_DOWN]:
		if index==history.size():
			draft = field.text
		index = clampi(index+(-1 if event.keycode==KEY_UP else 1),0,history.size())
		field.text = draft if index==history.size() else history[index]
		field.caret_column = field.text.length()
	elif event.keycode==KEY_TAB:
		complete()
	else:
		return
	get_viewport().set_input_as_handled()

func complete():
	var line := field.text
	var boundary := line.rfind(" ")+1
	var prefix := line.substr(boundary)
	var choices := PackedStringArray()
	if boundary==0:
		for cmd in desk.pc.shell.COMMANDS:
			if cmd.begins_with(prefix):
				choices.append(cmd+" ")
	else:
		var split := prefix.rfind("/")+1
		var base := prefix.left(split)
		var dir: String = desk.pc.resolve("." if base=="" else base,desk.world.device.cwd)
		if not desk.pc.directory(dir) or not desk.pc.allowed(dir,5):
			return
		for path in desk.pc.children(dir):
			if path.get_file().begins_with(prefix.substr(split)):
				var candidate: String = base+path.get_file()+("/" if desk.pc.directory(path) else "")
				if candidate.contains(" "):
					candidate = '"'+candidate+'"'
				choices.append(candidate)
	if choices.size()==1:
		field.text = line.left(boundary)+choices[0]
		field.caret_column = field.text.length()
	elif choices.size()>1:
		put("   ".join(choices)+"\n")

## Prints notices from tools (handshakes, finished analyses).
func deliver():
	var feed: Array = desk.pc.network.wifi.tools.feed
	while not feed.is_empty():
		for part in str(feed.pop_front()).split("\n"):
			var tint := TEXT
			if part.contains("NOT FOUND") or part.contains("failed") or part.contains("missed"):
				tint = Palette.RED
			elif part.contains("KEY FOUND") or part.contains("handshake") or part.contains("Access echo"):
				tint = Palette.GREEN
			put(part+"\n",tint)

func open_live():
	live = desk.pc.network.wifi.tools.foreground
	scroll.get_parent().hide()
	scan.show()
	scan.grab_focus()
	draw_live()

func close_live():
	live = 0
	scan.hide()
	scroll.get_parent().show()
	field.grab_focus()

func draw_live():
	var net = desk.pc.network
	var tools = net.wifi.tools
	var text: String = tools.screen(net,live)
	scan.clear()
	var header := " Ctrl+C  Stop     Ctrl+Z  Keep running and return to shell\n"
	if not tools.feed.is_empty():
		var lines := PackedStringArray()
		for line in str(tools.feed.back()).split("\n",false):
			if line.strip_edges()!="":
				lines.append(line)
		if lines.size()>6:
			lines = lines.slice(lines.size()-6)
		header += "\n Latest notice:\n "+"\n ".join(lines)+"\n"
	scan.add_text(header+"\n"+text)

func pulse():
	if not is_visible_in_tree():
		return
	var tools = desk.pc.network.wifi.tools
	if live and tools.foreground!=live:
		close_live()
	if live:
		draw_live()
		return
	deliver()
	if tools.foreground:
		open_live()

func background():
	var tools = desk.pc.network.wifi.tools
	put("^Z\n[%d]+  running in background   (jobs, fg, kill %%%d)\n" % [live,live])
	tools.foreground = 0
	close_live()

## Ctrl+C or Esc on a live tool stops it and keeps its last screen.
func back() -> bool:
	if not live:
		return false
	var net = desk.pc.network
	put(net.wifi.tools.screen(net,live)+"\n^C\n")
	net.wifi.tools.stop(live)
	close_live()
	deliver()
	return true
