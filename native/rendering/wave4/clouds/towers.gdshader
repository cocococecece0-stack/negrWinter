shader_type spatial;
render_mode cull_disabled,unshaded,blend_mix,depth_draw_never,fog_disabled,shadows_disabled;
uniform sampler2D detail : repeat_enable,filter_linear_mipmap;
uniform sampler2D loft : repeat_enable,filter_linear_mipmap;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
uniform sampler2D depth_copy : hint_depth_texture, repeat_disable, filter_nearest;
#endif
uniform vec4 placement; // canonical camera xz, deck relative Y, visual weight
uniform vec4 forcing; // coverage, upper side, night, energy pulse
uniform vec2 drift;
uniform vec3 sun;
uniform float immersion;
uniform vec3 rim:source_color;
uniform vec3 top:source_color;
uniform float gold;
uniform vec2 weather_mix; // rain, snow
uniform bool detailed;
varying flat vec3 inverse_axes;
varying flat vec3 origin;
varying flat vec3 parcel;
varying flat vec2 features;
varying vec3 sight;

// The macro relief displaces the optical centres as well as the solid deck.
// One analytic chord through a cloud cell, no iterative ray march.
void vertex(){
	vec4 id=INSTANCE_CUSTOM;
	float scale=id.w>.5 ? 1. : .63;
	vec2 advect=drift*737.*scale;
	vec2 delta=mod(id.xy*580.+advect-placement.xy+290.,580.)-290.;
	vec2 address=placement.xy+delta;
	vec2 st=address*.00076-drift*.60;
	float height=textureLod(loft,st,1.).r;
	float cluster=textureLod(detail,st*2.6,2.).r;
	float radius=scale*(31.+21.*id.z+21.*height);
	// A low ragged snow base, rising heads in convective air.
	float deep=radius*(.256+.262*cluster+.093*weather_mix.x-.054*weather_mix.y);
	float y=placement.z+(height-.51)*43.+(id.w>.5 ? 6. : -10.)+id.z*7.;
	vec3 center=vec3(delta.x,y,delta.y);
	float distance_m=length(center);
	float open_edge=smoothstep(.65,1.5,distance_m/radius)*(1.-smoothstep(220.,289.,length(delta)));
	float strength=smoothstep(.17,.59,height*.76+.24*cluster+.17*forcing.x);
	vec3 normal=center/max(.01,distance_m);
	vec3 side=normalize(vec3(-normal.z,0.,normal.x)+vec3(.00001,0.,0.));
	vec3 rise=cross(normal,side);
	vec3 axes=vec3(radius,deep,radius*.93);
	inverse_axes=1./axes;
	origin=-center*inverse_axes;
	parcel=vec3(address.x,0.,address.y);
	features=vec2(open_edge*placement.w*strength,cluster);
	// A slightly oversized projection keeps sunlit edges inside the hull.
	float span_y=length(rise*axes);
	sight=center+1.29*(VERTEX.x*side*radius+VERTEX.y*rise*span_y);
	POSITION=features.x>.007 ? PROJECTION_MATRIX*vec4(mat3(VIEW_MATRIX)*sight,1.) : vec4(2.,2.,2.,1.);
}
void fragment(){
	vec3 dir=normalize(sight);
	vec3 inv=dir*inverse_axes;
	float at=max(.0,-dot(inv,origin)/dot(inv,inv));
	vec3 close=origin+inv*at;
	float curve=1.-dot(close,close);
	vec3 local=close/inverse_axes;
	vec2 st=(parcel.xz+local.xz+local.y*vec2(.37,-.68))*.009-drift*4.9;
	float turbulence=texture(detail,st).r;
	float lace=texture(detail,st*2.65+.27*drift).r;
	// A second off-axis lobe shares the same quad and light field.
	// Project the offset perpendicular to the ray before measuring its chord.
	vec3 bud=vec3(.43*sin(17.*features.y),.58,.38*cos(13.*features.y));
	vec3 offset=bud-inv*(dot(bud,inv)/dot(inv,inv));
	vec3 cap=close-offset;
	float second=.264-dot(cap,cap);
	float billow=smoothstep(-.12,.12,second-curve+.27);
	float envelope=mix(curve-.27,second,billow)+.085*billow*(1.-billow);
	float shape=envelope+.55*(turbulence-.5)+.33*(lace-.5);
	if(detailed)shape+=.19*(texture(detail,st*6.3+vec2(.36,.15)).r-.5);
	float chord=sqrt(max(.0,shape));
	vec3 skin=mix(close,cap,billow)-normalize(inv)*chord;
	vec3 normal=normalize((skin+vec3(turbulence-.5,.001,lace-.5)*.31)*inverse_axes);
	float key=clamp(.48+.52*dot(normal,sun)-.22*chord,.0,1.);
	float bright=pow(max(.0,dot(dir,sun)),5.);
	float lining=bright*smoothstep(.0,.16,chord)*(1.-smoothstep(.16,.69,chord));
	float altitude=smoothstep(-.83,.67,skin.y+.53*chord*forcing.y);
	float body=clamp(.39+.53*altitude-.33*chord+.21*key,.0,1.);
	vec3 low=mix(top*.54,rim*.68,.49+.21*features.y);
	float warm=1.-smoothstep(.16,.63,sun.y);
	vec3 lit=mix(vec3(.82,.858,.93),vec3(.986,.76,.52),warm);
	vec3 upper=mix(rim*.79,lit,.15+.72*forcing.y);
	low=mix(low,vec3(.35,.344,.426),.66*forcing.y);
	float path=chord*(.76+.52*weather_mix.x+.19*weather_mix.y);
	float self_shadow=smoothstep(.03,.89,path*(1.-key)+.31*(.53-turbulence));
	float summit=clamp(.49*body+.36*key+.19*altitude+.087*forcing.y-.20*self_shadow,0.,1.);
	vec3 cloud=mix(low,upper,summit);
	cloud+=rim*weather_mix.y*.09*(1.-summit)*(1.-self_shadow);
	cloud*=mix(.76,1.18,.64*turbulence+.36*lace)*(1.-forcing.z*.37);
	cloud+=lit*forcing.y*(.11+.89*warm)*(.19*key+.11*billow)*(1.-.59*chord);
	cloud+=lit*bright*(1.-self_shadow)*.089*smoothstep(.44,.84,lace);
	cloud+=vec3(1.,.76,.41)*lining*(.32+.16*gold);
	cloud+=mix(vec3(.45,.62,.93),vec3(1.,.56,.18),gold)*forcing.w*(.23+.74*turbulence);
	vec3 shoulder=max(cloud-.79,vec3(0.));
	cloud-=shoulder*shoulder/(shoulder+.19);
	float fade=1.;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	float z=textureLod(depth_copy,SCREEN_UV,0.).r;
	vec4 wall=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
	float metres=length(wall.xyz/max(.00001,wall.w));
	fade=smoothstep(.0,10.,metres-at+chord/length(inv));
#endif
	ALBEDO=mix(cloud,rim*(.86+.26*turbulence),.69*immersion);
	ALPHA=features.x*fade*min(.84,1.26*chord)*smoothstep(.0,.21,shape);
}
