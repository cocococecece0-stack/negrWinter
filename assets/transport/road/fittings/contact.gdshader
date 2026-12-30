shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never;
uniform float clock;
uniform bool spray_only;
varying float age;
varying float snow;
varying float spray;
varying float force;
varying float height;
void vertex() {
	age=max(clock-INSTANCE_CUSTOM.x,0.);
	snow=INSTANCE_CUSTOM.y;
	force=INSTANCE_CUSTOM.z;
	spray=UV2.x;
	height=0.;
	if(spray>.0) {
		float t=min(age,.55);
		float j=fract(spray*.618034+INSTANCE_CUSTOM.x*.79);
		float speed=(.75+j*1.44)*force;
		height=t*(speed-4.905*t);
		VERTEX.y+=height;
		VERTEX.x+=INSTANCE_CUSTOM.w*t*(.73+j)*force;
		VERTEX.z+=t*(1.+1.8*fract(spray*.41))*force;
	}
}
void fragment() {
	float fade=1.-smoothstep(.22,2.95,age);
	float edge=smoothstep(.0,.13,min(UV.x,1.-UV.x));
	float groove=smoothstep(.16,.27,abs(fract(3.*UV.y+abs(.5-UV.x)*1.3)-.5));
	ALBEDO=mix(vec3(.025,.049,.061),vec3(.31,.36,.43),snow);
	ROUGHNESS=mix(.18,.8,snow);
	ALPHA=spray_only ? 0. : fade*edge*force*(.21+.22*groove);
	if(spray>.0) {
		ALBEDO=mix(vec3(.49,.63,.72),vec3(.79,.84,.9),snow);
		ALPHA=smoothstep(.0,.027,height)*(.48+snow*.24)*(1.-smoothstep(.24,.5,length(UV-.5)));
	}
}
