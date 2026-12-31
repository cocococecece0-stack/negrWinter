extends RefCounted
## PR133 ribbon shared with the expedition overlay, in the same canvas coordinates.
const Glass=preload("../mobile/skin.gd")
static var plate:StyleBoxFlat
const AIR:={"RUN":["POWER","run","Разгон"],"JUMP":["RISE","jump","Набор"],
	"USE":["DIVE","down","Пикировать"],"LOW":["LAND","down","Посадка"],"BREAK":["RUSH","dash","Рывок"]}

static func draw(c:CanvasItem,flight,mid:Vector2,u:float):
	var pitch:float=rad_to_deg(flight.grade)
	var span:=83.*u
	for k in range(-90,91,10):
		var dy:float=(float(k)-pitch)*3.4*u
		if absf(dy)>span: continue
		var col:=Color(1.,1.,.97,.93 if absi(k)%20==0 else .72)
		for side in [-1.,1.]:
			var a:=mid+Vector2(float(side)*14.*u,dy)
			c.draw_line(a,a+Vector2(float(side)*(23. if k==0 else 16.)*u,0),col,1.5,true)
			Glass.text(c,mid+Vector2((36. if side>0 else -61.)*u,dy),str(k),30.*u,17,col,true)
	for direction in [-1.,1.]:
		var side:=float(direction)
		var edge:=mid+Vector2(side*135.*u,0)
		c.draw_line(edge-Vector2(side*8.*u,span),edge,Color("f3f8f1a3"),1.4,true)
		c.draw_line(edge,edge-Vector2(side*8.*u,-span),Color("f3f8f1a3"),1.4,true)
		for tick in range(-5,6):
			var yy:=tick*span*.20
			var a:=edge+Vector2(-side*absf(yy)*.15,yy)
			c.draw_line(a,a+Vector2(side*(7. if tick%5==0 else 3.),0),Color("f7f9f5a5"),1.2,true)
	c.draw_set_transform(mid,flight.bank,Vector2.ONE)
	var origin:=mid
	mid=Vector2.ZERO
	c.draw_polyline(PackedVector2Array([mid+Vector2(-42,0)*u,mid+Vector2(-11,0)*u,mid+Vector2(0,9)*u,mid+Vector2(11,0)*u,mid+Vector2(42,0)*u]),Color("fffceee3"),2.,true)
	c.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
	mid=origin
	var altitude:float=flight.agl
	var height_text:=("≈" if not flight.surface_known else "")+("%d м"%roundi(maxf(altitude,0.)))
	label_at(c,mid+Vector2(-75.,98.)*u,flight.LABELS.get(flight.phase,""),150.*u,17)
	for i in 2:
		var x:float=mid.x+(-268. if i==0 else 148.)*u
		# One small, soft graphite backing per metric; no screen copy/blur.
		if plate==null:
			plate=StyleBoxFlat.new()
			plate.bg_color=Color("1c2833c9")
			plate.border_color=Color("c2c8ca5c")
			plate.set_border_width_all(1)
			plate.set_corner_radius_all(9)
			plate.shadow_color=Color("080c1259")
			plate.shadow_size=3
		c.draw_style_box(plate,Rect2(Vector2(x-5.*u,mid.y-35.*u),Vector2(130.,68.)*u))
		label_at(c,Vector2(x,mid.y-17.*u),"Высота" if i==0 else "Скорость",120.*u,roundi(21.*u))
		label_at(c,Vector2(x,mid.y+13.*u),height_text if i==0 else ("%d км/ч"%roundi(flight.measured.length()*3.6)),120.*u,roundi(27.*u))

static func label_at(c:CanvasItem,at:Vector2,label:String,w:float,px:int):
	var font:=ThemeDB.fallback_font
	var p:=at+Vector2(0,px*.34)
	c.draw_string_outline(font,p,label,HORIZONTAL_ALIGNMENT_CENTER,w,px,4,Color("101923ed"))
	c.draw_string(font,p,label,HORIZONTAL_ALIGNMENT_CENTER,w,px,Glass.PEARL)
