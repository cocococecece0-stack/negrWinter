extends RefCounted
## The published bed is the control net, including the two channels,
## the three retractable spans' landing lips and the M-2 abutment.
## Rows run from north to south. No second terrain body or height map.
const G=preload("res://native/country/geo.gd")
const SEED_MESH="res://native/noctis_rift/bed.res"
const BASE=Vector3(6000,68,3000)
const CELL:=2.5
const NX:=140
const NZ:=100
const ROW:=NX+1
static var _cache:ArrayMesh

# On the overland approach do the shaping on a worker before the rift
# enters the camera range. Only packed arrays cross the thread boundary.
var _task:=-1
var _result:Array

func _prepare(data:Array):
	_result=arrays(data)

func prefetch():
	if _cache or _task>=0: return
	G.prepare()
	var source:=load(SEED_MESH) as ArrayMesh
	_task=WorkerThreadPool.add_task(_prepare.bind(source.surface_get_arrays(0)),false,"Noctis rock profile")

func collect(block:bool):
	if _task<0 or (not block and not WorkerThreadPool.is_task_completed(_task)): return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task=-1
	if not _cache: _cache=upload(_result)
	_result.clear()


static func mesh()->ArrayMesh:
	if not _cache:
		G.prepare()
		var source:=load(SEED_MESH) as ArrayMesh
		_cache=upload(arrays(source.surface_get_arrays(0)))
	return _cache

# An oblique outcrop fades along its strike, rather than extruding a
# contour parallel to the edge of the country tile.
static func spur(p:Vector2,start:Vector2,tip:Vector2,width:float)->float:
	var run:=tip-start
	var along:=clampf((p-start).dot(run)/run.length_squared(),0.,1.)
	var radius:=width*(1.-.46*along)
	return 1.-smoothstep(.07,1.,p.distance_to(start+run*along)/radius)

static func shoulder(x:float,z:float,old:float,noise:FastNoiseLite)->float:
	var edge:=minf(minf(x+50.,300.-x),minf(z+100.,150.-z))
	if edge<.1: return old
	if x< -15. and absf(z-20.)<=11.: return old
	# Stay clear of decks, house feet and the safe launch/fall envelopes.
	var west:=smoothstep(27.,43.,-x)*smoothstep(11.,21.,absf(z-20.))
	var east:=smoothstep(231.,267.,x)
	var north:=smoothstep(53.,83.,-z)
	var south:=smoothstep(100.,141.,z)
	var change:=maxf(maxf(east,west),maxf(north,south))
	if change<=0.: return old
	var fold:=noise.get_noise_2d(.43*x+22.,.53*z-8.)
	var chip:=noise.get_noise_2d(x,z)
	var p:=Vector2(x+5.3*fold+2.25*chip,z+9.*fold+2.6*chip)
	# Glacial headwall with two saddles. A broken ridge descends
	# diagonally from the high eastern divide towards the river bend.
	var peak:=spur(p,Vector2(266,-66),Vector2(242,30),44.)*28.
	peak+=spur(p,Vector2(281,47),Vector2(227,98),36.)*18.
	peak+=spur(p,Vector2(183,-73),Vector2(99,-53),27.)*16.
	peak+=spur(p,Vector2(-17,-78),Vector2(43,-60),25.)*11.
	var face:=sin(.083*x+.041*z+fold*2.)
	var shelf:=5.4*fold+2.9*chip+face*3.2+peak
	# The trough opens into a slanting fan. Follow its bends, leaving
	# exposed ribs between gullies rather than a straight southern rim.
	var thalweg:=117.+6.6*sin(x*.032)+3.*cos(x*.113)+5.*fold+chip*2.
	var toe:=5.+4.*sin(.051*x+1.)+2.5*fold
	var bank:=smoothstep(toe-10.,toe+17.,z-thalweg)
	if z>90.:
		var ribs:=spur(p,Vector2(85,142),Vector2(123,118),19.)*12.
		ribs+=spur(p,Vector2(217,138),Vector2(179,120),17.)*8.
		var fan:=shelf+ribs+4.5*sin(.044*x+.13*z+chip*.7)
		shelf=lerpf(shelf,fan,south)
		change=maxf(west,maxf(east,smoothstep(100.,121.,z)*bank))
	if old< -32.: change*=smoothstep(-67.,-32.,old)
	var h:=lerpf(old,shelf,change)
	var bedding:=h*.104+x*.026-z*.019+fold*.64
	h+=(smoothstep(.25,.72,fposmod(bedding,1.))-.5)*2.35*change
	# Match the actual 5 m outside grade at the shared 2.5 m half-step.
	var approach:=0.
	if edge<10.:
		var q:=Vector2(BASE.x+x,BASE.z+z)
		var out:=Vector2.ZERO
		if edge==x+50.: out=Vector2.LEFT
		elif edge==300.-x: out=Vector2.RIGHT
		elif edge==z+100.: out=Vector2.UP
		else: out=Vector2.DOWN
		var rim:=q+out*edge
		approach=G.height(rim)-BASE.y-(G.height(rim+out*5.)-BASE.y)*edge/5.
	# Avoid flattening into a lip along the deeper rock faces.
	return lerpf(approach,h,smoothstep(2.5,9.5+1.9*fold,edge))

