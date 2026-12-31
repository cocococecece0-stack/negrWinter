float rv_distant=smoothstep(14.,86.,length(VERTEX));
ALPHA_SCISSOR_THRESHOLD=clamp(ALPHA_SCISSOR_THRESHOLD+.038*(1.-rv_distant),.215,.52);
ROUGHNESS=mix(ROUGHNESS,max(.435,ROUGHNESS*.85),WorldWetness);
BACKLIGHT=ALBEDO*vec3(.16,.21,.098)*(1.-.52*CityLightPhase);
ALBEDO*=1.-.07*WorldWetness;
float rv_up=smoothstep(.3,.87,rv_n.y);
ROUGHNESS=mix(ROUGHNESS,.214,rv_up*rv_ice);
ALBEDO=mix(ALBEDO,vec3(.53,.586,.64),rv_up*SnowCover*.42);
