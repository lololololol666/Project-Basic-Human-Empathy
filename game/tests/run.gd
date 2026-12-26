extends SceneTree

const World = preload("../scripts/sim/world.gd")
const TEST_SLOT = "user://phase21-test.save"
var failures := 0

func check(ok: bool, title: String):
	print("PASS " if ok else "FAIL ",title)
	if not ok:
		failures += 1

func _initialize():
	run.call_deferred()

func run():
	var world := World.new(37)
	check(world.snapshot() == World.new(37).snapshot(), "seed")
	var before := world.seconds
	for i in 10:
		world.advance(0.1)
	check(world.seconds == before + 60, "clock")
	world.paused = true
	world.advance(1)
	check(world.seconds == before + 60, "pause")
	world.command("cd notes")
	check(world.command("pwd") == "/home/ash/notes" and world.command("ls") == "drop" and world.command("cat drop").contains("key"), "navigation")
	check(world.command("cat ../../../../etc/passwd") == "No such path" and world.command("pwd;").begins_with("Unknown"), "virtual boundary")
	check(world.command("cd drop") == "Expected directory" and world.command("ls x y") == "Unexpected arguments" and world.command("   ") == "", "invalid input")
	world.location = Vector3(1,0,1)
	var copy := World.new(1)
	check(world.save_slot(TEST_SLOT) and copy.load_slot(TEST_SLOT) and copy.snapshot() == world.snapshot(), "round trip")
	for bad in ["{", '{"version":99}', '{"version":1,"seed":[]}']:
		var file := FileAccess.open(TEST_SLOT,FileAccess.WRITE)
		file.store_string(bad)
		file.close()
		check(not copy.load_slot(TEST_SLOT), "reject " + bad)
	DirAccess.remove_absolute(TEST_SLOT)
	check(not copy.load_slot(TEST_SLOT), "missing save")
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	check(game.mode == "menu","startup")
	game.start(false)
	await physics_frame
	await physics_frame
	check(game.ray.get_collider() == game.room.laptop,"laptop in reach")
	for app in ["Launcher","Terminal","Files","Settings"]:
		game.desktop(app)
		var t = game.sim.seconds
		await physics_frame
		check(game.sim.seconds > t,app)
	game.menu(true)
	var paused_at = game.sim.seconds
	await physics_frame
	check(game.sim.seconds == paused_at,"menu pause")
	print("Failures: ",failures)
	quit(int(failures > 0))
