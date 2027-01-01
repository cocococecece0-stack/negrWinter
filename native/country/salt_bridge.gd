extends RefCounted
## Local fittings, measured in the same frame as the section's edge strip.
## No scene access here. Everything is batched with the road, including LOD.
const G=preload("geo.gd")
const UP=Vector3.UP
const STOP:=56
const AXIS:="corridors.axis.00"
const TOWERS:=[91,119]

static func right(i:int)->Vector3:
	var line:=G.tracks[0]
	return (line[i+1]-line[i-1]).cross(UP).normalized()

static func booth()->Vector3:
	var at:=G.tracks[0][STOP]+right(STOP)*11.25
	at.y-=.21
	return at

static func radio()->Vector3:
	var r:=right(STOP)
	return booth()+UP.cross(r)*.81-r*.47+UP*1.26

static func apron(i:int)->float:
	return 2.88*smoothstep(49.,52.,float(i))*(1.-smoothstep(55.,57.,float(i)))

static func safe_strip(q:Vector2)->bool:
	var root:=G.tracks[0][STOP]
	if absf(q.y-root.z)>39.:return false
	var r:=right(STOP)
	var v:=Vector3(q.x-root.x,0.,q.y-root.z)
	return v.dot(r)>5. and v.dot(r)<15. and v.dot(UP.cross(r))>-35. and v.dot(UP.cross(r))<4.

# Timber seat in a riveted lee shelter. A recessed handset, orange hood,
# Bakelite cable and a twin-band whip mark the operational radio.
static func station(s):
	var o:=booth()
	var r:=right(STOP)
	var f:=UP.cross(r)
	var x:=f*1.83
	var roof:=o+UP*2.67
	for sign_dir:float in [-1.,1.]:
		var foot:Vector3=o+x*sign_dir
		s.post(foot-UP*.41,r,3.20,.145,5)
		s._span(foot+UP*2.02,foot-r*.83+UP*2.56,f,.092,.091,5)
		s._span(foot+UP*2.54-r*1.28,foot+UP*2.76+r*.4,f,.11,.11,5)
	s.quad(o-x-UP*.4,o+x-UP*.4,roof-x,roof+x,9,true)
	s.quad(roof-x-r*1.48-UP*.14,roof+x-r*1.48-UP*.14,roof-x+r*.43+UP*.13,roof+x+r*.43+UP*.13,5,true)
	s._span(roof-x-r*1.46-UP*.13,roof+x-r*1.46-UP*.13,r,.095,.18,7)
	var seat:=o-f*.77-r*.44+UP*.55
	s._span(seat-f*.83,seat+f*.83,r,.45,.095,5)
	s.quad(seat-f*.83-r*.22,seat+f*.83-r*.22,seat-f*.83-r*.22-UP*.9,seat+f*.83-r*.22-UP*.9,5,true)
	for side in [-1.,1.]:
		s.post(seat+f*side*.69-UP*.88,r,.86,.086,5)
	var unit:=radio()
	s._span(unit-UP*.47,unit+UP*.51,f,.64,.49,7)
	s.quad(unit-f*.32-r*.25-UP*.47,unit+f*.32-r*.25-UP*.47,unit-f*.32-r*.25+UP*.51,unit+f*.32-r*.25+UP*.51,7,true)
	s._span(o+f*1.64+UP*2.59,o+f*1.64+UP*5.4,r,.044,.044,5)
	if s.step>10:return
	for i in 11:
		var rib:=roof-x+f*(.16+i*.33)
		s._span(rib-r*1.48-UP*.12,rib+r*.43+UP*.15,f,.042,.045,5)
	for i in 6:
		var batten:=o-x+f*(.35+i*.584)-r*.045
		s._span(batten,batten+UP*2.58,f,.044,.076,5)
	var face:=unit-r*.275
	s._span(face-UP*.35,face+UP*.31,f,.55,.08,9)
	s._span(face-f*.35+UP*.47,face+f*.35+UP*.47,r,.58,.055,7)
	var grip:=face-f*.136-r*.114
	s._span(grip-UP*.19,grip+UP*.18,f,.089,.085,5)
	for end in [-1.,1.]:
		s._span(grip+UP*end*.158-r*.08,grip+UP*end*.158+r*.1,f,.128,.107,5)
	for j in 5:
		var slit:=face+f*.12+UP*(.06+j*.041)-r*.052
		s._span(slit-f*.088,slit+f*.088,r,.022,.013,8)
	s._span(face+f*.12-UP*.11,face+f*.12-UP*.11-r*.088,f,.114,.083,10)
	var tail:=grip-UP*.18
	for j in range(1,9):
		var t:=j/8.
		var p:=grip+f*t*.32-UP*(.18+.17*t+.44*sin(t*PI))
		s._span(tail,p,r,.021,.021,5)
		tail=p
	var rim:=roof-r*1.4-f*.99
	s._span(rim-UP*.81,rim+UP*.08,f,.85,.11,10)
	s._ink(rim-r*.065,f,Vector2(-.22,-.1),Vector2(.19,-.52),.085,8)
	for sign_dir:float in [-1.,1.]:
		var end:=Vector2(-.02,-.31)+Vector2(.21,-.21)*sign_dir
		s._ink(rim-r*.071,f,end,end-Vector2(.12,.12),.125,8)

