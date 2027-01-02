extends Node3D
## A small scenic set, composed from the shipped native assets. It has no
## gameplay, physics bodies, world state, audio, streamers or save references.
var cam:Camera3D
var sky:ShaderMaterial
var lantern:OmniLight3D
var beacon_wash:Node3D
var snow:GPUParticles3D
var beam:MeshInstance3D
var elapsed:=0.
var art:=true
var rng:=RandomNumberGenerator.new()
var terrain:ShaderMaterial
var plates:Dictionary={}
var settlement_finish:ShaderMaterial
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
    key.position=Vector3(1.35,10.7,4.0)
    key.light_color=Color("f9cc9b")
    key.light_energy=1.15
    key.omni_range=13.
    add_child(key)
    cam=Camera3D.new()
    cam.position=Vector3(-.48,9.27,4.45)
    cam.rotation_degrees=Vector3(-7.4,-1.3,0.)
    cam.fov=58.
    cam.near=.08
    cam.far=1000.
    add_child(cam)
    cam.make_current()
    build_sky()
    terrain=ShaderMaterial.new()
    terrain.shader=load("res://native/core/boot/title_ground.gdshader")
    terrain.set_shader_parameter("snow",load("res://assets/north/snow_02_diff.jpg"))
    terrain.set_shader_parameter("grit",plates.color if plates else load("res://assets/country/biomes/dark_rock_02_Diffuse.jpg"))
    terrain.set_shader_parameter("grit_normal",plates.normal if plates else load("res://assets/country/biomes/dark_rock_02_nor_gl.jpg"))
    ground(Rect2(-30,-30,60,62),72,0)
    ground(Rect2(-105,-145,160,125),64,1)
    ground(Rect2(-340,-720,680,570),128,2)
    var water:=PlaneMesh.new()
    water.size=Vector2(1200,1200)
    var wm:=ShaderMaterial.new()
    wm.shader=load("res://native/core/boot/title_water.gdshader")
    water.material=wm
    piece(water,Vector3(0,-9.8,-240)).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var light_at=Vector3(-17.,height(-17.,-86.,1),-86.)
    var lighthouse:=model("res://assets/country/beacon.glb",light_at,0.,.67)
    var places=load("res://native/country/places.gd").new()
    places.plates()
    places.material.set_shader_parameter("beacon",2.8)
    settlement_finish=places.material
    for part in lighthouse.find_children("*","MeshInstance3D",true,false):part.material_override=places.material
    places.free()
    lantern=OmniLight3D.new()
    lantern.position=light_at+Vector3.UP*19.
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
    beacon_wash=Node3D.new()
    beacon_wash.position=lantern.position
    add_child(beacon_wash)
    var beam_mesh:=ImmediateMesh.new()
    beam_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
    beam_mesh.surface_set_color(Color(1.,.75,.45,.27))
    beam_mesh.surface_add_vertex(Vector3.ZERO)
    beam_mesh.surface_set_color(Color(1.,.75,.45,0.))
    beam_mesh.surface_add_vertex(Vector3(-5.8,0.,-48.))
    beam_mesh.surface_add_vertex(Vector3(5.8,0.,-48.))
    beam_mesh.surface_end()
    var beam_m:=StandardMaterial3D.new()
    beam_m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    beam_m.cull_mode=BaseMaterial3D.CULL_DISABLED
    beam_m.vertex_color_use_as_albedo=true
    beam_m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    var ray:=MeshInstance3D.new()
    ray.mesh=beam_mesh
    ray.material_override=beam_m
    ray.rotation.x=.045
    ray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    beacon_wash.add_child(ray)
    # Glints in the coastal village are meshes, not thousands of lights.
    distant_houses()
    grove()
    rocks()
    var car_at:=Vector3(2.43,height(2.43,-1.75,0),-1.75)
    var car:=model("res://assets/vehicles/hero_v4/saloon/mobile.glb",car_at,.87)
    fit_car(car)
    var hero:=load("res://assets/skins/v4/catalog.tres").courier("frost","mobile",{"pack":"pack0","scarf":"scarf0"}) as Node3D
    hero.position=Vector3(.53,height(.53,-1.46,0),-1.46)
    hero.rotation.y=.10
    add_child(hero)
    # Lower the arms using the authored shoulder axes, keep a relaxed pose.
    var skeleton:Skeleton3D=hero.find_children("*","Skeleton3D",true,false)[0]
    for side in ["l","r"]:
        var bone:int=skeleton.find_bone("arm_"+side)
        if bone>=0:skeleton.set_bone_pose_rotation(bone,Quaternion(Vector3(0,0,1),-.13 if side=="l" else .13))
    flakes()

