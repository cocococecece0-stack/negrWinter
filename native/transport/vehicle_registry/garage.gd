extends RefCounted
## One resident chassis. Parked entries carry data only, never inventory contents,
## NodePaths or instance ids. All values round-trip through ConfigFile and JSON.
const Catalog=preload("../garage/catalog.gd")
const FIELD:="vehicle_fleet_v5"
var rows:Dictionary={}
var current:Dictionary={}
var active:=""
var distance_dirty:=0.

static func id(key:String)->String:
	return "garage."+key

func choose(key:String):
	active=id(key)
	if not rows.has(active):
		rows[active]={"km":0.,"fuel":1.,"salt":0.,"dirt":0.,"strapped":false,"charm":false,
			"parked":false,"view":false,"x":0.,"y":0.,"z":0.,"yaw":0.}
	current=rows[active]

func load_book(book:Variant,default_key:String)->String:
	rows={}
	choose(default_key)
	if not book is Dictionary or book.get("version")!=1 or not book.get("rows") is Dictionary: return default_key
	var selected:=default_key
	for model in Catalog.Fleet:
		var key:String=model.key
		var item=book.rows.get(id(key))
		if not item is Dictionary: continue
		choose(key)
		if book.get("active")==active: selected=key
		for tag in ["strapped","charm","view"]: current[tag]=item.get(tag)==true
		for tag in ["km","fuel","salt","dirt"]:
			var value=item.get(tag)
			if typeof(value) in [TYPE_FLOAT,TYPE_INT] and is_finite(value):
				current[tag]=clampf(value,0.,1.e8 if tag=="km" else 1.)
		var valid:bool=item.get("parked")==true
		for tag in ["x","y","z","yaw"]:
			var value=item.get(tag)
			if typeof(value) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(value) or absf(value)>20000.:
				valid=false
				break
			current[tag]=float(value)
		current.parked=valid
	choose(selected)
	return selected

func mark(car,at:Vector3):
	if id(car.spec.key)!=active: choose(car.spec.key)
	current.x=at.x
	current.y=at.y
	current.z=at.z
	current.yaw=wrapf(car.heading,-PI,PI)
	current.parked=true
	current.view=car.cockpit if car.occupied else car.preferred_view
	current.strapped=car.strapped

func record()->Dictionary:
	return {"version":1,"active":active,"rows":rows}

func advance(car,metres:float,dt:float):
	if id(car.spec.key)!=active: choose(car.spec.key)
	if metres<0. or metres>dt*80.+.065: return
	current.km+=metres*.001
	current.fuel=maxf(0.,current.fuel-metres*(.000019+.000009*absf(car.handling.pedal)))
	var road:int=car.road_contact
	var winter:bool=road in [car.Handling.Road.SNOW,car.Handling.Road.ICE]
	current.dirt=clampf(current.dirt+metres*(.00031 if winter else .00015 if car.damp else .00004)-(.00025*dt if car.damp else 0.),0.,1.)
	current.salt=clampf(current.salt+metres*(.00035 if winter else -.00016 if car.damp else 0.),0.,1.)
	distance_dirty+=metres
	if distance_dirty>=6.:
		distance_dirty=0.
		finish(car)

func finish(car):
	var paint:=Color(Catalog.Paint[Catalog.lookup(car.spec.key)])
	car.paint.albedo_color=paint
	car.coach.body_finish.set_shader_parameter("enamel",paint)
	var deposits:=Vector2(float(current.dirt),float(current.salt))
	car.coach.body_finish.set_shader_parameter("residue",deposits)
	car.coach.screen.set_shader_parameter("deposits",deposits)
	car.coach.body_finish.set_shader_parameter("rain",1. if car.damp else 0.)
	car.paint.clearcoat=lerpf(.12,.035,maxf(current.dirt,current.salt))
	car.paint.roughness=(.193 if car.damp else .245)+.24*current.dirt+.09*current.salt

func service(car,request:String)->bool:
	if car.occupied or car.swinging or car.coach.extended() or absf(car.velocity)>.01: return false
	match request:
		"wash":
			current.dirt=0.
			current.salt=0.
		"refill": current.fuel=1.
		"hang": current.charm=true
		"remove": current.charm=false
		_: return false
	finish(car)
	return true
