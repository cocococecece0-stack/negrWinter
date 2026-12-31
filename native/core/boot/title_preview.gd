extends Node3D
## A small scenic set, composed from the shipped native assets. It has no
## gameplay, physics bodies, world state, audio, streamers or save references.
var cam:Camera3D
var sky:ShaderMaterial
var lantern:OmniLight3D
var snow:GPUParticles3D
var beam:MeshInstance3D
var elapsed:=0.
var art:=true
var rng:=RandomNumberGenerator.new()
var terrain:ShaderMaterial
var rough:=FastNoiseLite.new()

func _ready():
    rng.seed=74319
    rough.seed=7521
    rough.frequency=.018
    rough.fractal_octaves=4
    var en:=WorldEnvironment.new()
    var e:=Environment.new()
    e.background_mode=Environment.BG_COLOR
    e.background_color=Color("20324d")
    e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color=Color("748bab")
    e.ambient_light_energy=.54
    e.tonemap_mode=Environment.TONE_MAPPER_ACES
    e.tonemap_exposure=.94
    e.fog_enabled=true
    e.fog_density=.003
    e.fog_light_color=Color("53677b")
    en.environment=e
    add_child(en)
    var moon:=DirectionalLight3D.new()
    moon.rotation_degrees=Vector3(-36,-38,0)
    moon.light_color=Color("a8c7e4")
    moon.light_energy=.88
    moon.shadow_enabled=true
    moon.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    moon.directional_shadow_max_distance=36.
    add_child(moon)
    var key:=OmniLight3D.new()
    key.position=Vector3(2.2,3.1,4.7)
    key.light_color=Color("f9cc9b")
    key.light_energy=.52
    key.omni_range=9.
    add_child(key)
    cam=Camera3D.new()
    cam.position=Vector3(-.8,2.35,7.8)
    cam.rotation_degrees=Vector3(-4.6,-2.6,0.)
    cam.fov=61.
    cam.near=.08
    cam.far=1000.
    add_child(cam)
    cam.make_current()
    build_sky()
    terrain=ShaderMaterial.new()
    terrain.shader=load("res://native/core/boot/title_ground.gdshader")
    terrain.set_shader_parameter("snow",load("res://assets/north/snow_02_diff.jpg"))
    terrain.set_shader_parameter("grit",load("res://assets/country/biomes/dark_rock_02_Diffuse.jpg"))
    terrain.set_shader_parameter("grit_normal",load("res://assets/country/biomes/dark_rock_02_nor_gl.jpg"))
    ground(Rect2(-30,-30,60,62),72,0)
    ground(Rect2(-105,-145,160,125),64,1)
    ground(Rect2(-340,-720,680,570),84,2)
    var water:=PlaneMesh.new()
    water.size=Vector2(1200,1200)
    var wm:=ShaderMaterial.new()
    wm.shader=load("res://native/core/boot/title_water.gdshader")
    water.material=wm
    piece(water,Vector3(0,-9.8,-240))
    var light_at=Vector3(-27.,height(-27.,-92.,1),-92.)
    model("res://assets/country/beacon.glb",light_at,0.,.76)
    lantern=OmniLight3D.new()
    lantern.position=light_at+Vector3.UP*21.9
    lantern.light_color=Color("ffd597")
    lantern.light_energy=2.4
    lantern.omni_range=13.
    add_child(lantern)
    var crown:=SphereMesh.new()
    crown.radius=.62
    crown.height=1.24
    crown.radial_segments=12
    crown.rings=6
    crown.material=lit(Color("ffd7a0"),2.6)
    piece(crown,lantern.position)
    # Glints in the coastal village are meshes, not thousands of lights.
    distant_houses()
    grove()
    rocks()
    var car:=model("res://assets/vehicles/hero_v4/saloon/mobile.glb",Vector3(3.65,.12,-2.85),.87)
    for name in ["Tail","LightL","LightR"]:
        var lamp:=car.get_node_or_null(name) as MeshInstance3D
        if lamp and name=="Tail": lamp.material_override=lit(Color("a43726"),1.35)
    var hero:=Node3D.new()
    hero.position=Vector3(.9,.055,-2.23)
    hero.rotation.y=.10
    add_child(hero)
    for name in ["courier","lower","hair","hands"]:
        var part_path:String="res://assets/characters/hero_v4/mobile/"+name+".glb"
        if ResourceLoader.exists(part_path): hero.add_child(load(part_path).instantiate())
    for name in ["pack0","scarf0"]:
        var part_path:String="res://assets/skins/v4/mobile/"+name+".glb"
        if ResourceLoader.exists(part_path):hero.add_child(load(part_path).instantiate())
    flakes()

