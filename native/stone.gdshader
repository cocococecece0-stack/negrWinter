shader_type spatial;
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic,repeat_enable;
uniform float wet=0.8;
varying vec3 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec2 p=world.xz;
 vec2 q=p/3.45;
 vec3 rgb=texture(rock,q).rgb;
 float rough=texture(grain,q).r;
 float pool=smoothstep(.18,.51,texture(grain,p*.039).r+.22*texture(rock,p*.101).r)*wet;
 vec3 norm=texture(relief,q).rgb;
 vec2 ripple=vec2(0.);
 for(int i=0;i<2;i++){
  vec2 cell=p*(1.4+float(i)*.7)+float(i)*3.37;
  vec2 id=floor(cell);
  float seed=fract(sin(dot(id,vec2(71.34,51.47)))*296.736);
  float age=fract(TIME*1.35+seed*13.);
  vec2 delta=fract(cell)-.5+vec2(seed-.5,fract(seed*37.)-.5)*.35;
  float r=length(delta);
  ripple+=normalize(delta+vec2(.0001))*sin((r-age*.32)*120.)*(1.-age)*exp(-abs(r-age*.32)*26.)*.085;
 }
 NORMAL_MAP=vec3(mix(norm.xy,vec2(.5),pool*.85)+ripple*wet,norm.z);
 ALBEDO=rgb*mix(vec3(.79,.84,.92),vec3(.16,.22,.29),pool);
 ROUGHNESS=mix(.28+rough*.57,.075+rough*.07,pool);
 METALLIC=.12+.69*pool;
 // Stretched reflections from the two rows of amber street lights.
 vec3 eye=CAMERA_POSITION_WORLD-world;
 vec2 ray=normalize(eye.xz+vec2(.0001));
 float reflect_light=0.;
 for(int side=-1;side<=1;side+=2){
  float x=float(side)*7.7;
  float z=round((p.y-14.)/14.)*14.+14.;
  vec2 off=vec2(x,z)-p;
  float a=abs(dot(off,vec2(ray.y,-ray.x)))+abs(norm.x-.5)*1.3;
  reflect_light+=exp(-a*3.2)*exp(-abs(dot(off,ray))*.44);
 }
 EMISSION=vec3(1.,.36,.074)*reflect_light*pool*2.8;
}
