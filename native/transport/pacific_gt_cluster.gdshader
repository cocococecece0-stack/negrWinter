shader_type spatial;
render_mode cull_disabled;
uniform sampler2D panel : source_color, filter_linear_mipmap;
uniform float kmh = 0.0;
const int masks[10] = {63,6,91,79,102,109,125,7,127,111};
float rect(vec2 p, vec2 center, vec2 extent) {
 vec2 edge=abs(p-center)-extent;
 return 1.0-smoothstep(-.018,.018,max(edge.x,edge.y));
}
float digit_shape(vec2 p,int n) {
 int s=masks[clamp(n,0,9)]; float d=0.0;
 if((s&1)!=0){d=max(d,rect(p,vec2(.5,.08),vec2(.29,.05)));}
 if((s&2)!=0){d=max(d,rect(p,vec2(.81,.285),vec2(.075,.16)));}
 if((s&4)!=0){d=max(d,rect(p,vec2(.81,.715),vec2(.075,.16)));}
 if((s&8)!=0){d=max(d,rect(p,vec2(.5,.92),vec2(.29,.05)));}
 if((s&16)!=0){d=max(d,rect(p,vec2(.19,.715),vec2(.075,.16)));}
 if((s&32)!=0){d=max(d,rect(p,vec2(.19,.285),vec2(.075,.16)));}
 if((s&64)!=0){d=max(d,rect(p,vec2(.5,.5),vec2(.29,.044)));}
 return d;
}
void fragment(){
 float authored=texture(panel,UV).r;
 if(UV.x>.529 && UV.x<.639 && UV.y>.155 && UV.y<.753){authored=0.;}
 vec2 q=(UV-vec2(.493,.182))/vec2(.18,.533);
 if(q.x>=0. && q.x<=1. && q.y>=0. && q.y<=1.) {
  int speed=int(clamp(round(kmh),0.,999.));
  int digits=speed>=100 ? 3 : (speed>=10 ? 2 : 1);
  float p=q.x*3.-(3.-float(digits))*.5;
  int column=int(floor(p));
  if(p>=0. && column<digits){
   int tail=digits-1-column;
   int digit=(tail==2 ? speed/100 : (tail==1 ? speed/10 : speed))%10;
   authored=max(authored,digit_shape(vec2(fract(p),q.y),digit));
  }
 }
 ALBEDO=vec3(.025,.029,.034); ROUGHNESS=.55;
 EMISSION=vec3(.9,.29,.069)*authored*.82;
}

