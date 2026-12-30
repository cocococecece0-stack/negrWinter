extends RefCounted
## Secondary ensembles. Anchors 0–21 retain their old transforms and action keys.
## Last value is the clear radius occupied by foundations, piers or an apron.
const LOTS = [
	["threshing_floor",Vector3(-1173,-5.34,6264),-1.92,8.1],
	["header_tank",Vector3(-1191,-6.87,6220),.18,3.6],
	["leaning_rail",Vector3(-1245,-6.07,6236),1.39,7.7],
	["leaning_rail",Vector3(-1217,-6.12,6282),.23,7.7],
	["leaning_rail",Vector3(-1186,-6.42,6276),-.83,7.7],
	["signal_yard",Vector3(1077,-22.36,8169),-1.12,10.1],
	["battered_wall",Vector3(1014,-24.69,8182),1.15,9.3],
	["relay_gallery",Vector3(6003,219.8,4071),-.62,8.9],
	["battered_wall",Vector3(5956,217.76,4107),2.41,9.3],
	["fish_stage",Vector3(162.64,-31.09,7160),0.,10.2],
	["fish_stage",Vector3(204.5,-31.07,7192),PI-.06,10.2],
	["cable_pit",Vector3(5767,7.13,2622),-1.12,6.3],
	["battered_wall",Vector3(5722,7.22,2647),2.39,9.3],
]
# Access paths and service pads. The same centre lines are sampled for
# foliage exclusion and the material, with a continuous width in metres.
const GROUPS = [
	[Vector2(-1210,6250), [
		Vector4(-1234,6235,-1235,6252),Vector4(-1231,6273,-1232,6251),
		Vector4(-1210,6230,-1210,6251),Vector4(-1202,6274,-1210,6250),
		Vector4(-1186,6244,-1210,6250),Vector4(-1209,6250,-1174,6264),
		Vector4(-1191,6220,-1187,6244)]],
	[Vector2(1059,8180), [
		Vector4(1039,8179,1059,8180),Vector4(1059,8180,1075,8168),
		Vector4(1039,8179,1031,8198)]],
	[Vector2(5990,4090), [
		Vector4(5970,4090,5967,4075),Vector4(5981,4096,5990,4090),
		Vector4(5990,4090,6000,4075)]],
	[Vector2(180,7160), [
		Vector4(180,7160,171,7160),Vector4(187,7192,197,7192)]],
	[Vector2(5746,2636),[Vector4(5749,2641,5766,2624)]]
]

static func clearance(q:Vector2) -> float:
	var r:=40.
	for group in GROUPS:
		if q.distance_squared_to(group[0])>8100.: continue
		for lot in LOTS:
			var d:=q.distance_squared_to(Vector2(lot[1].x,lot[1].z))
			if d<3600.: r=minf(r,sqrt(d)-lot[3]+6.)
		for line:Vector4 in group[1]:
			var foot:=Geometry2D.get_closest_point_to_segment(q,Vector2(line.x,line.y),Vector2(line.z,line.w))
			r=minf(r,q.distance_to(foot)+3.2)
		break
	return r
