extends SceneTree

const World = preload("../scripts/sim/world.gd")
const WorldChecks = preload("world_checks.gd")
const Computers = preload("computer_checks.gd")
const PhysicalChecks = preload("physical_checks.gd")
const TEST_SLOT = "user://phase21-test.save"
var failures := 0
var total := 0

func check(ok: bool, title: String):
	total += 1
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
	var data := World.new(5).snapshot().duplicate(true)
	for change in [["version","1"],["player","x"],["files",{}]]:
		var edited := data.duplicate(true)
		edited[change[0]] = change[1]
		var file := FileAccess.open(TEST_SLOT,FileAccess.WRITE)
		file.store_string(JSON.stringify(edited))
		file.close()
		check(copy.load_slot(TEST_SLOT) == (change[0] == "files"), "edited " + change[0])
	World.new(8).save_slot(TEST_SLOT)
	check(copy.load_slot(TEST_SLOT + ".bak") and copy.world_seed == 5, "backup")
	DirAccess.remove_absolute(TEST_SLOT + ".bak")
	DirAccess.remove_absolute(TEST_SLOT)
	check(not copy.load_slot(TEST_SLOT), "missing save")
	WorldChecks.run(check)
	Computers.run(check)
	preload("network_checks.gd").run(check)
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	check(game.mode == "menu","startup")
	game.start(false)
	await physics_frame
	await physics_frame
	check(game.ray.get_collider() == game.room.laptop,"laptop in reach")
	check(game.sim.registry.meta.population == 24, "new game generates world")
	for app in ["Launcher","Terminal","Files","Settings"]:
		game.desktop(app)
		var t = game.sim.seconds
		await physics_frame
		check(game.sim.seconds > t,app)
	game.menu(true)
	var paused_at = game.sim.seconds
	await physics_frame
	check(game.sim.seconds == paused_at,"menu pause")
	game.preferences(false)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	game._input(escape)
	check(game.mode == "menu", "settings escape returns to menu")
	game.menu(true)
	game.preferences(true)
	game._input(escape)
	check(game.mode == "pause", "pause settings escape returns to pause")
	game.load_menu()
	game._input(escape)
	check(game.mode == "menu", "load escape returns to menu")
	await Computers.desktop(game,self,check)
	await PhysicalChecks.run(check, self, game)
	print("Checks: ",total)
	print("Failures: ",failures)
	quit(int(failures > 0))
