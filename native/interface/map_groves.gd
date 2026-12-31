extends RefCounted
## A single optional, shadowless MultiMesh in the isolated atlas viewport.
## Never touch the live canopy, streaming or road system.
const DATA:="res://native/interface/map_groves.res"
static func make(plate:Texture2D) -> MultiMeshInstance3D:
	if not plate or not ResourceLoader.exists(DATA): return null
	var sources:Dictionary=plate.get_meta("manifest",{}).get("inputs",{})
	var asset=load(DATA)
	var own:Dictionary=asset.get_meta("inputs",{})
	if own.size()!=4: return null
	for key in own:
		if sources.get(key,"")!=own[key]: return null
	var rows:PackedFloat32Array=asset.get_meta("groves",PackedFloat32Array())
	if rows.is_empty() or rows.size()%16: return null
	var mesh:=CylinderMesh.new()
	mesh.height=1.
	mesh.bottom_radius=.5
	mesh.top_radius=.055
	mesh.radial_segments=5
	mesh.rings=0
	mesh.cap_bottom=false
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=mesh
	mm.instance_count=rows.size()/16
	mm.buffer=rows
	var trees:=MultiMeshInstance3D.new()
	trees.multimesh=mm
	trees.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pigment:=ShaderMaterial.new()
	pigment.shader=preload("map_groves.gdshader")
	trees.material_override=pigment
	return trees
