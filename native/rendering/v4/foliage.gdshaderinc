float rv_distant=smoothstep(14.,86.,length(VERTEX));
ALPHA_SCISSOR_THRESHOLD=clamp(ALPHA_SCISSOR_THRESHOLD+.038*(1.-rv_distant),.215,.52);
ROUGHNESS=mix(ROUGHNESS,max(.435,ROUGHNESS*.85),WorldWetness);
BACKLIGHT=ALBEDO*vec3(.16,.21,.098)*(1.-.52*CityLightPhase);
ALBEDO*=1.-.07*WorldWetness;
