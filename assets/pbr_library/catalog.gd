extends RefCounted
## One registry for runtime and import tests. Records are [source, span in
## metres, texture pattern, atlas cell]. A negative cell is a standalone scan.
const Maps = preload("res://native/morozov_surface_detail.gd")
const NORTH := "res://assets/morozov/facades/"
const SETS := {
	"aggregate": ["asphalt_02",3.0,"asphalt_02",-1],
	"wet_lane": ["asphalt_snow",2.0,"north/asphalt_snow",-1],
	"snow": ["snow_01",2.0,"streets/snow_01",-1],
	"ice": ["Snow006",2.5,"pbr_library/ice",-1],
	"precast": ["preconcrete_wall_001",4.0,"masonry",0],
	"brick": ["brick_wall_006",3.0,"masonry",1],
	"render": ["damaged_plaster",1.85,"masonry",2],
	"slab": ["concrete_slab_wall_02",2.1023,"masonry",3],
	"tile": ["rectangular_facade_tiles_02",2.105,"cladding",0],
	"enamel": ["box_profile_metal_sheet",2.0,"cladding",1],
	"oxide": ["rusty_metal_sheet",2.0,"joinery",1],
	"timber": ["wood_peeling_paint_weathered",.762,"joinery",2],
	"window": ["modular_factory_facade",1.6,"joinery",3],
	"oak": ["dark_wood",2.0,"streets/dark_wood",-1],
	"marble": ["marble_01",1.5,"streets/marble_01",-1]
}
const CHANNELS := ["diffuse","nor_gl","arm"]

static func path(id: String, channel: int) -> String:
	var entry: Array = SETS[id]
	if entry[3]>=0: return NORTH+entry[2]+"_"+CHANNELS[channel]+".svg"
	var stem: String = entry[2]
	if id=="aggregate" and channel==2: stem = "pbr_library/"+stem
	var suffix := ".jpg" if id=="wet_lane" else "_1k.jpg"
	if id=="ice" and channel==2: suffix = "_1k.png"
	return "res://assets/"+stem+"_"+("diff" if channel==0 else CHANNELS[channel])+suffix

static func bind(target: ShaderMaterial, prefix: String, id: String, active := true):
	for i in 3:
		var plate: Texture2D
		if active:
			if SETS[id][3]>=0:
				plate = load("res://native/north/street.gd")._plate(path(id,i))
			else:
				# These scans are dielectrics. Share the road's RG-only
				# software decode. The GPU keeps all native ORM channels.
				var dielectric := i==2 and id in ["ice","snow","wet_lane","oak","marble"]
				plate = Maps.vram_plate(path(id,i),i==1,dielectric)
		target.set_shader_parameter(prefix+"_"+CHANNELS[i],plate)

static func finish(id: String) -> ORMMaterial3D:
	assert(SETS[id][3]<0)
	var material := ORMMaterial3D.new()
	material.albedo_texture = Maps.vram_plate(path(id,0))
	material.normal_enabled = true
	material.normal_texture = Maps.vram_plate(path(id,1),true)
	material.normal_scale = 1.12
	material.ao_enabled = true
	material.orm_texture = Maps.vram_plate(path(id,2))
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE/float(SETS[id][1])
	return material
