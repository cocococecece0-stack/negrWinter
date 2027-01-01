extends RefCounted
## Both street elevations share one surface. Keep through-arcades clear.
const Kit = preload("res://native/architecture_mesh.gd")
const Counters = preload("res://native/urban_art/counters.gd")
const Shops = preload("res://native/aurelia_art/storefront.gd")
const Profile = preload("res://native/aurelia_art/envelope.gd")
const RAIL := Color("303c43")
const LAMP := Color("ffdda3")
const NAMES := [["TRUST","EXCHANGE","GRANT & CO","CAPITAL"],["ROAST","WORKS","MERCANTILE","COPPER"],["BLOOM","ATRIUM","GARDENS","GROVE"],["BAY","PIER","PACIFIC","HARBOR"]]
var stock := {}
var fixtures := preload("res://native/aurelia_art/fixtures.gd").new()

func replace(node: MeshInstance3D, city):
	if not node.name.begins_with("StreetCorner") and not node.name.begins_with("@MeshInstance3D"): return
	var original = city.fronts.cache.find_key(node.mesh)
	if original==null or original.x!=2: return
	var p: Vector3 = node.get_parent().position
	var area := int(p.x>=8200.)+2*int(p.z>=200.)
	var key := Vector3i(area,original.z,original.w)
	if not stock.has(key): stock[key] = build(area,key.y>0,key.z)
	node.mesh = stock[key]
	node.material_override = city.chapter.art.lobby
	if key.y==0 and not node.has_node("Oriel"):
		var bays: int = [8,6,10,9][area]
		var pitch := 20./bays
		var door := clampi(roundi(((key.z%3-1)*4.62+10.)/pitch-.5),1,bays-2)
		var mid := door+2 if door<bays/2 else door-1
		var at := Vector3(mid*pitch-10.,.358,10.35)
		preload("res://native/living/bay.gd").fit(node,at,2+(area+key.z)%4,Vector3((pitch-.16)/1.2,1.65,1.14))
	node.set_meta("retail",area)

