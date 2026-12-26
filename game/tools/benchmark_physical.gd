extends SceneTree
## godot --headless --path game --script res://tools/benchmark_physical.gd

const World = preload("../scripts/sim/world.gd")
const Outside = preload("../scripts/outside.gd")

func _initialize():
	run.call_deferred()

func run():
	print("population | buildings | layout ms | scene build ms (median of 7) | nodes")
	for population in [24, 100, 500, 1000]:
		var layout_times := []
		var scene_times := []
		var nodes := 0
		var buildings := 0
		for run_seed in 7:
			var world := World.new(run_seed)
			world.ensure_world(population)
			var start := Time.get_ticks_usec()
			var plan := world.layout()
			layout_times.append((Time.get_ticks_usec() - start) / 1000.0)
			start = Time.get_ticks_usec()
			var outside := Outside.new(plan)
			root.add_child(outside)
			scene_times.append((Time.get_ticks_usec() - start) / 1000.0)
			nodes = outside.find_children("*", "", true, false).size()
			buildings = plan.buildings.size()
			outside.free()
		layout_times.sort()
		scene_times.sort()
		print("%d | %d | %.1f | %.1f | %d" % [population, buildings, layout_times[3], scene_times[3], nodes])
	quit()
