extends "res://tools/campaign/journey.gd"
## Use the existing live journey, including its dialogue, price, slot and
## travel assertions. Do not author facts or fake a final scene ID.
var seen:=[]
func say(event:String, choice:=0, cancel_first:=false):
	await super.say(event,choice,cancel_first)
	if event not in ["breach","passenger","answer","credits"]: return
	var film=game.get_node("CutsceneDirector")
	var previous:=root.get_camera_3d()
	var before:=JSON.stringify(save.data)
	await frames(rate)
	var label:String={"breach":"breach","passenger":"signal","answer":"answer","credits":"credits"}[event]
	print("COMMITTED ",event," mode=",film.mode," key=",film.key," saved=",save.id()," accepted=",film.cuts.received)
	assert(film.mode==("credits" if label=="credits" else "scene"))
	assert(label=="credits" or film.key==label)
	assert(root.get_camera_3d()==film.lens.camera and film.lens.previous==previous)
	if event=="credits":
		await press(KEY_ENTER)
	elif event=="answer":
		await frames(22*rate)
	else:
		var key:=InputEventKey.new()
		key.physical_keycode=KEY_SPACE
		key.pressed=true
		root.push_input(key,true)
		await frames(rate)
		key=key.duplicate()
		key.pressed=false
		root.push_input(key,true)
	await frames(3)
	assert(film.mode.is_empty() and root.get_camera_3d()==previous and not game.get_node("MotionV2").borrowed)
	assert(JSON.stringify(save.data)==before)
	seen.append(event)
	if event=="credits":
		assert(seen==["breach","passenger","answer","credits"])
		assert(game.world.save_world() and game.world.load_world())
		assert(save.id()=="free" and game.world.progress.return_ticket_v1.episode=="free")
		print("CREDITS_RELOAD ",save.ending())
