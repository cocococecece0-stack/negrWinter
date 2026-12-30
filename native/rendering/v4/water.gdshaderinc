// Original Xinhai reflection ray + depth absorption, including ferry wakes.
// Bridge clearances follow canal_distance(), never draw over pier silhouettes.
float rv_pier = abs(abs(mod(p.x+50.,100.)-50.)-4.12);
float rv_edge = min(bank,rv_pier+max(0.,7.4-abs(p.y)));
float rv_crest = smoothstep(.025,.118,length(slope));
float rv_foam = (1.-smoothstep(.05,.82,rv_edge))*rv_crest*near_wave*(.24+.24*rv_air.y);
ALBEDO=mix(ALBEDO,vec3(.43,.55,.52),rv_foam);
ROUGHNESS=clamp(ROUGHNESS+rv_foam*.47+rv_air.y*.049,.091,.72);
RADIANCE.rgb*=vec3(.92,.965,.982)*(1.-.24*rv_foam);
