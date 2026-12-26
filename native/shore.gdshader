shader_type spatial;
uniform sampler2D rock:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D sand:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D normals:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
varying vec2 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
 vec2 uv=p*.095;
 float crests=texture(rock,p*.008).r;
 float tide=sin(length(p)*.24+crests*6.+TIME*.62);
 vec2 flow=texture(normals,p*.069+TIME*.006).rg-.5;
 vec3 n=texture(normals,uv+flow*.34).rgb;
 vec3 detail=texture(rock,uv).rgb;
 vec3 light=texture(sand,uv*.43).rgb;
 float patch=smoothstep(.14,.49,crests+.08*tide);
 vec3 biome=mix(vec3(.09,.31,.23),vec3(.68,.2,.07),smoothstep(-160.,324.,p.x));
 biome=mix(biome,vec3(.9,1.,1.25),smoothstep(510.,785.,-p.y));
 biome=mix(biome,vec3(.88,.62,.26),smoothstep(530.,770.,p.y));
 ALBEDO=mix(detail,light,patch)*biome;
 float pool=smoothstep(.21,.46,crests)*smoothstep(.3,.86,tide);
 NORMAL_MAP=vec3(mix(n.xy,.5+flow*.33,pool),n.z);
 ROUGHNESS=mix(.74,.085,pool);
 METALLIC=.51*pool;
 EMISSION=vec3(.04,.33,.38)*pool*.31;
}
