extends RefCounted
## Exact footprint data for reflective rays. Four texels per 100 m cell.
## 24 KiB RGBA16F includes the 5-cell apron beyond the playable square.
static func survey() -> Image:
	var skyline = load("res://native/aurelia_skyline.gd")
	var result := Image.create(62,62,false,Image.FORMAT_RGBAH)
	for x in range(-15,16):
		for z in range(-15,16):
			var key := Vector2i(80+x,z)
			var area := int(x>=2)+2*int(z>=2)
			var rng := RandomNumberGenerator.new()
			rng.seed = 8831+key.x*997+key.y*7919
			for sx in [-1,1]:
				for sz in [-1,1]:
					var lot: Vector4 = skyline.lot(key,area,sx,sz,rng)
					if area==2 and sx==sz: continue
					var open: bool = area==1 or (area==0 and sx==sz)
					var venue: bool = sx==-1 and sz==1 and key==skyline.ANCHORS[area]
					var gallery: bool = sx==1 and sz==(-1 if area==2 else 1) and posmod(key.x+key.y,3)==0
					var base := 5. if open and not (venue or gallery) else 0.
					result.set_pixel(30+2*x+int(sx>0),30+2*z+int(sz>0),Color(lot.x*.5,lot.y*.5,lot.z,base))
	return result
