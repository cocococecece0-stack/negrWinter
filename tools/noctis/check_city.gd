extends "res://native/tests/test_noctis_architecture.gd"
## Reuse the collision snapshots and three visits. Never capture frame data.
const Profile = preload("res://native/morozov_visual_profile.gd")

func _count(night: Node3D, pattern: String) -> int:
	var count := 0
	for node in night.find_children(pattern,"MultiMeshInstance3D",true,false):
		count += node.multimesh.instance_count
		assert(node.get_node("Near").visibility_parent==NodePath(".."))
	return count

func _verify(night, state: int) -> bool:
	if not super._verify(night,state): return false
	var atmosphere: Environment = night.city.scene.weather_environment.environment
	assert(atmosphere.tonemap_mode==Environment.TONE_MAPPER_AGX)
	assert(atmosphere.fog_mode==Environment.FOG_MODE_DEPTH and atmosphere.fog_depth_begin==24.)
	assert(atmosphere.sky.sky_material.sky_cover.resource_path.ends_with("overcast.jpg"))
	assert(night.spill.slots.size()==(3 if Profile.mobile() else 6))
	assert(night.find_children("*","ReflectionProbe",true,false).is_empty())
	for light in night.spill.slots: assert(not light.shadow_enabled)
	for key in ["CastStandards","GuildLights"]: assert(_count(night,key)==30)
	for key in ["Wicker","Casks","Samples"]: assert(_count(night,key)==18)
	assert(_count(night,"Cressets")==42 and _count(night,"Sconces")==12)
	assert(_count(night,"Pendants")==27 and _count(night,"NaveLights")==18)
	assert(_count(night,"Apples")+_count(night,"Pomegranates")==144)
	assert(_count(night,"Sacks")==36 and _count(night,"Cases")==24)
	assert(_count(night,"Planes")==21 and _count(night,"Registers")==9)
	if state:
		assert(_count(night,"Watchfires")==20)
		assert(night.tower.stacks.get_node("Bindings").multimesh.instance_count==6)
		assert(night.tower.bell.has_node("Bourdon") and night.tower.clapper.has_node("Tongue"))
		assert(night.tower.lift.has_node("Carriage") and night.tower.orbits.has_node("Epicycle"))
	print("PASS: Noctis night, lighting budget and instanced inventory state ",state)
	return true
