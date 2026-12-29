extends SceneTree
## Vulkan numerical probe of the same functions used by the surface passes.
## Storage buffer only, no viewport readback, renderer effects or game nodes.
const ROOT := "res://native/xinhai_surfaces/"
const COUNT := 4096

func _initialize():
	call_deferred("_run")

func _run():
	var rd := RenderingServer.create_local_rendering_device()
	assert(rd)
	var masks := FileAccess.get_file_as_string(ROOT+"weather.gdshaderinc")
	var waves := FileAccess.get_file_as_string(ROOT+"water.gdshaderinc")
	var wake := FileAccess.get_file_as_string("res://native/environment/wakes.gdshaderinc").replace("uniform vec4 surface_hits[4];","")
	var coast := FileAccess.get_file_as_string("res://native/environment/open_air.gdshaderinc").replace("uniform ","")
	var solids := FileAccess.get_file_as_string("res://native/environment/retention.gdshaderinc")
	var source := RDShaderSource.new()
	source.source_compute = """#version 450
layout(local_size_x=64) in;
layout(set=0,binding=0,std430) buffer Probe { vec4 record[]; };
vec4 world_film;
vec2 world_wind;
""" + FileAccess.get_file_as_string(ROOT+"shelter.gdshaderinc") + masks.substr(masks.find("float xh_hash")) + FileAccess.get_file_as_string(ROOT+"ripples.gdshaderinc") + coast + solids + wake + waves.substr(waves.find("vec3 wind_swell")).get_slice("void vertex()",0) + """
float finish_roughness(float kind, float metal) {
	vec3 col = vec3(.5);
	vec3 orm = vec3(1.,.78,metal);
	weather_finish(kind,1.,vec3(0.,1.,0.),col,orm);
	return orm.g;
}
void main() {
	int i = int(gl_GlobalInvocationID.x);
	vec2 p = vec2(i%64,i/64)*.39-12.;
	float dry = xh_wetness(p,.07,1.,.15,0.).y;
	float partial = xh_wetness(p,.07,1.,.15,.5).y;
	float rain = xh_wetness(p,.07,1.,.15,1.).y;
	float shade = xh_garden_exposure(vec2(-20.,0.)+.32*p);
	float roof = xh_wetness(p,.07,shade,.15,1.).y;
	record[i*6]=vec4(dry,partial,rain,roof);

	world_film=vec4(1.,1.,0.,1.);
	world_wind=vec2(0.);
	float still = wind_swell(p,1.).x;
	world_wind=vec2(15.,7.);
	vec3 w = wind_swell(p,1.);
	vec2 d = vec2(.005,0.);
	vec2 slope = vec2(wind_swell(p+d,1.).x-wind_swell(p-d,1.).x,
		wind_swell(p+d.yx,1.).x-wind_swell(p-d.yx,1.).x)*100.;
	record[i*6+1]=vec4(abs(w.x),abs(w.x-still),length(slope-w.yz),length(impact(p,1.)));
	record[i*6+2]=vec4(length(contact_slope(p*.25,vec4(0.,0.,.53,1.))),
		length(contact_slope(p*.25,vec4(0.,0.,2.2,1.))),
		rain_exposure(vec2(0.))+rain_exposure(vec2(7.,10.)),rain_exposure(vec2(7.,0.)));
	stop_roof=vec4(8012.7,-27.8,1.16,3.05);
	for(int j=0;j<4;j++) covered_walks[j]=vec4(8018.+40.*j,2.,4.,5.);
	record[i*6+3]=vec4(coastal_film(vec3(8012.7,0.,-27.8),.9),coastal_film(vec3(8058.,0.,2.),.9),
		coastal_film(vec3(8003.,0.,32.),.9),noctis_rain(vec3(16000.,1.,86.)));
	record[i*6+4]=vec4(finish_roughness(1.,0.),finish_roughness(7.,0.),
		finish_roughness(1.,1.),finish_roughness(10.,0.));
	vec2 shore = vec2(p.x*.08,9.89-abs(p.y)*.06);
	record[i*6+5]=vec4(length(bank_return(shore,vec4(.0,9.5,.62,1.))),
		length(bank_return(shore,vec4(.0,9.5,2.2,1.))),
		deck_exposure(vec2(26.,4.),vec2(26.,4.)),
		length(coastal_inlet(vec2(8015.3,-6.54)))+length(coastal_inlet(vec2(8006.54,44.3))));
}
"""
	var code := rd.shader_compile_spirv_from_source(source)
	assert(code.compile_error_compute.is_empty(), code.compile_error_compute)
	var shader := rd.shader_create_from_spirv(code)
	var pipeline := rd.compute_pipeline_create(shader)
	var buffer := rd.storage_buffer_create(COUNT*96)
	var binding := RDUniform.new()
	binding.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	binding.binding = 0
	binding.add_id(buffer)
	var uniforms := rd.uniform_set_create([binding],shader,0)
	var cmd := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cmd,pipeline)
	rd.compute_list_bind_uniform_set(cmd,uniforms,0)
	rd.compute_list_dispatch(cmd,COUNT/64,1,1)
	rd.compute_list_end()
	rd.submit()
	rd.sync()
	var results := rd.buffer_get_data(buffer).to_vector4_array()
	for rid in [uniforms,pipeline,shader,buffer]: rd.free_rid(rid)
	rd.free()
	var cover := Vector4.ZERO
	assert(results[3].is_equal_approx(Vector4(0.,0.,.9,0.)))
	assert(results[4].is_equal_approx(Vector4(.48,.31,.19,.62)))
	print("Coastal cover / arcade / street / workshop ",results[3]," stone / timber / iron / textile ",results[4])
	var peak := Vector4.ZERO
	var ring := Vector4.ZERO
	var echo := Vector4.ZERO
	for i in COUNT:
		var film := results[i*6]
		assert(film.is_finite() and film.x <= film.y and film.y <= film.z)
		cover += film/COUNT
		peak = peak.max(results[6*i+1])
		ring = ring.max(results[i*6+2])
		echo = echo.max(results[i*6+5])
	print("Quay echo / expired / ferry cover / inlet offset m ",echo)
	assert(echo.x>.01 and echo.y==0. and echo.z==0. and echo.w<.001)
	assert(ring.x>.02 and ring.y==0. and ring.z==0. and ring.w==1.)
	print("Wake slope, expired, bridge + bank, open ",ring)
	assert(cover.x==0. and cover.w==0. and cover.y>.01 and cover.z>cover.y+.09 and cover.z<.72)
	assert(peak.x<.053 and peak.y>.007 and peak.z<.0001 and peak.w>.1)
	print("PASS surface coverage dry/half/full/under roof ",cover,
		", canal crest m / wind delta m / slope error / impact ",peak)
	quit()
