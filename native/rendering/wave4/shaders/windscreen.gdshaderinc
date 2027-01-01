// The emitted mask shares the coach hinge, plane, length and wipe phase.
if(h>-.036 && h<.94 && abs(plane)<.19 && abs(point.x)<.94){
	vec2 pane=vec2(rel.x,h);
	float wipe=max(swept(pane-rv_joints.xy),swept(pane-rv_joints.zw));
	float rim=max(smoothstep(.48,.807,abs(point.x)),max(1.-smoothstep(.025,.159,h),smoothstep(.436,.69,h)));
	float film=max(wet,rv_air.y*.86)*(1.-wipe);
	float inside=rv_inside ? 1. : .0;
	float focus=1.-smoothstep(.009,.051,length(fwidth(pane)));
	// Each rivulet slips at a different rate. Gravity is tangent to the glazing.
	vec2 q=pane*vec2(41.,32.);
	float col=rv_seed(vec2(floor(q.x),.765));
	q.y+=rv_seconds*(.23+col*.62)*(.22+.78*wet);
	vec2 id=floor(q);
	vec2 o=fract(q)-.5+(vec2(rv_seed(id),rv_seed(id.yx+18.))-.5)*.46;
	o.y*=.71;
	float r=length(o);
	float bead=(1.-smoothstep(.093,.193,r))*smoothstep(.24,.73,rv_seed(id+.17))*film*focus;
	float shine=exp(-172.*dot(o+vec2(.044,.046),o+vec2(.044,.046)))*bead;
	float icegrain=rv_seed(floor(pane*vec2(329.,162.)+6.*col));
	float filigree=.47+.28*icegrain+.16*col+.09*cos(pane.y*443.+col*3.);
	float crystals=smoothstep(.09,.89,rim+.24*(filigree-.68))*max(frost,rv_frost)*filigree*(1.-wipe*.92);
	float salt=clamp(residue,0.,1.)*rim*(1.-wipe)*(.53+.47*icegrain);
	float slush=film*rim*(.46+.31*col);
	NORMAL=normalize(NORMAL+vec3(o.x,-o.y,0.)*bead*.86);
	ROUGHNESS=mix(.101-.042*film,.61,clamp(crystals+slush*.23+.47*salt,0.,1.));
	ALBEDO=mix(vec3(.138,.209,.222),vec3(.49,.648,.727),crystals)+vec3(.13,.115,.089)*slush;
	ALBEDO=mix(ALBEDO,vec3(.38,.32,.23),salt*.52);
	EMISSION+=mix(rv_horizon,rv_tint,.44)*(.29*shine+.038*bead+.454*crystals);
	ALPHA=clamp(.135-.052*inside+.029*film+.139*bead+.55*crystals+.14*salt+.09*slush,.072,.63);
	SPECULAR=mix(.43,.213,inside);
}
