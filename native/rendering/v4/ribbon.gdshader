shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_add,shadows_disabled;
#include "res://assets/rendering_v4/accents.gdshaderinc"
uniform int motif=0;
uniform float ion;
uniform vec3 end_point;
uniform float age=0.;
uniform float gain=.55;

void vertex() {
	float u=UV.x;
	float side=UV.y*2.-1.;
	float a=u*6.2831853;
	float pulse=sin(age*3.14159);
	vec3 eye=INV_VIEW_MATRIX[3].xyz-MODEL_MATRIX[3].xyz;
	if(motif<=1){
		vec3 d=normalize(end_point+vec3(.00001));
		vec3 across=cross(d,normalize(eye+vec3(.001)));
		across=normalize(across+vec3(.0001,.00012,0.));
		vec3 up=cross(across,d);
		float t=u;
		if(motif==1) {
			float head=age*age;
			t=max(0.,head-(1.-u)*.21);
			VERTEX=t*end_point+across*side*mix(.06,.82,u)+up*.09*sin(a*2.+age*5.);
		} else {
			float flex=min(1.,length(end_point)*.073)*sin(3.14159*u);
			float notch=floor(u*48.+.5);
			float knot=(fract(sin(notch*39.91+dot(end_point,vec3(.77,.398,.23)))*439.7)-.5)*.68;
			float trunk=floor(u*9.);
			float j=fract(u*9.);
			vec2 heights=fract(sin((vec2(trunk,trunk+1.)+end_point.x)*14.258)*3719.);
			knot+=1.55*(mix(heights.x,heights.y,j)-.5)+cos(a*1.39)*.68;
			VERTEX=t*end_point+across*(side*.245*(1.-age*.57)+knot*flex)+up*(sin(7.*a+age)*.163*flex);
		}
	} else if(motif==3 || motif==4) {
		// Open displacement front. Let the actual hanging drops carry the cue.
		vec3 side_axis=INV_VIEW_MATRIX[0].xyz;
		vec3 up_axis=INV_VIEW_MATRIX[1].xyz;
		float rise=motif==3 ? -.89+.82*age : -.36+1.71*age;
		float shear=.31*(u-.5)+.08*cos(4.7*u+age)+.026*sin(11.3*u);
		VERTEX=side_axis*((u-.5)*4.3)+up_axis*(rise+shear+side*.15)
			+INV_VIEW_MATRIX[2].xyz*(.16*sin(4.7*u)+age*.4);
	} else {
		float radius=mix(.14,1.31,1.-pow(1.-age,3.));
		float width=.137;
		if(motif==5 || motif==6) {
			float span=motif==6 ? 12. : 4.1;
			radius=.18+span*pow(1.-age,1.6);
			vec2 ground=vec2(cos(a),sin(a))*(radius+.21*side);
			VERTEX=vec3(ground.x,.09+.13*pulse+.044*sin(6.*a+age*6.),ground.y);
		} else {
			VERTEX=vec3(vec2(cos(a),sin(a))*(radius+side*width),.074*sin(5.*a+2.*age));
		}
	}
}

void fragment() {
	float edge=1.-abs(2.*UV.y-1.);
	float band=edge*edge*(.54+.46*smoothstep(.34,.91,edge));
	float fade=smoothstep(.0,.09,age)*(1.-smoothstep(.55,1.,age));
	vec3 pigment=(motif==1 || motif==2) ? RV_COPPER : RV_COLD;
	if(motif==1) band*=UV.x*UV.x;
	if(motif==0){
		pigment=mix(vec3(.85,.94,1.38),vec3(1.51,1.18,.67),ion);
		band=.23*edge*edge+.77*pow(edge,10.);
		band*=smoothstep(.0,.14,UV.x)*(1.-smoothstep(.89,1.,UV.x));
		fade*=.38+.62*exp(-9.*age)+.39*exp(-abs(age-.52)*31.);
	}
	if(motif==3 || motif==4){
		pigment=mix(vec3(.37,.49,.58),vec3(.98,.887,.7),edge);
		band*=.29*smoothstep(.0,.33,UV.x)*(1.-smoothstep(.55,1.,UV.x));
	}
	if(motif>=5) {
		float trail=.68+.29*cos(37.699*UV.x-age*4.);
		pigment=mix(pigment,RV_GOLD,.83*trail);
		band*=trail;
	}
	ALBEDO=pigment*gain*1.66;
	ALPHA=clamp(band*fade,.0,.87);
}
