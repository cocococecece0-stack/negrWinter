extends Node3D
## Original winter expedition gloves and sleeves; camera-local motion.
## Gameplay raycasts remain on the actual camera, never on the hand rig.
var response := preload("res://native/living/people_v4/reach.gd").new()
var arms: Array[Node3D] = []
var base_positions: Array[Vector3] = []
var coat := StandardMaterial3D.new()
var cuff := StandardMaterial3D.new()
var grips: Array[ShaderMaterial] = []
var curl := Vector2(.28,.28)
var fall_speed := 0.
var lift := 0.
var pads := StandardMaterial3D.new()
var metal := StandardMaterial3D.new()
var indicator := StandardMaterial3D.new()
var index_curl := Vector2(.28,.28)
var clock := 0.0
var stride_phase := 0.0
var motion_blend := 0.0
var sprint_blend := 0.0
var air_blend := 0.0
var landing := 0.0
var was_grounded := false
var sway := Vector2.ZERO
var action := ""
var action_time := 0.0
var gestures := Vector2.ZERO
const ACTION_LENGTH := {"interact": .58, "break": .48, "rewind": .86}

func _ready() -> void:
	_material(coat, Color("3d4b51"), .90)
	_material(cuff, Color("252e34"), .95)
	_material(pads, Color("20282d"), .92)
	_material(metal, Color("5c6870"), .46, .55)
	_material(indicator, Color("69bdc7"), .38)
	indicator.emission_enabled = true
	indicator.emission = Color("438d9c")
	indicator.emission_energy_multiplier = .45
	# Use the expedition jacket UVs and open seams at the wrist.
	coat.albedo_color = Color("c3d2de")
	coat.albedo_texture = preload("res://assets/human_v3/maps/look0.jpg")
	coat.normal_texture = preload("res://assets/human_v3/maps/look0_gl.jpg")
	coat.normal_enabled = true
	coat.normal_scale = 1.
	coat.ao_enabled = true
	coat.ao_texture = preload("res://assets/human_v3/maps/look0_orm.jpg")
	coat.roughness_texture = coat.ao_texture
	coat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	coat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var profile := "mobile" if preload("res://native/morozov_visual_profile.gd").mobile() else "pc"
	var gloves: Node = load("res://assets/human_v3/"+profile+"/palms.glb").instantiate()
	for side in [-1, 1]:
		var arm := Node3D.new()
		arm.name = "LeftGlove" if side < 0 else "RightGlove"
		var base := Vector3(side * .29, -.285, -.42)
		arm.position = base
		arm.rotation.y = side * .16
		add_child(arm)
		arms.append(arm)
		base_positions.append(base)
		var sleeve: MeshInstance3D = gloves.find_child("SleeveLeft" if side<0 else "SleeveRight",true,false)
		_piece(arm,sleeve.mesh,coat,Vector3.ZERO)
		_build_arm(arm, float(side))
		var glove := ShaderMaterial.new()
		glove.shader = preload("res://native/living/grip.gdshader")
		glove.set_shader_parameter("side",float(side))
		glove.set_shader_parameter("weave",load("res://assets/human_v3/maps/trim.jpg"))
		glove.set_shader_parameter("fibres",preload("res://assets/human_v3/maps/trim_gl.jpg"))
		glove.set_shader_parameter("orm",load("res://assets/human_v3/maps/trim_orm.jpg"))
		grips.append(glove)
		var source: MeshInstance3D = gloves.find_child("Left" if side<0 else "Right",true,false)
		_piece(arm,source.mesh,glove,Vector3.ZERO)
		_bake_arm(arm)
	gloves.free()
	if get_parent() is Camera3D: call_deferred("_bind_contacts")

func _bind_contacts():
	if is_inside_tree(): response.bind(get_parent())

func _exit_tree():
	response.release()

func _material(mat: StandardMaterial3D, color: Color, roughness: float, metallic := 0.0) -> void:
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic

func _piece(parent: Node3D, shape: Mesh, mat: Material, pos: Vector3, scale_value := Vector3.ONE) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.material_override = mat
	part.position = pos
	part.scale = scale_value
	parent.add_child(part)
	return part

func _rod(parent: Node3D, a: Vector3, b: Vector3, radius_a: float, radius_b: float, mat: Material) -> void:
	var shape := CylinderMesh.new()
	shape.bottom_radius = radius_a
	shape.top_radius = radius_b
	shape.height = a.distance_to(b)
	shape.radial_segments = 12
	shape.rings = 1
	var part := _piece(parent, shape, mat, (a + b) * .5)
	part.quaternion = Quaternion(Vector3.UP, (b - a).normalized())

func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	_piece(parent, shape, mat, pos)

func _build_arm(parent: Node3D, side: float) -> void:
	# Knit gasket and watch remain on the wrist pivot during a reach.
	_rod(parent, Vector3(0, 0, .004), Vector3(0, 0, -.073), .062, .052, cuff)
	# Compact wrist instrument, a visual cue for the rewind interaction.
	if side > 0:
		_box(parent, Vector3(0, .052, -.019), Vector3(.071, .021, .065), pads)
		_box(parent, Vector3(0, .065, -.019), Vector3(.055, .006, .044), metal)
		_box(parent, Vector3(0, .069, -.022), Vector3(.042, .003, .025), indicator)

