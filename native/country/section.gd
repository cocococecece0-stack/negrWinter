extends RefCounted
## CPU-only builder. No Resource or SceneTree access in worker jobs.
const G=preload("geo.gd")
const Bridge=preload("salt_bridge.gd")
var vertices:=PackedVector3Array()
var normals:=PackedVector3Array()
var codes:=PackedColorArray()
var uv:=PackedVector2Array()
var indices:=PackedInt32Array()
var solid:=PackedInt32Array()
var base:=Vector3.ZERO
var step:=5
var stems:=PackedVector4Array()
var canopies:=[PackedFloat32Array(), PackedFloat32Array()]
var flora:Dictionary={}
var borders:Dictionary={}
var blocks:Dictionary={}

var points:=PackedVector3Array()

func add(v:Vector3,n:Vector3,t:Vector2,code:int):
	vertices.append(v-base)
	normals.append(n)
	uv.append(t)
	# The same exposure as the adjoining land. Quantise only for the
	# 5 m ecology lookup, keep interpolation across the full crossfall.
	var snow:=G.habitat(roundi(v.x*.2)*5,roundi(v.z*.2)*5).r if code in [1,2,3,6] else clampf((7300.-v.z)*.0018+v.y*.006,0.,1.)
	codes.append(Color(code*.1,snow,0))

func join(a:int,b:int,c:int,d:int,collision:bool):
	indices.append_array(PackedInt32Array([a,b,c,c,b,d]))
	if collision and step==5: solid.append_array(PackedInt32Array([a,b,c,c,b,d]))

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,code:int,collision:=false,s:=0.,width:=0.):
	var n:=(c-a).cross(b-a).normalized()
	var w:=width if width else a.distance_to(b)
	var l:=s+a.distance_to(c)
	var i:=vertices.size()
	add(a,n,Vector2(0,s),code)
	add(b,n,Vector2(w,s),code)
	add(c,n,Vector2(0,l),code)
	add(d,n,Vector2(w,l),code)
	if code==3:
		for j in range(i,i+4): codes[j].b=w/16.
	elif code==1:
		# Signed transverse direction at the two joints. UV.y measures
		# station along the carriageway, not the local chord of its edge.
		var u:=G.xz(b-a).normalized()
		var v:=G.xz(d-c).normalized()
		for j in range(i,i+4):
			var tangent:=u if j<i+2 else v
			codes[j].b=.5+.5*tangent.x
			codes[j].a=.5+.5*tangent.y
			if j>=i+2: uv[j].y=s+5.
	join(i,i+1,i+2,i+3,collision)

var ground_end:=0
var ground_vertices:=0

func _sample(u:int,v:int) -> int:
	var h:=G.sample(u,v)
	var n:=Vector3(G.sample(u-5,v)-G.sample(u+5,v),10,G.sample(u,v-5)-G.sample(u,v+5)).normalized()
	vertices.append(Vector3(u,h,v)-base)
	normals.append(n)
	uv.append(Vector2.ZERO)
	codes.append(G.habitat(u,v))
	return vertices.size()-1

# UV.x stores local litter and contact under the actual L0 canopies.
# Tile borders reuse the same sample on either side of the 50 m block.
func duff(q:Vector2,radius:float):
	var cell:=(q*.2).floor()*5.
	for j in 2:
		for i in 2:
			var point:=cell+Vector2(i*5.,j*5.)
			var shade:=1.-smoothstep(0.,radius,q.distance_to(point))
			if shade<=0.: continue
			var p:=Vector2i(point)-Vector2i(base.x,base.z)
			if p.x<=0 or p.y<=0 or p.x>=200 or p.y>=200: continue
			for dz in (2 if p.y%50==0 else 1):
				for dx in (2 if p.x%50==0 else 1):
					var k:=Vector2i(p.x/50-dx,p.y/50-dz)
					if not blocks.has(k): continue
					var local:=p-k*50
					var slot:int=blocks[k]+local.y/5*11+local.x/5
					uv[slot]=Vector2(maxf(shade,uv[slot].x),0.)