static func grade(u:int,v:int)->Vector3:
	return Vector3(G.sample(u-5,v)-G.sample(u+5,v),10.,G.sample(u,v-5)-G.sample(u,v+5)).normalized()

static func boundary(q:Vector2)->Vector3:
	var u:=int(q.x/5)*5
	var v:=int(q.y/5)*5
	if q.x!=u: return (grade(u,v)+grade(u+5,v)).normalized()
	if q.y!=v: return (grade(u,v)+grade(u,v+5)).normalized()
	return grade(u,v)

static func arrays(data:Array)->Array:
	var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX].duplicate()
	var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var codes:PackedColorArray=data[Mesh.ARRAY_COLOR]
	assert(points.size()==ROW*(NZ+1) and G.CITY[3].position==G.xz(points[0]+BASE) and G.CITY[3].end==G.xz(points[-1]+BASE))
	var noise:=FastNoiseLite.new()
	noise.seed=66941
	noise.frequency=.069
	noise.fractal_octaves=3
	# Habitat has 10 m knots. Subdivide them exactly as Section does,
	# including the alpha (concavity) channel, not an sRGB tint.
	for j in range(0,NZ+1,4):
		for i in range(0,NX+1,4):
			var k:=i+j*ROW
			var p:=points[k]+BASE
			codes[k]=G.field(int(p.x),int(p.z))
			if i:
				for offset in range(1,4):
					codes[k-4+offset]=codes[k-4].lerp(codes[k],offset*.25)
	for j in NZ+1:
		for i in NX+1:
			var k:=i+j*ROW
			var p:=points[k]
			points[k].y=shoulder(p.x,p.z,p.y,noise)
			if j%4:
				var low:=k-(j%4)*ROW
				codes[k]=codes[low].lerp(codes[low+4*ROW],(j%4)*.25)
	# Erode isolated spurs left by the intersection of the two beds.
	# Relax only moved vertices; never resample the abutments or slots.
	var original:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	for _pass in 4:
		var prev:=points.duplicate()
		for j in range(2,NZ-1):
			for i in range(2,NX-1):
				var k:=i+j*ROW
				if points[k].y==original[k].y: continue
				var avg:=(prev[k-ROW].y+prev[k+ROW].y+prev[k-1].y+prev[k+1].y)*.25
				var below:=minf(minf(prev[k-ROW].y,prev[k+ROW].y),minf(prev[k-1].y,prev[k+1].y))
				points[k].y=minf(lerpf(prev[k].y,avg,.42),below+14.)
	var uv:=PackedVector2Array()
	uv.resize(points.size())
	for j in NZ+1:
		for i in NX+1:
			var k:=i+j*ROW
			if i==0 or j==0 or i==NX or j==NZ:
				normals[k]=boundary(G.xz(points[k]+BASE))
			else:
				normals[k]=Vector3(points[k-1].y-points[k+1].y,2.*CELL,points[k-ROW].y-points[k+ROW].y).normalized()
	data[Mesh.ARRAY_VERTEX]=points
	data[Mesh.ARRAY_COLOR]=codes
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_NORMAL]=normals
	return [data,{1.75:coarse(points,2),5.5:coarse(points,4)}]

static func upload(buffers:Array)->ArrayMesh:
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,buffers[0],[],buffers[1])
	return result

static func coarse(points:PackedVector3Array,step:int)->PackedInt32Array:
	var indices:=PackedInt32Array()
	for j in range(0,NZ,step):
		for i in range(0,NX,step):
			var a:=j*ROW+i
			var b:=a+step
			var c:=a+step*ROW
			var d:=c+step
			if step==4 and (i==0 or j==0 or i+step==NX or j+step==NZ):
				# Pin each 5 m rim station in both index LODs.
				var mid:=a+2+2*ROW
				var rim:=[a,b,d,c,a]
				for f in 4:
					var u:int=rim[f]
					var v:int=rim[f+1]
					if [j==0,i+step==NX,j+step==NZ,i==0][f]:
						var e:=(u+v)/2
						indices.append_array(PackedInt32Array([u,e,mid,e,v,mid]))
					else: indices.append_array(PackedInt32Array([u,v,mid]))
			elif absf(points[a].y-points[d].y)<absf(points[b].y-points[c].y):
				indices.append_array(PackedInt32Array([a,b,d,a,d,c]))
			else: indices.append_array(PackedInt32Array([a,b,c,b,d,c]))
	return indices
