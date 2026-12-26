extends VBoxContainer
const View = preload("../sim/net_console.gd")
const GREEN = Color("80e8ae")
const BLUE = Color("86d5ff")
const GOLD = Color("ffd17d")
const RED = Color("ff968c")
var desk
var net
var w
var list := ItemList.new()
var summary: Label
var detail: Label
var password := LineEdit.new()
var connect_button: Button
var feedback: Label
var training: Label
var selected := ""
var previous := ""

static func color(value: String) -> Color:
	for word in ["Disconnected","Unavailable","Incorrect","failed","No record","No reply","refused","Timed out","Interrupted"]:
		if value.contains(word):
			return RED
	if value.contains("Unknown") or value.contains("Closed"):
		return Color("b2bfcc")
	if value.contains("No internet") or value.contains("Weak signal") or value.contains("Connecting") or value.contains("LESSON") or value.contains("stale"):
		return GOLD
	if value.contains("Connected") or value.contains("succeeded") or value.contains("Reachable") or value.contains("established"):
		return GREEN
	return BLUE

static func icon(net) -> String:
	var state: String = net.wifi.status(net)
	match state:
		"Connecting": return "◌ …"
		"Disconnected": return "▂▄▆ ×"
		"Unavailable": return "×"
		"No internet": return "▂▄▆ !"
		"Weak signal": return "▂ !"
	return "▂▄▆█" if net.wifi.speed()>35 else "▂▄▆"

func setup(manager):
	desk = manager
	net = desk.pc.network
	w = net.wifi
	net.objective("manager")
	var tabs := TabContainer.new()
	add_child(tabs)
	tabs.size_flags_vertical = SIZE_EXPAND_FILL
	var page := VBoxContainer.new()
	page.name = "Wi-Fi"
	tabs.add_child(page)
	summary = desk.label(page,"")
	summary.clip_text = true
	var row := HBoxContainer.new()
	page.add_child(row)
	desk.label(row,"Nearby networks   /   SSID",BLUE).size_flags_horizontal = SIZE_EXPAND_FILL
	desk.button(row,"Refresh",refresh)
	list.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(list)
	list.item_selected.connect(select)
	detail = desk.label(page,"",BLUE)
	detail.clip_text = true
	var actions := HBoxContainer.new()
	page.add_child(actions)
	password.placeholder_text = "In-game password"
	password.secret = true
	password.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(password)
	connect_button = desk.button(actions,"Connect",toggle)
	feedback = desk.label(page,"",GOLD)
	feedback.clip_text = true
	var help := VBoxContainer.new()
	help.name = "Training"
	tabs.add_child(help)
	var modes := HBoxContainer.new()
	help.add_child(modes)
	for mode in ["guided","standard","unassisted"]:
		desk.button(modes,mode.capitalize(),set_mode.bind(mode))
	training = desk.label(help,"",BLUE)
	training.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	training.size_flags_vertical = SIZE_EXPAND_FILL
	var controls := HBoxContainer.new()
	help.add_child(controls)
	for action in ["start","pause","resume","repeat","skip","exit"]:
		desk.button(controls,action.capitalize(),train.bind(action))
	var timer := Timer.new()
	add_child(timer)
	timer.timeout.connect(update)
	timer.start(0.4)
	refresh()

func set_mode(mode):
	View.render(net,"nethelp",[mode])
	if w.mode=="guided":
		net.objective("manager")
	update()

func train(action):
	View.training(net,action)
	net.objective("manager")
	update()

func refresh():
	list.clear()
	var ids: Array = w.available()
	if not ids.has(selected):
		selected = ids.front() if ids else ""
	for id in ids:
		var ap: Dictionary = w.aps[id]
		var status := "Connected" if id==w.joined else ("Available" if w.active(id) else "Unavailable")
		var i := list.add_item("%3d%%     %-25s   %-8s   %s" % [w.nearby[id],ap.ssid,ap.security,status])
		list.set_item_metadata(i,id)
		list.set_item_custom_fg_color(i,color(status))
		if selected==id:
			list.select(i)
	previous = w.status(net)+w.joined
	update()

func select(index):
	selected = list.get_item_metadata(index)
	feedback.text = ""
	password.clear()
	update()

func toggle():
	if selected==w.joined:
		net.disconnect_wifi()
		feedback.text = "Disconnected"
	else:
		feedback.text = net.join_wifi(selected,password.text)
	password.clear()
	desk.tick()
	refresh()

func update():
	var state: String = w.status(net)
	if previous!=state+w.joined:
		feedback.text = state
		refresh()
		return
	feedback.modulate = color(feedback.text)
	summary.text = icon(net)+"   Wi-Fi   "+state
	summary.modulate = color(state)
	if w.active(w.joined):
		summary.text += "   "+w.aps[w.joined].ssid+"   "+w.aps[w.joined].security+"   %d%%   %d Mbps" % [w.nearby[w.joined],w.speed()]
		summary.text += "\nIPv4   "+w.leases[w.zone()]+"    Gateway   "+w.gateway()+"    Internet   "+("Yes" if w.internet(net) else "No")
	if selected!="":
		detail.text = "%s    %s    %d%%    %s" % [w.aps[selected].ssid,w.aps[selected].security,w.nearby[selected],"Saved profile" if w.profiles.has(selected) else "No profile"]
		password.visible = not w.profiles.has(selected) and w.aps[selected].security!="Open"
		connect_button.text = "Disconnect" if selected==w.joined else "Connect"
		connect_button.disabled = w.pending!="" or (not w.active(selected) and selected!=w.joined)
	training.text = "Assistance   "+w.mode+"\n\nGuided teaches by doing. Standard gives short hints. Unassisted keeps the technical readout.\n\n"+View.lesson(net)
	if w.paused:
		training.text += "Training paused. Press Resume to continue."
