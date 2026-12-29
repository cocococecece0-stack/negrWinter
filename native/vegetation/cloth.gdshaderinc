#include "res://native/environment/conditions.gdshaderinc"
// Finishes encode a negative free-edge weight in UV.y. Offset in metres,
// after building the material projection, so the weave moves with the edge.
vec3 lift_fabric(vec3 cloth_position, mat4 model, float t, float weight) {
	vec2 cloth_site = (model*vec4(cloth_position,1.)).xz;
	float phase = dot(cloth_site,vec2(1.12,1.64))-t*5.2;
	float tension = clamp(weight,0.,1.);
	float soak = max(world_film.y,world_film.z*.73);
	float billow = sin(phase)+.32*sin(phase*2.26-t*3.3);
	float give = tension*(1.-.37*soak);
	vec2 drift = world_wind*(.0048+.0024*billow);
	float lift = length(world_wind)*(.0019+.0031*billow);
	// Free hem flutters across the wind. Seams with zero weight stay pinned.
	drift += vec2(world_wind.y,-world_wind.x)*(.0018*tension*sin(phase*2.7+t)*(1.-soak*.6));
	vec3 motion = vec3(drift.x,lift,drift.y)*give;
	motion.y -= .028*soak*tension*tension;
	// Corner kits use independent frontage and depth scales.
	vec3 local_motion = transpose(mat3(model))*motion;
	vec3 scale2 = vec3(dot(model[0].xyz,model[0].xyz),
		dot(model[1].xyz,model[1].xyz),dot(model[2].xyz,model[2].xyz));
	return local_motion/max(scale2,vec3(.00001));
}
