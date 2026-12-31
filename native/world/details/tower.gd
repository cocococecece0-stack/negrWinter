extends RefCounted
const K=preload("kit.gd")
static func dress(k: K, id: String):
	k.configure(id,3,["tower"])
	if id=="market":
		for i in 3:
			var x := 16000.+i*100.
			k.shop("Bindery",K.pose(Vector3(x-7.24,-.1,78.827),PI),9)
			# The 6 m open arch lies between the two piers at +/-3.13.
			var frame := K.pose(Vector3(x+7.21,-.1,78.30),PI)
			k.put("Posting",frame,85.)
			k.plaque(8,frame.translated_local(Vector3(0,1.471,.175)),1.159,1.514)
			for side in [-1.,1.]:
				for j in 5:
					k.put("StoneRun",K.pose(Vector3(x+side*(3.+j*4.),-.1,68.61),0. if side>0 else PI),87.,19.)
			for j in 3:
				k.put("StoneRun",K.pose(Vector3(x+10.67,-.1,49.+j*4.),-PI*.5),83.,23.)
	else:
		for s in [-1.,1.]:
			for end in [-1.,1.]:
				for j in 4:
					var z: float = 21.5+end*(20.+8.*j)
					k.put("RailLock",K.pose(Vector3(16150.+s*2.382,33.735,z)),125.)
	k.flush()
