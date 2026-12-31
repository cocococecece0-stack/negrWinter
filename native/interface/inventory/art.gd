extends RefCounted
## Read-only illustrations of real records. No reward/ownership is created here.
const GIFTS:={"alina":"bread","kira":"sail","mei":"cup","vera":"chain","nikita":"print","ilya":"signal"}
const NAMES:={"bread":"Пакет из пекарни","sail":"Выкройка паруса","cup":"Стаканчик Мэй","chain":"Цепочка Веры","print":"Отпечаток ладони","signal":"Запись позывного"}
const TONES:={"bread":"b89568","sail":"667e81","cup":"9c8e78","chain":"b6a26e","print":"a9a28f","signal":"778993","letter":"bcaa82","clothing":"65747b","trunk":"77716a"}
static var icons:={}
static func gift_id(row:Dictionary)->String:
	var ref:String=row.get("id","")
	if ref.begins_with("life.pocket."):
		return GIFTS.get(ref.trim_prefix("life.pocket."),"")
	return ""

static func motif(row:Dictionary,tab:String)->String:
	var gift:=gift_id(row)
	if gift!="": return gift
	return "clothing" if tab=="clothing" else "trunk" if tab=="trunk" else "letter"

static func title(row:Dictionary)->String:
	return NAMES.get(gift_id(row),str(row.get("title","Запись")))

static func icon(kind:String)->Texture2D:
	if icons.has(kind): return icons[kind]
	var color:String=TONES.get(kind,TONES.letter)
	var picture:=""
	match kind:
		"bread":
			picture='<g transform="rotate(-13 60 47)"><path d="M34 19L84 20 93 74 80 83 30 76Z" fill="url(#tone)" stroke="#c5a47c"/><path d="M34 19L44 31 81 33 84 20M44 31L40 70 30 76" fill="none" stroke="#695341" stroke-width="2"/><path d="M48 46H77V60H48Z" fill="#d6b58c"/><path d="M53 51H71M53 55H65" stroke="#806141"/></g>'
		"cup":
			picture='<g transform="rotate(-14 60 48)"><path d="M34 30L43 78Q60 83 77 78L86 30Z" fill="url(#tone)" stroke="#c6b89d"/><ellipse cx="60" cy="28" rx="28" ry="10" fill="#ded0b3"/><ellipse cx="60" cy="28" rx="22" ry="6" fill="#38352f"/><path d="M40 45Q60 50 80 45L77 64Q60 69 43 63Z" fill="#665548"/><path d="M45 49Q60 52 75 49" stroke="#b0976e"/></g>'
		"chain":
			picture='<g transform="rotate(-17 60 48)" fill="none" stroke="#cfad71" stroke-width="4">'
			for i in 7:
				var x:=34.+i*8.
				var y:=27.+10.*sin(float(i)*.78)
				picture+='<ellipse cx="%f" cy="%f" rx="8" ry="5" transform="rotate(%d %f %f)"/>'%[x,y,(-32 if i%2 else 18),x,y]
			picture+='<path d="M37 34Q36 73 59 78 84 76 84 34" stroke-dasharray="5 3"/><circle cx="58" cy="75" r="5"/></g>'
		"sail":
			picture='<g transform="rotate(-12 59 49)"><path d="M28 19H88V80H28Z" fill="url(#tone)" stroke="#a5bab8"/><path d="M34 25H82V74H34Z" fill="none" stroke="#adc4c0" stroke-dasharray="2 4"/><path d="M45 65L72 31 80 66Z M45 65L78 66" fill="none" stroke="#ede2bd" stroke-width="2"/><path d="M44 69H79" stroke="#d8b46c" stroke-width="2"/></g>'
		"print":
			picture='<g transform="rotate(-9 60 48)"><path d="M34 16H83V84H34Z" fill="url(#tone)" stroke="#e6d6b2"/><path d="M45 25H72M45 74H68" stroke="#6d695c"/><path d="M48 61Q41 49 47 45L51 54 49 37Q52 34 54 38L56 47 56 32Q60 31 61 35L62 47 65 37Q69 36 68 43L67 50 72 43Q76 43 73 51L68 64Q58 71 52 65Z" fill="#686d61"/></g>'
		"signal":
			picture='<g transform="rotate(-10 60 48)"><rect x="30" y="26" width="60" height="46" rx="4" fill="url(#tone)" stroke="#bdc1bc"/><path d="M35 58H44L50 39 58 61 64 46 70 55H85" fill="none" stroke="#e1cb8a" stroke-width="2.5"/><path d="M37 34H76M37 66H64" stroke="#434c52"/></g>'
		"clothing":
			picture='<path d="M45 16L29 26 14 47 31 58 40 45 40 84H80V45L89 58 106 47 91 26 75 16 60 26Z" fill="url(#tone)" stroke="#8e9a9c"/><path d="M45 16L60 37 75 16M60 37V84M45 49H55M65 49H75" stroke="#aeb5b4" fill="none"/>'
		"trunk":
			picture='<path d="M43 22V16H77V22M28 26H92Q98 26 98 34V75Q98 82 90 82H30Q22 82 22 75V34Q22 26 28 26Z" fill="url(#tone)" stroke="#aaa394" stroke-width="3"/><path d="M23 48H97M45 27V81M75 27V81" stroke="#c6ad83" stroke-width="3"/>'
		_:
			picture='<g transform="rotate(-10 60 48)"><path d="M30 27H90V77H30Z" fill="url(#tone)" stroke="#e6ceaa"/><path d="M30 28L60 55 90 28M30 77L49 51M90 77L72 52" stroke="#8b7452" stroke-width="1.5" fill="none"/><circle cx="60" cy="53" r="7" fill="#965541" stroke="#d8a083"/></g>'
	var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="120" height="96" viewBox="0 0 120 96"><defs><linearGradient id="tone" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#e0d4bf"/><stop offset=".35" stop-color="#'+color+'"/><stop offset="1" stop-color="#393732"/></linearGradient><radialGradient id="shadow"><stop stop-color="#000" stop-opacity=".6"/><stop offset="1" stop-opacity="0"/></radialGradient></defs><ellipse cx="61" cy="83" rx="47" ry="7" fill="url(#shadow)"/>'+picture+'</svg>'
	var bitmap:=Image.new()
	if bitmap.load_svg_from_string(svg,2.)!=OK: return null
	icons[kind]=ImageTexture.create_from_image(bitmap)
	return icons[kind]
