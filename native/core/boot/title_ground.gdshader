shader_type spatial;
// Only the title's little scenic plate. Real scans in metric UVs, never a
// baked menu image or an imported photograph of another game's menu.
uniform sampler2D snow : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D grit : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D grit_normal : hint_normal, repeat_enable, filter_linear_mipmap;
varying vec3 wp;
varying vec3 slope;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; slope=normalize(mat3(MODEL_MATRIX)*NORMAL);}
void fragment(){
    vec2 q=wp.xz;
    float scatter=texture(grit,q*.13).r;
    float lane=(1.-smoothstep(.7,2.65,abs(q.x-1.5-.13*q.y)))*(1.-smoothstep(5.,34.,length(q)));
    float powder=smoothstep(.49,.88,slope.y)*(1.-.91*lane)*smoothstep(-6.5,-1.,wp.y);
    powder*=smoothstep(.085,.23,scatter+.13+.065*sin(q.x*1.14+q.y*.46));
    vec3 stone=texture(grit,q*.44).rgb*vec3(.64,.72,.83);
    vec3 ice=texture(snow,q*.30).rgb*vec3(.83,.92,1.);
    ALBEDO=mix(stone,ice,powder);
    ROUGHNESS=mix(.73-.42*lane,.88,powder);
    NORMAL_MAP=texture(grit_normal,q*.48).rgb;
    NORMAL_MAP_DEPTH=.72*(1.-.67*powder);
    AO=.85+.15*powder;
}
