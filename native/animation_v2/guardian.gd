extends RefCounted
## Decorative segments only. Use the live attack deadline and HP edges.
var hp:=8
var recoil:=0.
var phase:="sleep"
var rest:=[]
var echoes:=[]
var fade:=0.
var hold_angle:=0.
var progress:=0.

func update(game,parent:Node3D,dt:float) -> bool:
	var root:Node3D=game.boss
	var hit:bool=hp>game.boss_hp
	if hit: recoil=.24
	if hp>0 and game.boss_hp==0:
		fade=.67
		for i in range(1,mini(13,root.get_child_count())):
			var source=root.get_child(i)
			if not source is MeshInstance3D: continue
			var chip:=MeshInstance3D.new()
			chip.mesh=source.mesh
			chip.material_override=source.material_override
			chip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(chip)
			chip.global_transform=source.global_transform
			echoes.append([chip,chip.global_transform])
	hp=game.boss_hp
	if fade>0.:
		fade=maxf(0.,fade-dt)
		var u:=1.-fade/.67
		for pair in echoes:
			var at:Transform3D=pair[1]
			at.origin+=(at.origin-root.global_position).normalized()*u*3.-Vector3.UP*u*u*3.8
			at.basis=at.basis.rotated(Vector3.RIGHT,u*2.1).scaled(Vector3.ONE*maxf(.001,1.-u))
			pair[0].global_transform=at
			if fade<=0.: pair[0].queue_free()
		if fade<=0.: echoes.clear()
		phase="fracture"
		return hit
	if game.stage!=3:
		phase="sleep"
		return hit
	if rest.is_empty():
		for child in root.get_children(): rest.append(child.transform)
	recoil=maxf(0.,recoil-dt)
	var near:bool=root.global_position.distance_to(game.hero.position)<94.
	progress=clampf(1.-game.enemy_time/.98,0.,1.) if near else 0.
	phase="impact" if recoil>0. else "warning" if progress>0. else "pause" if game.enemy_time>2.04 else "orbit"
	hold_angle=lerpf(hold_angle,-.27 if phase=="pause" else 0.,1.-exp(-8.*dt))
	for i in range(1,mini(13,rest.size())):
		var t:Transform3D=rest[i]
		t.origin=t.origin.rotated(Vector3.BACK,hold_angle)*(1.-.32*progress+.11*recoil/.24)
		t.origin.z+=sin(game.seconds*2.+i)*.28+progress*1.9
		t.basis=t.basis.rotated(Vector3.BACK,hold_angle+progress*.55)
		root.get_child(i).transform=t
	return hit
