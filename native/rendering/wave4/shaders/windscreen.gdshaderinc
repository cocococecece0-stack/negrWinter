// Panes and the coach blade share a cubic centreline and even lateral terms.
// Local metres avoid UV seams between the two halves of the windscreen.
float rv_x2=point.x*point.x;
float rv_dy=rel.y;
float rv_z=dot(rv_profile,vec4(1.,rv_dy,rv_dy*rv_dy,rv_dy*rv_dy*rv_dy))
	+rv_x2*dot(rv_curve,vec4(1.,rv_dy,rv_dy*rv_dy,rv_x2));
float rv_fit=rv_profile.x==0. ? abs(plane) : min(abs(plane),abs(point.z-rv_z));
vec2 pane=vec2(rel.x,h);
float span=length(fwidth(pane));
if(h>-.055 && h<.96 && rv_fit<.195 && abs(point.x)<.99 && point.z<-.15){
	float wipe=max(swept(pane-rv_joints.xy),swept(pane-rv_joints.zw));
	float crown=smoothstep(.38,.64,h+.074*rv_x2);
	float footing=1.-smoothstep(.014,.165,h);
	float seal=max(smoothstep(.47,.8,abs(point.x)+.14*h),max(footing,crown));
	// A roof stops replenishment. The coach still dries its existing film.
	float feed=rv_roof ? .0 : rv_air.y;
	float film=clamp(max(wet*(1.-.53*rv_air.z),feed*.87)*(1.-wipe*.985),0.,1.);
	float focus=1.-smoothstep(.009,.049,span);
	// Sparse moving heads, pinned satellites and thin connecting trails.
	vec2 q=pane*vec2(38.,29.);
	q.x+=.22*sin(24.*pane.y+pane.x*8.)+.085*sin(81.*pane.y);
	float col=rv_seed(vec2(floor(q.x),.765));
	q.y+=8.4*col+rv_seconds*(.15+col*.68)*(.19+.81*wet);
	vec2 id=floor(q);
	vec2 o=fract(q)-.5+(vec2(rv_seed(id),rv_seed(id.yx+18.))-.5)*.55;
	float roll=rv_seed(id+.17);
	o.x+=.045*sin(51.*pane.y+col*47.);
	float trail=(1.-smoothstep(.0,.041,abs(o.x)))*smoothstep(.06,.28,o.y)*(1.-smoothstep(.29,.48,o.y))*roll;
	o*=vec2(1.,.72+.23*roll);
	float r2=dot(o,o);
	float shape=1.-smoothstep(.002,.012+.033*roll,r2);
	float bead=shape*smoothstep(.19,.73,roll)*film*focus*(.45+.55*rv_seed(id+7.));
	vec2 fine=mat2(vec2(.8,.6),vec2(-.6,.8))*pane*86.;
	vec2 seed=floor(fine);
	vec2 mote=fract(fine)-.5+(vec2(rv_seed(seed),rv_seed(seed.yx+.83))-.5)*.66;
	float dew=(1.-smoothstep(.001,.022,dot(mote,mote)))*rv_seed(seed+17.)*film*focus;
	vec2 lobe=o+vec2(.066,.071);
	float shine=exp(-195.*dot(lobe,lobe))*bead;
	float glint=shine+.45*dew+.26*bead*smoothstep(.015,.14,o.y);
	// Vary the direction of the hoarfrost along the seal. Leave a clear sight line.
	float rib=rv_seed(floor(pane*vec2(49.,18.)));
	vec2 grain=pane*vec2(289.,171.)+rib*8.;
	float needle=abs(fract(grain.x+.72*abs(fract(grain.y)-.5))-.5);
	float filigree=.37+.28*rv_seed(floor(grain))+.19*rib+.16*smoothstep(.18,.5,needle);
	float frostline=smoothstep(.13,.93,seal+.46*(filigree-.61));
	float crystals=frostline*max(frost,rv_roof ? 0. : rv_frost)*filigree*(1.-wipe*.92);
	float salt=residue*seal*(1.-wipe)*filigree;
	float slush=film*(seal*(.33+.24*col)+.54*trail*focus);
	NORMAL=normalize(NORMAL+vec3(o.x,-o.y,0.)*bead*1.84);
	ROUGHNESS=mix(.105-.06*film,.65,clamp(crystals+slush*.24+.48*salt,0.,1.));
	ALBEDO=mix(vec3(.13,.178,.19),vec3(.61,.72,.78),crystals)+vec3(.15,.132,.116)*slush;
	ALBEDO=mix(ALBEDO,vec3(.38,.32,.23),salt*.52);
	vec3 light=mix(rv_horizon,vec3(.72,.8,.84),.63);
	if(glint>.01)light+=min(rv_return(rv_p,reflect(normalize(rv_p-INV_VIEW_MATRIX[3].xyz),rv_n),.59),vec3(.95));
	EMISSION+=light*glint+(.27*rv_tint+.39*light)*crystals+.11*rv_tint*slush;
	ALPHA=clamp((rv_inside ? .076 : .13)+.027*film+.335*bead+.242*dew+.63*crystals+.15*salt+.14*slush,.07,.73);
	SPECULAR=rv_inside ? .18 : .42;
}
