shader_type spatial;
render_mode cull_disabled, shadows_disabled, diffuse_lambert, specular_disabled;
// Baked linear mineral/vegetation tint + signed elevation (metres). Sample
// by integer coordinate: a 200 m relocation changes neither phase nor height.
uniform sampler2D topography : filter_nearest,repeat_disable;
uniform vec2 centre;
uniform vec4 rift_bounds;
varying vec2 station;
uniform sampler2D divide : filter_linear, repeat_disable;

vec4 elevation(ivec2 c,ivec2 lim) {
	vec4 core=texelFetch(topography,clamp(c,ivec2(0),lim),0);
	ivec2 radius=abs(c-lim/2);
	float rim=float(max(radius.x,radius.y)-240)*25.;
	if (rim<550.) return core;
	// 25 m shelf, centred on a 100 m survey. Overlap the two grids
	// before reaching the last sample so no boundary texel is extruded.
	vec2 atlas=(vec2(c-lim/2)*.25+vec2(100.5))/201.;
	return mix(core,textureLod(divide,atlas,0.),smoothstep(550.,925.,rim));
}
varying vec3 cover;
varying float span;
void vertex(){
	vec2 site=centre+VERTEX.xz;
	station=site;
	ivec2 lim=textureSize(topography,0)-ivec2(1);
	ivec2 cell=ivec2(round((site-vec2(-4950.,-2650.))/25.))+ivec2(38);
	vec4 survey=elevation(cell,lim);
	span=length((MODEL_MATRIX*vec4(VERTEX,1.)).xz-CAMERA_POSITION_WORLD.xz);
	// The streamed mesh also has a 25 m stride. Tuck the duplicate
	// strip below it until its stitched outskirts are passed.
	float settle=1.-smoothstep(940.,1240.,span);

	// The source mesh is flat; this is the grade of the same 25 m survey
	// that displaces it, including the overlap with the outer divide.
	vec4 rim=vec4(elevation(cell+ivec2(1,0),lim).a,elevation(cell-ivec2(1,0),lim).a,
		elevation(cell+ivec2(0,1),lim).a,elevation(cell-ivec2(0,1),lim).a);
	float dx=rim.x-rim.y;
	float dz=rim.z-rim.w;
	// Relax high-frequency crest spikes only beyond the last physical
	// ring. Never lift a valley into a road or move a water level.
	float crest=clamp(survey.a-dot(rim,vec4(.25))-1.25,0.,11.);
	float grade=smoothstep(1300.,1670.,span)*smoothstep(36.,120.,survey.a);
	VERTEX.y=survey.a-.35-2.1*settle-crest*grade*.72;
	NORMAL=normalize(vec3(-dx,50.,-dz));
	// shelf.gd baked a fixed northwest sun for the miniature map. The
	// gameplay shell already sees a moving key; lift most of that baked
	// shade instead of lighting the same mountainside a second time.
	float stamp=.48+.52*max(dot(NORMAL,normalize(vec3(-.7,.75,.45))),0.);
	cover=min(vec3(.9),survey.rgb*mix(1.,1./max(.18,pow(stamp,2.2)),.76));
	// Broad bedding on exposed ridges, cooler debris at the feet. Use
	// the survey Laplacian already fetched, never displace the horizon.
	float outside=smoothstep(600.,1050.,length(site-vec2(6125.,3025.)));
	float range=outside*smoothstep(980.,1550.,span)*smoothstep(28.,96.,survey.a);
	float relief=survey.a-dot(rim,vec4(.25));
	float lee=1.-smoothstep(-3.4,1.,relief);
	float scree=smoothstep(.15,.63,1.-NORMAL.y);
	float strata=.5+.5*sin(survey.a*.092+site.x*.007-site.y*.004);
	vec3 stone=mix(vec3(.82,.84,.87),vec3(1.14,1.057,.94),strata);
	cover*=mix(vec3(1.),mix(vec3(1.),stone,scree)*mix(vec3(1.),vec3(.77,.86,.9),lee*.52),range);
	// Tint only, downstream of the height and normal solve. Follow drainage
	// and the loaded survey instead of repeating a synthetic mountain band.
	float shoulder=smoothstep(.16,.6,1.-NORMAL.y);
	float windward=clamp(dot(NORMAL.xz,vec2(.84,-.49))+.27,0.,1.);
	vec3 strata_tint=mix(vec3(.62,.76,.89),vec3(1.16,1.05,.89),windward);
	cover*=mix(vec3(1.),strata_tint,range*shoulder*(.48+.44*lee));
}
void fragment(){
	if(span<875.)discard;
	// Only the live Noctis inset replaces the flat 25 m city samples.
	if(all(greaterThanEqual(station,rift_bounds.xy)) && all(lessThan(station,rift_bounds.zw))) discard;
	ALBEDO=cover;
	ROUGHNESS=.94;
}
