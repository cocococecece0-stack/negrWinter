extends "res://tools/interface/journey.gd"

# The shipped entry point and real touch events are used; the long-letter and
# confirmation records below are local fixtures, not inserted into saves.
class FixturePort extends "res://native/interface/phone/ports.gd":
	var received:=[]
	func refresh(_hub):
		scope={"region_id":"ATLAS","slot":"test","timeline_id":"fixture"}
		model={"clock":"03:40","unread":1,"actions":{"fixture":["read","reply"]}}
	func library(_hub,tab):
		return [{"id":"fixture","title":"Письмо с перевала","body":("На перевале сегодня метель. Дорога открылась к вечеру; встретимся завтра.\n").repeat(60),"confirm":"Подтвердить выбранное действие?"}] if tab=="messages" else []
	func offers(action,target)->bool:
		return target=="fixture" and action in ["read","reply"]
	func request(action,target,_values={},confirmed=false)->Dictionary:
		received.append([action,target,confirmed])
		return {"status":"accepted"}

func assert_geometry(surface):
	var hit:=[]
	for k in surface.items:
		var item:Control=surface.items[k]
		var r:=item.get_global_rect()
		assert(surface.area.grow(1.).encloses(r),"Outside safe area: "+str(k)+" "+str(r)+" / "+str(surface.area))
		if item.disabled: continue
		assert(r.size.y>=43. and r.size.x>=70.,"Small button: "+str(k)+" "+str(r.size))
		hit.append([k,r])
	for k in surface.rails:
		var r:Rect2=surface.rails[k].get_global_rect()
		assert(surface.area.grow(1.).encloses(r),"Outside safe area: "+str(k))
		hit.append([k,r])
	for i in hit.size():
		for j in range(i+1,hit.size()):
			assert(not hit[i][1].intersects(hit[j][1]),"Overlapping controls: %s, %s"%[hit[i][0],hit[j][0]])

func run():
	assert(OS.get_cmdline_user_args().has("--disposable"))
	root.disable_3d=true
	await boot()
	await press("settings")
	await press("picture")
	var d=hub.surface
	assert_geometry(d)
	var base:=root.scaling_3d_scale
	# Actual HSlider signal paths: the rail's stops are the persisted values.
	for n in [75.,95.,85.]:
		d.rails.render_slider.value=n
		await frames()
		assert(d.rails.render_slider.value==roundi(O.RES[d.draft.render]*100),"Unsupported visual render scale: "+str(d.rails.render_slider.value))
		assert(d.slider_labels.render.text=="%d%%"%roundi(O.RES[d.draft.render]*100))
	await press("reset")
	assert(is_equal_approx(root.scaling_3d_scale,base*O.RES[d.draft.render]/O.RES[d.saved.render]))
	await press("undo")
	assert(is_equal_approx(root.scaling_3d_scale,base))
	await press("controls")
	assert_geometry(d)
	await press("preview")
	assert_geometry(d)
	await press("preview")
	await press("sound")
	assert_geometry(d)
	await press("world_ops")
	assert_geometry(d)
	await press("general")
	assert_geometry(d)
	await press("resume")
	assert(hub.page=="title")
	hub.close()
	hub.open("phone")
	await frames()
	var phone=hub.surface
	assert_geometry(phone)
	# Existing apps and their back-stack stay navigable by actual touch.
	await press("app/messages")
	assert_geometry(phone)
	assert(phone.scroll_body and phone.scroll_body.scroll_active)
	await press("app/gallery")
	assert_geometry(phone)
	await press("app/spark")
	assert_geometry(phone)
	await press("app/nav")
	assert_geometry(phone)
	await press("back")
	assert(phone.active=="phone")
	# Multi-option confirmation must remember the precise selected action.
	var port:=FixturePort.new()
	phone.ports=port
	port.refresh(hub)
	await press("app/messages")
	assert(phone.scroll_body.get_content_height()>phone.scroll_body.size.y)
	var p:Vector2=phone.scroll_body.get_global_rect().get_center()
	touch(15,p,true)
	drag(15,p+Vector2(0,-180),Vector2(0,-180))
	touch(15,p+Vector2(0,-180),false)
	await frames()
	assert(phone.scroll_body.get_v_scroll_bar().value>0.,"Long letter does not scroll by touch")
	assert(phone.scroll_pointer<0)
	await press("do/reply")
	assert(phone.pending=="fixture" and phone.pending_action=="reply" and port.received.is_empty())
	await press("cancel")
	assert(phone.pending.is_empty() and phone.pending_action.is_empty() and port.received.is_empty())
	await press("do/read")
	await press("confirm")
	assert(port.received==[["read","fixture",true]],"Wrong/duplicate confirmed action")
	assert(hub.visible and phone.active=="messages")
	hub.close()
	assert(not paused)
	print("PHONE_UI_PASS safe-area geometry, all settings tabs, supported render slider values, reset/undo, phone navigation, long touch scroll, confirmation dispatch")
	quit()