func build(area: int, arcade: bool, variant: int) -> Mesh:
	var m := Kit.new()
	m.lod_error = .063
	var trim: Color = [Color("b49360"),Color("c38964"),Color("819984"),Color("9daebb")][area]
	for side in 2:
		var style := (variant+side)%4
		var b := Basis(Vector3.UP,side*PI*.5)
		m.pose = Transform3D(b,b.z*10.)
		var head := 5.67 if arcade else 4.16
		preload("res://native/urban_art/downtown.gd").portico(m,area,style,head,arcade)
		Profile.course(m,head+.34,10.04,.48,trim,Kit.METAL)
		m.jamb(Vector3(0,head,.18),Vector3(20.,.62,.41),RAIL,Kit.METAL)
		# Recessed light coves in the four retail orders. They sit high in
		# the existing arcade and leave the moving entrance leaves alone.
		m.fine_detail=true
		var offset:=4.94 if style%2 else -4.94
		var count:=4 if area==2 else 3
		for j in count:
			var at:=Vector3(offset+(j-(count-1)*.5)*1.37,head-.247,.681)
			m.jamb(at,Vector3(1.32,.14,.871),RAIL,Kit.METAL)
			m.box(at+Vector3(0,-.076,.23),Vector3(1.13,.018,.27),LAMP,Kit.LIGHT)
			m.jamb(at+Vector3(0,.032,.457),Vector3(1.315,.038,.07),trim,Kit.METAL)
		m.fine_detail=false
		var width := 4. if style==1 else 2.86
		var center := (style%3-1)*4.62
		if not arcade:
			var bays: int = [8,6,10,9][area]
			var spacing := 20./bays
			var door := clampi(roundi((center+10.)/spacing-.5),1,bays-2)
			center = (door+.5)*spacing-10.
			var window := door+1 if door<bays/2 else door-2
			var display := Vector3(window*spacing-10.,.337,.18)
			Shops.window(m,area,style,display,display+Vector3.RIGHT*2.*spacing,Vector3.UP*3.513)
			if side==0:
				Counters.surround(m,display.x+spacing,spacing,area)
			for k in bays:
				var x := (k+.5)*spacing-10.
				var z := .066 if k==door else .163
				# One plane per bay. Recesses end behind the pier rather
				# than producing coplanar end caps between adjacent panes.
				var left := Vector3(x-.5*spacing,.031,z+.0165)
				var right := left+Vector3.RIGHT*spacing
				var rise := Vector3.UP*3.82
				if k!=window and k!=window+1:
					if k!=door:
						Counters.reveal(m,x,spacing,area,style,k)
					# Local pane coordinates keep the reveal on its real edges.
					var start := m.vertices.size()
					var pane := Color("547581")
					pane.a = (k+.5)/16.
					m.face(left,right,right+rise,left+rise,pane,Kit.GLASS)
					for j in 4: m.finishes[start+j] = Vector2(14.+int(j in [1,2]),float(j>1))
				m.jamb(Vector3(x,2.67,z+.033),Vector3(spacing,.103,.103),RAIL,Kit.METAL)
				if k==door:
					Shops.portal(m,x,spacing,area,style,trim)
					m.box(Vector3(x,.031,.151),Vector3(spacing,.062,.316),trim,Kit.METAL)
					m.jamb(Vector3(x,1.34,z+.05),Vector3(.085,2.63,.104),trim,Kit.METAL)
					for sign_x in [-1.,1.]:
						var pull := Vector3(x+sign_x*.126,1.19,z+.155)
						m.beam(pull-Vector3.UP*.42,pull+Vector3.UP*.42,.035,.046,trim)
						for y in [-.385,.385]:
							m.jamb(pull+Vector3(0,y,-.062),Vector3(.033,.038,.12),trim,Kit.METAL)
				else:
					m.jamb(Vector3(x,.175,.16),Vector3(spacing,.35,.226),RAIL,Kit.STONE)
			for k in bays+1:
				var solid := (k+style)%3==0 or k==0 or k==bays
				Profile.pier(m,spacing*k-10.,.02,3.97,.14 if solid else .044,.43 if solid else .243,trim if solid else RAIL,Kit.STONE if solid and area!=3 else Kit.METAL)
		if arcade:
			Shops.transom(m,area,style,center,trim)
			# Lamps suspended from the soffit leave both paths unobstructed.
			for x in [-6.35,0.,6.35]:
				m.box(Vector3(x,4.69,-1.47),Vector3(.093,.49,.093),RAIL,Kit.METAL)
				m.taper(Vector3(x,4.24,-1.47),.224,.49,.126,trim,Kit.METAL)
				m.box(Vector3(x,4.226,-1.47),Vector3(.554,.044,.554),LAMP,Kit.LIGHT)
		m.box(Vector3(center,head-.388,.71),Vector3(width*2.,.128,1.45),RAIL,Kit.METAL)
		m.fine_detail = true
		if side==variant%2:
			var blade_x := -7.74 if center>0. else 7.74
			Shops.blade(m,Vector3(blade_x,4.59 if arcade else 3.725,.498 if arcade else .215),area,style,trim)
			Shops.pipe(m,-9. if arcade else -9.73,arcade,trim)
			var service_x := 7.44 if center<0. else -7.44
			if area in [1,2] or style==2:
				fixtures.condenser(m,service_x,5.89 if not arcade else 6.67)
			if area in [0,3] or style==1:
				fixtures.append(m,"CameraCase",Vector3(center-width+.4,head-(1.19 if arcade else .79),.631 if arcade else .328))
				m.jamb(Vector3(center-width+.4,head-(1.01 if arcade else .584),.335 if arcade else .062),Vector3(.13,.54,.11),RAIL,Kit.METAL)
		if area==1 or area==2:
			# Shallow folded fabric over the copper arcade and garden shops.
			var dye := Color("803e31") if area==1 else Color("286056")
			var edge := Vector3(center-width,head-.414,1.48)
			for k in 12:
				var color := dye if (style+k)%3 else Color("eed9b1")
				var a := edge+Vector3.RIGHT*k*width/6.
				var tip := a+Vector3.RIGHT*width/6.
				var slope := Vector3(0,.34,-1.04)
				m.face(a,tip,tip+slope,a+slope,color,Kit.CLOTH)
				m.face(a-Vector3.UP*.177,tip-Vector3.UP*.177,tip,a,color,Kit.CLOTH)
				# The wall edge stays fixed. The valance clears the rail.
				const FREE_EDGE := [-.18,-.18,0.,0.,-1.,-1.,-.18,-.18]
				for j in 8: m.finishes[m.finishes.size()-8+j].y = FREE_EDGE[j]
		elif area==0:
			for k in 7:
				m.jamb(Vector3(center+(k-3)*.26,head-.518,1.416),Vector3(.104,.157,.089),trim,Kit.METAL)
		else:
			m.box(Vector3(center,head-.475,1.314),Vector3(width*1.82,.041,.114),Color("b9dfe6"),Kit.LIGHT)
		var type_size: float = [.331,.376,.31,.294][area]
		var color := Color("c7ebf9") if area==3 else LAMP
		m.lettering(NAMES[area][style],Vector3(center,head,.402),width*1.39,type_size,color)
		for s in [-1.,1.]:
			var q := Vector3(center+s*(width-.22),head-.351,1.25)
			m.beam(q,q+Vector3(0,1.04,-1.09),.041,.043,trim)
			m.box(q+Vector3(-s*.53,-.108,-.24),Vector3(.8,.023,.098),LAMP,Kit.LIGHT)
		m.fine_detail = false
	return m.bake()
