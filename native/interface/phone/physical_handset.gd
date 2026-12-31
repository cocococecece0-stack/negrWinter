extends Node3D
## World-space handset, camera-relative viewmodel. The caller owns the live UI,
## camera selection and inputs. No duplicate player, camera or world render.
const DISPLAY_WIDTH:=.071
const DISPLAY_HEIGHT:=.151
const DISPLAY_RADIUS:=.0068
const CASE_WIDTH:=.088
const CASE_HEIGHT:=.174
const HANDS=preload("res://assets/characters/hero_v4/mobile/hands.glb")
const WEAVE=preload("res://assets/human_v3/maps/trim.jpg")
const FIBRES=preload("res://assets/human_v3/maps/trim_gl.jpg")
const ORM=preload("res://assets/human_v3/maps/trim_orm.jpg")
const GRIP=preload("res://native/interface/phone/handset_glove.gdshader")
const GLASS=preload("res://native/interface/phone/handset_glass.gdshader")
var presented:=false
var focus_mode:=false
var _shown:=0.
var _focus:=0.
var _aspect_override:=0.
var _texture:Texture2D
var _display:MeshInstance3D
var _display_mat:StandardMaterial3D
var _glove_mat:ShaderMaterial
var _flake_mesh:MeshInstance3D
var _snow:=.30
var _built:=false
var _fit_key:=[]
var _cached_fit:=1.

func _ready():
	name="PhysicalHandset"
	_build()
	visible=presented or _shown>.001
	set_process(visible)
	_apply_pose()

## Feed the actual ViewportTexture of PhoneOS. This never copies/readbacks it.
func set_screen_texture(texture:Texture2D):
	_texture=texture
	if _display_mat:
		_display_mat.albedo_texture=texture
		_display_mat.albedo_color=Color.WHITE if texture else Color("141e27")

## The model can be added to/preserved beneath whichever camera is current.
func set_presented(open:bool,immediate:=false):
	presented=open
	if immediate: _shown=1. if open else 0.
	if not _built:return
	visible=open or _shown>.001
	set_process(visible)
	_apply_pose()

func set_focus_mode(active:bool,immediate:=false):
	focus_mode=active
	if immediate:_focus=1. if active else 0.
	if _built:
		set_process(visible)
		_apply_pose()

func set_view_aspect(aspect:float):
	# Optional value only for a separate viewport. Normal use is automatic.
	_aspect_override=aspect if is_finite(aspect) and aspect>0. else 0.
	if _built:_apply_pose()

func set_snow_amount(amount:float):
	_snow=clampf(amount,0.,1.)
	if _glove_mat:_glove_mat.set_shader_parameter("snow_amount",_snow)
	if _flake_mesh:_flake_mesh.visible=_snow>.15

func get_screen_mesh()->MeshInstance3D:
	return _display

## Position is in Camera3D viewport pixels. UV origin is the top left of the
## actual visible rounded display. A bezel, closed phone and rear hits are out.
func screen_uv(camera:Camera3D,screen_pos:Vector2)->Vector2:
	if not presented or not visible or not is_instance_valid(camera) or not _display:
		return Vector2(-1.,-1.)
	var ro:=_display.to_local(camera.project_ray_origin(screen_pos))
	var rd:=_display.global_basis.inverse()*camera.project_ray_normal(screen_pos)
	if rd.z>=-.0001 or ro.z<=0.:return Vector2(-1.,-1.)
	var pt:Vector2=Vector2(ro.x,ro.y)+Vector2(rd.x,rd.y)*(-ro.z/rd.z)
	var half:=Vector2(DISPLAY_WIDTH,DISPLAY_HEIGHT)*.5
	if absf(pt.x)>half.x or absf(pt.y)>half.y:return Vector2(-1.,-1.)
	# Distinguish the actual glass from the bounding rectangle's clipped corners.
	var corner:Vector2=pt.abs()-half+Vector2.ONE*DISPLAY_RADIUS
	if Vector2(maxf(corner.x,0.),maxf(corner.y,0.)).length_squared()>DISPLAY_RADIUS*DISPLAY_RADIUS:return Vector2(-1.,-1.)
	return Vector2(.5+pt.x/DISPLAY_WIDTH,.5-pt.y/DISPLAY_HEIGHT)

