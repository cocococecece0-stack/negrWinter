shader_type spatial;
// Only the two quay bay meshes reserve slot 6. Other cities and the bent
// never compile this path or reserve a room sampler.
#define TICKET_HALL
uniform sampler2D hall_rooms : filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool hall_night;
varying vec3 hall_coord;
#include "res://native/architecture_identity/order.gdshaderinc"
