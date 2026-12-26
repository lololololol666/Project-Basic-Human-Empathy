extends SceneTree
const Checks = preload("../tests/network_checks.gd")
const World = preload("../scripts/sim/world.gd")
const SLOT = "user://reed-network-test.save"
var failures := 0
func check(ok,title):
	print("PASS " if ok else "FAIL ",title)
	if not ok:
		failures += 1

func _initialize():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	if "--graphical" in args:
		await graphical(args)
	elif "--benchmark" in args:
		benchmark()
	else:
		Checks.run(check)
	print("Failures: ",failures)
	quit(int(failures>0))

func benchmark():
	for count in [24,200,1000]:
		var world := World.new(37)
		var start := Time.get_ticks_usec()
		world.ensure_world(count)
		var generated := Time.get_ticks_usec()
		var net := World.Network.new()
		net.generate(world.registry,world.seconds)
		var built := Time.get_ticks_usec()
		var token := ""
		for i in 1000:
			token = net.resolve(net.player,net.wifi.domains.keys()[0])
		var resolved := Time.get_ticks_usec()
		for i in 1000:
			net.evaluate(net.player,token)
		var routed := Time.get_ticks_usec()
		for i in 100:
			net.discover(net.player)
		var discovered := Time.get_ticks_usec()
		var ok := world.save_slot(SLOT)
		var saved := Time.get_ticks_usec()
		check(ok and World.new(0).load_slot(SLOT),"save/load "+str(count))
		var loaded := Time.get_ticks_usec()
		print("%d: world+fabric %.2fms fabric %.2fms resolve %.2fus route %.2fus discovery %.2fus save %.2fms load %.2fms %d bytes" % [
			count,(generated-start)/1000.0,(built-generated)/1000.0,(resolved-built)/1000.0,
			(routed-resolved)/1000.0,(discovered-routed)/100.0,(saved-discovered)/1000.0,
			(loaded-saved)/1000.0,FileAccess.get_file_as_bytes(SLOT).size()])
		DirAccess.remove_absolute(SLOT)

func shot(name):
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot")
	check(root.get_texture().get_image().save_png("res://.godot/"+name+".png")==OK,name)

func graphical(args):
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	if "--resume" in args:
		check(game.sim.load_slot(SLOT) and game.sim.command("cat report").contains("Lantern") and game.sim.command("hosts").contains("Lantern") and game.sim.network.wifi.lesson==8 and game.sim.network.wifi.mode=="guided","restart and restore")
		DirAccess.remove_absolute(SLOT)
		return
	game.start(false)
	await physics_frame
	await physics_frame
	game.interact()
	var desk = game.desk
	var n = desk.pc.network
	var w = n.wifi
	game.sim.command("training start")
	desk.tray.pressed.emit()
	await process_frame
	var panel = desk.windows.Network.get_child(0).get_child(1).get_child(0)
	check(w.lesson==1 and panel.list.item_count==w.available().size(),"tray and manager")
	await shot("manager")
	panel.set_mode("standard")
	var standard = game.sim.command("ping missing.example")
	panel.set_mode("unassisted")
	check(standard.contains("Check") and not game.sim.command("ping missing.example").contains("Check"),"assistance settings")
	panel.set_mode("guided")
	panel.connect_button.pressed.emit()
	await physics_frame
	check(w.joined=="" and desk.tray.tooltip_text.contains("Disconnected"),"disconnect")
	panel.connect_button.pressed.emit()
	for i in 36:
		await physics_frame
	check(w.joined==w.home,"reconnect")
	var guest := ""
	for id in w.available():
		if w.aps[id].security=="Open":
			guest = id
		elif id!=w.home:
			panel.select(w.available().find(id))
			panel.password.text = "wrong"
			panel.toggle()
			check(w.joined==w.home and panel.feedback.text.contains("Incorrect"),"reject password")
			break
	for id in w.available():
		if w.aps[id].security=="Open" and w.aps[id].internet:
			guest = id
			break
	panel.select(w.available().find(guest))
	panel.toggle()
	for i in 36:
		await physics_frame
	panel.refresh()
	check(guest!="" and w.joined==guest and panel.summary.text.contains(w.leases[w.zone()]),"guest lease")
	desk.close("Network")
	await process_frame
	desk.launch("Network")
	desk.launch("Terminal")
	var field = desk.inputs.Terminal
	var terminal = field.get_parent().get_parent()
	var name: String = w.domains.keys()[0]
	for cmd in ["ip addr","ip route","nslookup "+name,"recon"]:
		terminal.submit(cmd)
	await process_frame
	for code in [KEY_UP,KEY_ENTER,KEY_ENTER]:
		preload("../tests/computer_checks.gd").key(code)
		preload("../tests/computer_checks.gd").key(code,false)
	await shot("selector")
	desk.minimize("Terminal")
	desk.focus("Terminal")
	check(terminal.menu.has_focus() and terminal.stage=="actions" and w.lesson==5,"keyboard target selection")
	for code in [KEY_DOWN,KEY_ENTER,KEY_ESCAPE,KEY_ESCAPE,KEY_ESCAPE]:
		preload("../tests/computer_checks.gd").key(code)
		preload("../tests/computer_checks.gd").key(code,false)
	check(w.lesson==6 and field.has_focus() and game.mode=="desktop","inspect and escape")
	preload("../tests/computer_checks.gd").key(KEY_UP)
	preload("../tests/computer_checks.gd").key(KEY_UP,false)
	check(field.text=="recon","ordinary history after selector")
	for cmd in ["ping missing.example","probe "+name+" > report","hosts","ip addr"]:
		terminal.submit(cmd)
	check(w.lesson==8,"lesson progression")
	await shot("console")
	desk.launch("Files")
	var docs = desk.docs
	for i in docs.list.item_count:
		if docs.list.get_item_metadata(i).ends_with("/report"):
			docs.list.item_activated.emit(i)
	check(docs.text.text.contains("Lantern"),"report opened from Files")
	desk.launch("System")
	await shot("system")
	game.walk()
	check(game.sim.save_slot(SLOT),"graphical save")
