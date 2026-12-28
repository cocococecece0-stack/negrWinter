// Packed first-order irradiance, two bilinear lookups irrespective of the
// number of stained panels, hanging lamps and fires within a block.
uniform sampler2D irradiance : filter_linear, repeat_disable;
uniform int guilds = 0;

vec4 field_slice(vec2 p, float layer) {
	vec2 tile = vec2(mod(layer,2.)*512.,floor(layer*.5)*256.);
	return textureLod(irradiance,(tile+p+.5)/1024.,0.);
}

vec3 amber_bounce(vec3 pos,vec3 normal) {
	vec2 cell = clamp((pos.xz+vec2(60.,80.))/vec2(.625,.75),vec2(0.),vec2(511.,255.));
	float y = pos.y;
	float layer = y<20. ? clamp(min(y/3.,2.+(y-6.)*.25),0.,3.) :
		(y<52. ? 4.+clamp((y-32.)*.25,0.,2.) : 7.);
	float low = floor(layer);
	vec4 baked = mix(field_slice(cell,low),field_slice(cell,min(7.,low+1.)),fract(layer));
	float incidence = dot(normal,baked.rgb*2.-1.);
	float envelope = 1.-smoothstep(7.,15.,abs(y-(y<20.?4.: (y<52.?36.:64.))));
	float power = baked.a*baked.a*4.*envelope;
	// The three switchable guild halls have independent glass and pendants.
	if (y<10. && pos.z>80. && pos.z<98. && abs(mod(pos.x+50.,100.)-50.)<11.8) {
		int ward = clamp(int(round(pos.x/100.)),0,2);
		if ((guilds & (1<<ward))==0) power *= .32;
	}
	return vec3(1.,.435,.149)*power*(.19+.81*max(0.,incidence));
}
