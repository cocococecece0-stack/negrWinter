float rv_bare = smoothstep(.29,.81,METALLIC);
float rv_paint = (1.-smoothstep(.28,.53,ROUGHNESS))*(1.-rv_bare);
ROUGHNESS = mix(ROUGHNESS,mix(.272,.186,WorldWetness),rv_paint);
SPECULAR = mix(.38,.53,rv_bare);
EMISSION /= 1.+.24*max(EMISSION.r,max(EMISSION.g,EMISSION.b));
