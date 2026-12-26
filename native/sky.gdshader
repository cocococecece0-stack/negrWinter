shader_type sky;
uniform sampler2D pano : filter_linear_mipmap, repeat_enable;
uniform float storm : hint_range(0.,1.) = .45;
uniform float dawn : hint_range(0.,1.) = 0.;
void sky(){
	vec3 d=normalize(EYEDIR);
	vec2 uv=SKY_COORDS;
	uv.x=fract(uv.x+.26);
	vec3 hdr=texture(pano,uv).rgb;
	float luma=dot(hdr,vec3(.2126,.7152,.0722));
	// Preserve the HDR panorama's cloud luminance and real directional lighting.
	// Desaturate ink-blue shadows gently in rain, not every ray toward one flat tint.
	vec3 overcast=mix(hdr,vec3(luma),.53)*vec3(.65,.72,.85);
	vec3 night=mix(hdr*vec3(.58,.70,.96),overcast,storm*.73)*mix(.59,.42,storm);
	vec3 morning=hdr*vec3(1.02,.96,.87)*1.12;
	vec3 sky=mix(night,morning,dawn);
	vec3 axis=normalize(vec3(.237,.441,-1.));
	float radius=length(d-axis);
	float e=abs(radius-.113);
	float disk=1.-smoothstep(.1115,.1145,radius);
	vec3 corona=vec3(1.,.54,.23);
	float ray=pow(max(dot(d,axis),0.),53.);
	vec3 aureole=corona*(.084*ray+.009/(e+.0045)*smoothstep(.070,.113,radius)+2.65*exp(-e*457.));
	sky=mix(sky,vec3(.009,.013,.025),disk*(1.-dawn)) + aureole*(1.-dawn)*(1.-storm*.30);
	sky+=vec3(.085,.045,.023)*exp(-abs(d.y-.012)*15.)*(1.-dawn);
	COLOR=max(sky,vec3(0.));
}
