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
	distance_xz=length(VERTEX.xz);
	field=origin_xz+VERTEX.xz;
	float swell=textureLod(detail,field*.0031+drift,2.).r;
	VERTEX.y+=5.4*(swell-.5)-.000034*distance_xz*distance_xz;
}
float billow(vec2 q) {
	float base=texture(detail,q*.0029+drift).r;
	float edge=texture(detail,q*.0092-drift.yx*.61).r;
	float fine=texture(detail,q*.028+drift*1.41).r;
	float h=base*.52+edge*.31+fine*.17;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	h+=.068*(texture(detail,q*.073-drift*1.2).r-.5);
#endif
	return h;
}
void fragment(){
	float cloud=billow(field);
	float shade=billow(field+sun.xz*21.);
	float light=clamp(.52+(cloud-shade)*2.75,0.,1.);
	float peak=smoothstep(.29,.77,cloud);
	vec3 dusk=mix(rim*.48,vec3(.51,.473,.55),high);
	vec3 body=mix(dusk,vec3(1.,.755,.606),high*light);
	float front=pow(max(dot(normalize(mat3(INV_VIEW_MATRIX)*(-VIEW)),sun),0.),3.);
	vec3 silver=vec3(1.21,.73,.44)*(front*.76+.28)*smoothstep(.45,.65,cloud)*(1.-peak);
	float edge=1.-smoothstep(visibility*.56,visibility*.935,distance_xz);
	float separation=1.;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	float z=textureLod(depth_copy,SCREEN_UV,0.).r;
	vec4 other=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
	separation=smoothstep(.04,7.,VERTEX.z-other.z/max(.000001,other.w));
#endif
	ALBEDO=mix(rim,body*(.74+.33*peak)+silver*high,edge*.92);
	ALPHA=deck*edge*separation*(.47+.51*peak);
}