func _bake_arm(parent: Node3D) -> void:
	# Merge accessories by material into a single mesh on each animated pivot.
	var groups := {}
	for child in parent.get_children():
		var mat: Material = child.material_override
		if not groups.has(mat):
			groups[mat] = []
		groups[mat].append(child)
	var mesh := ArrayMesh.new()
	for mat in groups:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for child in groups[mat]:
			surface.append_from(child.mesh, 0, child.transform)
		surface.set_material(mat)
		surface.commit(mesh)
		for child in groups[mat]:
			parent.remove_child(child)
			child.free()
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)

func look_impulse(relative: Vector2) -> void:
	sway += relative * .0015
	sway = sway.clamp(Vector2(-.17, -.13), Vector2(.17, .13))

func play_action(kind: String) -> void:
	if ACTION_LENGTH.has(kind):
		action = kind
		action_time = 0.0

var clearance:=4.5
var stow:=0.
func update_pose(delta: float, velocity: Vector3, grounded: bool, sprinting: bool) -> void:
	var dt := clampf(delta, 0.0, .1)
	# Reach shortens before the glove would cross a door or instrument.
	var near:=1.-smoothstep(.43,.97,clearance)
	stow=maxf(near,move_toward(stow,near,dt*4.8))
	clock += dt
	var speed := Vector2(velocity.x, velocity.z).length()
	var ease := 1.0 - exp(-10.0 * dt)
	motion_blend = lerpf(motion_blend, clampf(speed / 5.0, 0.0, 1.0), ease)
	sprint_blend = lerpf(sprint_blend, float(sprinting) * motion_blend, ease)
	air_blend = lerpf(air_blend, float(not grounded), ease)
	if grounded and not was_grounded:
		landing = air_blend*smoothstep(1.2,7.,fall_speed)
	fall_speed = maxf(0.,-velocity.y)
	lift = lerpf(lift,clampf(velocity.y*.007,-.036,.036),ease)
	was_grounded = grounded
	landing *= exp(-9.0 * dt)
	sway = sway.lerp(Vector2.ZERO, ease)
	stride_phase = fposmod(stride_phase + dt * speed * 2.15 * (1.-air_blend), TAU)
	var reach := 0.0
	if not action.is_empty():
		action_time += dt
		var progress := clampf(action_time / float(ACTION_LENGTH[action]), 0.0, 1.0)
		reach = sin(PI * progress)
		if progress >= 1.0:
			action = ""
	response.advance(dt,self)
	for i in arms.size():
		var side := float(2 * i - 1)
		var phase := stride_phase + float(i) * PI
		# Preserve the current reach when one interaction interrupts another.
		# 7/s follows the fastest authored arc (PI / .48) without snapping.
		var target := reach if i == 1 or action == "rewind" else 0.0
		gestures[i] = move_toward(gestures[i], target, 7. * dt)
		var gesture := gestures[i]*(1.-stow*.94)
		var arm := arms[i]
		var hand := .27+.39*sprint_blend+.1*motion_blend-.134*air_blend
		var finger := hand
		match action:
			"interact":
				# Oppose thumb and index while the other fingers stay curled.
				hand = lerpf(hand,.62,gesture)
				finger = lerpf(finger,.045,gesture)
			"rewind":
				hand = lerpf(hand,.17 if i==0 else .38,gesture)
				finger = lerpf(finger,.06 if i==0 else .29,gesture)
			"break":
				hand = lerpf(hand,.97,gesture)
				finger = lerpf(finger,.86,gesture)
		index_curl[i] = lerpf(index_curl[i],finger,1.-exp(-15.*dt))
		grips[i].set_shader_parameter("index_grip",index_curl[i])
		curl[i] = lerpf(curl[i],hand,ease)
		grips[i].set_shader_parameter("grip",curl[i])
		arm.position = base_positions[i] + Vector3(
			side * sin(phase) * .016 * motion_blend - sway.x * .12 - side * gesture * .11,
			sin(clock * 2.1) * .004 + cos(phase) * .020 * motion_blend - lift - landing * .035 + gesture * .18,
			sin(phase) * .039 * motion_blend + sprint_blend * .045 + air_blend * .025 - gesture * .16)
		arm.rotation = Vector3(
			.04 + sin(phase) * .16 * motion_blend - sprint_blend * .14 - gesture * .33 + sway.y,
			side * .16 + sway.x + side * gesture * .12,
			side * (.06 + .09 * sprint_blend) + sway.x * .4)
		response.brace(arm,i,gesture)
		arm.position.y-=.091*(1.-gesture)+.145*stow
		arm.position.z+=.255*stow
	indicator.emission_energy_multiplier = .45 + (2.2 * reach if action == "rewind" else 0.0)