func terrain(x:int,z:int):
	if step==5: blocks[Vector2i(x-base.x,z-base.z)/50]=vertices.size()
	var start:=vertices.size()
	var count:=50/step
	var row:=count+1
	for j in row:
		for i in row: _sample(x+i*step,z+j*step)
	for j in count:
		for i in count:
			var at:=start+j*row+i
			var u:=x+i*step
			var v:=z+j*step
			if step==5 or (u>base.x and v>base.z and u+step<base.x+G.SIZE and v+step<base.z+G.SIZE):
				join(at,at+1,at+row,at+row+1,true)
			else:
				# Split only the perimeter, into the exact 5 m edge vertices
				# of L0. Every adjacent pair (5/10/25) now shares one profile.
				var corners:=[at,at+1,at+row+1,at+row]
				var border:=[v==base.z,u+step==base.x+G.SIZE,v+step==base.z+G.SIZE,u==base.x]
				var begin_edge:=indices.size()
				var mid:=_sample(u+step/10*5,v+step/10*5)
				for side in 4:
					var begin:int=corners[side]
					var end:int=corners[(side+1)%4]
					if border[side]:
						var d:=(vertices[end]-vertices[begin])/step
						var p:=vertices[begin]+base
						for k in range(5,step,5):
							var cut:=_sample(int(p.x+k*d.x),int(p.z+k*d.z))
							indices.append_array(PackedInt32Array([mid,begin,cut]))
							begin=cut
					indices.append_array(PackedInt32Array([mid,begin,end]))
				borders[Vector2i(u,v)]=Vector2i(begin_edge,indices.size())

func post(p:Vector3,side:Vector3,h:float,w:float,code:int):
	var up:=Vector3.UP*h
	var u:=side*w*.5
	var v:=side.cross(Vector3.UP)*w*.5
	for i in 4:
		quad(p-u-v,p+u-v,p-u-v+up,p+u-v+up,code,true)
		var tmp:=u
		u=v
		v=-tmp
	quad(p-u-v+up,p+u-v+up,p-u+v+up,p+u+v+up,code)

# The shoulder profile starts flush with the surveyed deck. Crossfall is
# shallow at the tyre line, then daylight it into the same collidable soil.
func _toe(p:Vector3,out:Vector3,id:int) -> Vector3:
	var width:float=(1.76 if id<5 else 1.12) + .23*sin(p.x*.42+p.z*.27)+.13*cos(p.z*.79)
	var q:=p+out*width
	q.y=clampf(G.floor_at(G.xz(q))-.045,p.y-.64,p.y-.12)
	return q