func _process(dt:float):
	_shown=move_toward(_shown,1. if presented else 0.,minf(dt,.10)/( .32 if presented else .23))
	_focus=move_toward(_focus,1. if focus_mode else 0.,minf(dt,.10)/.24)
	_apply_pose()
	if not presented and _shown<=0.:
		hide()
		set_process(false)

func _camera()->Camera3D:
	var node:=get_parent()
	while node and not node is Camera3D:node=node.get_parent()
	return node as Camera3D

func _apply_pose():
	var cam:=_camera()
	if not cam:return
	var size:=cam.get_viewport().get_visible_rect().size
	var aspect:=_aspect_override if _aspect_override>0. else maxf(.5,size.x/maxf(1.,size.y))
	var vtan:=tan(deg_to_rad(clampf(cam.fov,15.,125.))*.5)
	if cam.keep_aspect==Camera3D.KEEP_WIDTH:vtan/=aspect
	# Phone face, not the sleeve, obtains 76-82% of the vertical span.
	# Keep at least 8% clearance around the glass even in non-landscape.
	var blend:=smoothstep(0.,1.,_focus)
	var coverage:=lerpf(.755,.823,blend)
	coverage=minf(coverage,1.45*aspect)
	var shown:=smoothstep(0.,1.,_shown)
	var natural_depth:=DISPLAY_HEIGHT/(2.*vtan*coverage)
	var depth:=maxf(natural_depth,cam.near+.11)
	var height:=depth*vtan*2.
	if cam.projection==Camera3D.PROJECTION_ORTHOGONAL:
		height=cam.size/aspect if cam.keep_aspect==Camera3D.KEEP_WIDTH else cam.size
		depth=cam.near+.25
	var scale_to_fit:=height*coverage/DISPLAY_HEIGHT
	var right:=lerpf(.65,.52,blend)
	if aspect<1.25:right=lerpf(.53,.50,blend)
	# Small pitch and roll read as a hand-held object, not a rectangular HUD.
	# The entire pose moves together: glass, case, palm and sleeve.
	var centre:=Vector3((right-.5)*height*aspect,lerpf(-.016,-.002,blend)*height,-depth)
	# Perspective and the protective bevel expand the projected rectangle.
	# Fit the actual case envelope once per current camera pose; the hand
	# and sleeve may naturally extend beyond the bottom/right, never the phone.
	# Re-use the fit whenever the camera lens and presentation are stable.
	var fit_key:=[size,cam.projection,cam.keep_aspect,cam.fov,cam.near,height,aspect,blend,depth]
	if fit_key!=_fit_key:
		var safe:=cam.get_viewport().get_visible_rect().grow(-size.y*.017)
		var up_basis:=Basis.from_euler(Vector3(-.07,-.065,-.085))
		for iteration in 7:
			var all_inside:=true
			for x in [-.045,.045]:
				for y in [-.087,.087]:
					for z in [-.019,.003]:
						var point:Vector3=centre+up_basis*(Vector3(x,y,z)*scale_to_fit)
						if not safe.has_point(cam.unproject_position(cam.to_global(point))):all_inside=false
			if all_inside:break
			scale_to_fit*=.96
		_fit_key=fit_key
		_cached_fit=scale_to_fit
	scale=Vector3.ONE*_cached_fit
	position=centre+Vector3(.16,-.73,-.17)*height*(1.-shown)
	rotation=Vector3(lerpf(-.07,-.23,1.-shown),lerpf(-.065,-.33,1.-shown),lerpf(-.085,-.36,1.-shown))

func _material(tint:Color,roughness:float,metallic:=0.,spec:=.27)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=tint
	m.roughness=roughness
	m.metallic=metallic
	m.metallic_specular=spec
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m

