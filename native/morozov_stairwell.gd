extends Node3D
## Traversable stairwell blockout: two flights and landing per floor.
## Shared step and rail meshes, independent collision ramps.
@export var floors := 5
@export var floor_height := 2.9
var step_count := 0
var ramp_count := 0
var detail := preload("res://native/morozov_instancing.gd").new()
var concrete := StandardMaterial3D.new()
var metal := StandardMaterial3D.new()

func _ready() -> void:
	concrete.albedo_color = Color(0.44, 0.46, 0.47)
	concrete.roughness = 0.96
	metal.albedo_color = Color(0.24, 0.27, 0.29)
	preload("res://native/morozov_surface_detail.gd").apply(concrete,"concrete")
	metal.metallic = .52
	metal.roughness = .36
	_build()
	detail.build(self)
	preload("res://native/morozov_courtyard.gd").stair(self)

func _solid(position: Vector3, size: Vector3, material: Material, collidable := true) -> void:
	detail.box(material,position,size)
	if not collidable: return
	var body := StaticBody3D.new()
	body.position = position
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	add_child(body)

func _ramp(start: Vector3, finish: Vector3, width: float) -> void:
	var delta := finish - start
	var body := StaticBody3D.new()
	# Start and finish describe the walkable face. Offset the slab along
	# its normal so neither end forms a raised lip above the landing.
	var up := Vector3(0, absf(delta.z), -delta.y * signf(delta.z)).normalized()
	body.position = (start + finish) * .5 - up * .11
	body.rotation.x = -atan2(delta.y, delta.z)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 0.22, delta.length())
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	ramp_count += 1

func _build() -> void:
	# The test building sits at z=0; place stairwell behind its rear face.
	_solid(Vector3(0, -0.15, 5.1), Vector3(4.8, 0.3, 7.4), concrete)
	for floor_index in floors:
		var base_y := float(floor_index) * floor_height
		_solid(Vector3(0, base_y + 0.06, 2.5), Vector3(4.8, 0.14, 1.4), concrete)
		if floor_index == floors - 1:
			break
		var half := floor_height * 0.5
		_solid(Vector3(0, base_y + half, 7.2), Vector3(4.8, 0.16, 1.4), concrete)
		# Continuous slope colliders permit walking; visible steps dress the ramps.
		_ramp(Vector3(-1.1, base_y + 0.13, 3.2), Vector3(-1.1, base_y + half + 0.08, 6.5), 1.9)
		_ramp(Vector3(1.1, base_y + half + 0.08, 6.5), Vector3(1.1, base_y + floor_height + 0.13, 3.2), 1.9)
		# First flight goes toward +Z, second goes back toward -Z.
		for i in 9:
			var fraction := (float(i) + 0.5) / 9.0
			var y := base_y + fraction * half
			_solid(Vector3(-1.1, y, 3.3 + fraction * 3.5), Vector3(1.9, 0.17, 0.43), concrete, false)
			step_count += 1
			var y2 := base_y + half + fraction * half
			_solid(Vector3(1.1, y2, 6.8 - fraction * 3.5), Vector3(1.9, 0.17, 0.43), concrete, false)
			step_count += 1
		# Simple railing along the two flights.
		for i in 6:
			var t := float(i) / 5.0
			_solid(Vector3(-2.1, base_y + t * half + 0.55, 3.3 + t * 3.5), Vector3(0.07, 1.1, 0.07), metal)
			_solid(Vector3(2.1, base_y + half + t * half + 0.55, 6.8 - t * 3.5), Vector3(0.07, 1.1, 0.07), metal)
		for side in [-1,1]:
			var angle: float = side*atan2(half,3.5)
			var y: float = base_y+half+(half*.5*side)+1.08
			detail.box(metal,Vector3(2.1*side,y,5.05),Vector3(.096,.09,Vector2(half,3.5).length()+.08),null,Basis(Vector3.RIGHT,angle))
