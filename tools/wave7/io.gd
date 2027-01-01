extends SceneTree
## Fixed production payload. Only the generation and clock change between writes.
const World=preload("res://native/world_state.gd")
const C=World.CausalDisk.C

func stats(values:Array)->Array:
	values.sort()
	return [values[values.size()/2],values[ceili(.95*values.size())-1],values[-1]]

func _initialize():
	if not OS.get_environment("XDG_DATA_HOME").contains("campaign-qa-") or not "--disposable" in OS.get_cmdline_user_args():
		quit(2)
		return
	var world:=World.new()
	world.causal_enabled=true
	for batch in 6:
		var cmds:=[]
		for i in 32: cmds.append(C.command("balance","port","AURELIA","receipt.%d.%d"%[batch,i]))
		assert(world.causal.transaction(cmds).ok)
	var writes:=[]
	var loads:=[]
	var path:=world._save_path()
	assert(not FileAccess.file_exists(path))
	for i in 25:
		world.causal.advance(1.)
		var start:=Time.get_ticks_usec()
		assert(world.save_world())
		var end:=Time.get_ticks_usec()
		var other:=World.new()
		assert(other.load_world())
		var loaded:=Time.get_ticks_usec()
		if i>=3:
			writes.append(end-start)
			loads.append(loaded-end)
		assert(other.causal.get_projection("balance","port").value==192 and other.save_generation==i+1)
		other.free()
	print("IO_PASS records=192 bytes=",FileAccess.get_file_as_bytes(path).size()," n=22 us[p50,p95,max] save=",stats(writes)," fresh_load=",stats(loads))
	world.free()
	quit()