func height(x:float,z:float,section:int)->float:
    var n:=rough.get_noise_2d(x,z)
    if section==0:
        var lip=-7.0+.68*sin(x*.23)+.42*n
        var solid=smoothstep(lip-12.,lip+1.4,z)
        return lerpf(-14.,.04+.24*n+.21*absf(x*.025),solid)+.45*solid*smoothstep(4.8,26.,absf(x))
    if section==1:
        var hill=exp(-pow((x+27.)/26.,2.)-pow((z+91.)/20.,2.))
        var left=exp(-pow((x+75.)/40.,2.)-pow((z+42.)/72.,2.))
        return -18.+27.*hill+25.*left+6.*n
    var coastal=exp(-pow((z+360.)/195.,2.))
    var hill=18.+76.*pow(absf(rough.get_noise_2d(x*.47,z*.47)),.62)
    return -18.+coastal*hill+18.*n

func ground(box:Rect2,count:int,section:int):
    var st:=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var step:=box.size/float(count)
    for z in count:
        for x in count:
            var a:=box.position+Vector2(x,z)*step
            var b:=a+Vector2(step.x,0)
            var c:=a+step
            var d:=a+Vector2(0,step.y)
            for p in [a,b,c,a,c,d]:
                st.add_vertex(Vector3(p.x,height(p.x,p.y,section),p.y))
    st.generate_normals()
    st.set_material(terrain)
    var mesh:=st.commit()
    mesh.surface_set_material(0,terrain)
    piece(mesh,Vector3.ZERO)

func piece(mesh:Mesh,pos:Vector3)->MeshInstance3D:
    var item:=MeshInstance3D.new()
    item.mesh=mesh
    item.position=pos
    add_child(item)
    return item

func model(path:String,pos:Vector3,yaw:float,scale_factor:=1.)->Node3D:
    var item:=load(path).instantiate() as Node3D
    add_child(item)
    item.position=pos
    item.rotation.y=yaw
    item.scale=Vector3.ONE*scale_factor
    return item

func lit(tone:Color,energy:float)->StandardMaterial3D:
    var m:=StandardMaterial3D.new()
    m.albedo_color=tone
    m.emission_enabled=true
    m.emission=tone
    m.emission_energy_multiplier=energy
    m.roughness=.55
    return m

func distant_houses():
    var body:=BoxMesh.new()
    body.size=Vector3(4.,3.,5.)
    var dark:=StandardMaterial3D.new()
    dark.albedo_color=Color("354451")
    dark.roughness=.9
    body.material=dark
    var panes:=BoxMesh.new()
    panes.size=Vector3(.64,.54,.11)
    panes.material=lit(Color("ffbe74"),.94)
    var bodies:Array[Transform3D]=[]
    var lights:Array[Transform3D]=[]
    for i in 80:
        var x:=rng.randf_range(22.,235.)
        var z:=rng.randf_range(-420.,-313.)
        var y:=height(x,z,2)
        if y< -8.:continue
        bodies.append(Transform3D(Basis.IDENTITY,Vector3(x,y+1.5,z)))
        for j in [-1.,1.]:
            lights.append(Transform3D(Basis.IDENTITY,Vector3(x+j,y+1.7,z+2.55)))
    batch(body,bodies)
    batch(panes,lights)