func _verge(p:Vector3,q:Vector3,u:Vector3,v:Vector3,id:int,i:int):
	var a:=p+u*.49-Vector3.UP*.045
	var b:=q+v*.49-Vector3.UP*.045
	if id==0 and i>=49 and i<57 and (q-p).cross(Vector3.UP).dot(u)>0.:
		var h:=a+u*Bridge.apron(i)-Vector3.UP*Bridge.apron(i)*.027
		var j:=b+v*Bridge.apron(i+1)-Vector3.UP*Bridge.apron(i+1)*.027
		quad(h,p,j,q,6,true,i*5.)
		quad(_toe(h,u,id),h,_toe(j,v,id),j,6,true,i*5.)
		return
	var c:=_toe(p,u,id)
	var d:=_toe(q,v,id)
	# Reverse the strip on the opposite shoulder so normals still face up.
	if (q-p).cross(u).y>0.:
		quad(p,a,q,b,6,true,i*5.)
		quad(a,c,b,d,6,true,i*5.)
	else:
		quad(a,p,b,q,6,true,i*5.)
		quad(c,a,d,b,6,true,i*5.)
	if id>4: return
	# Never close a side road with a continuous crash barrier.
	for line in range(11):
		if line==id: continue
		if p.distance_to(G.tracks[line][0])<23. or p.distance_to(G.tracks[line][-1])<23.: return
	var fall:=p.y-G.height(G.xz(p+u*8.))
	var marker:=a+u*.32-Vector3.UP*.11
	var end:=b+v*.32-Vector3.UP*.11
	if fall>1.65 or id==3 and p.y>78. and u.x>.01:
		quad(marker+Vector3.UP*.58,marker+Vector3.UP*.89,end+Vector3.UP*.58,end+Vector3.UP*.89,5)
		if step==5:
			post(marker,u,.94,.1,5)
			quad(marker+Vector3.UP*.73-u*.046,marker+Vector3.UP*.73-u*.087,end+Vector3.UP*.73-v*.046,end+Vector3.UP*.73-v*.087,5)
			for pt in [marker,end,end+Vector3.UP*.78,marker,end+Vector3.UP*.78,marker+Vector3.UP*.78]:
				points.append(pt-base)
	elif i%7==3 and step==5 and i>6 and i<G.tracks[id].size()-6:
		post(marker,u,.73,.118,4)
		post(marker+Vector3.UP*.73,u,.18,.119,7)

		# Use the existing, already cleared delineator foot. No extra
		# actors, physics, intersections or independent draw surfaces.
		var travel:=(q-p).normalized()
		if travel.cross(Vector3.UP).dot(u)<0.: travel=-travel
		travel.y=0.
		travel=travel.normalized()
		var station:=i/7
		if station%5==2 and G.margin(G.xz(p),3)>300.:
			var bend:=G.xz(G.tracks[id][i+5]-G.tracks[id][i-5]).dot(G.xz(u))
			var approach:=G.tracks[id][i+5]+G.tracks[id][i-5]-G.tracks[id][i]*2.
			_guide(marker,u,travel,approach.dot(u),id,absf(bend))
		else:
			var shoulder:=marker+Vector3.UP*.56-travel*.061
			quad(shoulder-u*.049,shoulder+u*.049,shoulder-u*.049+Vector3.UP*.105,shoulder+u*.049+Vector3.UP*.105,8)

# A route-colour enamel plate with rolled lip, two pole faces, white
# station bands on straights and directional chevrons on an actual bend.
func _guide(anchor:Vector3,side:Vector3,travel:Vector3,curve:float,line:int,skew:float):
	var up:=Vector3.UP
	var p:=anchor+up*.9
	var sill:=p+up*.47
	quad(p-side*.031,p+side*.031,sill+up*.51-side*.031,sill+up*.51+side*.031,5)
	quad(p-travel*.031,p+travel*.031,sill+up*.51-travel*.031,sill+up*.51+travel*.031,5)
	var width:=side*.327
	quad(sill-width,sill+width,sill-width+up*.65,sill+width+up*.65,5)
	var lip:=sill+up*.65
	quad(lip-width,lip+width,lip-width-travel*.089,lip+width-travel*.089,5)
	var ink:=sill-travel*.026+up*.024
	var edge:=side*.299
	var turning:=absf(curve)>.98 or skew>1.7
	quad(ink-edge,ink+edge,ink-edge+up*.6,ink+edge+up*.6,7 if turning else (10 if line in [2,3] else 9))
	var face:=ink-travel*.011
	if turning:
		var tip:=face+up*.3+side*signf(curve)*.18
		var tail:=side*signf(curve)*-.26
		for s:float in [-1.,1.]:
			var foot:=tip+tail+up*.23*s
			quad(tip,tip+tail*.48,foot,foot+tail*.48,8)
	else:
		var bars:int=[1,2,3,3,1][line]
		for j in bars:
			var a:=face+side*(.188*(j-(bars-1)*.5)-.043)+up*.124
			quad(a,a+side*.086,a+up*.352,a+side*.086+up*.352,8)

func _girder(p:Vector3,q:Vector3,u:Vector3,v:Vector3):
	var a:=p-u*.42-Vector3.UP*.82
	var b:=q-v*.42-Vector3.UP*.82
	var h:=Vector3.DOWN*1.03
	quad(a,a+h,b,b+h,5)
	quad(a+h-u*.19,a+h+u*.19,b+h-v*.19,b+h+v*.19,5)
	if step==5:
		quad(a,a+u*.17,a+h,a+h+u*.17,5)
		quad(a+h,a+h*.84,b+h*.16,b,5)
		quad(a,a+h*.16,b+h*.84,b+h,5)
		quad(p+Vector3.UP*.43,p+Vector3.UP*.51,q+Vector3.UP*.43,q+Vector3.UP*.51,5)

