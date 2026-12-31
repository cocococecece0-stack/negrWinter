shader_type spatial;
render_mode cull_disabled,unshaded,blend_mix,depth_draw_never,fog_disabled,shadows_disabled;
uniform sampler2D detail:repeat_enable,filter_linear_mipmap;
uniform sampler2D loft:repeat_enable,filter_linear_mipmap;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D depth_copy:hint_depth_texture,repeat_disable,filter_nearest;
#endif
uniform vec2 drift;
uniform vec2 origin_xz;
uniform vec3 sun;
uniform vec3 rim:source_color;
uniform float deck;
uniform float high;
uniform float visibility;
uniform vec4 underside; // night, bank of storm cloud, intra-cloud flash, rain
varying vec2 field;
varying float distance_xz;
// Relief data is periodic. Two non-aligned wavelengths avoid a tiled line of
// identical cells. Texture GB contains signed dh/d(texel) scaled by seven.
const mat2 TURN = mat2(vec2(.8,.6),vec2(-.6,.8));
vec2 macro_uv(vec2 p) { return p*.00076-drift*.60; }
vec2 meso_uv(vec2 p) { return TURN*p*.00196-drift*1.21+vec2(.31,.79); }
void vertex(){
    vec2 radial=VERTEX.xz/1200.;
    VERTEX.xz*=.178+.822*abs(radial);
    distance_xz=length(VERTEX.xz);
    field=origin_xz+VERTEX.xz;
    float lid=textureLod(loft,macro_uv(field),1.).r;
    float plume=textureLod(loft,meso_uv(field),1.).r;
    // World units. Peaks stand tens of metres above hollows.
    VERTEX.y+=46.*(lid-.54)+16.*(plume-.52)-.000026*distance_xz*distance_xz;
}
void fragment(){
    vec2 uv=macro_uv(field);
    vec3 broad=texture(loft,uv).rgb;
    vec3 curls=texture(loft,meso_uv(field)).rgb;
    vec3 tuft=texture(loft,TURN*field*.0064-drift*3.31+vec2(.72,.15)).rgb;
    float fine=texture(detail,field*.011-drift*5.08).r;
    float near_air=1.-smoothstep(visibility*.26,visibility*.9,distance_xz);
    vec2 slope=(broad.gb-.5)*4.35+transpose(TURN)*((curls.gb-.5)*3.02+(tuft.gb-.5)*1.85*near_air);
    // Fine fleecy texture modulates extinction, not the whole lit surface.
    float height=.70*broad.r+.30*curls.r;
    float density=smoothstep(.30,.58,height+(tuft.r-.5)*.13+(fine-.5)*.065*near_air);
    vec3 normal_cloud=normalize(vec3(-slope.x,1.,-slope.y));
    vec2 to_sun=sun.xz/max(.025,length(sun.xz));
    float occluder=texture(loft,uv+to_sun*.042).r;
    float cast=smoothstep(.005,.24,occluder-broad.r);
    float ndl=dot(normal_cloud,sun);
    float scatter=smoothstep(-.35,.94,ndl+(.46-cast)*.53+.64*(height-.53));
    float warmth=(1.-smoothstep(.12,.62,sun.y))*high;
    vec3 cool=mix(rim*.59,vec3(.265,.286,.415),high);
    vec3 hot=mix(vec3(.84,.855,.88),vec3(1.11,.89,.67),warmth);
    vec3 cloud=mix(cool,hot,scatter);
    vec3 view_dir=normalize(mat3(INV_VIEW_MATRIX)*(-VIEW));
    float forward=pow(max(dot(view_dir,sun),0.),4.);
    float thin=4.*density*(1.-density);
    float lining=forward*warmth*(.28*thin+.14*smoothstep(.30,.84,ndl));
    cloud+=vec3(.78,.51,.26)*lining;
    cloud*=1.+near_air*((fine-.5)*.12+(tuft.r-.5)*.12);
    // A second optical height through openings in the first sheet. Project
    // by the view ray so mountain towers and gaps shift against the base.
    vec2 offset=view_dir.xz*min(156.,37./max(.15,abs(view_dir.y)));
    vec3 stratus=texture(loft,TURN*(field+offset)*.00113-drift*.47+vec2(.12,.39)).rgb;
    float base=smoothstep(.376,.641,stratus.r+.052*(fine-.5));
    float lower=(1.-high)*base;
    float crease=smoothstep(.08,.36,length(stratus.gb-.5));
    vec3 shadow=mix(rim*.52,rim*.224,underside.x);
    vec3 belly=mix(shadow,rim*.699,clamp(.24+.46*base+.22*ndl,0.,1.));
    float arc=height+.38*stratus.r;
    float shelf=underside.y*(1.-smoothstep(.025,.105,abs(arc-.69)));
    belly*=1.-.14*crease-.27*shelf-.17*underside.w;
    float back_light=smoothstep(.24,.83,stratus.r)*underside.z;
    cloud=mix(belly,cloud,smoothstep(.08,.89,high));
    cloud+=vec3(.72,.8,.96)*back_light*.43;
    cloud+=vec3(.29,.187,.075)*warmth*thin*max(.0,ndl+.15);
    density+=.61*(1.-density)*mix(lower,base*.84,high);
    float edge=1.-smoothstep(visibility*.57,visibility*.95,distance_xz);
    float separation=1.;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
    float z=textureLod(depth_copy,SCREEN_UV,0.).r;
    vec4 other=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
    separation=smoothstep(.04,8.,VERTEX.z-other.z/max(.000001,other.w));
#endif
    ALBEDO=mix(mix(rim,cloud,.56),cloud,.27+.73*near_air);
    ALPHA=deck*edge*separation*(.16+.835*density);
}
