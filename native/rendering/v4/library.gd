extends RefCounted
## Derive a local ShaderMaterial only on opted-in surfaces. The original
## Material, Mesh, Texture and shared ShaderInclude are never written.
const REFLECT = preload("cloud_return.gdshaderinc")
const LOFT = preload("../wave4/clouds/relief.png")
var sheet:=Vector4.ZERO
const COAT=preload("../wave4/shaders/coach.gdshader")
const PLANE=preload("../wave4/shaders/windscreen.gdshaderinc")
const AURORA=preload("../wave4/sky/aurora.gdshaderinc")
const PAVING=preload("../wave4/shaders/paving.gdshaderinc")
const COMMON = preload("inputs.gdshaderinc")
const DISPLAY = preload("display.gdshaderinc")
const GLASS = preload("glass.gdshader")
const ROAD = preload("road.gdshaderinc")
const SNOW = preload("snow.gdshaderinc")
const WATER = preload("water.gdshaderinc")
const FACADE = preload("facade.gdshaderinc")
const LEAVES = preload("foliage.gdshaderinc")
const VEHICLE = preload("vehicle.gdshaderinc")
const DEPOSIT = preload("res://native/country/deposit.gdshaderinc")
const KIT = preload("res://native/architecture_identity/order.gdshaderinc")
const CANAL = preload("res://native/xinhai_surfaces/water.gdshaderinc")
const GT = preload("res://native/coupe.gd")
const DOMAINS := {
	"country/land":"outcrop","country/formation":"causeway","country/wayside":"station",
	"country/uplands":"ridge","unified/alpine_apron":"apron","stone":"plaza",
	"courier_surface":"sail",
	"assets/transport/road/fittings/rain":"screen",
	"assets/transport/road/fittings/finish":"cabin",
	"transport/garage/street":"vehicle",
	"country/field":"grass","country/rush":"grass",
	"urban_art/furniture":"furniture","morozov_props/surface":"furniture",
	"architecture_identity/order":"facade","urban_art/skin":"facade",
	"north/elevation":"facade","facades/elevation":"facade","aurelia_art/tower":"facade",
	"morozov_blocks":"facade","assets/noctis/night":"bronze",
	"aurelia_art/avenue":"road","morozov_paving":"snow","xinhai_paving":"road",
	"xinhai_surfaces/water_fast":"water","xinhai_surfaces/water_mobile":"water","xinhai_canal":"water","country/sea":"delta",
	"aurelia_canopy":"foliage","morozov_bank":"bank","morozov_fir":"foliage","vegetation/myrtle":"foliage","country/crown":"foliage",
	"aurelia_art/automotive":"vehicle","morozov_winter/parked":"vehicle","transport/cloth":"cloth"
}
const VIEWS := ["","albedo","normal","roughness","orm","emission","hue","wetness","exposure"]
const ROAD_INPUTS := """
uniform sampler2D rv_road_map : filter_linear_mipmap_anisotropic,repeat_disable;
uniform vec4 rv_block = vec4(0.);
uniform bool rv_road_contact=true;
uniform vec4 rv_chassis=vec4(.8,-1.4,1.4,2.38); // half track, axle Z front/rear, half body length
"""
const SPACE := """
	vec3 rv_p=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 rv_n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
"""
var variants:={}
var entries:={}
var links:={}
var queued: Array[Node]=[]
var quality
var skip:=""
var debug:=0
var car
var cabinets:Dictionary={}
var road_map:Texture2D
var road_bounds:=Vector4.ZERO
var counts:={}
var cache_keys:={}
# Domain membership is immutable. Resolve it once when binding the donor.
const SHEET_DOMAINS=["water","snow","coat","delta"]
const LIT_DOMAINS=["snow","road","coat","water","delta","bronze","causeway","plaza","screen"]
const MOVING_DOMAINS=["snow","road","coat","screen","plaza","water","delta","causeway"]
const DARK_FIELDS=[&"night",&"after_dark",&"winter_night",&"boulevard_night",&"hall_night"]
const CABIN_FIELDS=[&"diff",&"nor_gl",&"arm"]
var uniform_names:={}

var scans:=0
var surface_clock:=0.
# The nearest three existing luminaires provide a broad specular return in
# the same receiver pass. No shadow camera, texture allocation or light clone.
var luminaires:={}
var sockets:=PackedVector4Array([Vector4.ZERO,Vector4.ZERO,Vector4.ZERO])
var spectra:=PackedVector3Array([Vector3.ZERO,Vector3.ZERO,Vector3.ZERO])
var sampled_at:=Vector3.INF
var read_at:=-1.
var reflected:=0

