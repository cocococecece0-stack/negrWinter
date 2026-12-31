shader_type spatial;
render_mode cull_disabled;
varying vec2 pos;
void vertex(){pos=VERTEX.xz;}
float ripples(vec2 p) {
    return sin(dot(p,vec2(.67,.23))*1.91+TIME*.86)+.46*sin(dot(p,vec2(-.31,.72))*5.32-TIME*1.12);
}
void fragment(){
    float d=length(VERTEX);
    float wet=ripples(pos);
    float far_mix=smoothstep(37.,455.,d);
    vec3 color=mix(vec3(.026,.068,.103),vec3(.078,.146,.212),far_mix);
    float grazing=pow(1.-abs(dot(NORMAL,VIEW)),3.);
    float path=exp(-.0023*pow(pos.x+17.,2.))*(.68+.30*sin(pos.y*.94+wet));
    ALBEDO=color;
    NORMAL_MAP=vec3(.5+.032*sin(pos.y*1.6+TIME),.5+.021*wet,1.);
    NORMAL_MAP_DEPTH=.83*(1.-.66*far_mix);
    ROUGHNESS=.26-.075*grazing;
    METALLIC=.12;
    EMISSION=vec3(.012,.024,.039)+vec3(.045,.080,.105)*grazing+vec3(.22,.125,.047)*path*.30+vec3(.018,.055,.062)*(.5+.5*wet)*grazing*(1.-far_mix);
}
