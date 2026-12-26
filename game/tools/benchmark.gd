extends SceneTree
## godot --headless --path game --script res://tools/benchmark.gd

const Generator = preload("../scripts/sim/population/generator.gd")
const Validator = preload("../scripts/sim/population/validator.gd")

func _initialize():
	print("population | generate ms (median/max of 20) | validate ms (median) | world JSON KB")
	for population in [24, 100, 500, 1000]:
		var generate := []
		var check := []
		var size := 0
		for run_seed in 20:
			var start := Time.get_ticks_usec()
			var data := Generator.generate(run_seed, population)
			generate.append((Time.get_ticks_usec() - start) / 1000.0)
			start = Time.get_ticks_usec()
			Validator.validate(data)
			check.append((Time.get_ticks_usec() - start) / 1000.0)
			size = JSON.stringify(data).length()
		generate.sort()
		check.sort()
		print("%d | %.1f / %.1f | %.1f | %d" % [population, generate[10], generate[-1], check[10], size / 1024])
	quit()
