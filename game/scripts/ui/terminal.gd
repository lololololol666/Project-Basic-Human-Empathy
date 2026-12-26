extends VBoxContainer

var desk
var output := RichTextLabel.new()
var field := LineEdit.new()
var prompt: Label
var index := 0
var draft := ""
const View = preload("../sim/net_console.gd")
const Palette = preload("wifi_panel.gd")
var stage := ""
var category := ""
var menu := ItemList.new()
var rows := []
var chosen := []
var report := ""
var heading := Label.new()
var guide := Label.new()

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
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.modulate = Palette.BLUE
	add_child(heading)
	add_child(menu)
	menu.size_flags_vertical = SIZE_EXPAND_FILL
	menu.add_theme_stylebox_override("selected_focus",desk.style(Color("235374")))
	menu.item_activated.connect(choose)
	add_child(guide)
	guide.modulate = Palette.GOLD
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.hide()
	menu.hide()
	guide.hide()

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
		if line.strip_edges()=="recon":
			field.clear()
			show_stage("categories")
			return
		if result!="":
			for part in result.split("\n"):
				var command: String = line.get_slice(" ",0)
				var tint := Color.WHITE
				if View.MANUAL.has(command) or View.ALIAS.has(command):
					tint = Palette.color(part)
				output.push_color(tint if desk.pc.shell.error=="" else Palette.RED)
				output.add_text(part+"\n")
				output.pop()
	field.clear()
	update_prompt()
	field.grab_focus()

func _input(event):
	if stage!="" and desk.active=="Terminal" and event is InputEventKey and event.pressed:
		var current := menu.get_selected_items()
		if current.is_empty():
			return
		if event.keycode in [KEY_UP,KEY_DOWN]:
			menu.select(posmod(current[0]+(-1 if event.keycode==KEY_UP else 1),menu.item_count))
			menu.ensure_current_is_visible()
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
			if not event.echo:
				choose(current[0])
		else:
			return
		get_viewport().set_input_as_handled()
		return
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

func show_stage(next: String, refresh := true):
	var net = desk.pc.network
	stage = next
	field.get_parent().hide()
	output.hide()
	heading.show()
	guide.show()
	menu.show()
	menu.clear()
	heading.modulate = Palette.color(report) if stage=="actions" else Palette.BLUE
	heading.text = "NETWORK DISCOVERY     /     "+stage.to_upper()
	match stage:
		"categories":
			for name in ["Local devices","Hidden Wi-Fi networks","Known hosts","Public listings"]:
				menu.add_item(name)
		"targets":
			if refresh:
				rows = View.choices(net,category)
			heading.text = category.capitalize()+"   /   "+View.stamp(net.now)
			for row in rows:
				menu.add_item(row[0]+"    "+row[1])
			if rows.is_empty():
				menu.add_item("No results · Back")
		"actions":
			heading.text = report
			for name in ["Test connectivity","Inspect services","Save report","Last observation","Back"]:
				menu.add_item(name)
		"wireless":
			heading.text = chosen[0]+"   "+chosen[1]+"\nHidden SSID detected. A protected network requires its own game password."
			menu.add_item("Back")
	guide.text = "↑ ↓  Select     Enter  Confirm     Esc  Back"
	var training := View.lesson(net)
	if training!="":
		if net.wifi.lesson==4 and stage=="categories":
			menu.set_item_custom_fg_color(3,Palette.GOLD)
		if net.wifi.lesson==5 and stage=="actions":
			menu.set_item_custom_fg_color(1,Palette.GOLD)
		if stage=="actions" and net.wifi.lesson>=6 and net.wifi.lesson<8:
			guide.text += "\nEsc three times returns to the command line."
		guide.text += "\n"+training
	elif net.wifi.mode=="standard" and stage=="actions":
		guide.text += "    Service details only · remote login unavailable."
	menu.select(0)
	menu.grab_focus()

func choose(i: int):
	var net = desk.pc.network
	match stage:
		"categories":
			category = ["local","hidden","known","public"][i]
			show_stage("targets")
		"targets":
			if rows.is_empty():
				back()
				return
			chosen = rows[i]
			if category=="hidden":
				show_stage("wireless")
				return
			if category=="public":
				net.objective("select")
			report = chosen[0]+"   "+chosen[1]+"\n"+View.stamp(net.now)+"   "+net.wifi.aps[net.wifi.joined].ssid if net.online(net.player) else "Disconnected"
			if net.observations.has(chosen[2]):
				report = View.known(net,chosen[2])
			show_stage("actions")
		"actions":
			match i:
				0,1:
					var action := "reach" if i==0 else "probe"
					report = chosen[0]+"   "+chosen[1]+"\n"+View.render(net,action,[chosen[0]])
					if report.contains("TCP") or report.contains("UDP"):
						net.objective("probe")
					if report.contains("No record"):
						net.objective("failure")
				2:
					var path: String = desk.pc.home+"/Documents/network-"+str(int(net.now))+".txt"
					var err: String = desk.pc.write(path,View.stamp(net.now)+"\n"+report+"\n",true)
					if err=="" and (report.contains("Reachable") or report.contains("Public service") or report.contains("Local device")):
						net.objective("save")
					report = "Saved "+path if err=="" else err
				3:
					report = View.known(net,chosen[2]) if net.observations.has(chosen[2]) else "No saved observation."
				4:
					back()
					return
			show_stage("actions")
		"wireless": back()

func back() -> bool:
	match stage:
		"": return false
		"categories":
			stage = ""
			heading.hide()
			menu.hide()
			guide.hide()
			output.show()
			field.get_parent().show()
			field.grab_focus()
		"targets": show_stage("categories")
		_: show_stage("targets",false)
	return true
