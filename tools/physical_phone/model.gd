extends SceneTree
## Model/viewport contract QA; all meshes and shaders are production resources.
## The screen runs a separate real SubViewport solely as a technical test.
const Phone=preload("res://native/interface/phone/physical_handset.gd")
var checks:=0
var problems:=[]
var camera:=Camera3D.new()
var phone:Phone
var vp:=SubViewport.new()
var label:Label
var image_dir:=""
func _initialize():call_deferred("run")
func check(ok:bool,tag:String):
	checks+=1
	if not ok:problems.append(tag);print("FAIL ",tag)

func run():
	if not OS.get_cmdline_user_args().has("--phone-model-test"):quit(2);return
	image_dir=OS.get_environment("NW_PHONE_MODEL_MEDIA")
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("52636f")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("c5d7eb")
	env.environment.ambient_light_energy=.43
	root.add_child(env)
	var key:=DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-41,148,0)
	key.light_energy=1.22
	key.light_color=Color("ffe5bd")
	root.add_child(key)
	var rim:=DirectionalLight3D.new()
	rim.rotation_degrees=Vector3(-25,-42,0)
	rim.light_energy=.52
	rim.light_color=Color("c1dfff")
	root.add_child(rim)
	root.add_child(camera)
	camera.current=true
	camera.near=.06
	camera.fov=68.
	phone=Phone.new()
	camera.add_child(phone)
	check(not phone.visible,"initially hidden")
	check(phone.get_screen_mesh()!=null and phone.get_screen_mesh().mesh.get_aabb().size.z<.0001,"real planar screen")
	check_grasp()
	vp.size=Vector2i(384,816)
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	vp.transparent_bg=false
	root.add_child(vp)
	var bg:=ColorRect.new()
	bg.color=Color("1d2b36")
	bg.size=Vector2(vp.size)
	vp.add_child(bg)
	label=Label.new()
	label.text="03:40    TEST"
	label.position=Vector2(40,36)
	label.add_theme_color_override("font_color",Color("e8d4a6"))
	label.add_theme_font_size_override("font_size",30)
	vp.add_child(label)
	var words:=Label.new()
	words.text="ЖИВОЙ ДИСПЛЕЙ\nSubViewport QA\n\n\nГеометрия • UV\n\nТочки нажатия"
	words.position=Vector2(40,176)
	words.add_theme_font_size_override("font_size",27)
	vp.add_child(words)
	for j in 3:
		var col:=ColorRect.new()
		col.position=Vector2(25+120*j,686)
		col.size=Vector2(96,70)
		col.color=[Color("b3a169"),Color("324c63"),Color("6f8a90")][j]
		vp.add_child(col)
	phone.set_screen_texture(vp.get_texture())
	phone.set_presented(true,true)
	var mesh:MeshInstance3D=phone.get_screen_mesh()
	var mat:StandardMaterial3D=mesh.material_override
	check(mat.albedo_texture==vp.get_texture(),"real texture identity retained")
	# Multiple lenses and both focus positions, keep UI hit testing aligned.
	for f in [50.,68.,90.]:
		camera.fov=f
		for keep in [Camera3D.KEEP_HEIGHT,Camera3D.KEEP_WIDTH]:
			camera.keep_aspect=keep
			for focused in [false,true]:
				phone.set_focus_mode(focused,true)
				await process_frame
				var rect:=root.get_visible_rect()
				for uv in [Vector2(.5,.5),Vector2(.14,.17),Vector2(.85,.83),Vector2(.18,.85),Vector2(.82,.17)]:
					var at:=mesh.to_global(Vector3((uv.x-.5)*Phone.DISPLAY_WIDTH,(.5-uv.y)*Phone.DISPLAY_HEIGHT,0))
					var point:=camera.unproject_position(at)
					check(rect.has_point(point),"actual pixel in viewport")
					var got:Vector2=phone.screen_uv(camera,point)
					check(got.distance_to(uv)<.0023,"UV roundtrip")
				var pixel:=camera.unproject_position(mesh.to_global(Vector3(Phone.DISPLAY_WIDTH*.5,Phone.DISPLAY_HEIGHT*.5,0)))
				check(phone.screen_uv(camera,pixel).x<0.,"rounded corner rejected")
				var rim_at:Vector3=phone.to_global(Vector3(.042,0,0))
				check(phone.screen_uv(camera,camera.unproject_position(rim_at)).x<0.,"rubber rim is not an app")
				var t_min:=INF
				for x in [-.042,.042]:
					for y in [-.084,.084]:
						var point:Vector3=phone.to_global(Vector3(x,y,.002))
						t_min=minf(t_min,-camera.to_local(point).z)
						check(rect.has_point(camera.unproject_position(point)),"case in viewport")
				check(t_min>camera.near+.01,"case stays past near plane")
	camera.fov=68.
	camera.keep_aspect=Camera3D.KEEP_HEIGHT
	phone.set_focus_mode(false,true)
	await process_frame
	var before:Vector2=camera.unproject_position(mesh.global_position)
	if image_dir!="":await capture("01-home")
	phone.set_focus_mode(true,true)
	await process_frame
	var after:Vector2=camera.unproject_position(mesh.global_position)
	var center:=root.get_visible_rect().get_center()
	check(absf(after.x-center.x)<absf(before.x-center.x),"focused app moves towards centre")
	if image_dir!="":await capture("02-focus")
	# Dynamic UI goes through the same Texture2D; no image capture is required
	# for the phone material itself.
	label.text="04:12    LIVE"
	check(mat.albedo_texture==vp.get_texture(),"updated screen still wired")
	var count:int=phone.get_child_count()
	for i in 3:
		phone.set_presented(false,true)
		check(not phone.visible and phone.screen_uv(camera,center).x<0.,"closed phone rejects input")
		phone.set_presented(true,true)
		check(phone.get_screen_mesh()==mesh and phone.get_child_count()==count,"re-open reuses the same geometry")
	phone.set_snow_amount(0.)
	if image_dir!="":await capture("03-live-dry")
	phone.set_presented(false)
	for i in 30:await process_frame
	check(not phone.visible,"close animation completes")
	phone.set_presented(true)
	for i in 35:await process_frame
	check(phone.visible and phone.presented,"raise animation completes")
	print("PHYSICAL_PHONE checks=",checks," failures=",problems)
	quit(int(not problems.is_empty()))
