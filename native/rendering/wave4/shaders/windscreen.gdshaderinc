// The fitted plane and wipe clock are owned by Coach.sync().
if(h>-.05 && abs(plane)<.194 && abs(rel.x)<.985){
	vec2 pane=vec2(rel.x,h);
	float wipe=max(swept(pane-rv_joints.xy),swept(pane-rv_joints.zw));
	float rim=max(smoothstep(.48,.83,abs(point.x)),1.-smoothstep(.0,.113,h));
	float line=sin(dot(pane,vec2(217.,109.)))*sin(dot(pane,vec2(-74.,326.)));
	float frost=rim*rv_frost*(.62+.29*line)*(1.-wipe*.9);
	float inside=rv_inside ? 1. : .0;
	ROUGHNESS=mix(ROUGHNESS,.49,frost);
	ALBEDO=mix(ALBEDO,vec3(.51,.68,.74),frost);
	ALPHA=clamp(ALPHA-.044*inside+frost*.42,.075,.61);
	SPECULAR=mix(.45,.235,inside);
}
