extends "res://tools/wave7/connected/closet.gd"
## Second process with the real PhotoOS output from sight.gd, no image fixtures.
const Album=preload("res://native/interface/phone/album.gd")
func run():
	root.disable_3d=true
	root.size=Vector2i(2436,1125)
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await scene_changed
	scene=current_scene
	scene.ui.toggle("")
	scene.music.stop()
	hub=scene.ui.hub
	await frames(4)
	hub.open("phone")
	await frames(4)
	hub.surface.activate("app/gallery")
	await frames(4)
	var book=hub.surface.album
	assert(book.files.size()==1 and hub.surface.active=="gallery")
	var name:String=book.files[0]
	var image:=Image.load_from_file(book.folder+name)
	assert(image and image.get_size()==Vector2i(512,288))
	assert(Album.new("slot_02").files.is_empty())
	hub.close()
	await frames(4)
	hub.open("people")
	await frames(3)
	var j=hub.surface.journal
	assert(j.photo_names==[name] and not j.photo_cache[name].evidence)
	assert(j.photo_texture.get_image().get_data()==image.get_data())
	layout()
	await tap("journal/expand/photo")
	assert(hub.surface.active=="journal_photo" and j.photo_texture.get_image().get_data()==image.get_data())
	layout()
	await tap("back")
	assert(hub.surface.active=="contacts" and j.photo_names==[name])
	# Force a mismatch of loop and then of city on view copies only.
	var sheet=hub.surface
	var info=sheet.ports.scope
	var rect:=Rect2(0,0,326,286)
	j.photos(sheet,rect,{"region_id":info.region_id,"timeline_id":"different"})
	assert(j.photo_names.is_empty() and not j.photo_texture)
	j.photos(sheet,rect,{"region_id":"NOCTIS","timeline_id":info.timeline_id})
	assert(j.photo_names.is_empty() and not j.photo_texture)
	hub.close()
	unload_current_scene()
	await frames(10)
	print("ALBUM_RESTART_PASS real_pixels=true slot=true region=true loop=true")
	quit()