func reflections(light):
	var eye:Vector3=light.source.address-light.source.offset
	if light.seconds<read_at and eye.distance_squared_to(sampled_at)<9.:return
	read_at=light.seconds+.192
	sampled_at=eye
	var ranges:=[1024.,1024.,1024.]
	var anchors:=PackedVector4Array([Vector4.ZERO,Vector4.ZERO,Vector4.ZERO])
	var tones:=PackedVector3Array([Vector3.ZERO,Vector3.ZERO,Vector3.ZERO])
	reflected=0
	for id in luminaires:
		var lamp:OmniLight3D=luminaires[id]
		if not is_instance_valid(lamp) or lamp.light_energy<.024 or lamp.light_negative or not lamp.is_visible_in_tree():continue
		var pos:=lamp.global_position
		var d:=eye.distance_squared_to(pos)
		if d>=ranges[2] or pos.y<eye.y-4.: continue
		var k:=0 if d<ranges[0] else (1 if d<ranges[1] else 2)
		for j in range(2,k,-1):
			ranges[j]=ranges[j-1]
			anchors[j]=anchors[j-1]
			tones[j]=tones[j-1]
		ranges[k]=d
		var hue:=lamp.light_color.srgb_to_linear()
		anchors[k]=Vector4(pos.x,pos.y,pos.z,minf(2.,lamp.light_energy)*clampf(lamp.omni_range*.16,.2,1.))
		tones[k]=Vector3(hue.r,hue.g,hue.b)
		reflected=mini(3,reflected+1)
	sockets=anchors
	spectra=tones

func observe(node:Node):
	if node is OmniLight3D:luminaires[node.get_instance_id()]=node
	if node is MeshInstance3D or node is MultiMeshInstance3D:
		queued.append(node)
		if node is MeshInstance3D and (node.get_meta("street_asset","")=="power_box_01" or node.get_parent().get_meta("street_asset","")=="power_box_01"):
			cabinets[node.get_instance_id()]=node
	if node is GT: car=node

func forget(node:Node):
	if node is OmniLight3D:luminaires.erase(node.get_instance_id())
	if not (node is MeshInstance3D or node is MultiMeshInstance3D): return
	var id:=node.get_instance_id()
	cabinets.erase(id)
	unbind(node,id)

func unbind(node:Node,id:int):
	if not links.has(id): return
	for pair in links[id]:
		var rec:Dictionary=entries[pair[0]]
		# Streamed objects may be detached and put back in a pool.
		if pair[1]<0 and node.material_override==rec.mat: node.material_override=pair[2]
		elif pair[1]>=0 and node.mesh and pair[1]<node.mesh.get_surface_count() and node.get_surface_override_material(pair[1])==rec.mat: node.set_surface_override_material(pair[1],pair[2])
		rec.refs-=1
		if rec.refs==0:
			entries.erase(pair[0])
			counts[rec.domain]-=1
			if counts[rec.domain]==0: counts.erase(rec.domain)
	links.erase(id)

