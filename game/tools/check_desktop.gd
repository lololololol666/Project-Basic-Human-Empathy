extends SceneTree

const Checks = preload("../tests/computer_checks.gd")
const World = preload("../scripts/sim/world.gd")
const SLOT = "user://reed-workflow-test.save"
var failures := 0

func check(ok,title):
	print("PASS " if ok else "FAIL ",title)
	if not ok:
		failures += 1

func _initialize():
	run.call_deferred()

func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	if "--resume" in OS.get_cmdline_user_args():
		check(game.sim.load_slot(SLOT) and game.sim.command("cat renamed")=="revised","restart and restore")
		DirAccess.remove_absolute(SLOT)
	else:
		await Checks.desktop(game,self,check)
		check(game.mode=="walk" and game.sim.command("cat renamed")=="revised" and game.sim.save_slot(SLOT),"save after running")
	print("Desktop failures: ",failures)
	quit(int(failures>0))
