extends RefCounted
# Deterministic, instanced street-level detail for the central avenue.
# All decorations are visual-only and preserve existing gameplay collision.
func populate(city: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261226
	var concrete: Material = city.dark
	var trim: Material = city.metal
	var stone: Material = city.pale
	var amber: Material = city.flame
	var bronze: Material = city.relic
	for side in [-1.0, 1.0]:
		for block in range(-7, 8):
			var z := float(block) * 28.0
			var x := side * 16.8
			# Facade-side utility cabinets and layered concrete plinths.
			city.stamp(Vector3(x, 0.46, z + 4.0), Vector3(1.35, .92, .68), concrete)
			city.stamp(Vector3(x, 1.0, z + 4.0), Vector3(1.48, .09, .76), trim)
			city.stamp(Vector3(x - side * .7, .45, z + 4.0), Vector3(.07, .74, .52), bronze)
			# Drain grates and curb wear break up the otherwise featureless road.
			for k in range(3):
				var dz := z - 9.0 + float(k) * 8.0
				city.stamp(Vector3(side * 8.68, .106, dz), Vector3(.55, .018, 1.12), concrete)
				for slat in range(5):
					city.stamp(Vector3(side * 8.68, .121, dz - .42 + slat * .21), Vector3(.49, .012, .045), trim)
			# Small illuminated shop-front frames, signs, and door reveals.
			var front_x := side * 15.98
			var sign_z := z - 4.0
			city.stamp(Vector3(front_x, 3.1, sign_z), Vector3(.18, .76, 4.6), concrete)
			city.stamp(Vector3(front_x - side * .13, 3.1, sign_z), Vector3(.065, .09, 4.2), amber)
			for edge in [-1.0, 1.0]:
				city.stamp(Vector3(front_x, 1.45, sign_z + edge * 2.15), Vector3(.24, 2.7, .13), trim)
			city.stamp(Vector3(front_x, 2.8, sign_z), Vector3(.24, .16, 4.4), trim)
			# Rooftop mechanical clutter on the low central blocks.
			var roof_z := z + rng.randf_range(-3.0, 3.0)
			city.stamp(Vector3(side * 25.0, 35.0, roof_z), Vector3(2.1, .35, 2.0), concrete)
			# Repeated roadside bollards, deliberately away from the driving lane.
			for bollard in range(3):
				var bz := z - 11.0 + bollard * 10.0
				city.stamp(Vector3(side * 10.2, .39, bz), Vector3(.19, .78, .19), trim)
				city.stamp(Vector3(side * 10.2, .79, bz), Vector3(.25, .12, .25), bronze)
