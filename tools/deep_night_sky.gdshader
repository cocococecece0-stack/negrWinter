shader_type sky;
uniform sampler2D pano : filter_linear_mipmap, repeat_enable;
uniform float storm : hint_range(0.,1.) = .45;
uniform float dawn : hint_range(0.,1.) = 0.;
float hash21(vec2 p) {
 vec3 q=fract(vec3(p.xyx)*.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p) {
 vec2 i=floor(p), f=fract(p);
 f=f*f*(3.-2.*f);
 return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),f.x),
            mix(hash21(i+vec2(0.,1.)),hash21(i+1.),f.x),f.y);
}
float fbm(vec2 p) {
 float n=0., a=.52;
 mat2 rot=mat2(vec2(.79,.61),vec2(-.61,.79));
 for(int i=0;i<5;i++){n+=a*noise2(p);p=rot*p*2.07+vec2(11.17,7.38);a*=.50;}
 return n;
}
void sky(){
 vec3 d=normalize(EYEDIR);
 vec2 uv=SKY_COORDS;
 uv.x=fract(uv.x+.26);
 vec3 hdr=texture(pano,uv).rgb;
 hdr=hdr/(1.+hdr*.24);
 float lum=dot(hdr,vec3(.2126,.7152,.0722));
 float elev=max(d.y,0.);
 vec3 horizon=mix(vec3(.31,.29,.29),vec3(.48,.47,.41),dawn);
 vec3 zenith=mix(vec3(.063,.104,.17),vec3(.13,.28,.46),dawn);
 vec3 base=mix(horizon,zenith,pow(elev,.40));
 base=mix(base, mix(hdr,vec3(lum),.37)*mix(.30,.65,dawn),.23);
 // Two unanimated cloud strata are sampled in the directional sky, not as a
 // camera-facing screen texture. Recompute radiance only on weather changes.
 vec2 plane=d.xz/max(.075,elev+.13);
 vec2 domain=plane*1.65+vec2(8.3,5.4);
 float turbulence=fbm(domain*.73);
 float cumulus=fbm(domain+vec2(turbulence*1.8,-turbulence*1.5));
 float cirrus=fbm(plane*vec2(1.7,7.1)+vec2(21.6,-8.2));
 float deck=smoothstep(mix(.59,.36,storm),mix(.83,.61,storm),cumulus);
 float whisp=smoothstep(.59,.81,cirrus)*(1.-storm)*.28;
 vec3 axis=normalize(vec3(.237,.441,-1.));
 float phase=pow(max(dot(d,axis),0.),5.);
 float light_edge=clamp((cumulus-fbm(domain+vec2(-.10,.12)))*4.+.52,0.,1.);
 vec3 shaded=mix(vec3(.15,.18,.23),vec3(.39,.42,.43),dawn);
 vec3 lit=mix(vec3(.38,.35,.32),vec3(.64,.62,.57),dawn);
 vec3 cloud=mix(shaded,lit,light_edge*.56+phase*.38)*(1.-storm*.23);
 base=mix(base,cloud,clamp(deck+whisp,0.,.97)*smoothstep(-.02,.13,d.y));
 // Preserve the central story eclipse at a more plausible apparent radius.
 // The dark disc and soft corona are occluded naturally by thick cloud.
 float r=length(d-axis);
 float disk=1.-smoothstep(.0565,.058,r);
 float edge=abs(r-.0575);
 vec3 glow=vec3(1.,.62,.36)*(1.7*exp(-edge*380.)+.065*exp(-edge*28.));
 float mask=(1.-dawn)*(1.-deck*.87);
 base=mix(base,vec3(.008,.011,.019),disk*mask)+glow*mask;
 // A capture-only midnight grade in the actual directional sky; stars remain world-locked.
 vec3 night=base*vec3(.041,.064,.128);
 vec2 star_uv=SKY_COORDS*vec2(1200.,600.);
 vec2 star_cell=floor(star_uv);
 vec2 star_dist=fract(star_uv)-.5;
 float star_chance=step(.986,hash21(star_cell));
 float star=star_chance*(1.-smoothstep(.035,.35,length(star_dist)))*smoothstep(.08,.5,elev)*(1.-deck*.75);
 COLOR=max(night+vec3(.61,.76,1.)*star*.21,vec3(.0008));
}
