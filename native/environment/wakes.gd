extends RefCounted
## Contacts use metres relative to the canal hub and ages in seconds.
const LIMIT := 4
const LIFE := 2.2
var waves := PackedVector4Array()
var cursor := 0
var previous := Vector4.INF
var travelled := Vector4.ZERO
var live := false
var written := false
var hits := 0

func _init():
	waves.resize(LIMIT)

func clear(water: ShaderMaterial):
	previous = Vector4.INF
	travelled = Vector4.ZERO
	cursor = 0
	live = false
	waves.fill(Vector4.ZERO)
	if written: water.set_shader_parameter("surface_hits",waves)
	written = false

func hit(p: Vector2, weight: float):
	if absf(p.y)>9.95 or weight<.04: return
	waves[cursor] = Vector4(p.x,p.y,0.,minf(1.,weight))
	cursor = (cursor+1)%LIMIT
	live = true
	hits += 1

func update(city, p: Vector3, dt: float):
	var fleet: Vector4 = city.line.sky.last_boats
	var x := p.x-12000.
	for i in 4:
		var origin := (i-1)*100.+26.
		var delta := fleet[i]-previous[i]
		if absf(origin-x)>31. or absf(p.z)>33. or absf(delta)>1.5 or absf(fleet[i])>9.:
			travelled[i] = 0.
			continue
		travelled[i] += absf(delta)
		# Preserve residual metres and interpolate each actual crossing. A
		# short frame no longer steals distance from the following packet.
		while travelled[i]>=.83:
			travelled[i] -= .83
			var stern := fleet[i]-signf(delta)*(1.93+travelled[i])
			var speed := absf(delta)/maxf(dt,.001)
			hit(Vector2(origin+(-1.58 if hits%2 else 1.58),stern),.42+.46*smoothstep(.16,3.7,speed))
	previous = fleet
	if not live: return
	live = false
	for i in LIMIT:
		if waves[i].w<=0.: continue
		waves[i].z += dt
		if waves[i].z>LIFE: waves[i].w = 0.
		else: live = true
	city.canal.water.set_shader_parameter("surface_hits",waves)
	written = true
