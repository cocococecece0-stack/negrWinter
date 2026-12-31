extends SubViewport
## Independent miniature. The drawing surface and instance buffers live only
## as long as the sheet. No gameplay nodes or resources enter this World3D.
const G = preload("geography.gd")
const ROAD = Color("263b4b")
const WALK = Color("869598")
const LINE = Color("e2b571")
const BLUE = Color("193e59")
const LAND = Color("4a686a")
const GREEN = Color("528675")
const STONE = Color("b2aea1")
const SLATE = Color("8896a3")
const CONTACT = Color("253641")
var cam := Camera3D.new()
var city := -1
var level := -1
var lod := -1
var yaw := 0.
var pitch := 73.
var flat := false
var frame := Rect2()
var window := Rect2()
var batches := []
var buffers := []
var revision := ""
var count := 0
var focus_y := 0.
var pacific := []
var outcrops:Array[Transform3D]=[]
var range_mesh:Mesh
var highlands:MultiMeshInstance3D
var network := []
var stamp := []
var build_us:=0
var section_mask:=0
var roof_open:=false
var zoom := 100.
var vertical:=1.
var compact:=true
var offset_y:=0.
var underlay:=false
var rebuilds:=0

# Both map projections apply the same display-only vertical exaggeration.
# The observation plane at street and floor scales stays exactly metric.
static func exaggeration(radius:float) -> float:
	return 1.+3.12*smoothstep(450.,2900.,radius)
var basin:MeshInstance3D

static func surface(at:Vector2) -> float:
	var chart:=Geo.inside(at)
	return Geo.SHIFT[chart].y if chart>=0 else maxf(Geo.SEA,Geo.surface(at))

static func datum(at:Vector2,r:float) -> float:
	# Keep all city charts co-planar with their own street datum across
	# both LOD thresholds. Sea-level flattening is a distant fit only.
	if r>=1600.: return 0.
	return surface(at)*(1.-smoothstep(420.,1600.,r))

const Geo=preload("../country/geo.gd")
var strips:MeshInstance3D
var plate:Texture2D
const Survey=preload("qa/survey_contract.gd")
var fallback:=false
var groves:MultiMeshInstance3D
var noctis_shell:MeshInstance3D

# Canonical survey-cell centres used by the game itself, not hand-placed
# pins or a second geography. Only the symbol contrast varies with distance.
static func north_centres() -> PackedVector2Array:
	var centres:=PackedVector2Array()
	for j in 8: centres.append(Vector2(G.P.CENTERS[j])*100.)
	return centres

func landscape(offset:Vector3,inset:=Rect2()):
	if not basin:
		Geo.prepare()
		basin=MeshInstance3D.new()
		basin.mesh=load(Survey.MESH)
		if ResourceLoader.exists(Survey.PLATE):
			plate=load(Survey.PLATE) as Texture2D
		fallback=not Survey.available(plate,basin.mesh)
		if fallback: plate=null
		var ink:=ShaderMaterial.new()
		ink.shader=preload("terrain.gdshader")
		ink.set_shader_parameter("base_only",fallback)
		ink.set_shader_parameter("north_centres",north_centres())
		if plate: ink.set_shader_parameter("survey",plate)
		var rect:=Geo.WORLD
		ink.set_shader_parameter("bounds",Vector4(rect.position.x,rect.position.y,rect.size.x,rect.size.y))
		for j in 4:
			var city_rect:Rect2=Geo.CITY[j]
			ink.set_shader_parameter("city"+str(j),Vector4(city_rect.position.x,city_rect.position.y,city_rect.end.x,city_rect.end.y))
		basin.material_override=ink
		add_child(basin)
		groves=preload("map_groves.gd").make(plate)
		if groves: add_child(groves)
		noctis_shell=MeshInstance3D.new()
		noctis_shell.mesh=preload("noctis_miniature.res")
		var photo:=ShaderMaterial.new()
		photo.shader=preload("map_stone.gdshader")
		noctis_shell.material_override=photo
		noctis_shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(noctis_shell)
		strips=MeshInstance3D.new()
		strips.mesh=preload("corridors.gd").mesh()
		var roads:=ShaderMaterial.new()
		roads.shader=preload("ink.gdshader")
		strips.material_override=roads
		add_child(strips)
	offset_y=offset.y
	for obj in [basin,strips]:
		obj.visible=true
		obj.position=-offset
	basin.material_override.set_shader_parameter("inset",Vector4(inset.position.x,inset.position.y,inset.end.x,inset.end.y))

