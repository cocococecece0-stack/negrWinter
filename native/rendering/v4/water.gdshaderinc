// Original Xinhai reflection ray + depth absorption, including ferry wakes.
// Bridge clearances follow canal_distance(), never draw over pier silhouettes.
float rv_pier = abs(abs(mod(p.x+50.,100.)-50.)-4.12);
float rv_edge = min(bank,rv_pier+max(0.,7.4-abs(p.y)));
float rv_crest = smoothstep(.025,.118,length(slope));
float rv_foam = (1.-smoothstep(.05,.82,rv_edge))*rv_crest*near_wave*(.24+.24*rv_air.y);
ALBEDO=mix(ALBEDO,vec3(.43,.55,.52),rv_foam);
ROUGHNESS=clamp(ROUGHNESS+rv_foam*.47+rv_air.y*.049,.091,.72);
RADIANCE.rgb*=vec3(.92,.965,.982)*(1.-.24*rv_foam);
// Use the wake-perturbed surface from the canal shader and retain
// the authored reflected building ray, rather than tinting its silhouette.
vec3 rv_mirror=reflect(mat3(INV_VIEW_MATRIX)*(-VIEW),normalize(rv_n+vec3(slope.x,0.,slope.y)*.55));
float rv_trough=1.-smoothstep(.035,.224,dot(ALBEDO,vec3(.26,.61,.13)));
ALBEDO+=rv_trough*vec3(.017,.040,.049)*(.62+.36*(1.-CityLightPhase));
EMISSION+=rv_return(rv_p,rv_mirror,.093)*near_wave*(.18+.22*CityLightPhase);
