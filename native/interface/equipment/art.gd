extends RefCounted
## Static miniatures of Courier meshes. Regenerate with catalog_sheet.gd.
const Sheet=preload("previews.webp")
const Order=["frost","harbor","monsoon","vesper","aviator","visor0","visor1","gloves0","gloves1","pack0","pack1","scarf0","scarf1","lower"]
static var bank:={}
static func wearable(id:String)->Texture2D:
	if bank.has(id):return bank[id]
	var index:=Order.find(id)
	if index<0:return null
	var tile:=AtlasTexture.new()
	tile.atlas=Sheet
	tile.region=Rect2((index%5)*192,floori(index/5.)*144,192,144)
	tile.filter_clip=true
	bank[id]=tile
	return tile

static func icon(kind:String,color:Color)->Texture2D:
	var key:=kind+color.to_html()
	if bank.has(key):return bank[key]
	var fill:="#"+color.to_html(false)
	var outline:="#c5c7c7"
	var path:=""
	match kind:
		"coat":path='<path d="M40 15 L55 8 64 17 73 8 88 15 104 52 91 59 85 41 86 91 42 91 43 41 37 59 24 52 Z" fill="'+fill+'" stroke="'+outline+'" stroke-width="2"/><path d="M64 20V89 M49 59H58 M70 59H79 M45 28L55 23 M83 28L73 23" stroke="#ded4b3" stroke-width="1.6" fill="none"/>'
		"jacket":path='<path d="M42 17L53 11 64 19 75 11 86 17 106 52 94 58 83 36 83 77 45 77 45 36 34 58 22 52Z" fill="'+fill+'" stroke="'+outline+'" stroke-width="2"/><path d="M64 19V76 M46 46L57 48 M71 48L82 46 M45 69H83" stroke="#a7aea8" stroke-width="2"/>'
		"aviator":path='<path d="M43 16L55 9 64 16 73 9 85 16 104 52 91 58 82 38 85 77 43 77 46 38 37 58 24 52Z" fill="'+fill+'" stroke="'+outline+'" stroke-width="2"/><path d="M53 15L48 75 M75 15L80 75 M64 18V76 M45 42H84" stroke="#a78c57" stroke-width="3"/>'
		"shoe":path='<path d="M19 49L45 49 47 25 65 25 69 52 97 58Q105 64 105 73H23Q19 69 19 60Z" fill="'+fill+'" stroke="'+outline+'" stroke-width="2"/><path d="M20 67H103 M49 37H66 M49 43H66" stroke="#a9a9aa" stroke-width="2"/>'
		"pack":path='<path d="M44 23Q64 4 84 23V79Q84 88 74 88H54Q44 88 44 79Z" fill="'+fill+'" stroke="'+outline+'" stroke-width="2"/><path d="M50 27H78V48H50Z M51 61H77V78H51Z M44 30Q32 30 32 57 M84 30Q96 30 96 57" stroke="#bcb8a7" fill="none" stroke-width="2.5"/>'
		"scarf":path='<path d="M44 16Q64 3 84 16L81 37 68 43 72 86 60 89 56 43 43 36Z" fill="'+fill+'" stroke="'+outline+'" stroke-width="2"/><path d="M46 28H81 M49 34H76 M61 79L69 77" stroke="#e4d1bb" stroke-width="2"/>'
		"gloves":path='<path d="M38 78L38 45 28 28Q27 23 32 23L42 38 43 17Q46 10 50 17L52 36 55 14Q59 11 61 16L60 36 66 18Q70 14 72 20L69 40 77 27Q82 24 85 28L79 50 71 62V78Z" fill="'+fill+'" stroke="'+outline+'" stroke-width="2"/>'
		"visor":path='<path d="M25 31Q64 10 103 31L100 56Q64 78 28 56Z" fill="'+fill+'" stroke="'+outline+'" stroke-width="2"/><path d="M38 31Q65 21 89 31L83 48Q64 59 45 48Z" fill="#314852" stroke="#91a6ad" stroke-width="2"/>'
		_:
			var roof:="M23 49L36 30 81 30 101 48 115 54 118 69H10V53Z"
			if kind=="van":roof="M12 31H77L101 45 116 53V68H10Z"
			elif kind=="suv":roof="M14 42L26 26H88L108 45 118 51V69H10Z"
			elif kind=="coupe":roof="M13 52L34 36 72 26 95 47 115 54V69H10Z"
			path='<path d="'+roof+'" fill="'+fill+'" stroke="'+outline+'" stroke-width="2"/><path d="M40 36L78 36 93 49H32Z" fill="#263b46" stroke="#9aadb6" stroke-width="1.2"/><path d="M15 56H25 M105 56H114" stroke="#dfc89c" stroke-width="3"/><circle cx="30" cy="68" r="12" fill="#171c21" stroke="#a8adb0" stroke-width="1.8"/><circle cx="98" cy="68" r="12" fill="#171c21" stroke="#a8adb0" stroke-width="1.8"/><circle cx="30" cy="68" r="5" fill="#858c90"/><circle cx="98" cy="68" r="5" fill="#858c90"/>'
	var svg='<svg xmlns="http://www.w3.org/2000/svg" width="128" height="96" viewBox="0 0 128 96">'+path+'</svg>'
	var im:=Image.new()
	if im.load_svg_from_string(svg,1.5)!=OK:return null
	var tex:=ImageTexture.create_from_image(im)
	bank[key]=tex
	return tex