func whole(locks:Array):
	var offset:Vector3=Vector3.ZERO if city==5 else Geo.SHIFT[city]
	var region:=Rect2(window.position+Geo.xz(offset),window.size)
	landscape(offset)
	for obj in batches: obj.position=-offset
	var towns:Dictionary=basin.mesh.get_meta("towns")
	var dominants:Dictionary={} if fallback else plate.get_meta("dominants")
	for k:Vector3i in towns:
		if not region.intersects(Rect2(k.y*400,k.z*400,400,400).grow(68)): continue
		for i in 3:
			var source:PackedFloat32Array=towns[k][i]
			if k.x==3 and i==0 and locks:
				for n in range(0,source.size(),16):
					var p:=Vector2(source[n+3],source[n+11])-Geo.xz(Geo.SHIFT[3])
					if p.y==-12. and locks.has(p+Vector2(0,4)) or p.y==70. and locks.has(p): continue
					buffers[i].append_array(source.slice(n,n+16))
					count+=1
			elif lod==3 and fallback and k.x==0:
				# Only current transforms. Never reuse offsets into a different mesh.
				for n in range(0,source.size(),64):
					buffers[i].append_array(source.slice(n,n+16))
					count+=1
			elif lod==3 and k.x==0 and not fallback and anchor_page(k):
				# Show actual multi-part lots and their crowns around the eight
				# surveyed district centres, rather than one tooth per grid cell.
				buffers[i].append_array(source)
				count+=source.size()/16
			elif lod==3 and dominants.has(k):
				for n in dominants[k][i]:
					if n+16<=source.size():
						buffers[i].append_array(source.slice(n,n+16))
						count+=1
			else:
				buffers[i].append_array(source)
				count+=source.size()/16

static func anchor_page(k:Vector3i) -> bool:
	# At most 8 x 2 x 2 pages (400 m each). Test on integer cell bounds,
	# not on a camera-dependent random selection: no popping while panning.
	for j in 8:
		var v:Vector2i=G.P.CENTERS[j]*100
		if absi(k.y*400+200-v.x)<=200 and absi(k.z*400+200-v.y)<=200: return true
	return false

func _init():
	world_3d = World3D.new()

func _ready():
	compact=RenderingServer.get_current_rendering_method()!="forward_plus"
	process_mode = Node.PROCESS_MODE_ALWAYS
	render_target_update_mode = UPDATE_DISABLED
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1c2933")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("deebff")
	env.ambient_light_energy = .93
	cam.environment = env
	cam.fov = 31.
	add_child(cam)
	cam.current = true
	var mat := ShaderMaterial.new()
	mat.shader=preload("relief.gdshader")
	mat.set_shader_parameter("north_centres",north_centres())
	var crown := CylinderMesh.new()
	crown.radial_segments = 8
	crown.rings = 0
	crown.height = 1.
	crown.top_radius = .23
	var roof := PrismMesh.new()
	for mesh in [BoxMesh.new(),roof,crown]:
		var m := MultiMeshInstance3D.new()
		m.multimesh = MultiMesh.new()
		m.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		m.multimesh.use_colors = true
		m.multimesh.mesh = mesh
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		batches.append(m)
		buffers.append(PackedFloat32Array())

func block(x: float,z: float,w: float,d: float,h: float,base: float,tone: Color,kind:=0):
	if underlay:
		# Reuse the real lower footprints and only the unlocked crossings.
		# Cut their silhouettes below the selected deck so they cannot occlude it.
		h = minf(h, maxf(.1, 12.-base))
		if base>=12.: return
		tone=Color("122938").lerp(tone,.23 if tone!=LINE else .37)
	# TRANSFORM_3D rows followed by linear instance RGBA.
	buffers[kind].append_array(PackedFloat32Array([w,0,0,x,0,h,0,base+h*.5,0,0,d,z,tone.r,tone.g,tone.b,1]))
	count+=1

