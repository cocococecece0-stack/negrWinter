extends RefCounted
## Point, look target and optional country track. Urban rows use the same
## chart coordinates as the player. Country rows use the canonical survey.
const Geo = preload("res://native/country/geo.gd")
const ROWS = [
	["north",0,Vector3(-6.8,1.61,21),Vector3(-12,1.75,29)],
	["mill",2,Vector3(2012,1.65,109),Vector3(2025,3,119)],
	["pier",8,Vector3(6956,1.65,-358),Vector3(6951,1.4,-330)],
	["cafe",8,Vector3(8375,1.65,10),Vector3(8368,2.6,18)],
	["canal",9,Vector3(12018,1.63,15),Vector3(12043,2,11)],
	["stalls",9,Vector3(11977,1.6,-17),Vector3(11974,2.75,-25)],
	["market",10,Vector3(16000,1.63,71),Vector3(16004,3.5,81)],
	["archive",10,Vector3(16150,33.64,-17),Vector3(16150,37,-28)],
	["siding",0,Vector3(-1229,-4.4,6252),Vector3(-1210,-4,6245),7],
	["radar",0,Vector3(5976,219.6,4094),Vector3(5990,223,4090),8],
	["ford",0,Vector3(188,-29.25,7194),Vector3(180,-30,7160),9],
	["beacon",0,Vector3(1035,-21.42,8166),Vector3(1059,-14,8180),6],
]
static func shift(row: Array, city) -> Vector3:
	return -Geo.SHIFT[city.country.frame] if row.size()>4 else Vector3.ZERO

static func active(row: Array, city, player: Vector3, reach: float) -> bool:
	if row.size()==4 and row[1]!=city.district: return false
	return player.distance_squared_to(row[2]+shift(row,city))<reach*reach
