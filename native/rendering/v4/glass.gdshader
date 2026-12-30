shader_type spatial;
render_mode cull_disabled,depth_draw_never,specular_schlick_ggx;
#include "res://native/rendering/v4/inputs.gdshaderinc"
uniform float rv_blade = 0.;
uniform float rv_speed = 0.;
varying vec3 local;
void vertex(){local=VERTEX;}
float swept(vec2 uv, vec2 hinge) {
	vec2 p = uv-hinge;
	float r = length(p);
	float arc = atan(p.y,-p.x);
	float trail = smoothstep(.03,.17,arc)*(1.-smoothstep(1.2,1.31,arc));
	float blade = 1.-smoothstep(.018,.124,abs(arc-rv_blade-.18));
	return max(blade,.76*trail)*smoothstep(.057,.12,r)*(1.-smoothstep(.407,.448,r));
}
void fragment() {
	vec2 plane=vec2(local.x,dot(local.yz-vec2(1.068,-.916),vec2(.721,.693)));
	bool front=local.z<-.18;
	if(!front) plane=local.zy;
	float facing=abs(dot(VIEW,NORMAL));
	float cleared=front ? max(swept(plane,vec2(-.164,0.)),swept(plane,vec2(.47,0.))) : 0.;
	vec2 st=plane*vec2(61.,48.);
	vec2 cell=floor(st);
	float seed=rv_seed(cell);
	float clock=TIME*(.28+min(.61,abs(rv_speed)*.021));
	float weight=1.-smoothstep(.014,.081,length(fwidth(plane)));
	vec2 p=fract(st)-.5-vec2(seed-.5,rv_seed(cell.yx+21.)-.5)*.47;
	p.y+=.154*(fract(clock*.7+seed)-.5);
	float rim=smoothstep(.072,.17,length(p))*(1.-smoothstep(.18,.255,length(p)));
	float rain=rv_air.y*(1.-cleared)*weight;
	float bead=rain*smoothstep(.18,.59,seed)*rim;
	vec3 n=FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL=normalize(n+vec3(p.x,-p.y,0.)*bead*1.16);
	ROUGHNESS=.081+.054*rain+.19*bead;
	SPECULAR=.35;
	ALBEDO=vec3(.038,.089,.102)+bead*vec3(.19,.23,.26);
	ALPHA=clamp(.129+.37*pow(1.-min(facing,1.),3.)+.29*bead+.044*rain,.115,.62);
}
