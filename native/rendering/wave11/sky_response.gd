extends RefCounted
## Optical response only. Synoptic owns both ends of a front and its phase.
## Never feed a visual override into Air, the clock, precipitation or a save.

# Incoming light at the observer. Both rainbows are centred on the antisolar
# vector. The useful portion of the main arc sinks below the horizon at 42°.
static func bow(sun_y:float,rain:float)->float:
	return smoothstep(.0,.044,sun_y)*(1.-smoothstep(.41,.66913,sun_y))*smoothstep(.045,.31,rain)

# A scheduled eclipse is a transit, not four hours of totality. Sunward
# rays need to be above the horizon. An approaching overcast hides the corona.
static func occultation(sun_y:float,cloud:float,phase:float)->float:
	var alignment:=1. if phase<0. else smoothstep(40.,75.,phase)*(1.-smoothstep(80.,113.,phase))
	return alignment*smoothstep(.035,.22,sun_y)*(1.-smoothstep(.37,.77,cloud))

static func blend(out:Dictionary,catalog,region:String,front:Dictionary,fallback:String,
		phase:float,temp:float,fields:bool):
	var left:String=front.a.id if not front.is_empty() else fallback
	var right:String=front.b.id if not front.is_empty() else fallback
	var fraction:float=front.blend if not front.is_empty() else 0.
	var a:Dictionary=catalog.table[left]
	var b:Dictionary=catalog.table[right]
	out.density=lerpf(a.density,b.density,fraction)
	out.lamp=out.lamp.lerp(Color("ffcf85"),lerpf(a.warm,b.warm,fraction)*.32)*lerpf(.86,1.09,lerpf(a.lamp,b.lamp,fraction))
	out.aurora=0.
	out.eclipse=0.
	out.transit=0. if phase<0. else clampf((phase-77.5)/32.,-1.,1.)
	out.rainbow=0.
	out.moon=0.
	out.halo=0.
	out.comet=0.
	out.gold=0.
	out.milk=0.
	out.coastal=0.
	out.stars=.83
	var warm:=0.
	var crimson:=0.
	var blue:=0.
	var vapor:=0.
	var salt:=0.
	for end in 2:
		var weight:=fraction if end==1 else 1.-fraction
		if weight<=0.:continue
		var id:=right if end==1 else left
		var visibility:float=weight*catalog.weight(id,region,clampf((12.-temp)/24.,0.,1.),out.phase) if fields else 0.
		match id:
			"gold":warm+=weight
			"crimson":crimson+=weight
			"blue":blue+=weight
			"sunshower":out.rainbow+=visibility*bow(out.disc.y,out.air.y)
			"eclipse":out.eclipse+=visibility*occultation(out.disc.y,out.air.x,phase)
			"aurora":out.aurora+=visibility*(1.-smoothstep(.23,.74,out.air.x))
			"chrono_storm":out.gold+=visibility
			"moon":out.moon+=visibility
			"pillars":out.halo+=visibility
			"fog":
				out.milk+=visibility
				vapor+=weight
			"salt","surge":
				out.coastal+=visibility
				if id=="salt":salt+=weight
			"steam":salt+=weight
			"stars","shower":
				out.stars+=1.03*weight
				if id=="shower":out.comet+=visibility
	var dusk:=warm+crimson
	if dusk>0.:
		# A four-hour warm-front cell can still be active *after* dark.
		# Tint the shoulder, never relight the horizon below civil twilight.
		dusk*=smoothstep(-.135,.01,out.disc.y)*(1.-smoothstep(.18,.56,out.disc.y))
		var accent:=Color("ffb259").lerp(Color("df776c"),crimson/(warm+crimson))
		out.edge=out.edge.lerp(accent,.55*dusk)
		out.key=out.key.lerp(accent,.32*dusk)
		out.top=out.top.lerp(Color("615873"),.34*dusk)
	out.edge=out.edge.lerp(Color("506e99"),.34*blue)
	out.key=out.key.lerp(Color("8fb5e7"),.43*blue)
	out.edge=out.edge.lerp(Color("e3dac2"),.32*vapor*(1.-out.phase))
	out.edge=out.edge.lerp(Color("92b6bc"),.32*salt*(1.-out.phase))
	out.key=out.key.lerp(Color("ffdd96"),.36*out.rainbow)
	out.energy*=1.+.32*out.rainbow
	out.energy*=1.-(.58 if phase>=0. else .14)*out.eclipse
	out.top=out.top.lerp(Color("314054"),.57*out.eclipse)
	out.fill*=1.-.23*out.eclipse
