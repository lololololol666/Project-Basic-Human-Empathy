extends SceneTree
const World = preload("../scripts/sim/world.gd")
const SLOT = "user://phase23-bench.save"

func _initialize():
	for count in [24,200,1000]:
		var start := Time.get_ticks_usec()
		var world := World.new(37)
		world.ensure_world(count)
		var generated := Time.get_ticks_usec()
		world.computer()
		var ready := Time.get_ticks_usec()
		var ok := world.save_slot(SLOT)
		var saved := Time.get_ticks_usec()
		var copy := World.new(0)
		ok = ok and copy.load_slot(SLOT)
		var loaded := Time.get_ticks_usec()
		if not ok:
			quit(1)
			return
		print("%d NPCs / generation %.2f ms, laptop %.2f ms, save %.2f ms, load %.2f ms, %d bytes" % [
			count,(generated-start)/1000.0,(ready-generated)/1000.0,(saved-ready)/1000.0,
			(loaded-saved)/1000.0,FileAccess.get_file_as_bytes(SLOT).size()])
		DirAccess.remove_absolute(SLOT)
	quit()