func show_area(c: int,area: Rect2,center: Vector2,r: float,deck: int,locks: Array):
	var begin:=Time.get_ticks_usec()
	if c==5: Geo.prepare()
	if highlands: highlands.visible=c==4
	var signature := [c,area,center,r,deck,locks.duplicate(),yaw,pitch,flat]
	if signature==stamp: return
	stamp = signature
	frame = area
	zoom = r
	vertical=exaggeration(r) if c in [0,1,2,5] and not flat else 1.
	# Canvas units may be larger than the physical display. Text remains native.
	var ratio:=clampf(get_parent().get_viewport().get_final_transform().get_scale().x,.5,1.)
	var budget:=900. if compact else 1400.
	var pixels := Vector2i((area.size*minf(ratio,budget/area.size.x)).ceil())
	if size!=pixels: size=pixels
	focus_y = maxf(0,deck)
	if c==5:
		focus_y=datum(center,r)
	var aspect := area.size.x/area.size.y
	cam.fov = minf(31.,rad_to_deg(2.*atan(r/200.)))
	var distance := maxf(570. if c==5 else 0.,r/tan(deg_to_rad(cam.fov)*.5))
	var az := Basis(Vector3.UP,yaw)
	var tilt := PI*.5 if flat else deg_to_rad(pitch)
	var point := Vector3(center.x,focus_y*vertical,center.y)
	cam.near = maxf(.3,distance*.002)
	cam.far = distance*5.+400.
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL if flat or c!=4 else Camera3D.PROJECTION_PERSPECTIVE
	cam.size = r*2.
	cam.position = point+az*Vector3(0,sin(tilt),cos(tilt))*distance
	cam.look_at(point,az*Vector3.FORWARD)
	var density:=2.*r/maxf(1.,float(size.y))
	var simplified:bool=r>=1400. or (compact and density>3.65 and r>=700.)
	var detail := 0 if r<134. else (1 if r<225. else (3 if simplified else 2))
	var rev := str(locks)
	var changed:=city!=c
	city=c
	var visible_box := Rect2(center,Vector2.ZERO)
	for edge in [area.position,area.end,Vector2(area.end.x,area.position.y),Vector2(area.position.x,area.end.y)]:
		visible_box=visible_box.expand(ground(edge))
	if changed or lod!=detail or deck!=level or revision!=rev or not window.encloses(visible_box) or window.size.length()>r*(11.+aspect*6.):
		window=visible_box.grow(maxf(65.,r*.44))
		lod=detail
		level=deck
		revision=rev
		rebuild(locks)
	for obj in batches:
		obj.scale.y=vertical
		if city==5 or city in [0,1,2] and lod>=2: obj.position.y=-offset_y*vertical
	if basin and basin.visible:
		for obj in [basin,strips]:
			obj.scale.y=vertical
			obj.position.y=-offset_y*vertical
	if noctis_shell:
		# The articulated floor diagram still wins on every explicit deck.
		# For the street and fit, place the actual courts on the real hill.
		noctis_shell.visible=basin.visible and not flat and (c!=3 or deck<0)
		if noctis_shell.visible:
			var shift_city:Vector3=Vector3.ZERO if c==5 else Geo.SHIFT[c]
			var local_origin:Vector3=G.N.HUB+Geo.SHIFT[3]-shift_city
			var relief_y:=vertical*lerpf(1.,4.1,smoothstep(4.,12.,density)) if c==5 and r>=1100. else vertical
			noctis_shell.scale=Vector3(1,relief_y,1)
			noctis_shell.position=Vector3(local_origin.x,local_origin.y*vertical,local_origin.z)
	if groves:
		groves.visible=basin.visible and not flat and c in [0,1,2,5] and r>=700.
		if groves.visible:
			groves.scale.y=vertical
			groves.position=basin.position
	var metres:=2.*r/size.y
	var material:ShaderMaterial=batches[0].material_override
	material.set_shader_parameter("metres",metres)
	# Height is enhanced only on the full world overview; the source
	# rectangles, linked routes and hit-tested ground remain untouched.
	material.set_shader_parameter("world_relief",c==5 and not flat and r>=1100.)
	material.set_shader_parameter("world_vertical",vertical)
	material.set_shader_parameter("north_sheet",c in [0,5] and lod==3 and not flat)
	for j in 4:
		var box:Rect2=Geo.CITY[j]
		material.set_shader_parameter("city"+str(j),Vector4(box.position.x,box.position.y,box.end.x,box.end.y))
	# Graphical foreshortening of high-rise parcels only. Never scale a
	# navigable floor, terrain elevation, route or positional datum.
	var factor:=1.
	if not flat and c in [1,2] and lod<2:
		factor=lerpf(.49,1.,maxf(smoothstep(43.,77.,pitch),smoothstep(105.,200.,r)))
	material.set_shader_parameter("profile",factor)
	if strips and strips.visible:
		strips.material_override.set_shader_parameter("metres",metres)
		basin.material_override.set_shader_parameter("metres",metres)
	render_target_update_mode=UPDATE_ONCE
	build_us=Time.get_ticks_usec()-begin

