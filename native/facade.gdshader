shader_type spatial;
uniform sampler2D stone : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D relief : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 w;
varying vec3 n;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec2 uv=vec2(abs(n.z)>.5?w.x:w.z,w.y)/vec2(2.4,3.65);
 vec2 f=fract(uv);
 vec2 id=floor(uv);
 float t=fract(sin(dot(id,vec2(51.7,73.17))+floor(w.x*n.x+w.z*n.z))*146.41);
 vec3 color=texture(stone,uv*.55).rgb;
 ALBEDO=color*vec3(.31,.35,.42);
 NORMAL_MAP=texture(relief,uv*.55).rgb;
 ROUGHNESS=.74;
 if(abs(n.y)<.5&&f.x>.135&&f.x<.865&&f.y>.18&&f.y<.87){
  float bar=step(.021,abs(f.x-.5))*step(.018,abs(f.y-.71));
  float lightstep=step(.49,t);
  vec2 interior=f+VIEW.xy*.23;
  float blinds=step(.31,fract(f.y*14.))*step(.75,t);
  float curtains=smoothstep(.12,.3,abs(interior.x-.5));
  vec3 warmth=mix(vec3(1.,.59,.26),vec3(.45,.77,1.),step(.96,t));
  ALBEDO=vec3(.038,.066,.103)*bar;
  ROUGHNESS=.16;
  METALLIC=.68;
  NORMAL_MAP=vec3(.5,.5,1.);
  EMISSION=warmth*(.31+t*t*1.4)*bar*lightstep*(1.-.52*blinds)*(.21+f.y*.62)*(1.-.7*curtains);
 }
}
