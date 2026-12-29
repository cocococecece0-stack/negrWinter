extends SceneTree
## Evaluate the production snow include against the imported tread and its
## actual R8 spatial lookup. Numerical buffer only, no viewport sampling.
const Prints = preload("res://native/environment/prints.gd")
const WIDTH := 128
const CASES := 6
var device: RenderingDevice
var release: Array[RID] = []

func _initialize():
	call_deferred("_run")

func _bind(image: Image, binding: int) -> RDUniform:
	var format := RDTextureFormat.new()
	format.format = RenderingDevice.DATA_FORMAT_R8_UNORM if binding==2 else RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
	format.width = image.get_width()
	format.height = image.get_height()
	format.mipmaps = 1+image.get_mipmap_count()
	format.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	var tex := device.texture_create(format,RDTextureView.new(),[image.get_data()])
	var state := RDSamplerState.new()
	if binding==1:
		state.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
		state.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
		state.mip_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	var sampler := device.sampler_create(state)
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u.binding = binding
	u.add_id(sampler)
	u.add_id(tex)
	release.append_array([sampler,tex])
	return u

func _run():
	device = RenderingServer.create_local_rendering_device()
	assert(device)
	var atlas: Image = load("res://assets/ground/winter_press.png").get_image()
	assert(atlas.has_mipmaps() and atlas.get_size()==Vector2i(1024,1024))
	if atlas.is_compressed(): assert(atlas.decompress()==OK)
	if atlas.get_format()!=Image.FORMAT_RGBA8: atlas.convert(Image.FORMAT_RGBA8)
	var field := Prints.new()
	field.contact(Vector2.ZERO,Vector2.UP,1.)
	field.raster(Vector2.ZERO)
	assert(field.origin.is_equal_approx(-Vector2.ONE*Prints.SPAN))
	var bake := FileAccess.get_file_as_string("res://native/morozov_press.gdshaderinc")
	var game := FileAccess.get_file_as_string("res://native/environment/prints.gdshaderinc")
	var source := RDShaderSource.new()
	source.source_compute = """#version 450
layout(local_size_x=8,local_size_y=8) in;
layout(set=0,binding=0,std430) buffer Samples { vec4 data[]; };
layout(set=0,binding=1) uniform sampler2D pressure_atlas;
layout(set=0,binding=2) uniform sampler2D local_press;
vec4 stamps[32];
vec2 soles[32];
vec4 snow_pack, press_window;
""" + bake.substr(bake.find("vec4 press_stamp")) + game.substr(game.find("float trapped_snow")) + """
void main() {
	ivec3 id = ivec3(gl_GlobalInvocationID);
	vec2 p = (vec2(id.xy)+.5-64.)*.004;
	int test = id.z;
	snow_pack = test==4 ? vec4(.0,1.,.8,1.) : vec4(1.,0.,0.,0.);
	press_window = vec4(-7.68,-7.68,1./15.36,1.);
	stamps[0] = vec4(0.,0.,-1.57079633,test==3 ? -1. : 1.);
	soles[0] = vec2(test==1 ? -1. : 1.,test==2 ? 1. : 0.);
	vec3 col = vec3(.6), normal = vec3(.5,.5,1.);
	float ao = test==4 ? .57 : 1.;
	float rough = .87;
	recent_pressure(p,.004,test==5 ? 35. : 1.5,1.,col,rough,normal,ao);
	data[id.x+128*id.y+16384*test] = vec4(.6-col.r,1.-ao,rough,length(normal.xy-.5));
}
"""
	var spirv := device.shader_compile_spirv_from_source(source)
	assert(spirv.compile_error_compute.is_empty(),spirv.compile_error_compute)
	var shader := device.shader_create_from_spirv(spirv)
	var pipeline := device.compute_pipeline_create(shader)
	var buffer := device.storage_buffer_create(WIDTH*WIDTH*CASES*16)
	var out := RDUniform.new()
	out.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	out.binding = 0
	out.add_id(buffer)
	var uniforms := device.uniform_set_create([out,_bind(atlas,1),_bind(field.field,2)],shader,0)
	var list := device.compute_list_begin()
	device.compute_list_bind_compute_pipeline(list,pipeline)
	device.compute_list_bind_uniform_set(list,uniforms,0)
	device.compute_list_dispatch(list,16,16,CASES)
	device.compute_list_end()
	device.submit()
	device.sync()
	var results := device.buffer_get_data(buffer).to_vector4_array()
	for rid in [uniforms,pipeline,shader,buffer]+release: device.free_rid(rid)
	device.free()
	var size := WIDTH*WIDTH
	var low := Vector2i(WIDTH,WIDTH)
	var high := Vector2i.ZERO
	var peak := Vector4.ZERO
	var mirror := 0.
	var variant := 0.
	var rim := 0.
	var wheel := 0.
	var compression := 0.
	for i in size:
		var sample := results[i]
		assert(sample.is_finite())
		var cell := Vector2i(i%WIDTH,i>>7)
		if sample.x>.045:
			low = low.min(cell)
			high = high.max(cell)
		compression += maxf(.0,sample.x)
		peak = peak.max(sample)
		rim = maxf(rim,-sample.x)
		# Tread relief mirrors. The cast shadow stays in world space.
		mirror = maxf(mirror,absf(sample.z-results[size+i+127-2*cell.x].z))
		variant += absf(sample.x-results[size*2+i].x)
		wheel += absf(results[size*3+i].x)
		assert(results[size*4+i].z<.23)
		assert(results[size*5+i].is_equal_approx(Vector4(0.,0.,.87,0.)))
	var span := (high-low+Vector2i.ONE)*4
	print("TREAD mm ",span," darkening, AO loss, roughness, slope ",peak," rim ",rim,
		" mirror error ",mirror," variant ",variant," compression ",compression," tyre ",wheel)
	assert(span.x>66 and span.x<200 and span.y>186 and span.y<396)
	assert(mirror<.004 and variant>1. and wheel>8. and peak.x>.15 and rim>.005 and peak.w>.04)
	print("PASS tread dimensions, mirror, two soles, tyre, ice and cull")
	quit()
