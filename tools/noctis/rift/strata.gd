extends RefCounted
## Local metres relative to Noctis.HUB. Only the inside of CITY[3] is
## sampled here. Neither the country height field nor the map origin moves.
const G=preload("res://native/country/geo.gd")
const CELL=2.5
const NX=140
const NZ=100
const STRIDE=NX+1
const BASE=Vector3(6000,68,3000)
const MIN_X=-50.
const MIN_Z=-100.
const RIM=4.
var bed:=PackedVector3Array()
var tint:=PackedColorArray()
var rock:=FastNoiseLite.new()

func _init():
	rock.seed=66941
	rock.frequency=.069
	rock.fractal_octaves=3

static func ledge(p:Vector2,w:float,d:float)->float:
	var b:=p.abs()-Vector2(w,d)
	return b.max(Vector2.ZERO).length()+minf(maxf(b.x,b.y),0.)

func height(x:float,z:float)->float:
	var edge:=minf(minf(x-MIN_X,300.-x),minf(z-MIN_Z,150.-z))
	var rim:=G.height(Vector2(BASE.x+x,BASE.z+z))-BASE.y
	if edge<=0.: return rim
	var abrasion:=rock.get_noise_2d(x,z)
	var fold:=rock.get_noise_2d(.34*x+16.,.39*z-21.)
	var chip:=rock.get_noise_2d(1.78*x,1.78*z)
	# Main cut lies across the backs of the guild houses. Two tributaries
	# run under the stone bridges. Vary the benches across opposing banks.
	var axis:=118.+8.*sin(.031*x)+3.*cos(.118*x)+4.*fold
	var river:=absf(z-axis+1.45*abrasion)
	var relief:=-67.+.029*x+minf(river,46.)*.62+9.*fold+4.*abrasion
	var saddle:=-32.+8.*sin(.029*x+.043*z)+7.*fold
	var h:=lerpf(relief,saddle,smoothstep(7.,33.,river))
	for i in 2:
		var fissure:=x-(49.+100.*i+5.7*sin(.059*z+.7*i)+3.9*fold+1.7*abrasion)
		h=minf(h,-54.+5.*fold+2.*abrasion+minf(absf(fissure)*1.47,51.))
	# Continuous rock benches, not one artificial support per tower.
	# Stone walls finish the last few metres at the actual deck footprints.
	for i in 3:
		var u:=x-100.*i
		var v:=u+3.2*fold+1.92*abrasion
		var led:=minf(ledge(Vector2(v,z-23.),19.,19.),
			ledge(Vector2(v,z-80.),23.,15.))
		led=minf(led,ledge(Vector2(u,z+35.),9.,11.))
		var top:=-5.48-1.27*i+1.83*fold+1.04*abrasion
		var flank:=smoothstep(-2.,21.,led+1.64*chip)
		h=lerpf(h,top,1.-flank)
		var rockline:=ledge(Vector2(v,z+67.+6.*fold),31.,7.)
		h=maxf(h,-13.+3.*abrasion-maxf(rockline,0.)*1.68)
	var spur:=ledge(Vector2(x-150.-3.*fold,z-21.),11.,12.)
	h=maxf(h,-7.8+1.84*abrasion-maxf(0.,spur)*1.86)
	# A cleaved eastern ridge between the last workshop and the divide.
	h+=smoothstep(240.,282.,x)*(15.+11.*fold+3.*sin(.14*z))
	var shelf:=h+.121*x-.044*z
	h+=1.6*(smoothstep(.25,.77,fposmod(shelf,7.8)/7.8)-.5)+.87*chip
	# Erosion leaves rock toes at BOTH ends of each retracting span.
	# The launch apron is below the court's -2.5 recovery plane, but
	# close enough for an ordinary misstep not to register as a long
	# free fall. Keep a deep open slot between the two shoulders.
	for i in 3:
		var u:=x-i*100.
		var launch:=absf(u)-4.4
		var mouth:=maxf(launch,minf(absf(z+2.5),absf(z+20.5))-3.2)
		var ramp:=maxf(absf(z-70.)-4.,absf(absf(u)-30.)-4.)
		var shoulder:=minf(mouth,ramp)
		h=maxf(h,-5.85+.54*chip-1.9*maxf(0.,shoulder))
	h=minf(-3.72,h)
	# The country mesh supplies a separate 5 m wide, 32 m long deck.
	# Stay under its underside and retain its west lip at X=-50.
	if x< -15.:
		var road:=(1.-smoothstep(2.8,11.,absf(z-20.)))*(1.-smoothstep(-20.,-15.,x))
		h=lerpf(h,-1.28-.056*(x+50.),road)
	var t:=clampf(edge/(17.+absf(fold)*9.+1.7*abrasion),0.,1.)
	return lerpf(rim,h,t*t*(3.-2.*t))

func build():
	G.prepare()
	assert(G.CITY[3]==Rect2(BASE.x+MIN_X,BASE.z+MIN_Z,NX*CELL,NZ*CELL))
	bed.clear()
	tint.clear()
	for j in NZ+1:
		for i in NX+1:
			var x:=MIN_X+i*CELL
			var z:=MIN_Z+j*CELL
			var y:=height(x,z)
			bed.append(Vector3(x,y,z))
			var layer:=sin(.098*x+.39*y-.012*z+rock.get_noise_2d(x*.7,z*.7)*1.6)
			var c:=Color("9caac4").lerp(Color("617fa6"),smoothstep(-.78,.86,layer))
			var moisture:=1.-smoothstep(-60.,-10.,y)
			c=c.lerp(Color("30455d"),moisture*.61)
			tint.append(c)

func faces(step:int)->PackedInt32Array:
	var result:=PackedInt32Array()
	for j in range(0,NZ,step):
		for i in range(0,NX,step):
			var a:=j*STRIDE+i
			var b:=a+step
			var c:=a+STRIDE*step
			var d:=c+step
			if absf(bed[a].y-bed[d].y)<absf(bed[b].y-bed[c].y):
				result.append_array(PackedInt32Array([a,b,d,a,d,c]))
			else:result.append_array(PackedInt32Array([a,b,c,b,d,c]))
	return result

func mesh()->ArrayMesh:
	var ids:=faces(1)
	var normals:=PackedVector3Array()
	normals.resize(bed.size())
	for i in range(0,ids.size(),3):
		var a:=ids[i]
		var b:=ids[i+1]
		var c:=ids[i+2]
		var n:=(bed[c]-bed[a]).cross(bed[b]-bed[a])
		assert(n.y>0.)
		for k:int in [a,b,c]: normals[k]+=n
	for i in normals.size(): normals[i]=normals[i].normalized()
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=bed
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=tint
	arrays[Mesh.ARRAY_INDEX]=ids
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{1.75:faces(2),5.5:faces(4)})
	result.set_meta("terrain",FileAccess.get_sha256("res://native/country/basin.res"))
	return result