func derive(src:Shader, domain:String) -> Shader:
	if variants.has(src): return variants[src]
	var code:String=src.code
	var folder:=src.resource_path.get_base_dir()+"/"
	# Relative includes need the donor's virtual path on an in-memory shader.
	code=code.replace('#include "res://','#include "@').replace('#include "','#include "'+folder).replace(folder+'@',"res://")
	code=code.replace('#include "res://native/architecture_identity/order.gdshaderinc"',KIT.code)
	code=code.replace('#include "res://native/xinhai_surfaces/water.gdshaderinc"',CANAL.code)
	code=code.replace('#include "res://native/country/deposit.gdshaderinc"',DEPOSIT.code)
	var start:=code.find("void fragment")
	var last:=code.rfind("}")
	if start<0 or last<start or code.find("void light",start)!=-1: return null
	var head:String=COMMON.code
	if domain in ["water","snow","delta"]:head+="\n"+REFLECT.code+"\n"
	var tail:=SPACE
	match domain:
		"sail":
			# SAIL and scarf are existing packed pigments on Courier's one surface.
			tail+="""
				float facing=smoothstep(.02,.87,abs(dot(rv_n,rv_sun)));
				float day=1.-CityLightPhase;
				if(id<.09 && distance(COLOR.rgb,vec3(.345,.40,.408))<.054){
					vec3 fabric=vec3(1.,.57,.218)*(.47+.53*facing)*day;
					BACKLIGHT=fabric*.89;
					EMISSION+=fabric*(.22+.17*(1.-abs(dot(NORMAL,VIEW))));
					ALBEDO=mix(ALBEDO,vec3(.56,.365,.21),.56*day);
				}
				if(id>.95 || (id<.09 && COLOR.r>COLOR.g*1.7)){
					ALBEDO=vec3(.6,.029,.016);
					EMISSION+=vec3(.091,.006,.002)*(.37+.63*day);
				}
			"""
		"screen":
			head+="""
				uniform vec4 rv_joints;
				uniform vec4 rv_profile;
				uniform vec4 rv_curve;
				uniform bool rv_roof;
				uniform float rv_frost;
				uniform bool rv_inside;"""
			# Keep the coach's exact swept() stroke and calibrated plane.
			# Replace only the old stationary bead layer, never double draw it.
			var start_beads:=code.find("if(max(wet,max(residue,frost))")
			var salted:=start_beads>=0
			if not salted:start_beads=code.find("if(wet>.001")
			if start_beads<0 or not code.contains("float swept("):return null
			code=code.left(start_beads)+"\n}"
			if not salted:tail+="\nfloat residue=0.; float frost=0.;\n"
			tail+=PLANE.code
		"cabin":
			tail+="""
				if(!alloy && code!=4 && code!=5 && code!=6 && code<10) {
					// Plastic and cloth use the actual trim atlas gradients.
					vec2 weave=.00391+.49218*fract(st*3.27);
					vec3 fine=textureGrad(nor_gl,cell+weave,dx*3.27,dy*3.27).rgb;
					float pebble=clamp(length(fine.xy-.5)*3.4,0.,1.);
					float closeTrim=1.-smoothstep(.78,2.75,length(VERTEX));
					NORMAL_MAP.xy=clamp(grain.xy+(fine.xy-.5)*.48*closeTrim,vec2(.04),vec2(.96));
					NORMAL_MAP_DEPTH=cloth ? .86 : .38;
					if(cloth){
						ALBEDO*=.92+.22*orm.r;
						ROUGHNESS=clamp(.68+.24*orm.g+.055*pebble,.804,.954);
					}else if(code==0){
						ROUGHNESS=clamp(.44+.26*orm.g,.46,.69);
					}else{
						ALBEDO=mix(ALBEDO,vec3(.059,.063,.068)*(.74+pigment*.69),.86);
						ROUGHNESS=clamp(.735+.17*orm.g+.042*pebble,.78,.92);
					}
					AO=mix(.55,1.,orm.r);
					AO_LIGHT_AFFECT=.37;
					SPECULAR=cloth ? .195 : .282;
					// Broad diffuse spill from the instrument panel only at arm's length.
					EMISSION+=ALBEDO*rv_tint*CityLightPhase*closeTrim*.32;
				}
				if(code>=10) EMISSION*=vec3(1.61,.86,.283);
				EMISSION/=1.+.252*max(EMISSION.r,max(EMISSION.g,EMISSION.b));"""
		"grass":
			tail+="ROUGHNESS=mix(ROUGHNESS,.59,WorldWetness*.64); ALBEDO=mix(ALBEDO,vec3(.68,.715,.78),SnowCover*.31);"
		"facade":
			# Keep the 16-layer suite sampler and original parallax rays.
			code=code.replace("step(district==0 ? .88 : .69,seed)","smoothstep(.02,.13,seed-mix(.98,district==0 ? .77 : .52,CityLightPhase))")
			code=code.replace("step(after_dark ? .56 : .81,light)","smoothstep(-.04,.04,light-mix(.91,.64,CityLightPhase))")
			code=code.replace("float active = night ? id.x*mix(.63,1.49,occupancy) : .046+id.x*.079;","float active = mix(.046+id.x*.079,id.x*mix(.63,1.36,occupancy),CityLightPhase);")
			code=code.replace("room = mix(room,sample_rgb,close);","""
				vec2 fabric = entry + slope*.051;
				float hem = abs(fabric.x-.5) + .06*pow(clamp(fabric.y,0.,1.),2.);
				float veil = smoothstep(.27+.19*fract(seed*17.),.303+.19*fract(seed*17.),hem);
				float fold = .53+.24*sin(93.*fabric.x+seed*19.)*(1.-smoothstep(.009,.053,footprint.x));
				sample_rgb = mix(sample_rgb,vec3(.35,.321,.28)*fold,.83*veil*(1.-smoothstep(2.,5.,mip)));
				room = mix(room,sample_rgb,close);""")
			code=code.replace("(hall_night ? .12+.55*warm : .11)","mix(.11,.12+.55*warm,CityLightPhase)")
			tail+=FACADE.code
		"furniture":
			# Cycles/vertex contacts and donor atlas coordinates stay intact.
			tail+="""
				float rv_base=(1.-smoothstep(.02,.31,abs(rv_p.y-MODEL_MATRIX[3].y)))*(1.-smoothstep(9.,28.,length(VERTEX)));
				float rv_deposit=rv_base*(1.-smoothstep(.48,.94,AO));
				AO*=1.-.14*rv_deposit;
				float rv_film=WorldWetness*smoothstep(.37,.73,ROUGHNESS)*(.43+.44*max(rv_n.y,0.));
				ROUGHNESS=mix(ROUGHNESS,.43+.12*AO,rv_film);
				ALBEDO*=1.-.086*rv_film-.057*rv_deposit;
				EMISSION/=1.+.38*max(EMISSION.r,max(EMISSION.g,EMISSION.b));"""
		"road","snow":
			# The source shaders used the global reservoir, including during a
			# local photo. Feed the existing scanned drainage and parcel returns
			# from the interpolated visual front. No gameplay globals are written.
			if domain=="road" and skip!="road":
				code=code.replace("world_film.y","WorldWetness").replace("world_film.x","rv_air.y")
				code=code.replace("TIME*1.84","rv_seconds*1.84").replace("TIME*1.99","rv_seconds*1.99")
				code=code.replace("1.-.55*site.y*close_up","1.-.30*site.y*close_up")
				code=code.replace("1.-.5*rim","1.-.17*rim").replace("site.x += .39*rim","site.x += .12*rim")
				code=code.replace("site.z -= .23*rim","site.z += .08*rim")
				code=code.replace("1.-.27*site.y*close_up","1.-.16*site.y*close_up")
			head+=ROAD_INPUTS+"\n"+AURORA.code
			if skip!="road": tail+=ROAD.code
			else: tail+="float rv_top=smoothstep(.66,.94,rv_n.y); float rv_open=AO; float rv_near=1.-smoothstep(18.,52.,length(VERTEX)); float rv_grit=clamp(length(NORMAL_MAP.xy-.5)*4.,0.,1.);"
			if skip!="road" and src.resource_path.ends_with("/xinhai_paving.gdshader"):
				# Rain on the scanned stone was discarded by the generic road
				# remap. Preserve local hollows and the actual horizon gradient.
				tail+="""
				float xh_film=rv_wet*rv_near*rv_open;
				float xh_sheet=xh_film*max(1.-smoothstep(.118,.255,rough),rv_basin*.74);
				// The quay walls occlude the bright sky at grazing angles.
				float xh_slot=1.-smoothstep(10.,20.,abs(world.z));
				float xh_reach=1.-smoothstep(.034,.32,abs(NORMAL_MAP.y-.5));
				float xh_facing=clamp(dot(NORMAL,VIEW)+.31*(bump.x-.5),0.,1.);
				float xh_edge=pow(1.-xh_facing,4.);
				ROUGHNESS=mix(ROUGHNESS,.082+.041*rv_grit,xh_sheet);
				ALBEDO*=1.-.22*xh_sheet;
				ALBEDO/=1.+.53*max(ALBEDO.r,max(ALBEDO.g,ALBEDO.b))*rv_top;
				SPECULAR=mix(SPECULAR,.34,xh_film);
				ROUGHNESS+=.067*(1.-xh_slot)*xh_film*(1.-xh_sheet);
				EMISSION*=.73;
				EMISSION+=mix(rv_horizon,rv_apex,xh_facing)*(.02+.118*xh_edge)*xh_sheet*xh_reach*(.33+.67*xh_slot);
				NORMAL_MAP_DEPTH*=1.-.58*xh_sheet;
				"""
			if domain=="snow" and skip!="snow": tail+="\n"+SNOW.code
			tail+="\n"+PAVING.code
		"bank":
			tail+="""float rv_grain=clamp(3.*length(NORMAL_MAP.xy-.5),0.,1.);
				ROUGHNESS=mix(mix(.73,.946,rv_grain),max(.092,ROUGHNESS),max(ice,thaw));
				ALBEDO*=mix(vec3(.89,.925,.965),vec3(.66,.61,.56),silt*.43);
				NORMAL_MAP_DEPTH*=mix(.97,.42,smoothstep(16.,53.,length(VERTEX)));"""
		"water":
			# MSAA-safe, fast and traced paths share the same wave phase.
			# Keep vessel/contact motion on the simulation clock. Only the
			# small circular rain impacts pause with the airborne droplets.
			# Interleave shorter, wind-offset rings only in nearby exposed
			# water. Both populations freeze on the same presentation clock.
			code=code.replace("impact(p*1.23, TIME*1.38)", "rv_showers(p,rv_seconds,pixel)")
			code=code.replace("world_film.x","rv_air.y")
			code=code.replace("vec3 wind_swell","""
vec2 rv_showers(vec2 xy,float seconds,float metres) {
	vec2 wave=impact(xy*1.23,seconds*1.38);
	if (rv_air.y>.47 && metres<.04) {
		vec2 delta=xy*1.94+vec2(3.7,1.8)-.012*WindVector;
		float extra=smoothstep(.47,.94,rv_air.y)*(1.-smoothstep(.012,.04,metres));
		wave+=impact(delta,seconds*1.79+.27)*(.82*extra);
	}
	return wave;
}
vec3 wind_swell""")
			code=code.replace("dot(world_wind,","dot(WindVector,").replace("length(world_wind)","length(WindVector)")
			# Replace just the analytic off-screen sky before mixing the
			# projected bank, vessels and screen hits into the incident ray.
			code=code.replace("aperture * mix(horizon,zenith,smoothstep(.015,.71,ray.y))",
				"aperture * mix(mix(horizon,zenith,smoothstep(.015,.71,ray.y)),rv_cloud_return(vec3(p.x,0.,p.y),ray,.16),.59)")
			tail+=WATER.code
		"delta":
			# Retain surveyed depth, shoals and the actor's original buoyancy.
			# Project the wind on two travelling waves. The surface clock is
			# frozen during photo mode, unlike the renderer's TIME.
			code=code.replace("TIME*","rv_seconds*")
			tail+="""
				float rv_fetch=smoothstep(2.2,10.8,length(WindVector));
				float rv_break=rv_fetch*smoothstep(.12,1.7,depth)*(1.-rv_ice);
				vec2 rv_heading=WindVector/max(1.,length(WindVector));
				vec2 rv_cross=vec2(-rv_heading.y,rv_heading.x);
				// Fixed wave vectors avoid rotating a kilometre-wide phase
				// field as the wind turns.
				float rv_roll=sin(dot(q,vec2(.41,.27))-1.73*rv_seconds+fetch.x);
				float rv_swell=cos(dot(q,vec2(-.19,.82))-2.16*rv_seconds+fetch.y*2.);
				float rv_whitecap=smoothstep(.81,1.45,rv_roll+.56*rv_swell+side.x)*rv_break;
				NORMAL_MAP.xy+=rv_break*(rv_heading*rv_roll*.069+rv_cross*rv_swell*.035);
				float rv_fringe=rv_whitecap*(.41+.37*shoal)*(1.-smoothstep(86.,251.,length(VERTEX)));
				ALBEDO=mix(ALBEDO,vec3(.55,.63,.65),rv_fringe);
				ROUGHNESS=clamp(ROUGHNESS+.041*rv_air.y+.26*rv_fringe,.118,.83);
				ALBEDO=mix(ALBEDO,vec3(.27,.36,.4),rv_ice*.58);
				NORMAL_MAP_DEPTH*=1.-rv_ice*.79;
				vec3 rv_slope=normalize(vec3(NORMAL_MAP.x-.5,1.,NORMAL_MAP.y-.5));
				vec3 rv_ray=reflect(mat3(INV_VIEW_MATRIX)*(-VIEW),rv_slope);
				RADIANCE=vec4(rv_cloud_return(rv_p,rv_ray,ROUGHNESS),.38*(1.-rv_fringe));"""
		"foliage":
			tail+=LEAVES.code
			# Native bending handles near plants. Only billboard crowns lack it.
			code=code.replace("POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(point,1.);","point.xz+=clamp(WindVector,vec2(-14.),vec2(14.))*.004*(1.-UV.y)*sin(TIME*1.24+dot(point.xz,vec2(.075,.041))); POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(point,1.);")
		"vehicle": tail+=VEHICLE.code
		"cloth": tail+="ROUGHNESS=clamp(ROUGHNESS,.73,.93); SPECULAR=.265; METALLIC=0.;"
		"bronze":
			tail+="""
				if(kind>=13. && n.y>.72){
					float wash=WorldWetness*near*smoothstep(.25,.74,orm.r);
					float hollows=max(1.-smoothstep(.16,.54,ROUGHNESS),smoothstep(.36,.67,1.-AO));
					ROUGHNESS=mix(ROUGHNESS,.116+.054*orm.r,wash*hollows);
					ALBEDO*=1.-.16*wash;
					vec3 echoRay=reflect(mat3(INV_VIEW_MATRIX)*(-VIEW),rv_n);
					EMISSION+=rv_return(rv_p,echoRay,.039+ROUGHNESS*.12)*wash*(.13+.36*hollows);
				}
				EMISSION/=1.+.33*max(EMISSION.r,max(EMISSION.g,EMISSION.b));
				SPECULAR=mix(.41,.47,METALLIC);"""
		"outcrop":
			tail+="""
				float rv_crag=(1.-smoothstep(.31,.84,normal.y))*(1.-.55*pack);
				float rv_lay=dot(fold,vec3(.22,.34,.24));
				float rv_lee=clamp(.44-dot(normal.xz,WindVector)*.045,0.,1.);
				vec3 rv_deposit=vec3(.55,.625,.707)*(.76+.25*arm.r);
				ALBEDO=mix(ALBEDO,rv_deposit,SnowCover*rv_lee*pack*.29);
				ALBEDO*=1.-.11*pack-.092*rv_crag+.045*rv_lay;
				NORMAL_MAP_DEPTH*=.83+.11*rv_crag;
				ROUGHNESS=clamp(ROUGHNESS+.05*pack-.07*rv_crag*WorldWetness,.32,.962);
				AO_LIGHT_AFFECT=.38;"""
		"ridge":
			tail+="""
				float rv_shelf=smoothstep(.33,.89,rv_n.y);
				float rv_firn=smoothstep(.34,.78,dot(cover,vec3(.22,.67,.11)));
				ALBEDO*=mix(vec3(.67,.72,.81),vec3(.902,.933,.957),rv_shelf);
				ALBEDO/=1.+.42*rv_firn*ALBEDO;
				ALBEDO=mix(ALBEDO,vec3(.145,.175,.205),rv_firn*(1.-rv_shelf)*.55);"""
		"apron":
			tail+="""
				float rv_exposed=clamp(.5+dot(n.xz,WindVector)*.062,0.,1.);
				float rv_crack=smoothstep(.49,.74,bench+.18*(1.-n.y));
				ALBEDO=mix(ALBEDO,basalt,rv_crack*(.22+.44*rv_exposed)*snow);
				ALBEDO*=1.-snow*(.091+.14*rv_exposed);
				AO=1.-.31*rv_crack;
				AO_LIGHT_AFFECT=.44;"""
		"station":
			tail+="""
				float rv_damp=WorldWetness*max(crust,.36+.37*max(rv_n.y,0.));
				ALBEDO*=1.-.084*rv_damp;
				ROUGHNESS=mix(ROUGHNESS,max(.18,ROUGHNESS*.74),rv_damp);
				AO_LIGHT_AFFECT=.41;"""
		"plaza","causeway":
			tail+="""
				float rv_low=(1.-smoothstep(.23,.58,ROUGHNESS))*smoothstep(.54,.94,rv_n.y);
				vec3 rv_lens=reflect(mat3(INV_VIEW_MATRIX)*(-VIEW),normalize(rv_n+vec3(NORMAL_MAP.x-.5,0.,NORMAL_MAP.y-.5)*.34));
				EMISSION+=rv_low*WorldWetness*(rv_return(rv_p,rv_lens,.073)*.28+rv_horizon*.077);
				ROUGHNESS=mix(ROUGHNESS,.117,rv_low*WorldWetness*(1.-METALLIC));
				AO_LIGHT_AFFECT=.31;"""
	if debug>0:
		var output:String=DISPLAY.code
		if domain in ["snow","road"] and skip!="road": output=output.replace("WorldWetness","rv_wet")
		if code.contains("NORMAL_MAP") and debug==2:
			output=output.replace("rv_n*.5+.5","vec3(NORMAL_MAP.xy,sqrt(max(0.,1.-dot(NORMAL_MAP.xy*2.-1.,NORMAL_MAP.xy*2.-1.)))*.5+.5)")
		tail+="\n"+output
	# Insert before vertex() for variants that consume wind there.
	var pos:=code.find("vec2 rv_showers(") if domain=="water" else code.find("void vertex")
	if pos<0: pos=code.find("void fragment")
	code=code.insert(code.rfind("}"),"\n"+tail+"\n").insert(pos,head+"\n")
	var built:=Shader.new()
	built.code=code
	var keys:=[]
	for prop in built.get_shader_uniform_list():
		keys.append(prop.name)
	if not keys.has("WorldWetness"): return null
	var params:=[]
	var fields:Array[StringName]=[]
	for prop in src.get_shader_uniform_list():
		fields.append(prop.name)
		if prop.name in ["centre","shift","beacon","press_window","local_press","snow_pack","stamps","soles","winter_night","boulevard_night","obsidian","canal","canal_city","hall_night","night","after_dark","horizon","zenith","rain","wet","rain_wetness","sweep","frost","deposits","echo_radius","reverse_echo","load_snow","full_detail","ferries","indicator","spill","far_lamps","surface_hits","wetness","storm","frozen","tracks","pressure","ice","service_power","enamel","heights","rises","phase","roll","kmh","wind","flare","light_power","trim","indicator","brake","headlights"]:
			params.append(prop.name)
	uniform_names[src]=fields
	cache_keys[src]=params
	variants[src]=built
	return built

