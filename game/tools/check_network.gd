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

func press(code):
	preload("../tests/computer_checks.gd").key(code)
	preload("../tests/computer_checks.gd").key(code,false)

func graphical(_args):
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.start(false)
	await physics_frame
	await physics_frame
	game.interact()
	var desk = game.desk
	var n = desk.pc.network
	var r = n.wifi
	desk.launch("Terminal")
	var field = desk.inputs.Terminal
	var terminal = field.get_meta("terminal")
	var targets = r.available().filter(func(id): return r.secrets[id].list!="" and r.power(id)+6>r.WEAK)
	for id in targets:
		desk.focus("Terminal")
		var ap: Dictionary = r.aps[id]
		terminal.submit("reed-radio start wlan0")
		field.text = "reed-survey reed-monitor"
		press(KEY_ENTER)
		await process_frame
		check(terminal.live>0 and terminal.scan.visible,"live table opens")
		for i in 60:
			await physics_frame
		terminal.pulse()
		if id==targets[0]:
			await shot("airodump")
		var stop := InputEventKey.new()
		stop.keycode = KEY_C
		stop.ctrl_pressed = true
		stop.pressed = true
		Input.parse_input_event(stop)
		Input.flush_buffered_events()
		await process_frame
		check(terminal.live==0 and field.has_focus(),"Ctrl+C returns to prompt")
		var station := Checks.victim(game.sim,id)
		terminal.submit("reed-survey --network %s --channel %d --output /tmp/c reed-monitor" % [ap.bssid,ap.channel])
		var file: String = r.tools.jobs[r.tools.serial].file
		var back := InputEventKey.new()
		back.keycode = KEY_Z
		back.ctrl_pressed = true
		back.pressed = true
		Input.parse_input_event(back)
		Input.flush_buffered_events()
		await process_frame
		check(terminal.live==0 and not r.tools.jobs.is_empty(),"Ctrl+Z keeps capture running")
		terminal.submit("reed-pulse --burst 5 --network %s --station %s reed-monitor" % [ap.bssid,station.mac])
		for i in 240:
			await physics_frame
		terminal.pulse()
		terminal.submit("reed-analyse --list /usr/share/wordlists/%s.txt %s" % [r.secrets[id].list,file])
		for i in 60:
			await physics_frame
		terminal.pulse()
		if id==targets[0]:
			await shot("aircrack")
		for i in 500:
			await physics_frame
		terminal.pulse()
		terminal.pulse()
		check(r.recovered(id)!="" and terminal.live==0,"key recovered")
		if id==targets[0]:
			await shot("found")
		terminal.submit("reed-radio stop reed-monitor")
		desk.launch("Network")
		var panel = desk.wifi_panel
		if panel==null:
			check(false,"network manager")
			return
		for i in panel.list.item_count:
			if panel.list.get_item_metadata(i)==id:
				panel.list.select(i)
				panel.select(i)
		check(panel.selected==id and panel.password.text==r.recovered(id),"key filled in Network Manager")
		panel.password.text = "wrong"
		panel.toggle()
		check(panel.feedback.text.contains("Incorrect"),"reject incorrect")
		panel.password.text = r.recovered(id)
		panel.connect_button.pressed.emit()
		for i in 36:
			await physics_frame
		panel.update()
		check(r.joined==id and r.internet(n),"connect or switch")
		await shot("wireless")
	desk.wifi_panel.toggle()
	check(r.joined=="","disconnect")
	desk.wifi_panel.toggle()
	for i in 36:
		await physics_frame
	check(r.internet(n),"reconnect")
	desk.focus("Terminal")
	press(KEY_UP)
	check(field.has_focus() and field.text.begins_with("reed-radio stop"),"terminal history")
	terminal.submit("ip addr")
	terminal.submit("recon public")
	await shot("online")
	check(terminal.output.get_parsed_text().contains("203.0.113.100"),"public discovery after reconnect")