static func saddle(j:int,side:float)->Vector3:
	return G.tracks[0][j]+right(j)*side*8.48+UP*21.7

static func gantry(s,i:int,side:float):
	var r:=right(i)*side
	var f:=UP.cross(r)
	var base:=G.tracks[0][i]+r*7.56
	var crown:=saddle(i,side)
	# The blade lands on an existing girder at a sampled pier, outside
	# the continuous parapet collider. No additional wall across the deck.
	s._span(base-r*4.2-UP*1.63,base+r*1.19-UP*1.63,f,2.82,1.24,4)
	for hand in [-1.,1.]:
		var heel:Vector3=base+f*.87*hand
		var tip:Vector3=crown+f*.33*hand
		s._span(heel-UP*1.5,tip,r,.89,.58,9)
		s._span(heel-UP*.86,heel.lerp(tip,.126),r,1.03,.69,4)
		s._span(heel.lerp(tip,.80),heel.lerp(tip,.92),r,.952,.64,8)
		s._span(heel.lerp(tip,.92),tip,r,.958,.65,7)
		if s.step<25:
			s._span(heel-r*.451,tip-r*.451,r,.058,.23,5)
			s.quad(heel-r*.45-f*.25,heel-r*.45+f*.25,tip-r*.45-f*.25,tip-r*.45+f*.25,9,true)
	for y in [.18,.48,.74,.98]:
		var bar:=base.lerp(crown,y)
		s._span(bar-f*.85,bar+f*.85,r,.64,.47,5)
	s._span(crown-f*1.03,crown+f*1.03,r,1.44,.5,5)
	s._span(crown+UP*.28,crown+UP*.62,f,.21,.23,7)
	for j:int in [-13,-9,-5,5,9,13]:
		var joint:=G.tracks[0][i+j]+right(i+j)*side*7.31-UP*.45
		var start:=crown-UP*(1.24+float(13-absi(j))*.24)
		s._span(start,joint,r,.116,.112,5)
		if s.step<25:s._span(joint,joint.lerp(start,.083),r,.31,.29,7)

static func feeder(s,i:int):
	# Follow the staggered luminaires on the seaward (west) side only.
	var a:=G.tracks[0][i]+right(i)*7.10+UP*6.34
	var b:=G.tracks[0][i+16]+right(i+16)*7.10+UP*6.34
	for k in (2 if s.step<25 else 1):
		var last:=a-UP*k*.27
		for j in range(1,9):
			var t:=float(j)/8.
			var at:=a.lerp(b,t)-UP*(k*.27+(5.5+.48*k)*t*(1.-t))
			var width:=UP*.022
			s.quad(last-width,last+width,at-width,at+width,5)
			last=at

static func furnish(s,i:int,a:Vector3,b:Vector3,u:Vector3,v:Vector3,w:float):
	if i==STOP:station(s)
	if i in TOWERS:
		for side in [-1.,1.]:gantry(s,i,side)
	if i in [62,78,94,110,126]:feeder(s,i)
	if i<59 or i>=164 or s.step>=25:return
	for side:float in [-1.,1.]:
		var p:=a+u*(w-.19)*side
		var q:=b+v*(w-.19)*side
		# Rolled concrete kerb, galvanised impact rail and drainage gap.
		s.quad(p-u*.16*side,q-v*.16*side,p-u*.11*side+UP*.19,q-v*.11*side+UP*.19,4)
		s.quad(p-u*.11*side+UP*.19,q-v*.11*side+UP*.19,p+u*.18*side+UP*.19,q+v*.18*side+UP*.19,4)
		for y:float in [.48,.65]:
			var lip:=.053 if y<.6 else -.053
			s.quad(p+UP*y,q+UP*y,p+UP*(y+.096)+u*lip*side,q+UP*(y+.096)+v*lip*side,5)
		if i%7==0:
			s._span(p-UP*.09,p+UP*.82,u,.128,.16,5)
			s._span(p+UP*.75,p+UP*1.38,u,.145,.152,7)
			s._span(p+UP*1.14,p+UP*1.25,u,.151,.158,8)
		if s.step==5 and i%3==1:
			for k in 7:
				var grate:=p.lerp(q,.36+.019*k)-u*side*.332+UP*.009
				s.quad(grate,grate-u*side*.32,grate+(b-a)*.01,grate-u*side*.32+(b-a)*.01,5)
