shader_type spatial;
render_mode cull_disabled,unshaded,blend_mix,depth_draw_never,fog_disabled,shadows_disabled;
uniform sampler2D detail:repeat_enable,filter_linear_mipmap;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D depth_copy:hint_depth_texture,repeat_disable,filter_nearest;
#endif
uniform vec2 drift;
uniform vec2 origin_xz;
uniform vec3 sun;
uniform vec3 rim:source_color;
uniform float deck;
uniform float high;
uniform float visibility;
varying vec2 field;
varying float distance_xz;
void vertex(){
	vec2 radial=VERTEX.xz/1200.;
	VERTEX.xz*=.178+.822*abs(radial);
	distance_xz=length(VERTEX.xz);
	field=origin_xz+VERTEX.xz;
	float swell=textureLod(detail,field*.00122-drift,1.).r;
	swell+=.45*(textureLod(detail,field*.0028-drift*2.17,1.).r-.5);
	VERTEX.y+=18.4*(swell-.5)-.000034*distance_xz*distance_xz;
}
float billow(vec2 q) {
	float base=texture(detail,q*.00122-drift).r;
	float edge=texture(detail,q*.0042-drift*3.13).r;
	float fine=texture(detail,q*.015-drift*10.91).r;
	float h=base*.68+edge*.22+fine*.10;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	h+=.068*(texture(detail,q*.073-drift*1.2).r-.5);
#endif
	return h;
}
void fragment(){
	float cloud=billow(field);
	// Finite difference along the actual sun gives broad, readable
	// windward/leeward faces. Run a single lower-frequency sample for the
	// long shadow rather than a new raymarch or another render target.
	float shade=billow(field+sun.xz*44.);
	float far_shade=texture(detail,(field+sun.xz*102.)*.00122-drift).r;
	float light=clamp(.53+(cloud-shade)*2.8+(cloud-far_shade)*.47,0.,1.);
	float peak=smoothstep(.29,.77,cloud);
	vec3 dusk=mix(rim*.48,vec3(.49,.51,.666),high);
	vec3 sunlit=mix(vec3(.825,.815,.813),vec3(1.10,.85,.67),.28+.72*max(sun.y,-sun.z*.12));
	vec3 body=mix(dusk*(.92+.08*peak),sunlit,high*smoothstep(.16,.91,light));
	float front=pow(max(dot(normalize(mat3(INV_VIEW_MATRIX)*(-VIEW)),sun),0.),3.);
	vec3 silver=vec3(1.21,.73,.44)*(front*.76+.28)*smoothstep(.45,.65,cloud)*(1.-peak);
	float edge=1.-smoothstep(visibility*.43,visibility*.93,distance_xz);
	// Slender gaps between banks reveal roofs and spires instead of a solid floor.
	float billows=smoothstep(.243,.505,cloud+.078*(far_shade-.5));
	float rimlight=4.*billows*(1.-billows)*light;
	silver+=vec3(.69,.374,.126)*rimlight*(.34+.72*front);
	float separation=1.;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	float z=textureLod(depth_copy,SCREEN_UV,0.).r;
	vec4 other=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
	separation=smoothstep(.04,7.,VERTEX.z-other.z/max(.000001,other.w));
#endif
	ALBEDO=mix(rim,body*(.827+.269*peak)+silver*high,edge*.92);
	ALPHA=deck*edge*separation*(.115+.877*billows);
}
