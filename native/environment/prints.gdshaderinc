// Local contacts reuse the original Blender relief atlas, including raised lips.
uniform sampler2D local_press : repeat_disable, filter_nearest;
uniform vec4 press_window = vec4(0.);
uniform vec4 snow_pack = vec4(0.);
uniform vec4 stamps[32];

float trapped_snow(float preset) {
	return mix(preset,.19+.76*snow_pack.x,press_window.w);
}

void recent_pressure(vec2 p, float px, float range_m, float loose, inout vec3 col, inout float rough, inout vec3 bump, inout float ao) {
	if (press_window.w<.5 || range_m>34.) return;
	float fade = 1.-smoothstep(19.,34.,range_m);
	float cavity = clamp((1.-ao)*1.63+.57*rough+.13*length(bump.xy-.5),0.,1.);
	float slush = snow_pack.z*fade*smoothstep(.12,.72,cavity);
	float glaze = snow_pack.w*fade*smoothstep(.42,.85,cavity)*(1.-.58*snow_pack.x);
	col *= 1.-.24*slush-.13*glaze;
	rough = mix(rough,.42,slush);
	rough = mix(rough,.137,glaze);
	vec2 uv = (p-press_window.xy)*press_window.z;
	if (any(lessThan(uv,vec2(0.))) || any(greaterThanEqual(uv,vec2(1.))) || px>.057) return;
	int index = int(textureLod(local_press,uv,0.).r*255.+.5)-1;
	if (index<0 || index>31) return;
	vec4 entry = stamps[index];
	vec2 along = vec2(cos(entry.z),sin(entry.z));
	vec2 across = vec2(-along.y,along.x);
	vec2 d = vec2(dot(p-entry.xy,across),dot(p-entry.xy,along));
	bool tyre = entry.w<0.;
	vec2 limit = tyre ? vec2(.191,.255) : vec2(.101,.198);
	if (any(greaterThan(abs(d),limit))) return;
	vec4 stamp = press_stamp(d,vec2(0.,tyre ? 0. : 1.),px);
	vec2 gradient = stamp.x*across+stamp.y*along;
	stamp.xy = vec2(gradient.x,-gradient.y);
	vec2 rim = smoothstep(limit*.82,limit,abs(d));
	float strength = abs(entry.w)*(1.-max(rim.x,rim.y))*(1.-smoothstep(.023,.057,px));
	press_snow(stamp,strength*loose*(1.-.63*glaze),col,rough,bump,ao);
}
