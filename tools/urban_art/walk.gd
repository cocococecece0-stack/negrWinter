extends "res://tools/horizon/measure.gd"
## Same production entry, FOV, streaming, weather and settle interval as
## the registry. Coordinates below are relative to point(), not spawn.
func itinerary():
	var route := []
	var names := ["north","station","foundry","port","academy","studio","plant","hangar"]
	var cells := [Vector3(100,0,-100),Vector3(-100,0,100),Vector3(0,0,100),Vector3(-100,0,-100),Vector3(100,0,100),Vector3(0,0,100),Vector3(100,0,-100),Vector3(-100,0,0)]
	for i in 8:
		var q: Vector3 = cells[i]
		var side := -1. if i in [1,5,7] else 1.
		var face := Vector3(side*21.,[8.,7.,5.8,4.9,11.,18.,7.,5.][i],19.)
		route.append([names[i]+"-corner",i,q+Vector3(side*10.,1.69,8.6),q+face,i%3])
		route.append([names[i]+"-rear",i,q+Vector3(side*52.,[31.,23.,18.,22.,36.,59.,32.,21.][i],50.),q+Vector3(side*26.,face.y*1.36,23.),0])
	for i in 4:
		var q := Vector3(400*(i%2)+100.,0.,400*(i/2)-100.)
		var district: String = ["trust","copper","grove","sail"][i]
		route.append([district+"-terrace",8,q+Vector3(46.,1.65,5.),q+Vector3(30.,5.,17.),[0,2,0,1][i]])
		route.append([district+"-crown",8,q+Vector3(-52.,[126.,61.,58.,95.][i],-48.),q+Vector3(17.,21.,27.),0])
	for i in 3:
		var q := Vector3([-100.,100.,-100.][i],0.,[0.,-300.,300.][i])
		var district: String = ["embankment","tea","yard"][i]
		route.append([district+"-arcade",9,q+Vector3(-44.,1.67,15. if i==0 else 8.),q+Vector3(-24.,4.,25. if i==0 else 16.),i])
		route.append([district+"-gable",9,q+Vector3(48.,94.,-44.),q+Vector3(-10.,19.,16.),0])
	for i in 3:
		var q := Vector3(100.*i,0,0)
		var district: String = ["lantern","clock","press"][i]
		route.append([district+"-threshold",10,q+Vector3(-3.8,1.66,68.),q+Vector3(0,6.,79.55),i])
		route.append([district+"-ridge",10,q+Vector3(11.,24.,34.),q+Vector3(-17.,16.,9.),i])
	return route

func _view(v):
	var home: Vector3 = city.point(v[1])
	print("EYE ",v[0]," ",home+v[2]," -> ",home+v[3])
	await super._view(v)
	assert(city.tiles.size()==25 and city.district==v[1])
	assert(demo.player.camera.global_position.distance_to(home+v[2])<.05,v[0])