func height(x:float,z:float,section:int)->float:
    var n:=rough.get_noise_2d(x,z)
    if section==0:
        var lip=-5.8+3.4*(1.-smoothstep(-4.,2.,x))+.68*sin(x*.23)+.42*n
        var solid=smoothstep(lip-8.,lip+1.4,z)
        return lerpf(-14.,7.+.24*n+.21*absf(x*.025),solid)+.45*solid*smoothstep(4.8,26.,absf(x))
    if section==1:
        var hill=exp(-pow((x+17.)/26.,2.)-pow((z+86.)/20.,2.))
        var left=exp(-pow((x+75.)/40.,2.)-pow((z+42.)/72.,2.))
        return -18.+27.*hill+25.*left+6.*n
    var coastal=exp(-pow((z+360.)/195.,2.))
    var hill=19.+54.*absf(sin(x*.012+sin(z*.006)))+35.*absf(rough.get_noise_2d(x*.14,z*.14))
    return -18.+coastal*hill+7.*n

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
    st.index()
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
    # Actual coastal compound models, batched rather than simplified cubes.
    # The window material and the gabled roofs come from the shipping map.
    var groups:Array=[]
    for key in ["keeper","fuel_shed"]:
        var src:Node=load("res://assets/country/"+key+".glb").instantiate()
        var part:MeshInstance3D=src.find_children("*","MeshInstance3D",true,false)[0]
        var mesh:Mesh=part.mesh.duplicate()
        for surface in mesh.get_surface_count():mesh.surface_set_material(surface,settlement_finish)
        src.free()
        groups.append(mesh)
    var records:Array[Transform3D]=[]
    var store:Array[Transform3D]=[]
    for i in 105:
        var x:=rng.randf_range(40.,240.)
        var z:=rng.randf_range(-230.,-165.)
        var y:=height(x,z,2)
        if y < -8. or y>12.:continue
        var s:=rng.randf_range(.55,.83)
        var place:=Transform3D(Basis(Vector3.UP,rng.randf_range(-.34,.34)).scaled(Vector3.ONE*s),Vector3(x,y,z))
        if i%3==0:store.append(place)
        else:records.append(place)
    batch(groups[0],records)
    batch(groups[1],store)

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
    var mesh:Mesh=node.mesh.duplicate()
    dress_fir(mesh)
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
        var tree:=model("res://assets/environment/silver_fir_0_near.glb",Vector3(p.x,height(p.x,p.y,0),p.y),rng.randf_range(0.,TAU),rng.randf_range(.65,.91))
        for limb in tree.find_children("*","MeshInstance3D",true,false):
            limb.mesh=limb.mesh.duplicate()
            dress_fir(limb.mesh)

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

func dress_fir(mesh:Mesh):
    var bark:=StandardMaterial3D.new()
    bark.albedo_texture=load("res://assets/environment/bark.jpg")
    bark.roughness=.92
    var leaf:=StandardMaterial3D.new()
    leaf.albedo_texture=load("res://assets/environment/fir_foliage.png")
    leaf.albedo_color=Color("809993")
    leaf.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
    leaf.alpha_scissor_threshold=.29
    leaf.roughness=.88
    leaf.cull_mode=BaseMaterial3D.CULL_DISABLED
    leaf.vertex_color_use_as_albedo=true
    if mesh.get_surface_count()>0:mesh.surface_set_material(0,bark)
    if mesh.get_surface_count()>1:mesh.surface_set_material(1,leaf)

func fit_car(car:Node3D):
    var enamel:=StandardMaterial3D.new()
    enamel.albedo_color=Color("253238")
    enamel.metallic=.43
    enamel.roughness=.36
    enamel.clearcoat_enabled=true
    enamel.clearcoat=.52
    for k in ["Coach","LeafL","LeafR"]:
        var part=car.get_node_or_null(k) as MeshInstance3D
        if part:part.material_override=enamel
    var rubber:=StandardMaterial3D.new()
    rubber.albedo_color=Color("151b21")
    rubber.roughness=.91
    var alloy:=StandardMaterial3D.new()
    alloy.albedo_color=Color("62717b")
    alloy.roughness=.36
    alloy.metallic=.9
    # Original Meridian S datums from fleet.json; reuse its actual tyre
    # and hub meshes at the documented four supports.
    for key in ["L","R"]:
        var tyre=car.get_node_or_null("Rim"+key) as MeshInstance3D
        var hub=car.get_node_or_null("Hub"+key) as MeshInstance3D
        if not tyre or not hub:continue
        var sign_x:float=-1. if key=="L" else 1.
        for z in [-1.472,1.385]:
            for part in [tyre,hub]:
                var wheel:=MeshInstance3D.new()
                wheel.mesh=part.mesh
                wheel.position=Vector3(sign_x*.7974,.3558,z)
                wheel.material_override=rubber if part==tyre else alloy
                car.add_child(wheel)
        tyre.hide()
        hub.hide()
    var loose=car.get_node_or_null("Steer")
    if loose:loose.hide()
    var tail=car.get_node_or_null("Tail") as MeshInstance3D
    if tail:tail.material_override=lit(Color("b53727"),1.35)

func flakes():
    snow=GPUParticles3D.new()
    snow.amount=116
    snow.lifetime=5.
    snow.preprocess=2.4
    snow.position=Vector3(0.,11.,-1.)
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
    quad.size=Vector2(.034,.034)
    var mat:=StandardMaterial3D.new()
    mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
    mat.albedo_color=Color("c8d9ed")
    mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    var grad:=Gradient.new()
    grad.colors=PackedColorArray([Color("ffffffcc"),Color("ffffff00")])
    var flake:=GradientTexture2D.new()
    flake.gradient=grad
    flake.fill=GradientTexture2D.FILL_RADIAL
    flake.fill_from=Vector2(.5,.5)
    flake.fill_to=Vector2(.96,.5)
    flake.width=24
    flake.height=24
    mat.albedo_texture=flake
    quad.material=mat
    snow.draw_pass_1=quad
    snow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(snow)

func _process(dt):
    elapsed+=dt
    if is_instance_valid(sky):sky.set_shader_parameter("moment",elapsed)
    if is_instance_valid(lantern):lantern.light_energy=1.55+.75*(.5+.5*cos(elapsed*.79))
    if is_instance_valid(beacon_wash):beacon_wash.rotation.y=2.1+elapsed*.22