func automotive(node:Node,source:StandardMaterial3D):
	var owner=node.get_parent()
	while owner and not owner is GT:
		if not owner is Node3D: return
		owner=owner.get_parent()
	if not owner: return
	if source==owner.paint and skip!="vehicle":
		var body:=ShaderMaterial.new()
		body.shader=COAT
		return body
	if source==owner.glass:
		if skip=="glass": return
		var pane:=ShaderMaterial.new()
		pane.shader=GLASS
		return pane
	if skip=="vehicle" or source.emission_enabled: return
	var out:StandardMaterial3D=source.duplicate()
	if source==owner.rubber:
		out.roughness=.855
	elif source==owner.metal:
		out.roughness=.36
	elif source.albedo_color.is_equal_approx(Color("352d26")):
		out.roughness=.69
		out.metallic=.012
		out.metallic_specular=.26
	elif source.albedo_color.is_equal_approx(Color("182126")):
		out.roughness=.632
		out.metallic=.04
		out.metallic_specular=.28
	else: return
	return out

func _make(n:Node,src:Material) -> Dictionary:
	var domain:=""
	var dst:Material
	if src is ShaderMaterial and src.shader:
		var name:String=src.shader.resource_path.trim_prefix("res://").trim_prefix("native/").trim_suffix(".gdshader")
		domain=DOMAINS.get(name,"")
		if (domain=="screen" and skip=="glass") or (domain=="grass" and skip=="foliage") or (domain=="cabin" and skip=="vehicle"): return {}
		if domain.is_empty() or (skip==domain and domain!="snow") or (domain=="delta" and skip=="water") or (domain=="bank" and skip=="snow") or (domain=="cloth" and skip=="vehicle") or (domain=="bronze" and skip=="facade"): return {}
		var custom:=derive(src.shader,domain)
		if not custom: return {}
		dst=ShaderMaterial.new()
		dst.shader=custom
		dst.render_priority=src.render_priority
		for field in uniform_names[src.shader]:
			var value=src.get_shader_parameter(field)
			if value!=null: dst.set_shader_parameter(field,value)
		if domain in ["road","snow"]:
			dst.set_shader_parameter("rv_road_contact",skip!="contact")
			dst.set_shader_parameter("rv_road_map",road_map)
			dst.set_shader_parameter("rv_block",road_bounds)
		dst.set_shader_parameter("rv_debug",debug)
	elif src is ORMMaterial3D and cabinets.has(n.get_instance_id()) and skip!="furniture":
		if not (src.albedo_texture and src.normal_texture and src.orm_texture): return {}
		dst=ShaderMaterial.new()
		dst.shader=preload("enamel.gdshader")
		dst.set_shader_parameter("paint",src.albedo_texture)
		dst.set_shader_parameter("relief",src.normal_texture)
		dst.set_shader_parameter("patina",src.orm_texture)
		dst.set_shader_parameter("rv_debug",debug)
		domain="enamel"
	elif src is StandardMaterial3D and n.name in [&"ReefL",&"ReefR",&"Slipstream"] and skip!="sail":
		if not (src.normal_texture and src.ao_texture and src.vertex_color_use_as_albedo):return {}
		if src.normal_texture.resource_path!="res://assets/denim_fabric_nor_gl_1k.jpg":return {}
		dst=ShaderMaterial.new()
		dst.shader=preload("membrane.gdshader")
		dst.set_shader_parameter("threads",src.normal_texture)
		dst.set_shader_parameter("fabric_arm",src.ao_texture)
		domain="membrane"
	elif src is StandardMaterial3D:
		dst=automotive(n,src)
		if not dst: return {}
		domain=("coat" if dst.shader==COAT else "glass") if dst is ShaderMaterial else "trim"
		if domain=="coat": dst.set_shader_parameter("rv_debug",debug)
	else: return {}
	if domain in SHEET_DOMAINS:dst.set_shader_parameter("rv_loft",LOFT)
	counts[domain]=counts.get(domain,0)+1
	return {"src":src,"mat":dst,"domain":domain,"refs":0,"old":{},
		"sheet":domain in SHEET_DOMAINS,"lit":domain in LIT_DOMAINS,
		"moving":domain in MOVING_DOMAINS,"road":domain=="road" or domain=="snow"}