# Only the bridge-side segment owns the joint. All wings flare outwards,
# clear of the tyre strip and turnout polygons. End caps run down to soil.
func _bank_end(at:Vector3,side:Vector3,into_bank:Vector3,w:float,rail:bool):
	var dir:=into_bank.normalized()
	var up:=Vector3.UP
	for sign_value:float in [-1.,1.]:
		var outside:=side*sign_value
		var start:=at+outside*(w+.02)
		var sill:=start+dir*6.+outside*2.74
		var toe:=Vector3(sill.x,G.floor_at(G.xz(sill))-.46,sill.z)
		var foot:=Vector3(start.x,minf(start.y-2.3,G.floor_at(G.xz(start))-.65),start.z)
		var top:=start+up*.96
		var end:=sill+up*.33
		var thick:=outside*.68
		quad(foot,top,toe,end,4,true)
		quad(toe+thick,end+thick,foot+thick,top+thick,4,true)
		quad(top,top+thick,end,end+thick,5)
		quad(foot+thick,top+thick,foot,top,4)
		quad(toe,end,toe+thick,end+thick,4)
		if step==5:
			var crown:=start+outside*.53
			post(crown-up*.36,outside,1.52,.83,4)
			post(crown+up*1.16,outside,.24,.88,7)
			post(crown+up*1.4,outside,.17,.91,5)
	if step==5 and not rail:
		var p:=at+up*.016
		quad(p-side*w,p+side*w,p-side*w+dir*.116,p+side*w+dir*.116,5)

# Salt Bridge furniture is surveyed by station on the actual M-1 centreline
# (~480 m starting on the approach). Render-only faces join the existing
# formation surface. In particular do not use post(): it adds collision.
func _span(a:Vector3,b:Vector3,right:Vector3,w:float,d:float,code:int):
	var axis:=(b-a).normalized()
	var z:=axis.cross(right).normalized()*d*.5
	var x:=z.cross(axis).normalized()*w*.5
	quad(a-x-z,b-x-z,a+x-z,b+x-z,code)
	quad(a+x+z,b+x+z,a-x+z,b-x+z,code)
	quad(a+x-z,b+x-z,a+x+z,b+x+z,code)
	quad(a-x+z,b-x+z,a-x-z,b-x-z,code)
	quad(b-x-z,b-x+z,b+x-z,b+x+z,code)
	quad(a-x+z,a-x-z,a+x+z,a+x-z,code)

# Opaque two-tone enamel: a port pictogram and a readable route shield.
# Strokes lie on a single sign face, not on the road or a camera overlay.
func _ink(o:Vector3,r:Vector3,a:Vector2,b:Vector2,width:float,paint:int):
	var dir:=(b-a).normalized()
	var d:=Vector2(-dir.y,dir.x)*width*.5
	var a3:=o+r*a.x+Vector3.UP*a.y
	var b3:=o+r*b.x+Vector3.UP*b.y
	var edge:=r*d.x+Vector3.UP*d.y
	quad(a3-edge,a3+edge,b3-edge,b3+edge,paint)

