extends SceneTree
## Execute the same vertex functions in an isolated Mobile Vulkan storage buffer.
## Coordinates only, no viewport readback. The game never dispatches compute.
const Wind = preload("res://native/vegetation/wind.gd")
const STEP := 1./60.
const COUNT := 72

func _initialize():
	call_deferred("_run")

func _run():
	var rd := RenderingServer.create_local_rendering_device()
	assert(rd)
	var kernel := FileAccess.get_file_as_string("res://native/vegetation/response.gdshaderinc")
	var bend := FileAccess.get_file_as_string("res://native/vegetation/wind.gdshaderinc")
	var src := RDShaderSource.new()
	src.source_compute = """#version 450
layout(local_size_x=1) in;
layout(set=0,binding=0,std430) buffer Trace { vec4 records[]; };
""" + kernel + bend.substr(bend.find("global uniform")).replace("global uniform ","") + """
void main() {
	int id = int(gl_GlobalInvocationID.x)*9;
	flora_body = records[id];
	flora_weather = vec4(0.);
	flora_trail1 = records[id+1];
	flora_trail2 = records[id+2];
	flora_trail3 = records[id+3];
	flora_trail4 = records[id+4];
	vec3 tip = vec3(0.,.28,.23);
	flora_wind = vec4(1.,0.,0.,0.);
	vec3 hit = bend_plant(tip,mat4(1.),.127,.18)-tip;
	vec3 far_tip = vec3(0.,.28,.68);
	vec3 remote = bend_plant(far_tip,mat4(1.),.127,.18)-far_tip;
	records[id+5] = vec4(hit,length(remote));
	flora_wind = vec4(1.,0.,float(gl_GlobalInvocationID.x)*.025,1.);
	vec3 root = vec3(0.,.01,0.);
	vec3 limb = vec3(2.1,6.,1.);
	vec3 trunk = vec3(.19,4.,0.);
	float error = length(bend_plant(root,mat4(1.),branch_flex(root),0.)-root);
	error += length(bend_plant(trunk,mat4(1.),branch_flex(trunk),0.)-trunk);
	vec3 crown = bend_plant(limb,mat4(1.),.11*branch_flex(limb),0.)-limb;
	mat4 next_tree=mat4(1.);
	next_tree[3].x=6.;
	vec3 other = bend_plant(limb,next_tree,.11*branch_flex(limb),0.)-limb;
	records[id+6] = vec4(error,length(crown),length(crown-other),length(bend_plant(tip,mat4(1.),.127,0.)-tip));
	// Keep the exact same point and flex in each test. This isolates the
	// species kernel and its weather damping from the authored mesh weights.
	vec3 root2=vec3(0.);
	vec2 fir = breeze(limb,root2,flora_wind,flora_weather,FIR_RESPONSE,1.);
	vec2 oak = breeze(limb,root2,flora_wind,flora_weather,TREE_RESPONSE,1.);
	vec2 cane = breeze(limb,root2,flora_wind,flora_weather,BAMBOO_RESPONSE,1.);
	vec2 hedge = breeze(limb,root2,flora_wind,flora_weather,SHRUB_RESPONSE,1.);
	records[id+7] = vec4(length(fir-oak),length(oak-cane),length(cane-hedge),length(fir));
	vec2 snow = breeze(limb,root2,flora_wind,vec4(0.,1.,0.,0.),FIR_RESPONSE,1.);
	vec2 rain = breeze(limb,root2,flora_wind,vec4(1.,0.,0.,0.),FIR_RESPONSE,1.);
	flora_body = vec4(0.);
	flora_wind = vec4(0.);
	flora_trail1 = flora_trail2 = flora_trail3 = vec4(0.);
	flora_trail4 = vec4(0.,.28,0.,-1.);
	vec3 bent = bend_plant(tip,mat4(1.),.127,.18)-tip;
	vec3 fixed_root = bend_plant(root,mat4(1.),0.,0.)-root;
	records[id+8] = vec4(length(snow),length(rain),bent.z,length(fixed_root));
}
"""
	var code := rd.shader_compile_spirv_from_source(src)
	assert(code.compile_error_compute.is_empty(),code.compile_error_compute)
	var shader := rd.shader_create_from_spirv(code)
	var pipeline := rd.compute_pipeline_create(shader)
	var data := PackedVector4Array()
	var sim := Wind.new()
	sim.samples.resize(5)
	for i in COUNT:
		sim.clock = i*STEP
		sim.track(Vector3((i-24)*STEP*8.,.81,0.),false)
		data.append_array(sim.samples)
		for slot in 4: data.append(Vector4.ZERO)
	sim.free()
	var bytes := data.to_byte_array()
	var buffer := rd.storage_buffer_create(bytes.size(),bytes)
	var binding := RDUniform.new()
	binding.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	binding.binding = 0
	binding.add_id(buffer)
	var uniforms := rd.uniform_set_create([binding],shader,0)
	var cmd := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cmd,pipeline)
	rd.compute_list_bind_uniform_set(cmd,uniforms,0)
	rd.compute_list_dispatch(cmd,COUNT,1,1)
	rd.compute_list_end()
	rd.submit()
	rd.sync()
	var results := rd.buffer_get_data(buffer).to_vector4_array()
	for rid in [uniforms,pipeline,shader,buffer]: rd.free_rid(rid)
	rd.free()
	var first := -1
	var last := -1
	var peak := 0.
	var depression := 0.
	var rebound := 0.
	var crown := 0.
	var difference := 0.
	var grass := 0.
	var separation := Vector3.ZERO
	for i in COUNT:
		var shift := results[i*9+5]
		var check := results[i*9+6]
		var species := results[i*9+7]
		var weather := results[i*9+8]
		assert(weather.x<weather.y and weather.y<species.w)
		assert(weather.z>.04 and weather.z<=.34 and weather.w==0.)
		separation += Vector3(species.x,species.y,species.z)/COUNT
		assert(shift.y<=0. and shift.y>-.06 and shift.w==0. and check.x==0.)
		if shift.length()>.0001:
			if first<0: first=i
			last=i
		peak = maxf(peak,shift.length())
		depression = minf(depression,shift.y)
		rebound = minf(rebound,shift.z)
		crown = maxf(crown,check.y)
		difference = maxf(difference,check.z)
		grass = maxf(grass,check.w)
	assert(separation[separation.min_axis_index()]>.08)
	print("SPECIES mean delta at unit flex ",separation)
	print("RESPONSE first=",first," last=",last," peak_m=",peak," rebound_m=",rebound,
		" compression_m=",depression," crown_m=",crown," neighbours_m=",difference," blade_m=",grass)
	assert(first==20 and last<54 and rebound<0. and peak>.09)
	assert(depression<-.008 and crown>.02 and difference>.01 and grass>.06)
	print("PASS: capsule, bounded recovery, root, trunk, crown phase and grass on Vulkan")
	quit()
