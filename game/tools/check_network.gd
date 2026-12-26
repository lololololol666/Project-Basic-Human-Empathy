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
			token = net.resolve(net.player,"beacon.reed")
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

func graphical(args):
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	if "--resume" in args:
		check(game.sim.load_slot(SLOT) and game.sim.command("cat report").contains("Lantern") and game.sim.command("hosts").contains("Lantern") and game.sim.command("cat notes/drop").contains("key") and game.sim.layout().home!="","network: restart with files, records and layout")
		DirAccess.remove_absolute(SLOT)
		return
	game.start(false)
	await physics_frame
	await physics_frame
	game.interact()
	var desk = game.desk
	desk.launch("Terminal")
	var field = desk.inputs.Terminal
	for cmd in ["netinfo","resolve beacon.reed","recon","probe beacon.reed","probe beacon.reed > report","reach absent","hosts","netlog"]:
		field.text = cmd
		field.text_submitted.emit(cmd)
		await process_frame
	var output: String = field.get_parent().get_parent().output.get_parsed_text()
	check(output.contains("No record") and output.contains("Lantern") and not output.contains("srv-directory"),"network: graphical console")
	desk.launch("Files")
	var docs = desk.docs
	for i in docs.list.item_count:
		if docs.list.get_item_metadata(i).ends_with("/report"):
			docs.list.item_activated.emit(i)
	check(docs.text.text.contains("Lantern"),"network: report opened from Files")
	desk.launch("System")
	await process_frame
	desk.focus("Terminal")
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.godot")
	check(root.get_texture().get_image().save_png("res://.godot/network.png")==OK,"network: screenshot")
	game.walk()
	check(game.sim.save_slot(SLOT),"network: graphical save")
