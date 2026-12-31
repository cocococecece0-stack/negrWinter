extends RefCounted
const K=preload("kit.gd")
static func dress(k: K, id: String):
	k.configure(id,2,["lock"])
	if id=="canal":
		# The landings step down on the water side of the existing
		# rail. They are mooring fittings, not another ferry boarding path.
		for x in [-38.,-16.,19.,42.]:
			k.put("TideStep",K.pose(Vector3(12000+x,-.09,10.),PI),96.)
		for x in [-35.6,-18.6,17.6,43.]:
			var at := K.pose(Vector3(12000+x,-.09,12.52))
			k.put("Canopy",at,184.,32.)
			k.put("Span",at,64.,23.)
	else:
		for x in [-46.,-10.,10.,46.]:
			var at := K.pose(Vector3(12000+x,-.09,-12.536),PI)
			k.put("Canopy",at,183.,33.)
			k.put("Span",at,64.,23.)
		# Blind outer ends of the bank. Keep the tables and bridge clear.
		k.shop("Teas",K.pose(Vector3(12039.08,-.09,-34.),PI*.5),7)
		k.shop("Scrolls",K.pose(Vector3(11960.92,-.09,-31.),-PI*.5),6)
	k.flush()
