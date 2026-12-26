extends RefCounted

var desk
var pc
var folder: String
var trail := []
var ahead := []
var list: ItemList
var address: LineEdit
var status: Label
var popup: PopupMenu
var clipboard := ""
var cut := false
var dirty := false
var text: TextEdit
var filename: LineEdit
var notice: Label
var original := ""
var saved_path := ""
var selected := ""
const ACTIONS = ["Open","New folder","New file","Rename","Copy","Cut","Paste","Delete","Properties"]

func _init(manager):
	desk = manager
	pc = desk.pc
	folder = pc.home
	pc.changed.connect(refresh)

func field(parent) -> LineEdit:
	var item := LineEdit.new()
	parent.add_child(item)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return item

func files(body):
	var row := HBoxContainer.new()
	body.add_child(row)
	desk.button(row," ← ",step.bind(trail,ahead))
	desk.button(row," → ",step.bind(ahead,trail))
	desk.button(row," ↑ ",func(): navigate(pc.parent(folder)))
	desk.button(row,"Home",func(): navigate(pc.home))
	address = field(row)
	address.text_submitted.connect(navigate)
	var tools := HBoxContainer.new()
	body.add_child(tools)
	for i in range(1,8):
		desk.button(tools,ACTIONS[i],action.bind(i))
	list = ItemList.new()
	body.add_child(list)
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.allow_rmb_select = true
	list.item_selected.connect(func(i): selected = list.get_item_metadata(i))
	list.item_activated.connect(func(i):
		selected = list.get_item_metadata(i)
		action(0))
	popup = PopupMenu.new()
	body.add_child(popup)
	for title in ACTIONS:
		popup.add_item(title)
	popup.id_pressed.connect(action)
	list.item_clicked.connect(func(i,pos,key):
		selected = list.get_item_metadata(i)
		if key==MOUSE_BUTTON_RIGHT:
			popup.position = Vector2i(list.global_position+pos)
			popup.popup())
	status = desk.label(body,"",desk.MINT)
	status.clip_text = true
	refresh()

func step(source,other):
	if source:
		other.append(folder)
		navigate(source.pop_back(),false)

func navigate(raw,remember := true):
	var path: String = pc.resolve(raw,folder)
	if path=="" or not pc.directory(path) or not pc.allowed(path,5):
		status.text = "Directory unavailable"
		return
	if remember and path!=folder:
		trail.append(folder)
		ahead.clear()
	folder = path
	refresh()

func refresh():
	if not is_instance_valid(list) or not desk.windows.has("Files"):
		return
	if pc.resolve(folder,pc.home)=="" or not pc.directory(folder) or not pc.allowed(folder,5):
		folder = "/"
	address.text = folder
	list.clear()
	selected = ""
	if not pc.allowed(folder,5):
		status.text = "Permission denied"
		return
	for p in pc.children(folder):
		var i := list.add_item(("▤   " if pc.directory(p) else "·    ")+p.get_file())
		list.set_item_metadata(i,p)
	status.text = "%d %s   /   Double-click to open   ·   Right-click for properties" % [list.item_count,"item" if list.item_count==1 else "items"]

func action(i):
	if i in [1,2,3]:
		if i==3 and selected=="":
			return
		var dialog := ConfirmationDialog.new()
		desk.add_child(dialog)
		dialog.title = ACTIONS[i]
		var name := field(dialog)
		name.custom_minimum_size.x = 340
		name.text = selected.get_file() if i==3 else ""
		var source := selected
		dialog.confirmed.connect(func():
			if not pc.valid_name(name.text):
				status.text = "Invalid name"
			else:
				var target := folder.path_join(name.text)
				if pc.nodes.has(target):
					status.text = "Already exists"
				elif i==3:
					change("mv",[source,target])
				else:
					change("touch" if i==2 else "mkdir",[target])
			dialog.queue_free())
		dialog.canceled.connect(dialog.queue_free)
		dialog.popup_centered()
		name.text_submitted.connect(func(_value):
			dialog.hide()
			dialog.confirmed.emit())
		name.grab_focus()
		name.select_all()
		return
	if i==6:
		if clipboard!="":
			if change("mv" if cut else "cp -r",[clipboard,folder]) and cut:
				clipboard = ""
		return
	if selected=="":
		status.text = "Select an item first"
		return
	match i:
		0:
			if pc.directory(selected):
				navigate(selected)
			else:
				open_file(selected)
		4,5:
			clipboard = selected
			cut = i==5
			status.text = "Paste destination ready for "+selected.get_file()
		7: change("rmdir" if pc.directory(selected) else "rm",[selected])
		8: status.text = pc.describe(selected)

func change(op,args) -> bool:
	var message: String = pc.mutate(op,args,desk.world.device.cwd)
	if message!="":
		status.text = message
	return message==""

func editor(body):
	var bar := HBoxContainer.new()
	body.add_child(bar)
	desk.button(bar,"New",open_file.bind(""))
	filename = field(bar)
	filename.placeholder_text = "Virtual path, e.g. ~/memo.txt"
	desk.button(bar,"Save",save)
	desk.button(bar,"Save As",func():
		filename.grab_focus()
		filename.select_all()
		notice.text = "Enter another path and press Save")
	text = TextEdit.new()
	text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	text.add_theme_font_override("font",desk.mono)
	body.add_child(text)
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desk.inputs.Editor = text
	notice = desk.label(body,"New document",desk.MINT)
	text.text_changed.connect(func():
		dirty = true
		notice.text = "●  Unsaved changes")
	original = ""
	saved_path = ""

func open_file(path,force := false):
	if dirty and not force:
		desk.ask(open_file.bind(path,true))
		return
	var value: String = "" if path=="" else pc.read(path)
	if path!="" and pc.error!="":
		status.text = pc.error
		return
	desk.launch("Editor")
	filename.text = path
	saved_path = path
	original = value
	text.text = value
	text.clear_undo_history()
	dirty = false
	notice.text = "New document" if path=="" else "Opened"

func save():
	var path: String = pc.resolve(filename.text,pc.home,true)
	if path=="":
		notice.text = pc.error
		return
	if pc.nodes.has(path) and (path!=saved_path or pc.read(path)!=original or pc.error!=""):
		notice.text = "File exists or changed. Save under a new name."
		return
	var problem: String = pc.write(path,text.text)
	if problem!="":
		notice.text = problem
		return
	original = text.text
	saved_path = path
	filename.text = path
	dirty = false
	notice.text = "Saved"