func ground(p: Vector2) -> Vector2:
	var uv := (p-frame.position)/frame.size*Vector2(size)
	var a := cam.project_ray_origin(uv)
	var b := cam.project_ray_normal(uv)
	var pos:=G.xz(a+b*((focus_y*vertical-a.y)/b.y))
	if city==5:
		for i in 5:
			var y:=surface(pos)*vertical
			var next:=G.xz(a+b*((y-a.y)/b.y))
			if next.distance_squared_to(pos)<.000025: return next
			pos=next
	return pos

func screen(p: Vector2,y:=0.) -> Vector2:
	var v := Vector3(p.x,y*vertical,p.y)
	if cam.projection==Camera3D.PROJECTION_PERSPECTIVE and cam.is_position_behind(v): return Vector2.INF
	return frame.position+cam.unproject_position(v)*frame.size/Vector2(size)

func arena():
	if highlands or outcrops.is_empty(): return
	highlands=MultiMeshInstance3D.new()
	var scans:=MultiMesh.new()
	scans.transform_format=MultiMesh.TRANSFORM_3D
	scans.mesh=preload("../country/uplands.gd").miniature()
	scans.instance_count=outcrops.size()
	for i in outcrops.size(): scans.set_instance_transform(i,outcrops[i])
	highlands.multimesh=scans
	var stone:=ShaderMaterial.new()
	stone.shader=preload("relief.gdshader")
	stone.set_shader_parameter("alpine",true)
	highlands.material_override=stone
	add_child(highlands)
	if range_mesh:
		var mountains:=MeshInstance3D.new()
		mountains.mesh=range_mesh
		mountains.material_override=stone
		highlands.add_child(mountains)