func bind(n:GeometryInstance3D,i:int,src:Material):
	if not src or src.next_pass: return
	var id:=src.get_instance_id()
	if not entries.has(id):
		var rec:=_make(n,src)
		if rec.is_empty(): return
		entries[id]=rec
	var item:Dictionary=entries[id]
	var prior:Material=n.material_override if i<0 else n.get_surface_override_material(i)
	if i<0: n.material_override=item.mat
	else: n.set_surface_override_material(i,item.mat)
	var nid:=n.get_instance_id()
	if not links.has(nid): links[nid]=[]
	links[nid].append([id,i,prior])
	item.refs+=1

func flush():
	# The cabinet owner replaces the entire material at its 82/112 m
	# streaming boundary. Release the old textures in the same frame.
	for id in cabinets:
		var panel:MeshInstance3D=cabinets[id]
		if links.has(id) and panel.material_override!=entries[links[id][0][0]].mat:
			unbind(panel,id)
		if not links.has(id) and panel.material_override and skip!="furniture":
			bind(panel,-1,panel.material_override)
	for n in queued:
		if not is_instance_valid(n) or not n.is_inside_tree() or n.is_queued_for_deletion() or links.has(n.get_instance_id()): continue
		scans+=1
		if n.material_override: bind(n,-1,n.material_override)
		elif n is MeshInstance3D and n.mesh:
			for i in n.mesh.get_surface_count(): bind(n,i,n.get_active_material(i))
		elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh and n.multimesh.mesh.get_surface_count()==1:
			bind(n,-1,n.multimesh.mesh.surface_get_material(0))
	queued.clear()

