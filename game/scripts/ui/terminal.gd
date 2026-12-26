extends VBoxContainer

var desk
var output := RichTextLabel.new()
var field := LineEdit.new()
var prompt: Label
var index := 0
var draft := ""

func setup(manager):
	desk = manager
	index = desk.pc.history.size()
	output.size_flags_vertical = SIZE_EXPAND_FILL
	output.selection_enabled = true
	output.scroll_following = true
	output.add_theme_font_override("normal_font",desk.mono)
	output.add_theme_stylebox_override("normal",desk.style(Color("09121c")))
	add_child(output)
	output.add_text("Reed console   /   Type help for commands\n")
	var row := HBoxContainer.new()
	add_child(row)
	prompt = desk.label(row,"",desk.MINT)
	prompt.add_theme_font_override("font",desk.mono)
	update_prompt()
	field.add_theme_font_override("font",desk.mono)
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	field.caret_blink = true
	field.keep_editing_on_text_submit = true
	field.max_length = 1024
	row.add_child(field)
	field.text_submitted.connect(submit)

func update_prompt():
	var pc = desk.pc
	var path: String = desk.world.device.cwd
	if pc.within(path,pc.home):
		path = "~"+path.substr(pc.home.length())
	prompt.text = pc.account.username+"@"+pc.device.hostname+":"+path+"$ "
	prompt.clip_text = true
	prompt.custom_minimum_size.x = minf(310,desk.mono.get_string_size(prompt.text,0,-1,16).x+6)
	prompt.tooltip_text = prompt.text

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
		output.push_color(desk.MINT)
		output.add_text(prompt.text+line+"\n")
		output.pop()
		output.push_color(Color.WHITE if desk.pc.shell.error=="" else Color("ff9c89"))
		output.add_text(result+"\n" if result!="" else "")
		output.pop()
	field.clear()
	update_prompt()
	field.grab_focus()

func _input(event):
	if not field.has_focus() or not event is InputEventKey or not event.pressed:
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
		output.add_text("   ".join(choices)+"\n")