func rebuild(locks: Array):
	rebuilds+=1
	offset_y=0.
	count=0
	for data in buffers: data.clear()
	if basin:
		basin.visible=false
		strips.visible=false
	for obj in batches: obj.position=Vector3.ZERO
	if city==5 or city<3 and lod>=2: whole(locks)
	elif city==4:
		arena()
		block(0,0,2160,2160,1,-1.38,LAND)
		for a in pacific:
			var p: Vector3 = a.get_center()
			if window.has_point(G.xz(p)):
				block(p.x,p.z,a.size.x,a.size.z,a.size.y,a.position.y,STONE if a.size.y>2 else WALK)
		for a in network:
			block(a.position.x,a.position.y,a.size.x,a.size.y,.18,-.22,ROAD)
	elif city==3:
		if level<0: landscape(Geo.SHIFT[3])
		noctis(locks)
	else:
		var area: Rect2 = G.LIMIT[city]
		if not area.encloses(window):
			# Same watershed under the street inset on edge cells. Draw
			# the street plan in chart space without occluding country roads.
			var offset:Vector3=Geo.SHIFT[city]
			landscape(offset,Rect2(area.position+Geo.xz(offset),area.size))
		# The miniature's near-scale ground is the visible metric inset.
		# A city-sized floor puts the MultiMesh AABB centre kilometres
		# from the camera and can hide every building when selecting a POI.
		var ground_area:=area.intersection(window.grow(10.))
		if ground_area.has_area():
			var center:=ground_area.get_center()
			block(center.x,center.y,ground_area.size.x,ground_area.size.y,1,-1.42,LAND)
		var keys := G.cover(window,city)
		for k in keys:
			var p := Vector2(k)*100.
			if k==Vector2i.ZERO:
				block(0,0,10,42,.18,-.35,ROAD)
				for side in [-1,1]:
					block(0,side*35.5,14,29,.18,-.35,ROAD)
					block(side*35.5,0,29,14,.18,-.35,ROAD)
				if lod<2: north()
			elif city==2 and k.y==0:
				block(p.x,0,100,20,.2,-.28,BLUE)
				block(p.x,0,8,20,1,-.7,ROAD)
				for edge in [-1,1]:
					block(p.x+edge*3.85,0,.45,20.,1.2,.3,LINE)
					if lod==0: tied_arch(p.x+edge*4.12)
					block(p.x,edge*10.3,100.,.6,.6,-.38,CONTACT)
				for side in [-1,1]:
					block(p.x,side*17,100,13,.22,-.34,WALK)
					block(p.x,side*30,9,40,.15,-.31,ROAD)
			else:
				var width := 10. if k==Vector2i.ZERO else (9. if city==2 else 14.)
				block(p.x,p.y,width,100,.19,-.35,ROAD)
				block(p.x,p.y,100,width,.18,-.35,ROAD)
				if lod<2:
					block(p.x,p.y,width+6,100,.09,-.35,WALK)
					block(p.x,p.y,100,width+6,.1,-.35,WALK)
			parcels(k)
		if city==1:
			var hub:Vector3=G.A.HUB
			var platform:Vector3=hub+preload("../transport/exchange.gd").FLOOR
			rail(platform.x,hub.z,460,platform.y)
			station(platform.x,platform.z,platform.y)
			block(8000,-94,7,7,49,0,LINE)
			block(8050,-100,100,6,.7,48,WALK)
		elif city==2:
			var stops:=G.X.STOPS
			rail(12008,(stops[-1]+stops[0])*.5,stops[-1]-stops[0],G.X.HEIGHT)
			for z in stops: station(12008,z,G.X.HEIGHT)
			for i in 4:
				for side in [-1,1]: block(11926+100*i,side*G.Dock.PIER,4,3,.6,0,LINE)
	for i in batches.size():
		var mm: MultiMesh = batches[i].multimesh
		var data: PackedFloat32Array = buffers[i]
		mm.instance_count=data.size()/16
		if mm.instance_count: mm.buffer=data
		# Frustum clips the surveyed window. Whole-batch distance culling
		# would incorrectly drop visible parcels near a large AABB margin.
		batches[i].visibility_range_end = 0.
		buffers[i]=PackedFloat32Array()

# Public arches follow Xinhai Quay's 20 m parabolic span. Rotated
# segments share the same batch as parapets and buildings.
func tied_arch(x:float):
	for i in 8:
		var z:=i*2.5-10.
		var a:=4.65*(1.-z*z*.01)
		var b:=4.65*(1.-(z+2.5)*(z+2.5)*.01)
		var length:=Vector2(2.5,b-a).length()
		var tone:=Color("eaad65")
		buffers[0].append_array(PackedFloat32Array([
			.46,0,0,x, 0,1.15/length,b-a,(a+b)*.5,
			0,.46*(a-b)/length,2.5,z+1.25,tone.r,tone.g,tone.b,1.]))
		count+=1
		if i in [2,4,6]: block(x,z,.21,.21,a,0,LINE)

func station(x:float,z:float,y:float):
	if not window.grow(12).has_point(Vector2(x,z)): return
	block(x,z,12.,9.,.7,y-.6,WALK)
	for hand in [-1,1]:
		for end in [-1,1]:
			block(x+hand*4.5,z+end*3.5,.38,.38,3.8,y,CONTACT)
		block(x+hand*4.3,z,3.4,11.,1.2,y+3.8,LINE,1)
		block(x+hand*2.55,z,.26,8.,.22,y+.1,LINE)