func send(rec:Dictionary,key:StringName,value):
	if rec.old.get(key)==value: return
	rec.mat.set_shader_parameter(key,value)
	rec.old[key]=value

func update(light,foot:Vector4,rewind:float,ice:float):
	flush()
	var data:Dictionary=light.mix_state
	reflections(light)
	var gt:bool=is_instance_valid(car) and car.is_inside_tree()
	var axle:=Vector4(0,-999.,0,0)
	var support:=Vector4(.8,-1.4,1.4,2.38)
	if gt:
		var p:Vector3=car.global_position
		axle=Vector4(p.x,p.y,p.z,car.global_rotation.y)
		if car.spec.has("extent"):
			support=Vector4(car.spec.track,car.spec.front,car.spec.rear,car.spec.extent.z)
	var wind:Vector2=light.wind*quality.wind_gain
	for id in entries:
		var rec:Dictionary=entries[id]
		var src:Material=rec.src
		if rec.sheet:send(rec,&"rv_sheet",sheet)
		if rec.domain=="coat": send(rec,&"coat",src.albedo_color)
		if rec.domain=="screen" and gt and car.blades.size()==2:
			var a:Vector3=car.blades[0].get_parent().position
			var b:Vector3=car.blades[1].get_parent().position
			var centre:float=(a.x+b.x)*.5
			send(rec,&"rv_joints",Vector4(a.x-centre,0.,b.x-centre,0.))
			send(rec,&"rv_inside",car.cockpit)
			send(rec,&"rv_roof",car.coach.covered)
			if car.spec.has("key") and car.coach.GLASS.has(car.spec.key):
				var fit:Array=car.coach.GLASS[car.spec.key]
				send(rec,&"rv_profile",fit[0])
				send(rec,&"rv_curve",fit[1])
			send(rec,&"rv_frost",(1.-smoothstep(-18.,1.,data.temp))*(.81 if car.occupied else 1.))
		if rec.domain=="cabin":
			for field in CABIN_FIELDS: send(rec,field,src.get_shader_parameter(field))
		if rec.lit:
			send(rec,&"rv_lamps",sockets)
			send(rec,&"rv_colors",spectra)
			send(rec,&"rv_horizon",data.edge)
			send(rec,&"rv_apex",data.top)
		if rec.moving:
			send(rec,&"rv_aurora",data.aurora)
			send(rec,&"rv_seconds",surface_clock)
			send(rec,&"rv_under",data.under)
		if rec.domain=="membrane":
			send(rec,&"key_ray",data.sun)
			send(rec,&"beam",data.key)
			send(rec,&"shelter",Vector4(data.energy,data.cloud,data.above,maxf(data.air.y,data.air.z)))
			continue
		if rec.domain=="trim":
			if rec.mat.clearcoat_enabled: rec.mat.roughness=lerpf(.27,.19,data.wet)
			continue
		if src is ShaderMaterial:
			for k in cache_keys[src.shader]:
				if k in DARK_FIELDS:
					var actual=src.get_shader_parameter(k)
					if rec.domain=="furniture": send(rec,k,actual)
					elif actual is bool: send(rec,k,data.phase>.48)
					elif actual is float or actual is int: send(rec,k,data.phase)
				elif k=="horizon": send(rec,k,data.edge)
				elif k=="zenith": send(rec,k,data.top)
				elif k=="full_detail": send(rec,k,quality.detail_water)
				else:
					var value=src.get_shader_parameter(k)
					if value!=null: send(rec,k,value)
		elif gt and rec.domain=="glass":
			send(rec,&"rv_blade",.557*(1.-cos(car.sweep)))
			send(rec,&"rv_speed",car.velocity)
		send(rec,&"WorldWetness",data.wet)
		send(rec,&"CityLightPhase",data.phase)
		send(rec,&"SnowCover",data.snow)
		send(rec,&"WindVector",wind)
		send(rec,&"rv_air",data.air)
		send(rec,&"rv_sun",data.sun)
		send(rec,&"rv_tint",data.lamp)
		send(rec,&"rv_city",light.region)
		if debug==8: send(rec,&"rv_exposure",data.exposure)
		send(rec,&"rv_ice",ice)
		send(rec,&"RewindPhase",rewind)
		if rec.road:
			send(rec,&"rv_foot",foot)
			send(rec,&"rv_vehicle",axle)
			send(rec,&"rv_chassis",support)

func release():
	luminaires.clear()
	for id in links:
		var node=instance_from_id(id)
		if not is_instance_valid(node): continue
		for pair in links[id]:
			var rec:Dictionary=entries[pair[0]]
			if pair[1]<0 and node.material_override==rec.mat: node.material_override=pair[2]
			elif pair[1]>=0 and node.get_surface_override_material(pair[1])==rec.mat: node.set_surface_override_material(pair[1],pair[2])
	links.clear()
	cabinets.clear()
	entries.clear()
	counts.clear()
	variants.clear()
	cache_keys.clear()
	uniform_names.clear()
	queued.clear()
	car=null
