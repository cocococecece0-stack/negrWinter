extends "res://tools/living_v4/scene.gd"
## Inherit the title, actual USE, scene changes and slot roundtrip. Never
## set partner_id here. That shortcut would hide a broken appearance binding.
const Appearance = preload("res://native/actors/looks.gd")

func meet(who:String, offset:Vector3):
	await super.meet(who,offset)
	var site:String=manager.life.Book.PEOPLE[who][2]
	var resident=p.life.citizens.live.get(site)
	if not is_instance_valid(resident):
		check(false,"lost resident "+who)
		return
	var key:String=Appearance.PARTNERS[who][0]
	var actual:String=resident.get_meta("look_id","")
	print("ENCOUNTER ",who," ",site," expected=",key," actual=",actual," lod=",resident.current_lod," bones=",resident.rig.get_bone_count())
	check(actual==key and resident.person_id==Appearance.Catalog.citizens[key],"portrait identity "+who)
	check(resident.get_meta("partner_id","")==who,"owner "+who)
	check(resident.garment.skin!=null and resident.garment.get_node(resident.garment.skeleton)==resident.rig,"live skin "+who)
