// All dimensions in metres, U east, V north (-Z). The same plates serve the
// streamed city batch and the raised M10 pedestrian strip. No per-tile state.
#include "res://native/morozov_press.gdshaderinc"
#include "res://native/morozov_plate.gdshaderinc"
#include "res://native/environment/prints.gdshaderinc"

void winter_path(vec2 pos, float px, float range_m, float frost_level, vec4 zone,
		float wind, bool gallery, inout vec3 col, inout float rough,
		inout vec3 bump, inout float ao) {
	vec2 cell = mod(pos+50.,100.)-50.;
	vec2 block = abs(cell);
	vec2 uv_m = vec2(pos.x,-pos.y);
	bool lobby = abs(pos.x)<21. && abs(pos.y)<21.;
	if (lobby) block.y = 50.;
	if (gallery) block.x = abs(pos.x);
	bool lateral = block.y<block.x;
	float edge = min(block.x,block.y)-(lobby ? 5. : 7.);
	float axis = lateral ? pos.x : -pos.y;
	float path_m = lobby ? 2.1 : (gallery ? 2.39 : 3.64);
	float path = abs(edge-path_m);
	float storm = smoothstep(.54,.94,trapped_snow(frost_level));
	float drift = clamp((wind-.71)*2.2,-.56,.53);
	float compact = 1.-smoothstep(.62,2.58,path+drift);
	float door = 0.;
	if (gallery) {
		float entry_z = min(abs(pos.y-35.),abs(pos.y-71.));
		door = 1.-smoothstep(.64,1.62,entry_z+.23*drift);
		compact = max(compact,door);
	}
	// Branch off the main footway at actual building axes. Open courts
	// retain windblown snow between the loading apron and the rear walk.
	float transverse = max(block.x,block.y);
	float quay = smoothstep(.47,.79,zone.y);
	float crossing = abs(transverse-29.);
	float return_m = abs(transverse-43.4);
	float spread = mix(1.67,5.24,quay);
	float apron = (1.-smoothstep(.42,spread,crossing+drift*.61))
			*smoothstep(.12,2.4,edge)*(1.-smoothstep(12.,16.,edge));
	float court = (1.-smoothstep(.37,2.31+quay,return_m+drift))*smoothstep(1.,4.,edge);
	float branch = (gallery || lobby) ? 0. : max(apron,court*.86);
	compact = max(compact,branch);
	door = max(door,branch);
	float fade = 1.-smoothstep(25.,63.,range_m);
	float ridge = 1.-smoothstep(.04,1.27,abs(edge-.44)+drift*.47);
	float brine = (1.-smoothstep(-.4,1.92,edge+drift))*(1.-.53*storm);
	// The darker low spots are visible under a shallow crust. The old snow
	// retains the measured OpenGL relief and occlusion of walking tracks.
	col *= vec3(.86,.91,.96) * (1.-.19*compact-.11*ridge);
	rough = mix(.93,.69,compact);
	if (fade<.005 || (path>3.45 && edge>1.98 && door<.01)) return;
	vec4 crust;
	vec4 packed;
	ground_plate(uv_m,vec2(1.),2.,px,crust,packed);
	float travelled = max(compact,ridge*.63);
	float old = clamp(.2+travelled*(.79-.55*storm)+.31*(.51-crust.a),0.,1.)*fade;
	old *= 1.-smoothstep(2.42,3.44,path)*(1.-ridge)*(1.-door);
	vec3 dust = mix(vec3(.92,.96,1.),vec3(.62,.49,.36),brine*(.48+.44*zone.z));
	col = mix(col,crust.rgb*dust,old);
	rough = mix(rough,packed.a,old);
	ao = mix(1.,packed.b,old);
	// snow_01 has a small mean slope baked into the scan. Restore the
	// tangent plane so a repeating tile doesn't lean towards one light.
	bump.xy = mix(bump.xy,clamp(packed.rg-vec2(.083,.092),vec2(.08),vec2(.92)),old*.84);
	if (compact>.001) {
		bool works = zone.y>.62 || zone.x<.16;
		vec4 slab;
		vec4 grain;
		ground_plate(uv_m,works ? vec2(0.,1.) : vec2(1.,0.),works ? 2. : 1.92,px,slab,grain);
		float elevation = (slab.a-(works ? .50 : .58))*(works ? 2.8 : 1.74);
		// Snow settles in recesses and on the shoulders first. Salt lowers
		// the clearing threshold, while refrozen runoff fills low paver joints.
		float melt = .81*compact+.38*zone.w-.48*zone.x-.52*storm;
		float height = elevation + (.46-crust.a)*.94-.42*drift;
		float joints = (1.-smoothstep(.29,.59,slab.a))*(1.-smoothstep(.53,.88,grain.b));
		float bare = smoothstep(.12,.58,melt+height+.17*branch-.19*joints)*compact*fade;
		float ice = smoothstep(.085,.38,.23-height*.42-melt*.09+.23*(1.-grain.b));
		float runoff = smoothstep(.04,.29,.53-crust.a+.24*drift-.13*elevation);
		ice = max(ice*.72,runoff);
		ice *= compact*(1.-.68*storm)*(.61+.37*bare)*fade;
		vec3 stone = slab.rgb*vec3(.975,.963,.948)*(1.-.26*ice);
		stone *= 1.-joints*(.33-.14*storm);
		stone *= mix(vec3(1.),vec3(.78,.645,.536),branch*zone.z);
		col = mix(col,stone,bare);
		col += vec3(.078,.088,.097)*joints*(1.-bare)*compact;
		col *= 1.-.46*ice;
		bump.xy = mix(bump.xy,grain.rg,bare);
		bump.xy = mix(bump.xy,vec2(.5),.76*ice);
		float slab_r = mix(clamp(.58+.39*grain.a,.8,.96),.4+.2*grain.a,runoff);
		rough = mix(mix(rough,slab_r,bare),.093,ice);
		ao = mix(ao,grain.b,bare);
		if (apron>.23 && branch>.23 && px<.034) {
			float curb_axis = lateral ? cell.x : cell.y;
			float lane = curb_axis-sign(curb_axis)*29.;
			vec2 heading = vec2(lateral ? sign(cell.x) : -sign(cell.y),1.);
			boot_track(vec2(lane,lateral ? -pos.y : pos.x),heading,!lateral,zone.y,
				(1.-smoothstep(.012,.034,px))*(1.-bare*.83)*branch,px,col,rough,bump,ao);
		}
		if (path<.78 && px<.044) {
			vec2 heading = vec2(lateral ? -sign(cell.y) : sign(cell.x),1.);
			float weight = (1.-smoothstep(.012,.044,px))*(1.-.36*storm)*(1.-.84*bare);
			boot_track(vec2(edge-path_m-.29,axis),heading,lateral,zone.y,weight,px,col,rough,bump,ao);
		}
	}
	recent_pressure(pos,px,range_m,.94,col,rough,bump,ao);
	// Salty splashback, confined to the bank next to the actual kerb.
	col *= 1.-vec3(.23,.29,.32)*brine*(.49+zone.z*.58)*fade;
}
