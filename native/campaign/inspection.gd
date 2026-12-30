extends RefCounted
## A paper reconstruction in the ticket book. Sliding the negative or the
## counterfoil never saves an answer. Closing the page drops the alignment.
const G = preload("res://native/mobile/skin.gd")
const NIGHT = Color("132535")
const IVORY = Color("efd9b0")
const RUST = Color("a34632")
const SEA = Color("287179")
const REFLECTION = Color("b6d7d7")
var kind := ""
var index := 0
var tried := false

func open(event: String):
	kind=event if event in ["window","compare"] else ""
	index=0 if kind=="window" else 2
	tried=false

func select(choice: int):
	if choice==2:
		if index==1: kind=""
		else: tried=true
	else:
		index=clampi(index+(-1 if choice==0 else 1),0,2)
		tried=false

func draw(book,ui,q,w,en: bool):
	var coach := kind=="window"
	var heading: String
	var note: String
	if coach:
		heading="M10    /    Hold the ticket up to the carriage" if en else "М10    /    Посмотри на вагон сквозь билет"
		note=["A coat on a hook. No mark on the glass.","A small palm. The tall passenger was standing.","Two cases strapped into an empty seat."][index] if en else ["Пальто на крючке. На стекле чисто.","Маленькая ладонь. Высокий пассажир стоял.","На пустом сиденье стянуты ремнём два чемодана."][index]
	else:
		heading="Exchange    /    Align the punches on the two records" if en else "Биржа    /    Совмести проколы на двух записях"
		note=("The time matches. A dry hollow under the stroke of ink." if en else "Время совпало. В углублении под росчерком сухо.") if index==1 else ("The cut edge breaks the line. Check the time." if en else "Срез обрывает строку. Сверь время.")
	if tried: note=("The two halves still disagree. " if en else "Края не сошлись. ")+note
	G.text(ui,q+Vector2(35,120),heading,w-70,22,G.GOLD)
	var k:=minf(1.,(w-76.)/738.)
	ui.draw_set_transform(q+Vector2(w*.5,245),0.,Vector2.ONE*k)
	if coach: _coach(ui)
	else: _record(ui)
	ui.draw_set_transform(Vector2.ZERO)
	book._say(ui,q,w,374,note,2)
	var labels:=["‹   Back","Next   ›","Show Semyon" if coach else "Hold to light"] if en else ["‹   Левее","Правее   ›","Показать Семёну" if coach else "На просвет"]
	book._row(ui,q,w,420.,["CH0","CH1","CH2"],labels)

func _coach(ui):
	ui.draw_rect(Rect2(-361,-91,722,184),IVORY)
	ui.draw_rect(Rect2(-361,-79,722,151),SEA)
	for j in 3:
		var x: float=(j-1)*218
		var hot := index==j
		var color := IVORY if hot else REFLECTION
		ui.draw_rect(Rect2(x-96,-65,192,122),NIGHT)
		ui.draw_rect(Rect2(x-89,-58,178,95),color if hot else Color("64888c"))
		for i in [-1,1]:
			ui.draw_rect(Rect2(x+56*i-23,-6,46,43),Color("783d38"))
			ui.draw_rect(Rect2(x+56*i-21,-8,42,13),IVORY)
		if j==1:
			ui.draw_circle(Vector2(x-20,-28),13.,NIGHT)
			ui.draw_rect(Rect2(x-36,-14,33,51),NIGHT)
			ui.draw_circle(Vector2(x+39,-11),10.,SEA)
			for i in 5:
				var u := Vector2(x+29+i*5,-20)
				ui.draw_line(u,u+Vector2(i-2,-10.+abs(i-2)*2.),SEA,3.,true)
		elif j==0:
			ui.draw_line(Vector2(x,-48),Vector2(x,-23),NIGHT,4.)
			ui.draw_colored_polygon(PackedVector2Array([Vector2(x,-33),Vector2(x+18,-19),Vector2(x+23,37),Vector2(x-23,37),Vector2(x-18,-19)]),SEA)
		else:
			for i in 2:
				ui.draw_rect(Rect2(x-36,15-i*23,72,21),RUST)
			ui.draw_rect(Rect2(x-6,-9,8,46),NIGHT)
		if hot: ui.draw_rect(Rect2(x-98,-67,196,126),G.GOLD,false,4.)
		G.text(ui,Vector2(x-34,45),"0"+str(6+j),68,18,G.GOLD,true)
	ui.draw_line(Vector2(-357,82),Vector2(357,82),RUST,4.)

func _record(ui):
	for j in 2:
		var x: float=(j*2-1)*164
		var y: float=0 if j==0 else (index-1)*29.
		var at:=Vector2(x,y)
		ui.draw_rect(Rect2(at-Vector2(164,69),Vector2(328,138)),IVORY if j==0 else REFLECTION)
		G.text(ui,at+Vector2(-130,-43),"M10    /    07" if j==0 else "А    /    07",174,21,NIGHT)
		G.text(ui,at+Vector2(52,-43),"22:37" if j==0 else ["22:36","22:37","22:38"][index],100,24,RUST)
		for r in 3:
			ui.draw_line(at+Vector2(-164,-20+r*28),at+Vector2(164,-20+r*28),SEA,1.)
		for r in 2:
			var punch:=Vector2(0,y-14+r*46)
			ui.draw_circle(punch,12.,NIGHT)
			ui.draw_arc(punch,13.,0.,TAU,24,Color("f8efd3"),2.)
		if j==1:
			ui.draw_circle(at+Vector2(-69,8),31.,SEA)
			ui.draw_circle(at+Vector2(-69,8),26.,IVORY)
			ui.draw_arc(at+Vector2(-69,8),23.,0.,TAU,28,SEA,2.)
			for i in 15:
				var a:=at+Vector2(-142+i*13,13.+sin(i*1.9)*9.)
				if i<4 or i>6: ui.draw_line(a,a+Vector2(16,-18.+i%4*9),RUST,4.,true)
