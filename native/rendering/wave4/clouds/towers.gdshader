shader_type spatial;
render_mode cull_disabled,unshaded,blend_mix,depth_draw_never,fog_disabled,shadows_disabled;
uniform sampler2D detail : repeat_enable,filter_linear_mipmap;
uniform sampler2D loft : repeat_enable,filter_linear_mipmap;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D depth_copy : hint_depth_texture, repeat_disable, filter_nearest;
#endif
uniform vec4 placement; // canonical camera xz, deck relative Y, visual weight
uniform vec4 forcing; // coverage, upper side, night, energy pulse
uniform vec2 drift;
uniform vec3 sun;
uniform vec3 rim:source_color;
uniform vec3 top:source_color;
uniform float gold;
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
	float deep=radius*(.26+.21*cluster);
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
	float shape=curve-.24+.73*(turbulence-.5)+.41*(lace-.5);
	if(detailed)shape+=.19*(texture(detail,st*6.3+vec2(.36,.15)).r-.5);
	float chord=sqrt(max(.0,shape));
	vec3 normal=normalize(close-vec3(.0,.001,.0)-normalize(inv)*chord);
	float key=clamp(.48+.52*dot(normal,sun)-.22*chord,.0,1.);
	float bright=pow(max(.0,dot(dir,sun)),5.);
	float lining=bright*smoothstep(.0,.16,chord)*(1.-smoothstep(.16,.69,chord));
	float altitude=smoothstep(-.71,.81,close.y);
	vec3 low=mix(top*.54,rim*.68,.49+.21*features.y);
	vec3 upper=mix(rim*.83,vec3(1.,.84,.65),.16+.46*forcing.y);
	vec3 cloud=mix(low,upper,clamp(.51*altitude+.41*key+.23*forcing.y,.0,1.));
	cloud*=mix(.69,1.,.55*turbulence+.45*lace)*(1.-forcing.z*.42);
	cloud+=vec3(1.,.76,.41)*lining*(.55+.21*gold);
	cloud+=mix(vec3(.45,.62,.93),vec3(1.,.56,.18),gold)*forcing.w*(.23+.74*turbulence);
	float fade=1.;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	float z=textureLod(depth_copy,SCREEN_UV,0.).r;
	vec4 wall=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
	float metres=length(wall.xyz/max(.00001,wall.w));
	fade=smoothstep(.0,10.,metres-at+chord/length(inv));
#endif
	ALBEDO=cloud;
	ALPHA=features.x*fade*min(.77,1.11*chord)*smoothstep(.0,.13,shape);
}
