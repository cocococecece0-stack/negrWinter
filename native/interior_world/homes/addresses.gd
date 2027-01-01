extends RefCounted
## Fixed city chart metres, not Geo.world(). No coordinates are accepted from disk.
## The sitting room at flat01 and its upstairs bedroom share one identity.
const HOUSES={
	"morozov/flat01":"panel","home/panel":"panel","home/depot":"depot",
	"home/studio":"studio","home/bay":"bay","home/canal":"canal",
	"home/workshop":"workshop","home/cell":"cell","home/attic":"attic"
}
const DOORS={
	"morozov/flat01":"panel","morozov/workshop":"depot","aurelia/1":"studio",
	"aurelia/3":"bay","xinhai/1":"canal","xinhai/0":"workshop","noctis/0":"cell","noctis/2":"attic"
}
const BOOK=preload("res://native/living_v4/home.gd")
const SLOT="interior_visit_v1"
# Fixture-local wall contact and centre of the upstairs floor, then view yaw.
# The two port residences occupy the water side of the landing, not the
# high-rise behind the ferry office. Positive local Z points back into the room.
const FLATS={
	# Both wings share the weather hood in north.gd (top at 8.247 m).
	# Keep the full 198 mm slab and 75 mm of clearance on entry and reload.
	"panel":[Vector3(1.622,0,-.50),Vector3(-15,8.52,-4),PI],
	"depot":[Vector3(-2.54,0,-.50),Vector3(15,8.52,5),0.],
	"studio":[Vector3(-2.79,0,-.99),Vector3(8371,22.22,30),PI],
	"bay":[Vector3(2.87,0,-.49),Vector3(8371,50.62,429),PI],
	"canal":[Vector3(3.06,0,-.78),Vector3(12026,10.4,19.82),0.],
	"workshop":[Vector3(-3.02,0,-.78),Vector3(11926,10.4,-19.82),PI],
	"cell":[Vector3(2.23,0,-.78),Vector3(16000,12.6,89),0.],
	"attic":[Vector3(2.23,0,-.78),Vector3(16200,15.4,89),0.]
}
# Interior point used only to rebind a saved address to its actual lobby.
const LANDINGS={
	"panel":Vector3(-13.5,.95,-2.9),"depot":Vector3(16.8,.95,6.1),
	"studio":Vector3(8368,.93,24.94),"bay":Vector3(8371,.93,436.27),
	"canal":Vector3(12028.4,.93,42.23),"workshop":Vector3(11928.4,.93,-42.23),
	"cell":Vector3(16003.9,.93,82.67),"attic":Vector3(16203.9,.93,82.67)
}

static func title(id:String)->String:
	return BOOK.NAMES[BOOK.ROOMS.find(id)]

static func city(id:String)->int:
	return BOOK.ROOMS.find(id)/2

static func floor_pose(id:String)->Transform3D:
	var row:Array=FLATS[id]
	return Transform3D(Basis(Vector3.UP,row[2]),row[1]).translated_local(Vector3(-2.5,0,-3.35))

static func entrance(id:String)->Vector3:
	return FLATS[id][0]

static func aimed(player,at:Vector3,radius:float,distance:=2.48)->bool:
	var ray:RayCast3D=player.ray
	var d:=at-ray.global_position
	if d.length_squared()>distance*distance or d.dot(ray.global_basis.z)>-.12: return false
	if d.cross(ray.global_basis.z).length_squared()>radius*radius: return false
	ray.force_raycast_update()
	return not ray.is_colliding() or ray.global_position.distance_to(ray.get_collision_point())+.115>=d.length()

static func clear_at(player,at:Vector3)->bool:
	var probe:=PhysicsShapeQueryParameters3D.new()
	var shape:=CapsuleShape3D.new()
	shape.radius=.39
	shape.height=1.81
	probe.shape=shape
	probe.transform=Transform3D(Basis.IDENTITY,at)
	probe.exclude=[player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty()