func _port_board(root:Vector3,right:Vector3,travel:Vector3):
	var up:=Vector3.UP
	var arm:=root+up*7.25
	var end:=arm-right*5.05
	_span(root-up*.36,root+up*.54,right,.52,.54,4)
	_span(root+up*.48,arm+up*.14,right,.27,.28,5)
	_span(arm,end,travel,.23,.23,5)
	_span(arm-up*1.14,arm-right*2.65,travel,.12,.17,5)
	var center:=arm-right*2.72-travel*.23
	var c:=center-travel*.07
	_span(center-right*2.39,center+right*2.39,travel,.13,1.67,5)
	quad(c-right*2.35-up*.79,c+right*2.35-up*.79,c-right*2.35+up*.79,c+right*2.35+up*.79,9)
	if step>=25: return
	var ink:=c-travel*.018
	# White edge stripe; deliberate separation from the blue face at oblique angles.
	for y:float in [-.70,.70]:
		_ink(ink,right,Vector2(-2.25,y),Vector2(2.25,y),.042,8)
	for x:float in [-2.25,2.25]:
		_ink(ink,right,Vector2(x,-.70),Vector2(x,.70),.042,8)
	# Port approach: lighthouse over a waterline, M-1, and straight ahead.
	_ink(ink,right,Vector2(-1.95,-.39),Vector2(-1.25,-.39),.11,8)
	_ink(ink,right,Vector2(-1.6,-.35),Vector2(-1.60,.20),.23,8)
	_ink(ink,right,Vector2(-1.83,.19),Vector2(-1.37,.19),.09,8)
	_ink(ink,right,Vector2(-1.82,.34),Vector2(-1.38,.34),.15,8)
	_ink(ink,right,Vector2(-.93,-.36),Vector2(-.93,.36),.10,8)
	_ink(ink,right,Vector2(-.94,.34),Vector2(-.63,-.01),.10,8)
	_ink(ink,right,Vector2(-.63,-.01),Vector2(-.32,.34),.10,8)
	_ink(ink,right,Vector2(-.32,.36),Vector2(-.32,-.36),.10,8)
	_ink(ink,right,Vector2(-.10,-.03),Vector2(.29,-.03),.10,8)
	_ink(ink,right,Vector2(.50,.20),Vector2(.72,.36),.10,8)
	_ink(ink,right,Vector2(.72,.38),Vector2(.72,-.36),.10,8)
	_ink(ink,right,Vector2(1.59,-.43),Vector2(1.59,.40),.14,8)
	_ink(ink,right,Vector2(1.28,.09),Vector2(1.59,.43),.14,8)
	_ink(ink,right,Vector2(1.59,.43),Vector2(1.90,.09),.14,8)

func _salt_crossing(i:int,a:Vector3,b:Vector3,u:Vector3,w:float,bridge:bool):
	var up:=Vector3.UP
	var f:=b-a
	f.y=0.
	f=f.normalized()
	# In Godot +X locally is drivers' right when looking along -Z.
	var right:=f.cross(up).normalized()
	if i==79 or i==135:
		var r:=right if i==79 else -right
		_port_board(a+r*(w+.10),r,f if i==79 else -f)
	# Opposite-bank mast lines are staggered, not two walls of poles.
	if i%8==6 and i!=134:
		var out:=u if (i/8)%2==0 else -u
		var foot:=a+out*(w+.10 if bridge else w+1.33)
		if not bridge: foot.y=G.floor_at(G.xz(foot))-.13
		var shoulder:=foot+up*6.9
		var elbow:=shoulder-out*.82+up*.61
		var tip:=elbow-out*1.52+up*.10
		_span(foot-up*.26,foot+up*.43,out,.38,.38,4)
		_span(foot+up*.41,shoulder,out,.145,.145,5)
		_span(shoulder,elbow,f,.13,.12,5)
		_span(elbow,tip,f,.12,.10,5)
		_span(tip-out*.41,tip+out*.24,f,.31,.13,5)
		if step<25:
			var bulb:=tip-up*.073
			quad(bulb-out*.32-f*.12,bulb+out*.14-f*.12,bulb-out*.32+f*.12,bulb+out*.14+f*.12,8)
	if not bridge or step>=25 or i%4!=0: return
	# Plates sit on existing rail posts, above the rail, facing traffic.
	# Alternating white and ochre lenses distinguish the two directions.
	for hand:float in [-1.,1.]:
		var out:=right*hand
		var p:=a+out*w
		var face:=p+up*1.02-f*.092*hand
		quad(face-out*.09,face+out*.09,face-out*.09+up*.225,face+out*.09+up*.225,5)
		face+=up*.034-f*.008*hand
		quad(face-out*.068,face+out*.068,face-out*.068+up*.112,face+out*.068+up*.112,8 if hand>0 else 7)