# Ordered around each radius. Front surfaces use Godot's clockwise triangle
# winding, explicit +Z normals and a genuine 0..1 screen UV layout.
func _loop(w:float,h:float,r:float,z:float)->PackedVector3Array:
	var points:=PackedVector3Array()
	var half:=Vector2(w,h)*.5
	var centers:=[Vector2(half.x-r,half.y-r),Vector2(-half.x+r,half.y-r),
		Vector2(-half.x+r,-half.y+r),Vector2(half.x-r,-half.y+r)]
	for c in 4:
		for step in 9:
			var a:=float(c)*PI*.5+float(step)*PI/16.
			var v:Vector2=centers[c]+Vector2(cos(a),sin(a))*r
			points.append(Vector3(v.x,v.y,z))
	return points

func _tri(tool:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,w:float,h:float):
	for p in [a,b,c]:
		tool.set_uv(Vector2(.5+p.x/w,.5-p.y/h))
		tool.add_vertex(p)

func _plate(w:float,h:float,r:float)->ArrayMesh:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge:=_loop(w,h,r,0.)
	tool.set_normal(Vector3.BACK)
	for i in edge.size():_tri(tool,Vector3.ZERO,edge[(i+1)%edge.size()],edge[i],w,h)
	tool.generate_tangents()
	return tool.commit()

# Cross-sections [width,height,radius,z]. The final profile can either close
# as a solid or leave a recessed aperture for the actual separate display.
func _shell(profile:Array,ends:=false)->ArrayMesh:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	var rings:=[]
	for p in profile:rings.append(_loop(p.x,p.y,p.z,p.w))
	var w:float=profile[0].x
	var h:float=profile[0].y
	for k in range(rings.size()-1):
		var a:PackedVector3Array=rings[k]
		var b:PackedVector3Array=rings[k+1]
		for i in a.size():
			var j:=(i+1)%a.size()
			_tri(tool,a[i],b[j],a[j],w,h)
			_tri(tool,a[i],b[i],b[j],w,h)
	if ends:
		tool.set_smooth_group(-1)
		for i in rings[0].size():
			var j:int=(i+1)%rings[0].size()
			_tri(tool,Vector3(0,0,profile[0].w),rings[0][i],rings[0][j],w,h)
			_tri(tool,Vector3(0,0,profile.back().w),rings.back()[j],rings.back()[i],w,h)
	tool.generate_normals()
	tool.generate_tangents()
	tool.index()
	return tool.commit()

func _piece(label:String,shape:Mesh,finish:Material,at:=Vector3.ZERO,parent_node:Node3D=null)->MeshInstance3D:
	var piece:=MeshInstance3D.new()
	piece.name=label
	piece.mesh=shape
	piece.material_override=finish
	piece.position=at
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(self if parent_node==null else parent_node).add_child(piece)
	return piece

