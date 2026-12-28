// All dimensions in metres, U east, V north (-Z). The same plates serve the
// streamed city batch and the raised M10 pedestrian strip. No per-tile state.
#include "res://native/morozov_press.gdshaderinc"
uniform sampler2D ground_ch : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D ground_xyar : repeat_disable, filter_linear_mipmap;

// 16 wrapped pixels on all sides. Choose mips from the continuous surface,
// not the discontinuity in fract(). Clamp before a tap could see another tile.
void ground_plate(vec2 coordinates, vec2 cell, float size_m, float pixel_m, out vec4 ch, out vec4 xyar) {
	vec2 uv = (cell*768.+16.+fract(coordinates/size_m)*736.)/1536.;
	float mip = clamp(log2(max(1.,pixel_m*(736./size_m))),0.,4.);
	ch = textureLod(ground_ch,uv,mip);
	xyar = textureLod(ground_xyar,uv,mip);
}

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
	float path_m = gallery ? 2.39 : 3.64;
	float path = abs(edge-path_m);
	float storm = smoothstep(.54,.94,frost_level);
	float drift = clamp((wind-.71)*2.2,-.62,.53);
	float compact = 1.-smoothstep(.62,2.58,path+drift);
	float door = 0.;
	if (gallery) {
		float entry_z = min(abs(pos.y-35.),abs(pos.y-71.));
		door = 1.-smoothstep(.64,1.62,entry_z+.23*drift);
		compact = max(compact,door);
	}
	float fade = 1.-smoothstep(22.,59.,range_m);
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
		float melt = .69*compact+.35*zone.w-.50*zone.x-.44*storm;
		float height = elevation + (.46-crust.a)*.94-.42*drift;
		float bare = smoothstep(.19,.66,melt+height)*compact*fade;
		float ice = smoothstep(.08,.45,.28+height*.53-melt*.19+.22*(1.-grain.b));
		ice *= compact*(1.-.66*storm)*fade;
		vec3 stone = slab.rgb*vec3(.92,1.02,1.17)*(1.-.26*ice);
		col = mix(col,stone,bare);
		col *= 1.-.16*ice;
		bump.xy = mix(bump.xy,grain.rg,bare);
		bump.xy = mix(bump.xy,vec2(.5),.57*ice);
		rough = mix(mix(rough,grain.a,bare),.198,ice);
		ao = mix(ao,grain.b,bare);
		if (path<.78 && px<.044) {
			vec2 heading = vec2(lateral ? -sign(cell.y) : sign(cell.x),1.);
			float weight = (1.-smoothstep(.012,.044,px))*(1.-.36*storm)*(1.-.84*bare);
			boot_track(vec2(edge-path_m-.29,axis),heading,lateral,zone.y,weight,px,col,rough,bump,ao);
		}
	}
	// Salty splashback, confined to the bank next to the actual kerb.
	col *= 1.-vec3(.23,.29,.32)*brine*(.49+zone.z*.58)*fade;
}
