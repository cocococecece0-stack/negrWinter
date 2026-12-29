extends RefCounted
## Four-sided rolled sill and pier system. The 20 m working grid is
## stretched only in plan. Floor heights and the arcade clearance never scale.
const Kit = preload("res://native/architecture_mesh.gd")
const GUN = Color("374046")
const ZINC = Color("918e84")
const BONE = Color("bead95")
const OXIDE = Color("855538")
const BRASS = Color("ba8b5e")

static func course(m: Kit, y: float, span: float, depth: float, color: Color, kind: int):
	# Soffit, drip return, bevel, rolled cap and fall back to the wall.
	var section := [Vector2(-.008,-.112),Vector2(depth-.028,-.112),Vector2(depth,-.076),
		Vector2(depth,.058),Vector2(depth-.042,.088),Vector2(-.004,.128)]
	for k in section.size()-1:
		var a := Vector3(-span,y+section[k].y,section[k].x)
		var b := Vector3(-span,y+section[k+1].y,section[k+1].x)
		var w := Vector3.RIGHT*(span*2.)
		m.face(a,a+w,b+w,b,color.darkened(.21) if k==0 else color,kind)

static func pier(m: Kit,x: float,low: float,high: float,w: float,d: float,tint: Color,kind: int):
	var path := [Vector2(-w,0.),Vector2(-w,d-.035),Vector2(.035-w,d),Vector2(w-.035,d),Vector2(w,d-.035),Vector2(w,0.)]
	for i in path.size()-1:
		var a := Vector3(x+path[i].x,low,path[i].y)
		var b := Vector3(x+path[i+1].x,low,path[i+1].y)
		var lift := Vector3.UP*(high-low)
		m.face(a,b,b+lift,a+lift,tint,kind)

# Mirror office_bays in bays.gdshaderinc, including the two projected views.
static func divisions(area: int, style: int) -> int:
	return [11,8,9,13][area]+[-2,0,1,-1][style]

static func apply(m: Kit, area: int, style: int, floors: int):
	var h := 3.15*floors
	var bays := divisions(area,style)
	var finish: Color = [BRASS,OXIDE,BONE,ZINC][area]
	var recess: float = [.176,.285,.31,.109][area]
	for face in 4:
		var b := Basis(Vector3.UP,face*PI*.5)
		m.pose = Transform3D(b,b.z*10.)
		var depth := .167+style*.037
		course(m,5.07,10.13,.51,finish,Kit.METAL)
		course(m,h-.16,10.16,.345,GUN,Kit.METAL)
		# Fold the upper edge back into a walkable roof garden.
		m.jamb(Vector3(0,h+.207,-.067),Vector3(20.,.505,.195),GUN,Kit.METAL)
		course(m,h+.47,10.07,.14,ZINC,Kit.METAL)
		var stride := 2 if area==1 or area==2 else (3 if style==1 else 1)
		for j in range(1,bays):
			if j%stride!=0 and area!=1: continue
			var heavy := (j+style)%3==0 or area==1
			var w: float = ([.103,.184,.154,.066][area] if heavy else .052)
			var x := (float(j)/bays-.5)*20.
			m.fine_detail = not heavy
			pier(m,x,5.08,h-.188,w,recess if heavy else .099,finish if heavy else GUN,Kit.STONE if area==1 else Kit.METAL)
			if area==1 and face<2:
				pier(m,x,5.12,h-.22,.059,.35,BONE,Kit.STONE)
		m.fine_detail = false
		for row in range(2,floors):
			var major := (row+style)%(4 if area!=2 else 3)==0
			if major:
				course(m,3.15*row,10.09,depth+.119,finish,Kit.STONE if area==1 else Kit.METAL)
			elif face<2 and area!=1:
				m.fine_detail = true
				m.jamb(Vector3(0,row*3.15,.074),Vector3(20.,.107,.153),ZINC,Kit.METAL)
				m.fine_detail = false
		# Copper spandrels and projecting paired sun shades differ per lot.
		if face<2:
			for row in range(2,floors,3+style):
				var slot := posmod(style+row+face,bays-2)+1
				var x := ((slot+.5)/bays-.5)*20.
				var y := row*3.15
				m.fine_detail = true
				if area==2:
					m.jamb(Vector3(x,y+2.76,.276),Vector3(4.2,.125,.677),BONE)
					m.jamb(Vector3(x,y+2.46,.28),Vector3(4.2,.071,.49),ZINC,Kit.METAL)
				else:
					m.jamb(Vector3(x,y+.43,.063),Vector3(18.75/bays,.77,.146),OXIDE if area!=3 else GUN,Kit.PAINT)
				m.fine_detail = false
	m.pose = Transform3D.IDENTITY