func _build():
	if _built:return
	_built=true
	var rubber:=_material(Color("21282e"),.88,0.,.18)
	var side:=_material(Color("434c53"),.66,0.,.29)
	var chamfer:=_material(Color("55616a"),.49,.28,.31)
	var face:=_material(Color("101619"),.80,0.,.21)
	var trim:=_material(Color("151c22"),.67,0.,.23)
	var button:=_material(Color("343f46"),.67,0.,.29)
	# Raised protective corners and two subtle material changes at the edges.
	_piece("RuggedCase",_shell([Vector4(.081,.168,.011,-.0185),Vector4(.088,.174,.013,-.0155),
		Vector4(.088,.174,.013,-.0060),Vector4(.086,.172,.0122,-.0025)],true),rubber)
	_piece("EdgeChamfer",_shell([Vector4(.086,.172,.0122,-.0030),Vector4(.087,.173,.0126,-.0016),
		Vector4(.084,.170,.0114,.0008),Vector4(.0825,.1685,.0107,.0011)]),side)
	_piece("RecessedBezel",_shell([Vector4(.0825,.1685,.0107,.0011),Vector4(.0785,.1625,.0095,.002),
		Vector4(.0734,.1534,.0078,.00095),Vector4(DISPLAY_WIDTH,DISPLAY_HEIGHT,DISPLAY_RADIUS,-.00025)]),face)
	# A narrow lip catches the light separately from the matte rubber.
	_piece("BevelHighlight",_shell([Vector4(.087,.173,.0126,-.0015),Vector4(.0856,.1716,.0119,-.0002)]),chamfer)
	var corner_mesh:=_shell([Vector4(.022,.026,.006,-.016),Vector4(.024,.028,.007,-.012),
		Vector4(.024,.028,.007,-.007),Vector4(.022,.026,.006,-.0034)],true)
	for x in [-1.,1.]:
		for y in [-1.,1.]:_piece("CornerGuard",corner_mesh,rubber,Vector3(x*.032,y*.072,0.))
	# Small recessed power/volume keys, physical side slits, upper receiver.
	var key_mesh:=_shell([Vector4(.003,.018,.001,-.0021),Vector4(.0038,.019,.0016,0),Vector4(.003,.018,.001,.002)],true)
	_piece("PowerKey",key_mesh,button,Vector3(.0447,.028,-.008))
	_piece("VolumeUp",key_mesh,button,Vector3(-.0447,.033,-.008))
	_piece("VolumeDown",key_mesh,button,Vector3(-.0447,.010,-.008))
	_piece("Earpiece",_plate(.019,.0026,.0012),trim,Vector3(0,.079,.0019))
	_piece("FrontLens",_plate(.0036,.0036,.0017),_material(Color("344956"),.16,.14,.34),Vector3(.016,.079,.0019))
	_display_mat=_material(Color("141e27"),.65,0.,0.)
	_display_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	_display_mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var glass_mesh:=_plate(DISPLAY_WIDTH,DISPLAY_HEIGHT,DISPLAY_RADIUS)
	_display=_piece("Display",glass_mesh,_display_mat)
	var glass:=ShaderMaterial.new()
	glass.shader=GLASS
	_piece("CoverGlass",glass_mesh,glass,Vector3(0.,0.,.00055))
	_build_hand()
	_build_snow()
	set_snow_amount(_snow)
	set_screen_texture(_texture)

func _build_hand():
	var wrist:=Node3D.new()
	wrist.name="RightHand"
	add_child(wrist)
	# Model space: fingers extend toward the left edge, the opposing thumb
	# remains to its right, and the hand's wrist runs down into the sleeve.
	# This fitted pose uses the project's existing licensed Courier geometry.
	var axes:=Basis(Vector3.DOWN,Vector3.FORWARD,Vector3.RIGHT)
	wrist.basis=(Basis(Vector3.BACK,-.30)*axes).scaled(Vector3.ONE*.91)
	wrist.position=Vector3(.12,-.052,-.078)
	var gloves:=HANDS.instantiate()
	var original=gloves.find_child("Right",true,false)
	_glove_mat=ShaderMaterial.new()
	_glove_mat.shader=GRIP
	_glove_mat.set_shader_parameter("weave",WEAVE)
	_glove_mat.set_shader_parameter("fibres",FIBRES)
	_glove_mat.set_shader_parameter("orm",ORM)
	_piece("Glove",original.mesh,_glove_mat,Vector3.ZERO,wrist)
	gloves.free()
	# Sleeve made directly on this pose's wrist rather than using a loose
	# action sleeve built for a different first-person animation. It shares
	# the project's licensed textile maps and has a sealed knit overlap.
	var coat:=_material(Color("74736a"),.94,0.,.23)
	coat.albedo_texture=WEAVE
	coat.normal_enabled=true
	coat.normal_texture=FIBRES
	coat.normal_scale=.68
	coat.ao_enabled=true
	coat.ao_texture=ORM
	coat.roughness_texture=ORM
	coat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	coat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_piece("ParkaSleeve",_sleeve_mesh([
		Vector3(.015,.036,.028),Vector3(.028,.041,.033),Vector3(.048,.043,.034),
		Vector3(.058,.047,.037),Vector3(.069,.044,.035),Vector3(.087,.050,.040),
		Vector3(.105,.048,.038),Vector3(.130,.055,.044),Vector3(.168,.059,.048),
		Vector3(.226,.065,.054),Vector3(.280,.069,.056)],true),coat,Vector3.ZERO,wrist)
	var black:=_material(Color("484b4b"),.98,0.,.14)
	black.albedo_texture=WEAVE
	black.normal_enabled=true
	black.normal_texture=FIBRES
	black.normal_scale=.45
	black.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var cuff_mesh:=_sleeve_mesh([Vector3(-.039,.033,.025),Vector3(-.025,.036,.028),
		Vector3(-.012,.038,.029),Vector3(.005,.039,.031),Vector3(.024,.041,.033),Vector3(.032,.041,.033)],false)
	_piece("KnitCuff",cuff_mesh,black,Vector3.ZERO,wrist)

