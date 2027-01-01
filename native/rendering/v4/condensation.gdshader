shader_type spatial;
render_mode unshaded,depth_draw_never,cull_back,shadows_disabled;
// The existing six local particles supply age through their colour ramp.
// Preserve their centre, lifetime and movement relative to the cup.
uniform float drift=0.;
varying vec2 silk;
void vertex(){
	float k=drift*4.9+float(INSTANCE_ID)*2.4;
	silk=VERTEX.xy/vec2(.009,.0145);
	vec2 off=VERTEX.xy*vec2(1.92,2.1);
	off.x+=.005*sin(2.3*silk.y+k);
	POSITION=PROJECTION_MATRIX*(MODELVIEW_MATRIX[3]+vec4(off,VERTEX.z,0.));
}
void fragment(){
	float density=1.-smoothstep(.04,1.,dot(silk,silk));
	ALBEDO=vec3(.95,.859,.73);
	ALPHA=min(.33,COLOR.a*2.26*density);
}
