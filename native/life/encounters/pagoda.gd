extends "res://native/life/encounters/place.gd"
## Auxiliary water passage in the south quay facing the east side of the
## central bridge. Local axes point east and south. No changes to ferry lanes.
const LANTERN := Vector3(10.,1.31,9.71)
const WATER := -.65
const VIEW := Vector3(3.37,1.46,7.42)
var reflection
var gate
var stamp
var boat
var angle := false
var raised := false
var position_on_water := Vector3.ZERO
var wave_tick := -1
var response := -100.

func build():
	answers = ["passage","still"]
	# Fold the lamp under the water plane. The intersection of this sight
	# line with the canal is the only point that lights the key.
	var virtual := LANTERN
	virtual.y = 2.*WATER-LANTERN.y
	position_on_water = VIEW.lerp(virtual,(VIEW.y-WATER)/(VIEW.y-virtual.y))
	target("image",position_on_water,.355,4.42)
	var m := Kit.new()
	for i in 3:
		var y := .35+i*.293
		var r := .97-.198*i
		m.taper(Vector3(8,y,9.8),.17,r,r*.43,INK,Kit.METAL,4)
		m.taper(Vector3(8,y-.033,9.8),.041,r,r,GOLD,Kit.METAL,4)
	for side in [-1.,1.]:
		m.box(Vector3(8+side*.755,-.096,9.78),Vector3(.18,1.32,.26),OAK,Kit.ASH)
		var handle := Vector3(8.+side*.58,1.137,10.28)
		wheel(m,handle,.151,GOLD,.031)
		m.beam(handle-Vector3.RIGHT*.15,handle+Vector3.RIGHT*.15,.038,.043,RED)
		m.taper(handle-Vector3.UP*.12,.145,.063,.055,INK,Kit.METAL)
		target("west" if side<0. else "east",handle,.256)
	mesh(m,"ThreeEaves")
	m = Kit.new()
	for i in 7: m.box(Vector3((i-3)*.181,0,0),Vector3(.174,.961,.115),OAK,Kit.ASH)
	for y in [-.33,.33]: m.box(Vector3(0,y,-.065),Vector3(1.28,.067,.032),GOLD,Kit.METAL)
	gate = mesh(m,"Sluice",Vector3(8.,-.16,9.74))
	# Reuse the existing XinhaiLock lamp at x=10, lower edge of its glass.
	m = Kit.new()
	for i in 8:
		var span := .045+.212*sin(PI*i/8.)
		m.box(Vector3(0,0,(i-4)*.09),Vector3(span,.008,.052),HOT,Kit.LIGHT)
	reflection = mesh(m,"BrokenReflection",position_on_water+Vector3.UP*.047)
	stamp = lamp(position_on_water+Vector3.UP*.081,.046,BLUE)
	m = Kit.new()
	for side in [-1.,1.]:
		m.beam(Vector3(0,.12,.39*side),Vector3(0,.035,0),.306,.081,PAPER,Kit.ASH)
	m.taper(Vector3(0,.1,0),.18,.098,.012,HOT,Kit.LIGHT,4)
	boat = mesh(m,"PaperSkiff")
	light.position = LANTERN+Vector3.FORWARD*.32

func display():
	var gaze: Vector3 = -life.player.ray.global_basis.z
	var incidence := (position_on_water-eye).normalized()
	var reflected := incidence.bounce(Vector3.UP)
	var match_ray := reflected.dot((LANTERN-position_on_water).normalized())>.997
	angle = match_ray and gaze.dot(incidence)>.996
	var wet: float = life.climate.wetness
	reflection.visible = outcome!="passage" and (step==0 or outcome=="still") and eye.x<4. and eye.x>1.
	reflection.scale.x = (.32 if not match_ray else 1.)+.13*sin(now*3.)*(1.+wet)
	stamp.visible = reflection.visible and (angle or seen!=0)
	raised = outcome=="passage" or (step==1 and outcome=="")
	var fraction := smoothstep(0.,.6,age) if step else smoothstep(0.,.6,now-response)
	if not raised: fraction = 1.-smoothstep(0.,.65,now-replay)
	if outcome=="still": fraction = 0.
	gate.position.y = -.16+fraction*.86
	light.light_energy = .48+fraction
	boat.visible = outcome=="passage"
	var lap := fposmod(maxf(0.,now-response-.6),11.)
	boat.position = Vector3(8.+.3*sin(lap),-.605+.017*sin(now*2.),9.26-lap*.73)
	boat.scale = Vector3.ONE*minf(1.,(11.-lap)*2.)
	if boat.visible and int(lap)!=wave_tick:
		wave_tick = int(lap)
		life.climate.contact.wakes.hit(Vector2(boat.position.x,boat.position.z),.45)

func hint(part: String) -> String:
	if outcome!="": return "Посмотреть на затвор"
	if step: return "Откатить пробный подъём" if notes.can_undo(id) else "Опустить затвор"
	if part=="image": return "Совместить огни" if angle else "Посмотреть с моста"
	if seen: return "Открыть водный ход" if part=="west" else "Оставить тихую воду"
	return "Прочитать насечку"

func use(part: String):
	if outcome!="":
		say("Из-под пагоды выходят бумажные лодки." if outcome=="passage" else "По обе стороны заслонки снова одна гладь.")
	elif step and not notes.can_undo(id): move(0,"Затвор опустился. Поймайте блик ещё раз.")
	elif step: say("С поднятым затвором знак исчез. Верните его Откатом.")
	elif part=="image" and angle:
		move(1,"Створка поднимается. Вспомните погасший знак Откатом.")
		if step: life.climate.contact.wakes.hit(Vector2(8.,9.31),.92)
	elif part=="image" or not seen:
		say("Восточные перила моста, ближе к югу. Прижмитесь к ним и поймайте блик в воде.")
	elif part=="west":
		decide(0,"Левая рукоять открыла малый ход. Первая лодка уже на воде.")
		if outcome=="passage": response = now
	else: decide(1,"Правая рукоять заперта. На воде остаётся целый огонь.")

func witness(_old: int) -> int: return 1

func undone(_old: int):
	life.climate.contact.wakes.hit(Vector2(8.,9.31),.6)
	say("Под бликом две насечки. На южной набережной левый штурвал открывает ход, правый запирает.",5.)
