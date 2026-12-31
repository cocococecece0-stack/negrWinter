extends SceneTree
## Drive the production wardrobe and close/far actor projection, not a mock rig.
const Walker=preload("res://native/aurelia_walker.gd")
const Catalog=preload("res://assets/skins/v4/catalog.tres")
var checks:=0
var failures:=[]
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures.append(label)
		print("FAIL ",label)
func set_phase(w,phase:float):
	var seed:int=w.acting.index+w.person_id*17
	var period:=3.13+.29*posmod(seed,9)
	w.acting.elapsed=fposmod(phase-.541*seed-1.2,period)
func blink(w,part:MeshInstance3D)->float:
	var idx:=part.find_blend_shape_by_name(&"Blink")
	if idx<0:return -1.
	return part.get_blend_shape_value(idx)
func run():
	for tier in ["mobile","pc"]:
		var w=Walker.new()
		root.add_child(w)
		w.set_meta(&"partner_id","alina")
		w.setup(Color.WHITE,0,"Winter")
		w.set_process(false)
		w._lod(tier,false)
		var near_core:bool=w.garment.find_blend_shape_by_name(&"Blink")>=0
		var line=w.rig.find_child("Waterline",true,false)
		check(near_core and is_instance_valid(line),"real near skin and lash morphs "+tier)
		if not near_core or not line: w.free();continue
		set_phase(w,.08)
		w.face.sample(w,2.,Vector3(.05,1.61,-2.))
		check(blink(w,w.garment)>.98,"eyelid driven "+tier)
		check(blink(w,line)>.98,"lashes follow eyelid "+tier)
		var p:Variant=w.garment.get_instance_shader_parameter(&"expression")
		check(p is Vector4 and is_zero_approx(p.x),"no duplicate UV2 eyelid displacement "+tier)
		set_phase(w,.24)
		w.face.sample(w,2.,Vector3(.05,1.61,-2.))
		check(is_zero_approx(blink(w,w.garment)) and is_zero_approx(blink(w,line)),"both reopen "+tier)
		w.speaking=true
		w.acting.action=&"talk"
		var jaw:=0.
		for i in 120:
			w.acting.elapsed=i*.024
			w.face.sample(w,2.,Vector3(0.,1.61,-2.))
			var k:int=w.garment.find_blend_shape_by_name(&"AA")
			jaw=maxf(jaw,w.garment.get_blend_shape_value(k))
		check(jaw>.05 and jaw<.125,"speech uses bounded imported mouth target "+tier)
		w.speaking=false
		set_phase(w,.08)
		w.face.sample(w,2.,Vector3.ZERO)
		w._lod("mobile_far",true)
		w.face.sample(w,30.,Vector3.ZERO)
		check(w.current_lod=="mobile_far" and w.face.last==Vector4.ZERO and not is_instance_valid(w.rig.find_child("Waterline",true,false)),"far has no face overlay "+tier)
		w._lod(tier,false)
		line=w.rig.find_child("Waterline",true,false)
		set_phase(w,.08)
		w.face.sample(w,2.,Vector3.ZERO)
		check(is_instance_valid(line) and blink(w,w.garment)>.98 and blink(w,line)>.98,"new near rig rebinds without stale state "+tier)
		w.face.sample(w,7.,Vector3.ZERO)
		check(is_zero_approx(blink(w,w.garment)) and is_zero_approx(blink(w,line)),"fade outside close range "+tier)
		w.free()
	# Legacy mesh is deliberately present for many background citizens.
	var other:=Walker.new()
	root.add_child(other)
	other.set_meta(&"partner_id","kira")
	other.setup(Color.WHITE,0,"Office")
	other.set_process(false)
	other._lod("mobile",false)
	check(other.garment.find_blend_shape_by_name(&"Blink")<0,"legacy rig has no morph")
	set_phase(other,.08)
	other.face.sample(other,2.,Vector3.ZERO)
	var fallback:Variant=other.garment.get_instance_shader_parameter(&"expression")
	check(fallback is Vector4 and fallback.x>.98,"legacy skin retains UV2 blink")
	other.free()
	print("FACE_QUALITY checks=",checks," failures=",failures)
	quit(int(not failures.is_empty()))
