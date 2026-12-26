shader_type sky;
uniform sampler2D pano:filter_linear_mipmap,repeat_enable;
uniform float storm=0.45;
uniform float dawn=0.;
void sky(){
 vec3 d=EYEDIR;
 vec2 uv=SKY_COORDS;
 uv.x+=.26;
 vec3 sky=texture(pano,uv).rgb;
 sky=mix(sky*vec3(.56,.68,.96),vec3(.075,.109,.183)*sqrt(length(sky)),storm*.68);
 sky*=.47+dawn*.95;
 vec3 axis=normalize(vec3(.237,.441,-1.));
 float dist=length(d-axis);
 float e=abs(dist-.113);
 vec3 halo=vec3(1.,.42,.105);
 sky+=halo*(.013/(e+.004))*smoothstep(.07,.112,dist);
 sky=mix(sky,vec3(.013,.012,.039), (1.-smoothstep(.111,.114,dist))*(1.-dawn));
 sky+=halo*exp(-e*490.)*4.;
 sky+=vec3(.56,.23,.068)*exp(-abs(d.y-.01)*15.);
 float stars=fract(sin(dot(floor(uv*vec2(1650.,825.)),vec2(37.,58.)))*427.41);
 sky+=vec3(.58,.76,1.)*smoothstep(.997,1.,stars)*smoothstep(.1,.45,d.y)*step(.116,dist);
 COLOR=sky;
}
