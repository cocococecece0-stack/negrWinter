extends "res://tools/interface/journey.gd"
## Uses actual production title/handset/causal owner and mesh-projected taps.
## No mock UI or copied app state. A long letter is a local scroll fixture only.
const Glass=preload("res://native/mobile/skin.gd")
var adapter
var handset
var output:=OS.get_environment("NW_PHONE_MEDIA")

func settle():
	await frames(24)

func project_pixel(p:Vector2)->Vector2:
	var mesh:MeshInstance3D=adapter.model.get_screen_mesh()
	var aabb:=mesh.get_aabb()
	var uv:=p/Vector2(adapter.display.size)
	var local:=Vector3(aabb.position.x+uv.x*aabb.size.x,aabb.end.y-uv.y*aabb.size.y,0.)
	return root.get_camera_3d().unproject_position(mesh.to_global(local))

func press_screen(key:String):
	assert(hub.visible and adapter.shown and handset.items.has(key),"Physical target missing: "+key)
	var item:Button=handset.items[key]
	var intended:=item.get_global_rect().get_center()
	var point:=project_pixel(intended)
	assert(Glass.bounds(root.get_visible_rect().size).has_point(point),"Target outside landscape safe area: "+key)
	assert(adapter.point(point).distance_to(intended)<2.,"UV projection mismatch: "+key)
	await tap(point)
	await settle()

func screen_geometry():
	var bounds:=Rect2(Vector2.ZERO,Vector2(adapter.display.size))
	assert(handset.get_viewport()==adapter.display and handset.size==bounds.size)
	assert(adapter.display.disable_3d and adapter.display.size==Vector2i(416,884))
	var boxes:=[]
	for key in handset.items:
		var b:Button=handset.items[key]
		var rect:=b.get_global_rect()
		assert(bounds.grow(1).encloses(rect),"Physical clipped: "+key)
		assert(rect.size.x>=90. and rect.size.y>=90.,"Physical tiny target: "+key)
		boxes.append([key,rect])
		var point:=project_pixel(rect.get_center())
		assert(Glass.bounds(root.get_visible_rect().size).has_point(point),"Unsafe projected button: "+key)
	for i in boxes.size():
		for j in range(i+1,boxes.size()):
			assert(not boxes[i][1].intersects(boxes[j][1]),"Overlapping "+str(boxes[i][0])+" / "+str(boxes[j][0]))

func shot(tag:String):
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	await frames(3)
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	await frames(1)
	var img:=root.get_texture().get_image()
	assert(img and not img.is_empty())
	assert(img.save_jpg(output+"/"+tag+".jpg",.94)==OK)
	print("PHYSICAL_UI_FRAME ",tag," ",img.get_size())

func run():
	assert(OS.get_cmdline_user_args().has("--disposable"))
	assert(OS.get_cmdline_user_args().has("--physical-phone-qa"))
	root.disable_3d=DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().has("--physical-phone-layout")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--window="):
			var parts:Array=arg.substr(9).split("x")
			assert(root.size==Vector2i(int(parts[0]),int(parts[1])),"Unexpected physical window: "+str(root.size))
	await boot()
	hub.close()
	await settle()
	var causal=game.get_node("CausalWorld")
	var tick:int=causal.db.tick
	hub.open("phone")
	await settle()
	adapter=hub.physical_phone
	handset=hub.surface
	assert(adapter and adapter.shown and handset.physical and hub.phone_live and not paused)
	assert(causal.db.tick>tick,"Atlas causal clock stops in live phone")
	assert(adapter.canvas.get_child_count()==1 and adapter.canvas.get_child(0)==handset)
	screen_geometry()
	await shot("01_home")
	# A drag started on a button and then released off the glass cannot
	# activate any application or propagate a gameplay gesture.
	var start:=project_pixel(handset.items["app/messages"].get_global_rect().get_center())
	touch(9,start,true)
	drag(9,Vector2(3,3),Vector2(3,3)-start)
	touch(9,Vector2(3,3),false)
	await frames()
	assert(handset.active=="phone" and adapter.pointers.is_empty())
	await press_screen("app/messages")
	assert(handset.active=="messages" and hub.surface==handset)
	screen_geometry()
	await shot("02_messages")
	var body:RichTextLabel=handset.scroll_body
	assert(is_instance_valid(body))
	body.text=("На перевале сегодня метель. Встретимся завтра.\n").repeat(45)
	adapter.request_frame()
	await frames(4)
	var r:=body.get_global_rect()
	var middle:=project_pixel(r.get_center())
	var destination:=project_pixel(r.get_center()-Vector2(0,74))
	touch(7,middle,true)
	drag(7,destination,destination-middle)
	touch(7,destination,false)
	await frames()
	assert(body.get_v_scroll_bar().value>0.,"Touch scroll did not reach actual phone body")
	await press_screen("back")
	await press_screen("app/spark")
	assert(handset.active=="spark")
	screen_geometry()
	await shot("03_spark")
	await press_screen("back")
	await press_screen("app/echo")
	assert(handset.active=="echo")
	screen_geometry()
	await shot("04_echo")
	await press_screen("back")
	await press_screen("app/gallery")
	assert(handset.active=="gallery" and handset.album)
	screen_geometry()
	# Existing public photo mode borrows the real camera. The phone returns
	# with the same app, not a parallel launcher, and restores live time.
	await press_screen("lens")
	assert(handset.active=="lens" and paused and not adapter.shown and not handset.physical)
	var prior:int=causal.db.tick
	await settle()
	assert(causal.db.tick==prior)
	handset.choose("back")
	await settle()
	assert(handset.active=="gallery" and hub.surface==handset and not paused and adapter.shown)
	await press_screen("back")
	await press_screen("full")
	assert(hub.surface==handset and not handset.physical and not adapter.shown)
	assert(handset.items.has("settings"))
	handset.choose("settings")
	await frames(4)
	assert(hub.page=="settings" and paused and not adapter.shown)
	prior=causal.db.tick
	await settle()
	assert(causal.db.tick==prior)
	hub.close()
	await frames(4)
	assert(not paused and not hub.visible)
	hub.open("phone")
	await settle()
	assert(hub.physical_phone==adapter and adapter.canvas.get_child_count()==1 and adapter.shown)
	hub.close()
	await settle()
	assert(adapter.canvas.get_child_count()==0 and adapter.pointers.is_empty() and not adapter.shown)
	assert(adapter.display.render_target_update_mode==SubViewport.UPDATE_DISABLED and not paused)
	print("PHYSICAL_PHONE_UI_PASS window=",root.size," root=",root.get_visible_rect().size," texture=",adapter.display.size," live clock, projected taps, canceled drag, scroll, camera, fallback, no duplicate viewport/PhoneOS")
	quit()
