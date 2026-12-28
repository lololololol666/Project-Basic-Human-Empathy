extends RefCounted
const World = preload("../scripts/sim/world.gd")
const SLOT = "user://phase23-test.save"

static func run(check: Callable):
	var w := World.new(37)
	var pc = w.computer()
	var home: String = pc.home
	check.call(pc.directory(home+"/Documents") and pc.directory("/etc"),"home and system folders")
	check.call(w.command("mkdir test")=="" and w.command("cd test")=="" and w.command("touch example.txt")=="" and w.command("ls")=="example.txt","create and enter")
	check.call(w.command("rm example.txt")=="" and w.command("cd ..")=="" and w.command("rmdir test")=="" and not pc.nodes.has(home+"/test"),"remove empty directory")
	check.call(w.command("cd ../../../../")=="" and w.command("pwd")=="/" and w.command("cd ~")=="","root clamp and home")
	check.call(w.command("cat 'broken")=="Unclosed quote" and w.command("cat missing")=="No such path","invalid paths and quotes")
	check.call(w.command("touch /etc/bad")=="Permission denied" and w.command("echo bad > /etc/hostname")=="Permission denied","protected system")
	var initial: int = pc.usage("/")
	w.command('echo "two words" > "a b"')
	w.advance(2)
	w.command('echo more >> "a b"')
	var entry: Dictionary = pc.nodes[home+"/a b"]
	check.call(w.command('cat "./a b"')=="two words\nmore\n" and entry.modified-entry.created==120 and pc.usage("/")==initial+15,"quoted writes, append, timestamps and size")
	check.call(w.command("cp 'a b' Documents")=="" and w.command("mv 'Documents/a b' Documents/item")=="" and w.command("cat ~/Documents/item")=="two words\nmore\n","copy and rename")
	check.call(w.command("cp -r Documents duplicate")=="" and w.command("rm -r duplicate")=="" and not pc.directory(home+"/duplicate"),"recursive copy and removal")
	check.call(w.command("chmod 000 'a b'")=="" and w.command("cat 'a b'")=="Permission denied" and pc.write(home+"/a b","x")=="Permission denied","shared permission enforcement")
	check.call(w.command("chmod 777 /etc")=="Permission denied" and w.command("rm -r /")=="Directory in use","root and protected modes")
	check.call(w.command("hostname")==w.registry.devices[w.device.id].hostname and w.command("whoami")=="ash" and w.command("history").contains("chmod"),"identity and history")
	check.call(w.command("uname")=="GemOS 1.0" and w.command("hostname")=="gem-0037"
		and pc.nodes["/etc/hostname"].text=="gem-0037"
		and pc.nodes["/var/log/boot"].text=="GemOS 1.0 • gem-0037","GemOS system identity and gem hostname")
	check.call(w.command("ps").contains("kernel") and w.command("df").contains(str(pc.usage("/"))) and w.command("free").contains(str(pc.memory())),"live process and hardware")
	check.call(pc.write(home+"/huge","x".repeat(pc.hardware.storage))=="Storage full" and not pc.nodes.has(home+"/huge"),"quota")
	var remote = w.computer("device-0002")
	check.call(remote.account.id!=pc.account.id and remote.device.id!=pc.device.id and remote.device.id==remote.account.device_id and remote==w.computer(remote.device.id),"independent registry accounts")
	remote.write(remote.home+"/private","secret")
	check.call(w.command("cat "+remote.home+"/private")=="No such path" and not remote.nodes.has(home+"/a b"),"device isolation")
	w.command("rm readme")
	w.command("cd Documents")
	var office = w.registry.devices.values().filter(func(d): return d.category=="workstation")[0]
	var work = w.computer(office.id)
	check.call(work.account.organization_id==office.owner_id and work.read(work.home+"/Documents/profile").contains(w.registry.organizations[office.owner_id].name),"corporate profile and ownership")
	var restored := World.new(0)
	check.call(w.save_slot(SLOT) and restored.load_slot(SLOT) and restored.snapshot()==w.snapshot() and not restored.computer().nodes.has(home+"/readme") and restored.computer(remote.device.id).read(remote.home+"/private")=="secret","device contents, deletion, metadata, history and world persist")
	var before := JSON.stringify(restored.snapshot())
	var bad := w.snapshot().duplicate(true)
	bad.computers[w.device.id].nodes.erase(home)
	var file := FileAccess.open(SLOT,FileAccess.WRITE)
	file.store_string(JSON.stringify(bad))
	file.close()
	check.call(not restored.load_slot(SLOT) and JSON.stringify(restored.snapshot())==before,"reject damaged filesystem atomically")
	var wrong := w.snapshot().duplicate(true)
	wrong.world.accounts[pc.account.id].role = "administrator"
	file = FileAccess.open(SLOT,FileAccess.WRITE)
	file.store_string(JSON.stringify(wrong))
	file.close()
	check.call(not restored.load_slot(SLOT) and JSON.stringify(restored.snapshot())==before,"reject inconsistent laptop account")
	var old := w.snapshot()
	old.erase("computers")
	old.erase("network")
	old.version = 3
	old.device.cwd = home+"/notes"
	w.go_outside()
	old.area = w.area
	old.position = [w.location.x,0,w.location.z]
	file = FileAccess.open(SLOT,FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	check.call(restored.load_slot(SLOT) and restored.loaded_version==3 and restored.registry==w.registry and restored.area=="outside" and restored.command("cat drop").contains("key") and restored.save_slot(SLOT) and FileAccess.file_exists(SLOT+".v3.bak"),"v3 outdoor migration and backup")
	for suffix in ["",".bak",".v3.bak"]:
		DirAccess.remove_absolute(SLOT+suffix)

static func key(code,down := true,unicode := 0):
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	event.unicode = unicode
	Input.parse_input_event(event)
	Input.flush_buffered_events()

static func drag(tree,point: Vector2,delta: Vector2):
	var click := InputEventMouseButton.new()
	click.position = point
	click.global_position = point
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	tree.root.push_input(click,true)
	var motion := InputEventMouseMotion.new()
	motion.position = point+delta
	motion.global_position = motion.position
	motion.relative = delta
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	tree.root.push_input(motion,true)
	click.position += delta
	click.pressed = false
	tree.root.push_input(click,true)

static func desktop(game,tree,check):
	game.start(false)
	await tree.physics_frame
	await tree.physics_frame
	var start := Time.get_ticks_usec()
	key(KEY_E)
	key(KEY_E,false)
	var desk = game.desk
	check.call(desk.panel.get_child(0).text.contains("GemOS"),"desktop launcher shows GemOS")
	desk.launch("Terminal")
	var host: String = game.sim.device.hostname
	var terminal = desk.inputs.Terminal.get_meta("terminal")
	check.call(host.begins_with("gem-") and terminal.banner.get_parsed_text().contains(host)
		and desk.panel.get_children().any(func(c): return c is Label and c.text.contains(host)),
		"terminal prompt and panel show gem hostname")
	print("Desktop + terminal construction us ",Time.get_ticks_usec()-start)
	await tree.process_frame
	var input = desk.inputs.Terminal
	var at: Vector3 = game.actor.position
	for line in ["mkdir test","cd test","touch example.txt","echo sample > example.txt","cat example.txt"]:
		for c in line:
			var code: int = c.to_upper().unicode_at(0)
			key(code,true,c.unicode_at(0))
			key(code,false)
		key(KEY_ENTER)
		key(KEY_ENTER,false)
		await tree.process_frame
		check.call(input.has_focus() and input.text=="" and desk.pc.history.back()==line,"uninterrupted input "+line)
	key(KEY_UP)
	key(KEY_UP,false)
	check.call(input.text=="cat example.txt" and game.actor.position==at,"history recall and movement blocked")
	key(KEY_DOWN)
	key(KEY_DOWN,false)
	input.text = "cat ex"
	key(KEY_TAB)
	key(KEY_TAB,false)
	check.call(input.text=="cat example.txt" and input.has_focus(),"Tab completes file path")
	input.clear()
	desk.launch("Files")
	var docs = desk.docs
	docs.navigate("test")
	check.call(docs.list.item_count==1,"file manager shares terminal state")
	docs.list.item_activated.emit(0)
	check.call(docs.text.text=="sample\n","open in editor")
	docs.text.text = "revised"
	docs.save()
	check.call(game.sim.command("cat example.txt")=="revised","editor save visible to terminal")
	desk.minimize("Editor")
	desk.switch_task("Terminal")
	check.call(desk.windows.size()==3 and input.has_focus() and game.sim.command("ps").contains("Editor"),"multitasking and focus")
	desk.maximize("Terminal")
	desk.maximize("Terminal")
	desk.close("Editor")
	check.call(not game.sim.command("ps").contains("Editor"),"close process")
	desk.launch("System")
	var system_info: RichTextLabel = desk.windows.System.find_children("*","RichTextLabel",true,false)[0]
	check.call(system_info.get_parsed_text().contains("GemOS 1.0   "+host+"   ash"),"system info shows GemOS and gem hostname")
	desk.close("System")
	game.sim.command("mv example.txt renamed")
	check.call(docs.list.get_item_metadata(0).ends_with("/renamed"),"live file refresh")
	var terminal_tabs: TabContainer = desk.windows.Terminal.find_children("*","TabContainer",true,false)[0]
	var shell_count := terminal_tabs.get_tab_count()
	for item in desk.windows.Terminal.find_children("*","Button",true,false):
		if item.text=="+ New shell":
			item.pressed.emit()
			break
	check.call(terminal_tabs.get_tab_count()==shell_count+1,"multiple terminal shells")
	var retained_desk = desk
	game.walk()
	check.call(not retained_desk.visible and game.desk==retained_desk,"leave laptop retains desktop session")
	game.desktop()
	check.call(game.desk==retained_desk and retained_desk.visible and terminal_tabs.get_tab_count()==shell_count+1 and retained_desk.windows.has("Terminal"),"reopen laptop restores terminal tabs and windows")
	if DisplayServer.get_name()!="headless":
		await tree.process_frame
		var frame = desk.windows.Terminal
		var pos: Vector2 = frame.position
		var extent: Vector2 = frame.size
		drag(tree,pos+Vector2(86,20),Vector2(-55,-10))
		check.call(frame.position==pos+Vector2(-55,-10),"drag title bar")
		drag(tree,frame.position+extent-Vector2(12,14),Vector2(-60,-55))
		check.call(frame.size==extent-Vector2(60,55),"drag resize")
		desk.windows.Terminal.position = Vector2(114,30)
		desk.windows.Files.position = Vector2(495,142)
		desk.windows.Files.size = Vector2(640,435)
		desk.focus("Files")
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute("res://.godot")
		check.call(tree.root.get_texture().get_image().save_png("res://.godot/reed.png")==OK,"capture desktop")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE,false)
	await tree.physics_frame
	game.actor.rotation.y = PI/2
	key(KEY_W)
	for i in 6:
		await tree.physics_frame
	var walked: float = at.x-game.actor.position.x
	var mid: float = game.actor.position.x
	key(KEY_SHIFT)
	for i in 6:
		await tree.physics_frame
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	check.call(game.mode=="walk" and walked>0 and mid-game.actor.position.x>walked*1.4,"leave laptop, walk and run")
