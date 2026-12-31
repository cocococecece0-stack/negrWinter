extends RefCounted
## Native canvas layer for the atlas. Both hosts supply the same hit regions.
const Glass=preload("../mobile/skin.gd")
const BLUE=Color("181c20")
const INK=Color("101215")
const AQUA=Color("d8b46c")
const DIM=Color("c9c5bc")
const ICONS={"SYSTEM":"settings","CLOSE":"back","FIT":"map","HOME":"look","TRAVEL":"rail","GT":"car","CLEAR":"close","STAR":"pin","GO":"walk","NORTH":"up","WAY":"pin"}
static var styles:={}
const TINT:=[Color("badefa"),Color("f8be83"),Color("83d0c8"),Color("d8c5e1")]

static func card(c,r:Rect2,color:Color,radius:=9):
	var k:=[color,radius]
	if not styles.has(k):
		var style:=StyleBoxFlat.new()
		style.bg_color=color
		style.set_corner_radius_all(radius)
		styles[k]=style
	c.draw_style_box(styles[k],r)

static func action(h,key:String,r:Rect2,text:String,active:=false):
	h.regions[key]=r
	card(h,r,AQUA if active else Color("282c30"))
	var col:=INK if active else Glass.PEARL
	var p:=r.get_center()
	var icon:bool=ICONS.has(key) and r.size.x>116.
	if key=="FIND":
		h.draw_arc(Vector2(r.position.x+23,p.y-2),8.,0,TAU,24,col,2.,true)
		h.draw_line(Vector2(r.position.x+29,p.y+4),Vector2(r.position.x+35,p.y+10),col,2.,true)
		icon=true
	elif icon:
		Glass.icon(h,ICONS[key],Vector2(r.position.x+23,p.y),26,col)
	var pad:=38 if icon else 6
	Glass.text(h,Vector2(r.position.x+pad,p.y),text,r.size.x-pad-7,21 if r.size.x>90 else 23,col,true)

static func tab(h,a,i:int,loc:Vector2):
	var r:Rect2=h.map_rect
	if not r.grow(-4).has_point(loc): return
	var dir:float=-1. if i<2 else 1.
	var sz:=Vector2(155,58)
	var x:float=r.get_center().x+dir*(r.size.x*.5-94.)
	var y:float=clampf(loc.y+[-76.,68.,44.,-54.][i],r.position.y+36,r.end.y-36)
	var tag:=Rect2(Vector2(x,y)-sz*.5,sz)
	var placed:=false
	for delta in [0.,-66.,66.,-132.,132.,-198.,198.]:
		tag.position.y=y+delta-sz.y*.5
		if not r.encloses(tag): continue
		placed=true
		for taken in a.used:
			if taken.intersects(tag): placed=false
		if placed: break
	if not placed: return
	var anchor:=tag.get_center()-Vector2(dir*sz.x*.5,0)
	var tint:Color=TINT[i]
	var path:=PackedVector2Array([loc,Vector2(lerpf(loc.x,anchor.x,.74),anchor.y),anchor])
	h.draw_polyline(path,Color("0b182585"),3.,true)
	h.draw_polyline(path,tint,1.3,true)
	h.draw_circle(loc,5.,INK,true,-1.,true)
	h.draw_circle(loc,3.,tint,true,-1.,true)
	card(h,tag,Color("191d22f5"))
	h.draw_rect(Rect2(tag.position+Vector2(0,10),Vector2(3,38)),tint)
	Glass.text(h,tag.position+Vector2(0,29),a.G.TITLES[i],sz.x,23,tint,true)
	var key:="CITY"+str(i)
	h.regions[key]=tag
	a.query_hits.append([tag,key])
	a.used.append(tag.grow(5))

static func keyline(h,r:Rect2,ppm:float,chart:=-1):
	var y:=r.end.y+22.
	var units:=pow(10.,floorf(log(125./ppm)/log(10.)))
	if units*ppm<23.: units*=5.
	elif units*ppm<55.: units*=2.
	var p:=Vector2(r.position.x+10,y)
	var end:=p+Vector2.RIGHT*units*ppm
	h.draw_line(p,end,Glass.PEARL,2.)
	for at in [p,end]: h.draw_line(at-Vector2(0,6),at+Vector2(0,1),Glass.PEARL,2.)
	Glass.text(h,end+Vector2(8,0),("%d км"%(units/1000.)) if units>=1000 else "%d м"%units,82,17,DIM)
	var names:=["Шоссе","Мост","Рельсы","Маршрут"]
	if chart==3: names=["Мостки","Лифт","Закрыто","Маршрут"]
	elif chart in [0,1,2]: names=["Улица","Мост","Рельсы","Маршрут"]
	var step:=(r.size.x-218.)/4
	if step<90: return
	for i in 4:
		var q:=Vector2(r.position.x+218+i*step,y)
		var tone:Color=[Glass.GOLD,Color("ff9961"),Glass.PEARL,AQUA][i]
		if chart==3 and i in [1,2]:
			Glass.icon(h,"close" if i==2 else "expand",q+Vector2(13,0),24,Color("ff9777") if i==2 else Glass.GOLD)
		elif i==2: h.draw_dashed_line(q,q+Vector2(27,0),tone,3.,5.)
		else: h.draw_line(q,q+Vector2(26,0),tone,4.)
		if i==1 and chart!=3:
			for dx in [3,23]: h.draw_line(q+Vector2(dx,-5),q+Vector2(dx,5),tone,2.)
		if i==3: h.draw_polyline(PackedVector2Array([q+Vector2(20,-5),q+Vector2(26,0),q+Vector2(20,5)]),tone,2.)
		Glass.text(h,q+Vector2(36,0),names[i],step-38,17,DIM)