func rail(x: float,z: float,d: float,y: float):
	block(x,z,4,d,.9,y,CONTACT)
	for edge in [-1,1]: block(x+edge*1.14,z,.42,d,.32,y+.89,LINE)
	for j in range(-int(d/2),int(d/2),25): block(x,z+j,1.5,1.6,y,0,CONTACT)

func parcels(k: Vector2i):
	var row := G.tile(k)
	var district := G.P.district(k)
	for i in range(0,row.size(),G.STRIDE):
		var x := row[i]
		var z := row[i+1]
		var w := row[i+2]
		var d := row[i+3]
		var h := row[i+4]
		var style := int(row[i+6])
		var use := int(row[i+7])
		var rise := row[i+9]
		var tint:=Color("908296")
		match city:
			0: tint=Color(G.P.COLORS[district])
			1: tint=G.P.Business.TONES[G.P.zone(k)]
			2: tint=G.P.Canal.TONES[style]
		var tone := STONE.lerp(SLATE,.12*(style%6)).lerp(tint,.63)
		if use>=G.P.Use.CARGO:
			block(x,z,w,d,.26,-.34,GREEN if use==G.P.Use.PERGOLA else CONTACT)
			continue
		if lod==0:
			var run:=minf(h*.22,5.)
			block(x+run*.5,z+run*.5,w+run+1.,d+run+1.,.23,-.28,CONTACT)
			if h>6.: block(x,z,w+.8,d+.8,.6,h-.55,tone.lightened(.12))
		var gap := 6. if use==G.P.Use.FERRY else (5. if use in [1,2,3] else 0.)
		if gap>0 and lod==0:
			for a in [-1,1]:
				for b in [-1,1]: block(x+a*(w*.5-1),z+b*(d*.5-1),1.6,1.6,gap,0,STONE)
		else: gap=0.
		block(x,z,w,d,h-gap,gap,tone)
		if city==2:
			for plan in G.P.Canal.PLANS[style]:
				var cap:float=h+3.15*(plan[3]+plan[4])
				block(x+plan[0],z,plan[1],plan[2],3.15*plan[4],h+3.15*plan[3],tone.darkened(.18))
				if lod==0:
					block(x+plan[0],z,plan[1]+.95,plan[2]+.95,.52,cap-.5,tint.lightened(.28))
			if lod==0:
				for edge in [-1,1]:
					for end in [-1,1]:
						block(x+edge*(w*.5-.32),z+end*(d*.5-.32),1.1,1.1,h-gap,gap,tint.darkened(.25))
				if use==G.P.Use.FERRY: block(x,z-signf(z)*10.,w,3.,.8,5.6,LINE)
		elif city==1:
			for j in style+1:
				var f := maxf(.26,.82-.145*j)
				block(x,z,w*f,d*f,3.15,h+3.15*j,SLATE.lightened(.12*j))
			if rise==38.: block(x,z,1.4,1.4,38.,h,LINE)
		elif city==3: block(x,z,w,d,rise,h,SLATE,2)
		elif district in [1,2,3,7]:
			var n := 3 if district==2 else 1
			for j in n: block(x-w*.5+w*(j+.5)/n,z,w/n,d,rise*.79,h,SLATE,1)
		else:
			block(x,z,w*.55,d*.5,3,h,SLATE)
			if district in [5,6]: block(x,z,2,2,rise-3,h+3,STONE,2)
	if lod>0: return
	for a in [-1,1]:
		for b in [-1,1]:
			var n := hash(Vector3i(k.x,k.y,a+b*2))
			if city==1: block(k.x*100+a*11,k.y*100+b*36,4,4,5,0,GREEN,2)
			if city==0 and (district not in [2,3,6,7] or n%3==0):
				block(k.x*100+a*(14.25+.31*(n%5)),k.y*100+b*(45.+.35*((n>>3)%5)),4,4,6,0,GREEN,2)

