extends RefCounted
## The original door adapter already defers its moving slab. For a whole
## structural bay defer the transaction itself, including dependent floors.
static func fits(scene, delta: Dictionary) -> bool:
	var player = scene.player
	var journey = scene.districts.journey
	if scene.transit.opened or (journey and journey.is_physics_processing()):
		if player.life: player.life.notify("Завершите переход перед Откатом")
		return false
	for id in delta:
		var section = scene.structure.nodes.get(id)
		if not section or delta[id].get("destroyed",false) or section.get_collision_layer_value(1): continue
		if section.global_position.distance_squared_to(player.global_position)>17.: continue
		for part in section.get_children():
			if not part is CollisionShape3D or not part.shape is BoxShape3D or part.disabled: continue
			# Capsule = 1.04 m line segment swept by a .38 m sphere.
			var gap: Vector3 = part.to_local(player.global_position).abs()-part.shape.size*.5
			gap.y -= .52
			if gap.max(Vector3.ZERO).length_squared()<.379*.379:
				if player.life: player.life.notify("Отойдите от восстанавливаемой стены")
				return false
	return true
