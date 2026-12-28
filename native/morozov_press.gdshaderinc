// Millimetre-scale Blender depth bakes. Four sectors of 496 usable texels,
// padded with eight periodic texels per edge. The alpha channel is displaced
// snow, never transparency. Choose mips BEFORE the stamp's modulo operation.
uniform sampler2D pressure_atlas : repeat_disable, filter_linear_mipmap;

vec4 press_stamp(vec2 local_m, vec2 tile, float footprint) {
	vec2 st = vec2(.5) + local_m/.512;
	st.y = fract(st.y);
	st = (tile*512.+8.+496.*st)/1024.;
	float level = clamp(log2(max(1.,footprint*968.75)),0.,5.);
	vec4 stamp = textureLod(pressure_atlas,st,level);
	stamp.rg = (stamp.rg-.5)*2.;
	return stamp;
}

void press_snow(vec4 stamp, float amount, inout vec3 colour, inout float rough,
		inout vec3 bump, inout float ao) {
	float pit = stamp.b * amount;
	float lip = stamp.a * amount;
	ao *= 1.-.28*pit;
	colour *= 1.-.39*pit;
	colour += vec3(.105,.12,.137)*lip;
	rough = clamp(rough+.23*lip-.18*pit,.16,.98);
	bump.xy = clamp(bump.xy + stamp.rg*(.54*amount),vec2(.04),vec2(.96));
}

void boot_track(vec2 across_along, vec2 direction, bool lateral, float work,
		float amount, float footprint, inout vec3 colour, inout float rough,
		inout vec3 bump, inout float ao) {
	float along = across_along.y;
	float stride = .69;
	float step_id = floor(along/stride+.5);
	float side = mod(step_id,2.)*2.-1.;
	float path = .21*sin(.31*step_id)+.047*sin(1.7*step_id);
	vec2 d = vec2(across_along.x-path-side*.099,along-step_id*stride-.045*sin(step_id*.91));
	float yaw = side*.127+.092*cos(step_id*.31);
	mat2 turn = mat2(vec2(1.,-yaw),vec2(yaw,1.));
	d = turn*d;
	if (amount>.01 && abs(d.x)<.102 && abs(d.y)<.198) {
		vec4 shoe = press_stamp(vec2(d.x*side,d.y),vec2(step(.48,work),1.),footprint);
		shoe.x *= side;
		shoe.xy = (shoe.xy*turn)*direction;
		if (lateral) shoe.xy = shoe.yx;
		press_snow(shoe,amount,colour,rough,bump,ao);
	}
}