func section(id:int,i:int):
	var path:=G.tracks[id]
	var a:=path[i]
	var b:=path[i+1]
	var w:=G.widths[id]*.5
	var u:=(a-path[maxi(0,i-1)]+b-a).cross(Vector3.UP).normalized()*-1.
	var v:=(path[mini(path.size()-1,i+2)]-a).cross(Vector3.UP).normalized()*-1.
	var rail:=id>=11
	var bridge:=G.bridges[id][i]!=0
	var lift:=Vector3.UP*(.025 if id>4 else .0)
	# Endpoints meet the -9 cm city footway with no step over a tyre.
	a+=lift
	b+=lift
	quad(a-u*w,a+u*w,b-v*w,b+v*w,2 if rail else (1 if id<=4 else 3),true,i*5.,12. if id<=4 else 2.*w)
	# Finish tags on the actual coastal service roads and coastal rail.
	# Leave the Gates, mountain trail and Upper Line on original finishes.
	if id in [6,7,8,9,11] and G.margin(G.xz(a),3)>450.:
		for k in range(codes.size()-4,codes.size()):
			codes[k].a=.25 if id in [6,9] else .5
			if k>=codes.size()-2: uv[k].y=(i+1)*5.
	if id==0 and i>=48 and i<=176:
		Bridge.furnish(self,i,a,b,u,v,w)
		_salt_crossing(i,a,b,u,w,bridge)
	if step>=25:
		# Carry depth and pier silhouettes past the L1 boundary.
		if bridge:
			var cellar:=Vector3.DOWN*1.76
			quad(a+u*w+cellar,a-u*w+cellar,b+v*w+cellar,b-v*w+cellar,4)
			quad(a+u*w,a+u*w+cellar,b+v*w,b+v*w+cellar,4)
			quad(b-v*w,b-v*w+cellar,a-u*w,a-u*w+cellar,4)
			if i%7==0 and not (id==11 and absf(a.x+2000.)<13.):
				var floor_y:=G.height(G.xz(a))-2.
				if a.y-floor_y>1.83:
					for s:float in [-.54,.54]:
						var foot:=Vector3(a.x,floor_y,a.z)+u*w*s
						post(foot,u,a.y-floor_y-1.75,1.64,4)
		return
	if bridge:
		if i>0 and not G.bridges[id][i-1]: _bank_end(a,u,a-b,w,rail)
		if i+1<path.size()-1 and not G.bridges[id][i+1]: _bank_end(b,v,b-a,w,rail)
	var apron:=Vector3.DOWN*(.88 if bridge else .36)
	for direction in [-1.,1.]:
		var p:Vector3=a+u*w*direction
		var q:Vector3=b+v*w*direction
		if not bridge:
			_verge(p,q,u*direction,v*direction,id,i)
		else:
			quad(p,p+apron,q,q+apron,4)
			_girder(p,q,u*direction,v*direction)
			var edge:=Vector3.UP*.8
			quad(p+edge,p+edge+Vector3.UP*.19,q+edge,q+edge+Vector3.UP*.19,5)
			if step==5:
				# Solid parapet, visually open between posts.
				post(p,u,1.,.14,5)
				if i%3==0: post(p+Vector3.UP,u,.12,.147,7)
				var wall:=PackedVector3Array([p,q,q+edge,p,q+edge,p+edge])
				for pt in wall: points.append(pt-base)
		if rail:
			var r:Vector3=u*direction*.7175
			var t:Vector3=v*direction*.7175
			quad(a+r,a+r+Vector3.UP*.15,b+t,b+t+Vector3.UP*.15,5)
			quad(a+r+Vector3.UP*.15,a+r+Vector3.UP*.15+u*.076,b+t+Vector3.UP*.15,b+t+Vector3.UP*.15+v*.076,5)
	if bridge:
		quad(a+u*w+apron,a-u*w+apron,b+v*w+apron,b-v*w+apron,4)
		if i%7==0 and not (id==11 and absf(a.x+2000.)<13.):
			var foot:=G.height(G.xz(a))-2.
			if a.y-foot>1.5:
				var across:=u*(w-.2)
				var along:=u.cross(Vector3.UP)*1.07
				var slab:=a-Vector3.UP*1.83
				var down:=Vector3.DOWN*1.36
				for sign_value:float in [-1.,1.]:
					var edge:=slab+along*sign_value
					quad(edge-across,edge+across,edge-across+down,edge+across+down,4)
					var corner:=slab+across*sign_value
					quad(corner-along,corner+along,corner-along+down,corner+along+down,4)
				quad(slab-across-along+down,slab+across-along+down,slab-across+along+down,slab+across+along+down,4)
				for hand in [-.54,.54]:
					var toe:=Vector3(a.x,foot,a.z)+u*w*float(hand)
					post(toe,u,a.y-foot-1.83,1.64,4)
					if step==5 and a.y-foot>6.:
						# Splayed concrete bearing at the crosshead, seated
						# on this pier. No intrusion into the deck or fairway.
						var joint:=slab+u*w*float(hand)+down
						post(joint-Vector3.UP*1.29,u,.19,1.96,4)
						var lower:=joint-Vector3.UP*1.13
						for side:Vector3 in [u,along.normalized(),-u,-along.normalized()]:
							var width:=side.cross(Vector3.UP)
							var cap:=joint+side*1.055
							var stem:=lower+side*.84
							quad(cap-width*1.055,cap+width*1.055,stem-width*.84,stem+width*.84,4)
					if a.y>G.SEA+3. and foot<G.SEA:
						post(Vector3(toe.x,G.SEA-.55,toe.z),u,1.24,2.32,4)