func capture(tag:String):
	for i in 3:await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	check(img and not img.is_empty(),"real frame "+tag)
	if img and not img.is_empty():img.save_png(image_dir+"/"+tag+".png")

# CPU mirror of the fitted presentation shader for the imported right glove;
# checks actual source triangles (not the original flat bind-pose AABB).
# Nothing here is installed in the game or supplies another animation path.
func grasp_vertex(v:Vector3,uv:Vector2)->Vector3:
	var reach:float=-v.z
	var extra:float=v.x
	var thumb:=1.-uv.x
	for j in 3:
		var hinge:float=.202-.034*j-.24*maxf(extra,0.)
		var angle:float=-.53*(.66+.15*j)*smoothstep(hinge-.009,hinge+.009,reach)*thumb
		var a:=Vector2(v.y+.004,v.z+hinge).rotated(angle)
		v.y=a.x-.004
		v.z=a.y-hinge
	var twist:=Vector2(v.x,v.y).rotated(uv.x*.39)
	v.x=twist.x
	v.y=twist.y
	v+=Vector3(-.008,-.015,.048)*uv.x
	var arch:=smoothstep(.045,.09,reach)*(1.-smoothstep(.135,.18,reach))*(1.-.82*uv.x)
	v.y-=.045*arch
	return v

func above_display(v:Vector3)->bool:
	return v.z>.0004 and absf(v.x)<Phone.DISPLAY_WIDTH*.5 and absf(v.y)<Phone.DISPLAY_HEIGHT*.5

func check_grasp():
	var hand:Node3D=phone.get_node("RightHand")
	var surface:MeshInstance3D=hand.get_node("Glove")
	var posed:=PackedVector3Array()
	var vertices:PackedVector3Array=surface.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var weights:PackedVector2Array=surface.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var indices:PackedInt32Array=surface.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var contact:=0
	var obstructions:=0
	for i in vertices.size():
		var v:Vector3=hand.transform*grasp_vertex(vertices[i],weights[i])
		posed.append(v)
		if above_display(v):obstructions+=1
		if absf(v.x)<.040 and absf(v.y)<.082 and v.z>-.022 and v.z<-.015:contact+=1
	# In addition to vertices, sample triangle interiors, so a large edge
	# cannot traverse the display and evade a vertex-only clearance check.
	for i in range(0,indices.size(),3):
		var a:Vector3=posed[indices[i]]
		var b:Vector3=posed[indices[i+1]]
		var c:Vector3=posed[indices[i+2]]
		for u in 4:
			for v in range(0,4-u):
				var pt:=a+(b-a)*(float(u)/3.)+(c-a)*(float(v)/3.)
				if above_display(pt):obstructions+=1
	print("GRASP contacts=",contact," front_obstructions=",obstructions," source_vertices=",vertices.size())
	check(contact>12,"glove actually meets the case back")
	check(obstructions==0,"posed glove never overlays the screen")