func north():
	for j in 15:
		if section_mask&(1<<j): continue
		block((j%3-1)*3.8,0,3.6,2.2,2.86,.08+floori(j/3.)*2.9,STONE)
	block(0,-4.2,3.2,4.5,3.,0,SLATE)
	block(0,5.1,4.8,7.4,.16,-.16,WALK)
	for j in 4:
		block(0,7.2,4.8,1.4,.16,j*2.9+1.45,STONE)
		block(0,2.5,4.8,1.4,.16,j*2.9,STONE)
		for step in (9 if lod==0 else 1):
			var u:float=(step+.5)/(9 if lod==0 else 1)
			for side in [-1,1]:
				block(side*1.1,5.05+side*(.5-u)*3.5,1.9,.4 if lod==0 else 3.5,.18,j*2.9+1.45*(u+int(side==1)),LINE)

func arch(x:float,z:float,y:float):
	for side in [-1,1]: block(x+side*3,z,.9,1.6,6,y,SLATE)
	block(x,z,7,1.7,3,y+6,STONE,1)

func noctis(locks: Array):
	underlay=level>0
	lower_court(locks)
	underlay=false
	tower(locks)

func lower_court(locks:Array):
	for i in 3:
		var x := 16000+100*i
		parcels(Vector2i(160+i,0))
		block(x,23,38,46,3,-3,WALK)
		block(x,-31,18,16,3,-3,WALK)
		arch(x,-31,0)
		if i: arch(x,38,0)
		if not locks.has(Vector2(x,-8)): block(x,-11.5,5,23,1,-1,LINE)
		block(x+9,53,6,14,1,-1,LINE)
		block(x,80,56,40,3,-3,LAND)
		block(x,89,24,18,8,0,STONE)
		block(x,89,24,18,4,8,SLATE,1)
		if i<2 and not locks.has(Vector2(x+50,70)): block(x+50,70,44,6,1,-1,LINE)
	block(16128,21.5,18,5,1,-1,LINE)
	block(16150,21.5,26,26,3,-3,WALK)

func tower(locks:Array):
	# The shaft and landings remain distinct from the active floor.
	block(16146,21.5,4.6,4.6,32,0,CONTACT)
	for side in [-1,1]:
		for end in [-1,1]:
			block(16146+side*2.2,21.5+end*2.2,.31,.31,32.,0.,LINE)
	for floor_y in [0.,32.]:
		if level==-1 or level==floor_y: block(16146,21.5,4.8,4.8,.4,floor_y,LINE)
	if level in [-1,32] or level==64 and not roof_open:
		for side in [-1,1]:
			block(16150+7.5*side,21.5,11,26,1,31,STONE)
			block(16150,21.5+side*7.5,4,11,1,31,STONE)
			if level==-1:
				for edge in [-1,1]:
					block(16150+side*12.5,21.5+edge*7.75,1,10.5,44,0,SLATE)
					block(16150+side*7.75,21.5+edge*12.5,10.5,1,44,0,SLATE)
		for side in [-1,1]:
			block(16150,21.5+side*32.5,5,37,1,31,LINE)
			for edge in [-1,1]:
				block(16150+edge*2.32,21.5+side*32.5,.3,37,1.6,32,STONE)
				for j in 3:
					block(16150+edge*2.32,21.5+side*(17+j*14),.7,.7,2.5,32,SLATE,2)
			block(16150,21.5+side*64,28,28,2,30,STONE)
			arch(16150,21.5+side*74,32)
			for edge in [-1,1]:
				block(16150+edge*13.5,21.5+side*64,1,28,13,32,SLATE)
				for k in 5:
					var h:=26.+k*6.
					block(16150+edge*(19+k*2),21.5+side*64+k*7-14,6,6,h,38-h,CONTACT)
	if level in [-1,64]:
		if roof_open:
			block(16150,21.5,26,26,1.8,62.2,SLATE)
			for side in [-1,1]:
				for end in [-1,1]:
					block(16150+side*10,21.5+end*10,4.,4.,8.,64.,STONE,2)
				block(16150+side*12,21.5,.5,24.,1.8,64.,LINE)
			for i in 24:
				var pos:=Vector2(16150,21.5)+Vector2.from_angle(PI*.5-TAU*i/24.)*(44.+(i%3)*8.)
				var h:=6.+(7*i)%11
				block(pos.x,pos.y,5,5,h,68. if i%2 else 60.-h,SLATE)