func batch(mesh:Mesh,data:Array[Transform3D]):
    if data.is_empty():return
    var mm:=MultiMesh.new()
    mm.transform_format=MultiMesh.TRANSFORM_3D
    mm.mesh=mesh
    mm.instance_count=data.size()
    for i in data.size():mm.set_instance_transform(i,data[i])
    var inst:=MultiMeshInstance3D.new()
    inst.multimesh=mm
    inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(inst)

func grove():
    var source:Node=load("res://assets/environment/silver_fir_1_far.glb").instantiate()
    var node:MeshInstance3D=source.find_children("*","MeshInstance3D",true,false)[0]
    var mesh:Mesh=node.mesh
    source.free()
    var data:Array[Transform3D]=[]
    for i in 150:
        var x:=rng.randf_range(-82.,-8.)
        var z:=rng.randf_range(-136.,-27.)
        if Vector2(x+27.,z+92.).length()<13.: continue
        var y:=height(x,z,1)
        if y< -9.:continue
        var s:=rng.randf_range(.45,1.1)
        data.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0.,TAU)).scaled(Vector3.ONE*s),Vector3(x,y,z)))
    batch(mesh,data)
    for p in [Vector2(12.,-4.5),Vector2(15.,-9.),Vector2(-14.,-4.)]:
        model("res://assets/environment/silver_fir_0_near.glb",Vector3(p.x,height(p.x,p.y,0),p.y),rng.randf_range(0.,TAU),rng.randf_range(.65,.91))

func rocks():
    for i in 19:
        var x:=rng.randf_range(-19.,18.)
        var z:=rng.randf_range(-6.,-11.)
        var y:=height(x,z,0)
        model("res://assets/country/field/erratic.glb",Vector3(x,y,z),rng.randf_range(0.,TAU),rng.randf_range(.25,1.25))

func build_sky():
    var noise:=FastNoiseLite.new()
    noise.seed=5841
    noise.frequency=.02
    var map:=noise.get_seamless_image(128,128)
    map.generate_mipmaps()
    sky=ShaderMaterial.new()
    sky.shader=load("res://native/rendering/wave4/sky/horizon.gdshader")
    sky.set_shader_parameter("detail",ImageTexture.create_from_image(map))
    sky.set_shader_parameter("apex",Color("24446c"))
    sky.set_shader_parameter("rim",Color("8594ad"))
    sky.set_shader_parameter("sun",Vector3(-.65,-.10,-.75).normalized())
    sky.set_shader_parameter("weather",Vector4(.32,.79,.32,.28))
    sky.set_shader_parameter("rare",Vector4(.93,0.,.3,0.))
    sky.set_shader_parameter("cirrus",.31)
    sky.set_shader_parameter("star_gain",.63)
    var dome:=SphereMesh.new()
    dome.radial_segments=32
    dome.rings=16
    dome.material=sky
    var cover:=piece(dome,Vector3.ZERO)
    cover.custom_aabb=AABB(Vector3(-2000,-2000,-2000),Vector3(4000,4000,4000))
    cover.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func flakes():
    snow=GPUParticles3D.new()
    snow.amount=92
    snow.lifetime=5.
    snow.position=Vector3(0.,4.,-1.)
    snow.visibility_aabb=AABB(Vector3(-9,-9,-9),Vector3(18,18,18))
    var p:=ParticleProcessMaterial.new()
    p.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
    p.emission_box_extents=Vector3(7.,3.,6.)
    p.direction=Vector3(.23,-1.,-.14).normalized()
    p.spread=14.
    p.initial_velocity_min=.54
    p.initial_velocity_max=1.05
    p.gravity=Vector3.ZERO
    p.scale_min=.55
    p.scale_max=1.1
    snow.process_material=p
    var quad:=QuadMesh.new()
    quad.size=Vector2(.026,.026)
    var mat:=StandardMaterial3D.new()
    mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
    mat.albedo_color=Color("b1c4d9")
    quad.material=mat
    snow.draw_pass_1=quad
    snow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(snow)

func _process(dt):
    elapsed+=dt
    if is_instance_valid(sky):sky.set_shader_parameter("moment",elapsed)
    if is_instance_valid(lantern):lantern.light_energy=1.55+.75*(.5+.5*cos(elapsed*.79))
