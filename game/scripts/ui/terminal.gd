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
var scan := RichTextLabel.new()
var ids := []
var cursor := 0
var dial := 7
var note := ""
var sweep := 0
var detected := {}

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
	scan.size_flags_vertical = SIZE_EXPAND_FILL
	scan.focus_mode = FOCUS_ALL
	scan.add_theme_font_override("normal_font",desk.mono)
	scan.add_theme_font_size_override("normal_font_size",14)
	scan.add_theme_stylebox_override("normal",desk.style(Color("09121c")))
	add_child(scan)
	scan.hide()
	var timer := Timer.new()
	add_child(timer)
	timer.timeout.connect(pulse)
	timer.start(0.45)
	if not desk.pc.network.wifi.internet(desk.pc.network):
		output.add_text("[!] Offline   /   Run airscan to inspect nearby Wi-Fi.\n")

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
		if line.strip_edges()=="airscan" and desk.pc.shell.error=="":
			field.clear()
			stage = "survey"
			field.get_parent().hide()
			output.hide()
			scan.show()
			scan.grab_focus()
			cursor = 0
			sweep = 0
			detected.clear()
			pulse()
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
		if event.keycode==KEY_ESCAPE:
			return
		get_viewport().set_input_as_handled()
		if not ids.is_empty() and (not event.echo or event.keycode in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]):
			control(event.keycode)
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

func pulse():
	if stage=="" or not is_visible_in_tree():
		return
	var w = desk.pc.network.wifi
	var old: String = ids[cursor] if ids else ""
	# Strong signals appear first. Retain discoveries across subsequent sweeps.
	var nearby: Array = w.available()
	for id in nearby:
		if detected.is_empty() or w.nearby[id]>=60-sweep*30:
			detected[id] = true
	ids = nearby.filter(func(id): return detected.has(id) and w.active(id))
	if old!="" and not ids.has(old):
		stage = "survey"
	cursor = maxi(0,ids.find(old))
	sweep += 1
	draw_scan()

func control(code):
	var w = desk.pc.network.wifi
	var id = ids[cursor]
	if stage=="survey":
		match code:
			KEY_UP: cursor = posmod(cursor-1,ids.size())
			KEY_DOWN: cursor = (cursor+1)%ids.size()
			KEY_ENTER,KEY_KP_ENTER:
				stage = "inspect"
				dial = 7
				note = ""
	elif code in [KEY_LEFT,KEY_RIGHT]:
		dial = clampi(dial+(1 if code==KEY_RIGHT else -1),0,14)
		note = ""
	elif code==KEY_SPACE:
		note = "Fragment stored. Find the next peak." if w.collect(id,dial) else "Off peak. Tune for a stronger echo."
	elif code==KEY_M and w.recovered(id)!="":
		desk.launch("Network")
		desk.wifi_panel.use_key(id)
	draw_scan()

func line(value: String, tint := Color.WHITE):
	scan.push_color(tint)
	scan.add_text(value+"\n")
	scan.pop()

func draw_scan():
	var w = desk.pc.network.wifi
	scan.clear()
	line(" AIRSCAN  /  wlan0       SWEEP %04d       %s" % [sweep,View.stamp(desk.pc.network.now)],Palette.GREEN)
	line(" "+"─".repeat(57),Palette.BLUE)
	if ids.is_empty():
		line(" No signals in range.   Esc  Exit")
		return
	var id = ids[cursor]
	var ap = w.aps[id]
	if stage=="survey":
		line("   %-21s %-7s CH   SIGNAL   ACTIVITY" % ["SSID","AUTH"],Palette.BLUE)
		var first := clampi(cursor-3,0,maxi(0,ids.size()-6))
		for i in range(first,mini(first+6,ids.size())):
			var key = ids[i]
			var a = w.aps[key]
			var activity: int = w.activity(key,desk.pc.network.now)
			var marker := "> " if i==cursor else "  "
			line(" %s%-21s %-7s %2d    %3d%%    %-7s %s" % [marker,a.ssid,a.security,a.channel,w.nearby[key],"▮".repeat(activity),"KEY" if w.recovered(key)!="" else ""],Palette.GOLD if i==cursor else Color.WHITE)
		line("\n %d/%d   ↑ ↓ Select    Enter Inspect    Esc Exit" % [cursor+1,ids.size()],Palette.BLUE)
		line(" Look for an echo on a protected residential signal.")
		return
	line(" %s    %s    CH %02d    %d%%\n" % [ap.ssid,ap.security,ap.channel,w.nearby[id]],Palette.BLUE)
	if not ap.echo:
		line(" Local access only." if not ap.internet else " Sealed signal. No recoverable echoes.",Palette.GOLD)
		line("\n Esc  Return to signals")
		return
	var count: int = w.fragments.get(id,0)
	line(" ECHO   "+"[+] ".repeat(count)+"[ ] ".repeat(3-count)+"   %d/3 fragments" % count,Palette.GREEN)
	if count==3:
		line("\n Access key recovered   "+w.recovered(id),Palette.GREEN)
		line("\n M  Load key in Network Manager    Esc  Back",Palette.GOLD)
		return
	var level: int = w.resonance(id,dial)
	var trace := ""
	for i in 15:
		trace += "▁▂▃▄▅▆▇█"[w.resonance(id,i)*7/100]
	line("\n TRACE  ["+trace+"]",Palette.BLUE)
	line(" DIAL   ["+"·".repeat(dial)+"◆"+"·".repeat(14-dial)+"]     %02d" % dial)
	line(" ECHO   ["+"█".repeat(level/5)+" ".repeat(20-level/5)+"]  %3d%%" % level,Palette.GREEN if level==100 else Palette.BLUE)
	line("\n "+("Peak locked. Press Space to collect." if level==100 else (note if note!="" else "Tune until the echo reaches 100%.")),Palette.GOLD)
	line(" ← → Tune     Space Collect     Esc Back")

func back() -> bool:
	if stage=="":
		return false
	if stage=="inspect":
		stage = "survey"
		draw_scan()
	else:
		stage = ""
		scan.hide()
		output.show()
		field.get_parent().show()
		field.grab_focus()
	return true