func build(k:Vector2i,lod:int):
	var p:=G.origin(k)
	base=Vector3(p.x,0,p.y)
	step=lod
	for j in 4:
		for i in 4:
			var origin:=Vector2(p.x+i*50,p.y+j*50)
			var mid:=origin+Vector2.ONE*25.
			if not G.WORLD.has_point(mid) or G.inside(mid)>=0: continue
			terrain(int(origin.x),int(origin.y))
	ground_end=indices.size()
	ground_vertices=vertices.size()
	for e:Vector2i in G.bins.get(k,[]): section(e.x,e.y)
	for index in solid: points.append(vertices[index])
	preload("woodland.gd").sow(self,k)


func create(material:Material,formation:Material) -> Node3D:
	var root:=StaticBody3D.new()
	root.position=base
	if not vertices.is_empty():
		var mesh:=ArrayMesh.new()
		for road in 2:
			var first:=ground_vertices if road else 0
			var end:=vertices.size() if road else ground_vertices
			if first==end: continue
			var ids:=indices.slice(ground_end) if road else indices.slice(0,ground_end)
			if first:
				for i in ids.size(): ids[i]-=first
			var arrays:=[]
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX]=vertices.slice(first,end)
			arrays[Mesh.ARRAY_NORMAL]=normals.slice(first,end)
			arrays[Mesh.ARRAY_COLOR]=codes.slice(first,end)
			arrays[Mesh.ARRAY_TEX_UV]=uv.slice(first,end)
			arrays[Mesh.ARRAY_INDEX]=ids
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			mesh.surface_set_material(mesh.get_surface_count()-1,formation if road else material)
		var instance:=MeshInstance3D.new()
		instance.mesh=mesh
		instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(instance)
	if not points.is_empty():
		var collision:=CollisionShape3D.new()
		var shape:=ConcavePolygonShape3D.new()
		shape.backface_collision=true
		shape.set_faces(points)
		collision.shape=shape
		root.add_child(collision)
	return root

func soil(q:Vector2) -> float:
	if step>5:
		var k:=Vector2i((q/step).floor())*step
		if borders.has(k):
			var edge:Vector2i=borders[k]
			var pt:=q-G.xz(base)
			for i in range(edge.x,edge.y,3):
				var a:=vertices[indices[i]]
				var b:=vertices[indices[i+1]]
				var c:=vertices[indices[i+2]]
				var u:=G.xz(b-a)
				var v:=G.xz(c-a)
				var t:=pt-G.xz(a)
				var den:=u.cross(v)
				var s:=t.cross(v)/den
				var z:=u.cross(t)/den
				if minf(s,z)>=-.0001 and s+z<=1.0001: return a.y+(b.y-a.y)*s+(c.y-a.y)*z
	return G.floor_at(q,step)
