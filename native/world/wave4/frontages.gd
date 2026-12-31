extends RefCounted
## Attach extra orders to the real PR119 owner. When the host tile leaves,
## its existing _retire removes both sets of MultiMesh transforms together.
const W=preload("geography.gd")
const P=W.Plan
const K=preload("res://native/world/details/kit.gd")
const PATTERN={
	"north":["Loggia","VentStack",2], "campus":["Loggia","VentStack",3],
	"station":["ExchangeFan","Sawtooth",1],"steel":["Ladder","Sawtooth",3],
	"river_port":["Ladder","VentStack",1],"broadcast":["Loggia","Finial",4],
	"heat":["Ladder","VentStack",2],"airfield":["ExchangeFan","Sawtooth",2],
	"exchange":["ExchangeFan","Finial",2],"copper":["Ladder","VentStack",3],
	"terraces":["Loggia","VentStack",3],"cape":["ExchangeFan","Finial",1],
	"gardens":["Lattice","Lattice",2],"canal":["Lattice","Lattice",3],
	"shipyard":["Ladder","Sawtooth",2],
	"silence":["Shrine","Shrine",1],"belfry":["Shrine","Finial",2],"rift":["Shrine","Shrine",3]
}
const MARK=&"wave4_frontage"
const PACK="res://assets/props/world_detail_v4/v4_frontage.glb"
var installed:=0
var counts:={}
var missing:=false

# Outer return, opposite the authored street and the door. Geometry in metres.
static func flank(r)->Transform3D:
	var sign_x:=signf(r.base.x)
	return K.pose(r.base+Vector3(sign_x*(r.extent.x*.5-.043),-.09,0),sign_x*PI*.5)

static func orders(r,profile:String)->Array:
	var out:=[]
	if not r.built(): return out
	if r.district==0 and r.id.x==0 and r.id.y in [0,1]: return out
	var scheme:Array=PATTERN[profile]
	var root:=flank(r)
	var phase:int=posmod(r.seed,5)
	var h:float=r.extent.y
	if r.kind==P.Use.CLOISTER:
		# Z faces of the actual 3 x 4 m pier, clear of the inward lancet.
		var a:=K.pose(r.base+Vector3(0,8.55,1.945))
		if (r.id.z+scheme[2])%3!=0: out.append(["Shrine",a,154.])
		if profile=="belfry" and h>19.:
			out.append(["Finial",K.pose(r.base+Vector3.UP*h,0.,Vector3(.74,.7,.74)),251.])
		return out
	if r.kind==P.Use.FERRY: return out
	var height:=6.3 if r.district==8 else 3.15
	var x:float=(-1. if r.seed&32 else 1.)*(r.extent.z*.5-3.1)
	if r.district==9: height=7.2
	if phase!=4 or profile=="canal":
		for i in scheme[2]:
			var y:float=height+i*P.PITCH
			if y+3.>h: break
			if scheme[0] in ["Lattice","ExchangeFan"]:
				y=height+1.14
				x=(i-(scheme[2]-1)*.5)*4.38
			out.append([scheme[0],root.translated_local(Vector3(x,y,0)),156.])
	# Place plant on the roof corners, never over a GLB showroom opening.
	if r.entrance or phase==0: return out
	if scheme[1]=="Lattice":
		out.append(["Lattice",root.translated_local(Vector3(0,h-.92,0)),193.])
		return out
	var teeth:bool=scheme[1]=="Sawtooth"
	var n:int=mini(3,1+phase%3) if teeth else 1
	if scheme[1]=="Finial" and phase>2: return out
	for j in n:
		var roof:=root.translated_local(Vector3((j-(n-1)*.5)*4.85 if teeth else -x,h,-2.52))
		out.append([scheme[1],roof,267.])
	return out

func sync(tree:SceneTree):
	if missing: return
	for kit in tree.get_nodes_in_group("architecture_orders"):
		if kit.is_queued_for_deletion(): continue
		if not kit.has_meta(MARK):
			if not ResourceLoader.exists(PACK):
				missing=true
				return
			var pack:=load(PACK) as PackedScene
			if not pack:
				missing=true
				return
			var model:=pack.instantiate()
			for mesh in model.find_children("*","MeshInstance3D",true,false):
				kit.meshes[String(mesh.name)]=mesh.mesh
			model.free()
			kit.set_meta(MARK,true)
		for id in kit.owners:
			var body:=instance_from_id(id) as Node3D
			if not body or body.has_meta(MARK) or body.is_queued_for_deletion(): continue
			var p:=body.global_position
			var key:=Vector2i(roundi(p.x*.01),roundi(p.z*.01))
			if kit.library=="noctis": key=Vector2i(160+roundi(body.position.x*.01),0)
			var profile:=W.profile(key)
			var lots:Array=body.get_meta("parcels") if body.has_meta("parcels") else W.cell(key)
			for lot in lots:
				for rec in orders(lot,profile):
					if not kit.meshes.has(rec[0]) or not kit.meshes.has(rec[0]+"Far"): continue
					kit.place(body,rec[0],rec[1],rec[2])
					counts[profile]=counts.get(profile,0)+1
					installed+=1
			body.set_meta(MARK,true)
