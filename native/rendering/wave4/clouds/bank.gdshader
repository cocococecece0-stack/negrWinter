shader_type spatial;
render_mode cull_disabled,unshaded,blend_mix,depth_draw_never,fog_disabled,shadows_disabled;
uniform sampler2D detail:repeat_enable,filter_linear_mipmap;
uniform sampler2D loft:repeat_enable,filter_linear_mipmap;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
uniform sampler2D depth_copy:hint_depth_texture,repeat_disable,filter_nearest;
#endif
uniform vec2 drift;
uniform vec2 origin_xz;
uniform vec3 sun;
uniform float immersion;
uniform float snow;
uniform vec3 rim:source_color;
uniform float deck;
uniform float high;
uniform bool detailed;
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
    // The last 5% is fully transparent. Keep the same field coordinates
    // and fade distances, concentrating the mesh on visible relief.
    VERTEX.xz*=(.178+.822*abs(radial))*min(1.,visibility/1200.);
    distance_xz=length(VERTEX.xz);
    field=origin_xz+VERTEX.xz;
    float lid=textureLod(loft,macro_uv(field),1.).r;
    float plume=textureLod(loft,meso_uv(field),1.).r;
    // World units. Peaks stand tens of metres above hollows.
    float bulge=smoothstep(.27,.78,.68*lid+.32*plume);
    VERTEX.y+=32.*(lid-.54)+15.*(plume-.52)+16.*(bulge-.49)-.000026*distance_xz*distance_xz;
}
void fragment(){
    vec2 uv=macro_uv(field);
    vec3 broad=texture(loft,uv).rgb;
    // Curl optically along the macro ridges instead of repeating parallel waves.
    vec2 curl=(broad.gb-.5)*.054;
    vec3 curls=texture(loft,meso_uv(field)+curl).rgb;
    vec3 tuft=texture(loft,TURN*field*.0057-drift*3.31+vec2(.72,.15)+.11*(curls.gb-.5)).rgb;
    float fine=texture(detail,field*.011-drift*5.08).r;
    float near_air=1.-smoothstep(visibility*.26,visibility*.9,distance_xz);
    vec2 slope=(broad.gb-.5)*3.18+transpose(TURN)*((curls.gb-.5)*2.40+(tuft.gb-.5)*1.47*near_air);
    // Fine fleecy texture modulates extinction, not the whole lit surface.
    float height=.59*broad.r+.28*curls.r+.13*tuft.r;
    float wool=near_air*(fine-.5);
    if(detailed)wool+=.39*near_air*(texture(detail,TURN*field*.032-drift*11.).r-.5);
    float density=smoothstep(.273,.633,height+.154*(tuft.r-.5)+.159*wool);
    vec3 normal_cloud=normalize(vec3(-slope.x,1.,-slope.y));
    vec2 to_sun=sun.xz/max(.025,length(sun.xz));
    float occluder=texture(loft,uv+to_sun*.042).r;
    float hummock=texture(loft,meso_uv(field)+to_sun*.024+curl).r;
    float cast=smoothstep(-.014,.23,.74*(occluder-broad.r)+.54*(hummock-curls.r)-.13*sun.y);
    float crest=smoothstep(.49,.79,height-.17*cast+.13*wool);
    float ndl=dot(normal_cloud,sun);
    float scatter=smoothstep(-.48,.84,.68*ndl+(.52-cast)*.59+.41*(height-.53)+.26*crest+.22*wool);
    float warmth=(1.-smoothstep(.12,.62,sun.y))*high;
    // Long oblique paths through the sheet have a cold shadow, even
    // above the ceiling. Preserve a separate crown at high sun angles.
    float path=smoothstep(.32,.81,height+.22*cast+.08*(1.-ndl));
    float cavity=path*(1.-.73*crest)*(.31+.69*cast);
    vec3 cool=mix(rim*.52,vec3(.282,.337,.461),high);
    vec3 hot=mix(vec3(.81,.835,.88),vec3(.959,.739,.513),warmth);
    float scatter_height=clamp(scatter*.85+.15*crest-.19*cavity,0.,1.);
    vec3 cloud=mix(cool,hot,scatter_height);
    vec3 view_dir=normalize(mat3(INV_VIEW_MATRIX)*(-VIEW));
    float forward=pow(max(dot(view_dir,sun),0.),4.);
    float thin=4.*density*(1.-density);
    float lining=forward*(.27+.73*warmth)*(.26*thin+.099*smoothstep(.30,.84,ndl));
    cloud+=vec3(.78,.51,.26)*lining;
    cloud*=1.+.20*wool+near_air*(tuft.r-.5)*.17;
    cloud+=vec3(.154,.101,.061)*crest*warmth*(1.-cast);
    cloud+=vec3(.102,.084,.065)*thin*crest*(1.-cast)*high;
    // A second optical height through openings in the first sheet. Project
    // by the view ray so mountain towers and gaps shift against the base.
    vec2 offset=view_dir.xz*min(156.,37./max(.15,abs(view_dir.y)));
    vec3 stratus=texture(loft,TURN*(field+offset)*.00113-drift*.47+vec2(.12,.39)).rgb;
    float base=smoothstep(.376,.641,stratus.r+.052*(fine-.5));
    // Distinct light and parallax in holes: a lower shadowed layer catches
    // diffuse light from the cap, even when facing away from the sun.
    float lower=(1.-high)*base;
    float cotton=clamp(.48+dot(stratus.gb-.5,to_sun)*1.6+.38*(stratus.r-.5)+wool*.22,.0,1.);
    vec3 lowlight=mix(cool*.83,mix(rim,hot,.43),cotton*(1.-.47*cast));
    cloud=mix(lowlight,cloud,smoothstep(.12,.83,density));
    float crease=smoothstep(.08,.36,length(stratus.gb-.5));
    vec3 shadow=mix(rim*.52,rim*.224,underside.x);
    vec3 belly=mix(shadow,rim*.699,clamp(.24+.46*base+.22*ndl,0.,1.));
    float arc=height+.38*stratus.r;
    float shelf=underside.y*(1.-smoothstep(.46,.99,arc+.14*wool));
    belly*=1.-.095*crease-.22*shelf-.17*underside.w+.18*wool;
    belly+=vec3(.23,.17,.117)*(1.-density)*thin*forward*(1.-underside.x);
    // Alternating cross-light and extinction on the underside of the
    // shelf. Snow picks up more diffuse ground light than a rain shaft.
    belly=mix(belly,vec3(.79,.91,1.)*rim*(.46+.31*cotton),.49*snow);
    belly*=1.-.19*path+.115*(1.-cast)*thin;
    float back_light=smoothstep(.24,.83,stratus.r)*underside.z;
    float through=smoothstep(.055,.96,high+.21*(height-.5)-.07*cast);
    cloud=mix(belly,cloud,through);
    cloud+=vec3(.72,.8,.96)*back_light*.43;
    cloud+=vec3(.19,.143,.075)*warmth*thin*max(.0,ndl+.15);
    // Smooth highlight shoulder keeps the up-sun snow top textured.
    vec3 excess=max(vec3(0.),cloud-.74);
    cloud-=excess*excess/(excess+.235);
    density+=.71*(1.-density)*mix(lower,base*.85,high);
    float edge=1.-smoothstep(visibility*.57,visibility*.95,distance_xz);
    float separation=1.;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
    float z=textureLod(depth_copy,SCREEN_UV,0.).r;
    vec4 other=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
    separation=smoothstep(.04,8.,VERTEX.z-other.z/max(.000001,other.w));
#endif
    vec3 radiance=mix(mix(rim,cloud,.55),cloud,.27+.73*near_air);
    ALBEDO=mix(radiance,rim*(.82+.23*fine+.19*tuft.r),.76*immersion);
    float thickness=mix(.58,1.,smoothstep(.08,.65,density+.14*base));
    ALPHA=deck*edge*separation*(.125+.87*density)*thickness;
}
