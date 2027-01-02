extends RefCounted
## Only fixed 2D GPU block layouts, never an imported scene or a remap.
## Internal names are owned by the installed application, not by the host.
const GROUPS = {
	"city_aurelia": {
		"asphalt_05_arm_1k.ctex": "res://assets/aurelia_art/asphalt_05_arm_1k.jpg",
		"concrete_pavement_02_arm_1k.ctex": "res://assets/aurelia_art/concrete_pavement_02_arm_1k.jpg",
	},
	"city_xinhai": {
		"lock_cast_1k.ctex": "res://assets/xinhai/lock_cast_1k.png",
		"lock_rooms_1k.ctex": "res://assets/xinhai/lock_rooms_1k.png",
		"river_inlay_1k.ctex": "res://assets/xinhai/river_inlay_1k.png",
		"loom_base_1024.ctex": "res://assets/xinhai_world/loom_base_1024.jpg",
		"loom_base_2048.ctex": "res://assets/xinhai_world/loom_base_2048.jpg",
		"loom_normal_1024.ctex": "res://assets/xinhai_world/loom_normal_1024.jpg",
		"loom_normal_2048.ctex": "res://assets/xinhai_world/loom_normal_2048.jpg",
		"loom_orm_1024.ctex": "res://assets/xinhai_world/loom_orm_1024.jpg",
		"loom_orm_2048.ctex": "res://assets/xinhai_world/loom_orm_2048.jpg",
	},
	"city_noctis": {
		"monastery_stone_floor_diff_1k.ctex": "res://assets/noctis/monastery_stone_floor_diff_1k.jpg",
		"monastery_stone_floor_nor_gl_1k.ctex": "res://assets/noctis/monastery_stone_floor_nor_gl_1k.jpg",
		"monastery_stone_floor_arm_1k.ctex": "res://assets/noctis/monastery_stone_floor_arm_1k.jpg",
		"cobblestone_floor_07_diff_1k.ctex": "res://assets/noctis/cobblestone_floor_07_diff_1k.jpg",
		"cobblestone_floor_07_nor_gl_1k.ctex": "res://assets/noctis/cobblestone_floor_07_nor_gl_1k.jpg",
		"cobblestone_floor_07_arm_1k.ctex": "res://assets/noctis/cobblestone_floor_07_arm_1k.jpg",
	},
}

# The offline filter adds this marker to the installed base only. Downloaded
# archives cannot supply native/* paths or change the required closure.
static func required()->bool:
	return OS.has_feature("cities_pack") or bool(ProjectSettings.get_setting("winter/packs/cities",false)) or FileAccess.file_exists("res://native/core/packs/required.cities")

static func side(leaf:String)->int:
	return 2048 if leaf.ends_with("_2048.ctex") else 1024

static func size(leaf:String)->int:
	return 5592484 if side(leaf)==2048 else 1398180

static func limit(id:String)->int:
	var total:=4096
	for leaf:String in GROUPS[id]:total+=size(leaf)
	return total

static func valid(file:FileAccess,leaf:String,length:int,mobile:bool)->bool:
	for group:Dictionary in GROUPS.values():
		if not group.has(leaf):continue
		var width:=side(leaf)
		var flags:=226492416 if group[leaf].ends_with(".png") else 142606336
		if length!=size(leaf) or file.get_buffer(4).get_string_from_ascii()!="GST2":return false
		for field in [1,width,width,flags,0xffffffff,0,0,0,0]:
			if file.get_32()!=field:return false
		if file.get_16()!=width or file.get_16()!=width:return false
		if file.get_32()!=(11 if width==2048 else 10):return false
		return file.get_32()==(Image.FORMAT_ASTC_4x4 if mobile else Image.FORMAT_BPTC_RGBA)
	return false
