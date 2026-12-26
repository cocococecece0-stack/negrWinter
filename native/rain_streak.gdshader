shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;
uniform vec4 streak_tint : source_color = vec4(.66,.77,.88,.6);
void vertex() {
  vec3 pos=MODEL_MATRIX[3].xyz;
  vec3 right=normalize(INV_VIEW_MATRIX[0].xyz);
  vec3 up=normalize(vec3(-.14,1.,.03));
  float scale=length(MODEL_MATRIX[0].xyz);
  VERTEX=(inverse(MODEL_MATRIX)*vec4(pos+right*VERTEX.x*scale+up*VERTEX.y*scale,1.)).xyz;
}
void fragment(){
 // A refractive-looking streak, thin luminous core, finite feathered tail.
 float x=UV.x-.5 + (UV.y-.5)*.21;
 float core=exp(-x*x*120.);
 float taper=smoothstep(0.,.12,UV.y)*(1.-smoothstep(.68,1.,UV.y));
 float bright=.36+.64*smoothstep(.22,.74,UV.y);
 ALBEDO=streak_tint.rgb*bright;
 ALPHA=core*taper*streak_tint.a;
}
