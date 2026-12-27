extends VBoxContainer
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

var selected := ""
var previous := ""

static func color(value: String) -> Color:
	for word in ["Disconnected","Unavailable","Incorrect","failed","No record","No reply","refused","Timed out","Interrupted"]:
		if value.contains(word):
			return RED
	if value.contains("Unknown") or value.contains("Closed"):
		return Color("b2bfcc")
	if value.contains("No internet") or value.contains("Weak signal") or value.contains("Connecting") or value.contains("stale"):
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
	var page = self
	summary = desk.label(page,"")
	summary.clip_text = true
	var row := HBoxContainer.new()
	page.add_child(row)
	var header = desk.label(row,"  SIG   %-21s   %-6s   STATUS" % ["SSID","AUTH"],BLUE)
	header.add_theme_font_override("font",desk.mono)
	header.add_theme_font_size_override("font_size",14)
	header.size_flags_horizontal = SIZE_EXPAND_FILL
	desk.button(row,"Refresh",refresh)
	list.add_theme_font_override("font",desk.mono)
	list.add_theme_font_size_override("font_size",14)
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
	feedback.text = "Offline · Run airscan in Terminal to find an access key." if w.joined=="" else ""
	password.text_submitted.connect(func(_text): toggle())
	var timer := Timer.new()
	add_child(timer)
	timer.timeout.connect(update)
	timer.start(0.4)
	refresh()

func use_key(id):
	selected = id
	refresh()
	password.text = w.recovered(id)
	feedback.text = "Recovered key loaded · Press "+connect_button.text if password.visible else "Saved profile available"

func refresh():
	list.clear()
	var ids: Array = w.available()
	if not ids.has(selected):
		selected = ids.front() if ids else ""
		password.text = w.recovered(selected)
	for id in ids:
		var ap: Dictionary = w.aps[id]
		var status := "Connected" if id==w.joined else ("Available" if w.active(id) else "Unavailable")
		var i := list.add_item("%3d%%   %-21s   %-6s   %s" % [w.nearby[id],ap.ssid,ap.security,status])
		list.set_item_metadata(i,id)
		list.set_item_custom_fg_color(i,color(status))
		if selected==id:
			list.select(i)
			list.ensure_current_is_visible()
	previous = w.status(net)+w.joined
	update()

func select(index):
	selected = list.get_item_metadata(index)
	password.text = w.recovered(selected)
	feedback.text = "Local access only" if not w.aps[selected].internet else ""
	update()

func toggle():
	if connect_button.disabled:
		return
	if selected==w.joined:
		net.disconnect_wifi()
		feedback.text = "Disconnected"
	else:
		feedback.text = net.join_wifi(selected,password.text)
	if w.pending!="":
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
	if selected=="":
		connect_button.disabled = true
		password.hide()
		detail.text = "No networks in range"
	else:
		detail.text = "%s    %s    %d%%    %s" % [w.aps[selected].ssid,w.aps[selected].security,w.nearby[selected],"Saved profile" if w.profiles.has(selected) else "No profile"]
		password.visible = not w.profiles.has(selected) and w.aps[selected].security!="Open"
		connect_button.text = "Disconnect" if selected==w.joined else ("Switch" if w.joined!="" else "Connect")
		connect_button.disabled = w.pending!="" or (not w.active(selected) and selected!=w.joined)
