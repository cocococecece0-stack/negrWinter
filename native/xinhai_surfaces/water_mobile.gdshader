shader_type spatial;
render_mode depth_draw_always, specular_schlick_ggx;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
#define XH_TRACE
#define XH_COLOR_ONLY
#endif
#include "res://native/xinhai_surfaces/water.gdshaderinc"
