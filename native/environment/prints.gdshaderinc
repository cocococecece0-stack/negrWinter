// Local contacts reuse the original Blender relief atlas, including raised lips.
uniform sampler2D local_press : repeat_disable, filter_nearest;
uniform vec4 press_window = vec4(0.);
uniform vec4 snow_pack = vec4(0.);
uniform vec4 stamps[32];
uniform vec2 soles[32];

float trapped_snow(float preset) {
	return mix(preset,.19+.76*snow_pack.x,press_window.w);
}

void recent_pressure(vec2 p, float px, float range_m, float loose, inout vec3 col, inout float rough, inout vec3 bump, inout float ao) {
	if (press_window.w<.5 || range_m>34.) return;
	float fade = 1.-smoothstep(19.,34.,range_m);
	float cavity = clamp((1.-ao)*1.63+.57*rough+.13*length(bump.xy-.5),0.,1.);
	// Water remains in compact hollows after fresh flakes settle on the edges.
	float valley = clamp(.64*cavity+.57*(1.-rough)+.19*(1.-ao),0.,1.);
	float slush = snow_pack.z*fade*smoothstep(.12,.72,valley);
	float glaze = snow_pack.w*fade*smoothstep(.32,.74,valley)*(1.-.64*snow_pack.x);
	float lens = smoothstep(.43,.94,glaze+.42*slush)*smoothstep(.32,.83,valley);
	bump.xy = mix(bump.xy,vec2(.5),lens*.61);
	col *= 1.-.24*slush-.13*glaze;
	rough = mix(rough,.42,slush);
	rough = mix(rough,.155,glaze);
	rough = mix(rough,.091,lens);
	col = mix(col,col*vec3(.77,.856,.95),.56*lens);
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
	// Preserve physical dimensions of the two 15 mm Blender relief bakes.
	vec2 sole = soles[index];
	float side = tyre ? 1. : sole.x;
	vec2 tile = vec2(sole.y,tyre ? 0. : 1.);
	vec2 shoe = vec2(d.x*side,d.y);
	vec4 stamp = press_stamp(shoe,tile,px);
	vec2 gradient = stamp.x*side*across+stamp.y*along;
	stamp.xy = vec2(gradient.x,-gradient.y);
	vec2 rim = smoothstep(limit*.84,limit,abs(d));
	float strength = abs(entry.w)*(1.-max(rim.x,rim.y))*(1.-smoothstep(.026,.057,px));
	float fill = strength*mix(.38,1.,loose)*(1.-.66*glaze);
	// Read the next two mip levels as the wider compression basin beneath
	// individual cleats. Only shaded pixels inside a recent print pay for it.
	vec4 bed = press_stamp(shoe,tile,max(px,.013));
	float pit = smoothstep(.018,.43,bed.b)*fill;
	float lip_light = clamp(dot(gradient,vec2(-.68,.73))+.27,0.,1.);
	ao *= 1.-pit*(.31+.17*lip_light);
	col *= 1.-pit*vec3(.28,.237,.184);
	col += vec3(.116,.133,.158)*fill*max(stamp.a,bed.a)*(.48+lip_light);
	press_snow(stamp,fill,col,rough,bump,ao);
	rough = mix(rough,mix(.52,.134,glaze),pit*(.49+.36*slush));
}