# Rounded parka sleeve follows the physical forearm and seals the cuff around
# the existing glove. Cross-sections are (z, radius_x, radius_y), gently
# changing to suggest the compression creases of a thick fabric.
func _sleeve_mesh(profile:Array,folds:bool)->ArrayMesh:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	var rings:=[]
	const SEG:=28
	for n in profile.size():
		var p:Vector3=profile[n]
		var ring:=PackedVector3Array()
		for j in SEG+1:
			var a:=TAU*float(j)/float(SEG)
			var rumple:=.0025*sin(a*3.+float(n)*.92)*sin(a*.5) if folds and n>1 else 0.
			ring.append(Vector3((p.y+rumple)*cos(a),-.010+(p.z+rumple)*sin(a),p.x))
		rings.append(ring)
	var length:float=profile.back().x-profile[0].x
	for k in range(rings.size()-1):
		for j in SEG:
			var u:=float(j)/float(SEG)
			var v0:float=(profile[k].x-profile[0].x)/length
			var v1:float=(profile[k+1].x-profile[0].x)/length
			var u1:=float(j+1)/float(SEG)
			var a:Vector3=rings[k][j]
			var b:Vector3=rings[k][j+1]
			var c:Vector3=rings[k+1][j]
			var d:Vector3=rings[k+1][j+1]
			for vertex in [[a,Vector2(u,v0)],[d,Vector2(u1,v1)],[b,Vector2(u1,v0)],
				[a,Vector2(u,v0)],[c,Vector2(u,v1)],[d,Vector2(u1,v1)]]:
				tool.set_uv(vertex[1])
				tool.add_vertex(vertex[0])
	# Both ends close behind the connected wrist/jacket, which prevents
	# seeing a black hole or the inside of the cloth at the oblique view.
	tool.set_smooth_group(-1)
	for j in SEG:
		_tri(tool,Vector3(0,-.010,profile[0].x),rings[0][j],rings[0][j+1],.14,.12)
		_tri(tool,Vector3(0,-.010,profile.back().x),rings.back()[j+1],rings.back()[j],.14,.12)
	tool.generate_normals()
	tool.generate_tangents()
	tool.index()
	return tool.commit()

func _build_snow():
	# Local geometrical flecks on the rim only, never inside the display.
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rand:=RandomNumberGenerator.new()
	rand.seed=33704
	for i in 26:
		var side_i:=i%4
		var p:=Vector3()
		p.z=.00235
		if side_i<2:
			p.x=(-1. if side_i==0 else 1.)*rand.randf_range(.0398,.0425)
			p.y=rand.randf_range(-.072,.072)
		else:
			p.y=(-1. if side_i==2 else 1.)*rand.randf_range(.079,.082)
			p.x=rand.randf_range(-.029,.029)
		var radius:=rand.randf_range(.00032,.00084)
		for j in 5:
			var a:=float(j)*TAU/5.
			var b:=float(j+1)*TAU/5.
			_tri(surface,p,p+Vector3(cos(b),sin(b),0)*radius,p+Vector3(cos(a),sin(a),0)*radius,CASE_WIDTH,CASE_HEIGHT)
	surface.generate_normals()
	var finish:=_material(Color("c4ced3"),.98,0.,.15)
	_flake_mesh=_piece("SnowDust",surface.commit(),finish)
