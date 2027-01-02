extends RefCounted
## Wheel groups share one draw with their chassis. UV2 attributes are
## produced by tools/mobility/assemble.py. Offsets measured in source metres.
const Root="res://assets/transport/road/street/"
const Axles={
	"city":Vector4(-1.2502,1.2563,.329,.717),
	"tourer":Vector4(-1.4912,1.4428,.363,.946),
	"hatch":Vector4(-1.274,1.410,.348,.725),
	"taxi":Vector4(-1.774,1.143,.349,.785),
	"patrol":Vector4(-1.458,1.381,.381,.815),
	"shuttle":Vector4(-1.170,1.274,.3525,.759),
	"hybrid":Vector4(-1.419,1.400,.371,.815),
	"compact":Vector4(-1.173,1.317,.328,.699),
	"electric":Vector4(-1.618,1.386,.376,.833),
	"freight":Vector4(-1.459,1.206,.462,.930),
	"coach":Vector4(-3.015,2.615,.634,1.308),
	"quattro":Vector4(-1.515,1.386,.383,.796)
}
const Winter=["shuttle","tourer","city","compact","hatch","patrol","shuttle","tourer"]
const Exchange=["electric","taxi","quattro","hybrid","hatch","tourer","compact"]
var key: String
var near: Mesh
var far: Mesh
var finish:=ShaderMaterial.new()
var radius: float
var dimensions: Vector3
var rear: float
var track: float

# A GLB's PackedScene can expire as soon as its temporary root is freed.
# Share the imported, immutable mesh while any instance still uses it.
# Keep no ownership of a retired sector or its material overrides.
static var meshes: Dictionary = {}

static func mesh(id: String, tier: String) -> Mesh:
	var path:=Root+id+"/"+tier+".glb"
	if meshes.has(path):
		var existing:Mesh=meshes[path].get_ref()
		if existing: return existing
	var node: Node=load(path).instantiate()
	var skin:=node as MeshInstance3D
	if not skin: skin=node.find_children("*","MeshInstance3D",true,false)[0]
	var resource:=skin.mesh
	node.free()
	meshes[path]=weakref(resource)
	return resource

func _init(id: String, mobile: bool, paint: Color, length: float, flipped:=false):
	key=id
	near=mesh(id,"mobile" if mobile else "pc")
	far=mesh(id,"far")
	var box:=near.get_aabb()
	var scale:=minf(1.,length/box.size.z)
	dimensions=box.size*scale
	var wheels: Vector4=Axles[key]
	radius=wheels.z*scale
	rear=(wheels.y-box.get_center().z)*scale
	track=wheels.w*scale
	finish.shader=preload("street.gdshader")
	finish.set_shader_parameter("liner",load(Root+"liner.png"))
	finish.set_shader_parameter("grain",load(Root+"liner_gl.png"))
	finish.set_shader_parameter("orm",load(Root+"liner_orm.png"))
	finish.set_shader_parameter("paint",paint)
	finish.set_shader_parameter("wheel",wheels)
	finish.set_shader_parameter("fit",Vector4(scale,box.get_center().z,-1. if flipped else 1.,dimensions.z*.5))

func mount(node: MeshInstance3D, close: bool):
	node.mesh=near if close else far
	node.set_surface_override_material(0,finish)
	node.custom_aabb=AABB(Vector3(-dimensions.x*.5,0,-dimensions.z*.5),dimensions).grow(.12)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func advance(actor: MeshInstance3D, proxy: MeshInstance3D, close: bool, motion: Vector4, angle: float, clock: float, light: float):
	actor.visible=close
	proxy.visible=not close
	finish.set_shader_parameter("braking",float(motion.w>0.))
	finish.set_shader_parameter("lamps",light)
	if close:
		var corner:=angle>0. and angle!=PI
		finish.set_shader_parameter("turn",float(corner and fposmod(clock,.78)<.395))
		finish.set_shader_parameter("wheel_angle",.416 if corner else 0.)
		finish.set_shader_parameter("roll",fposmod(motion.z/radius,TAU))
