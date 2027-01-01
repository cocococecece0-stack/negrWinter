extends RefCounted
## Stable IDs, never catalog offsets. Only materials on the original rims change.
const COLORS={"factory":["Заводской",""],"graphite":["Графит","343d49"],"pearl":["Жемчуг","e6dfcb"],"claret":["Гранат","863340"],"pine":["Хвоя","235857"],"amber":["Янтарь","cc8538"]}
const COATS={"gloss":"Глянец","satin":"Сатин","metal":"Металлик"}
const HUBS={"factory":["Заводские",""],"dark":["Графит","434a53"],"bronze":["Бронза","b39773"],"alloy":["Сплав","c2c7ca"]}
const TRIMS={"factory":["Заводская",""],"cognac":["Коньяк","b06e4c"],"night":["Индиго","5b718d"],"linen":["Лён","d6c4a6"]}
const DEFAULT={"paint":"factory","coat":"gloss","hub":"factory","trim":"factory"}

static func valid(row) -> bool:
	return row is Dictionary and row.size()==4 and COLORS.has(row.get("paint")) and COATS.has(row.get("coat")) and HUBS.has(row.get("hub")) and TRIMS.has(row.get("trim"))

static func apply(unit,row:Dictionary):
	if not valid(row):return
	var tone:String=COLORS[row.paint][1]
	unit.body_finish.set_shader_parameter("custom_enamel",Color(tone) if tone else Color.TRANSPARENT)
	unit.body_finish.set_shader_parameter("finish_type",COATS.keys().find(row.coat))
	var trim:String=TRIMS[row.trim][1]
	if unit.cockpit_finish:
		unit.cockpit_finish.set_shader_parameter("seat_tint",Color(trim) if trim else Color.TRANSPARENT)
	elif unit.spec.has("trim_atlas"):
		unit.lining.set_shader_parameter("trim",Color(trim if trim else unit.MOUNTS[unit.spec.key][3]))
	else:
		unit.lining.albedo_color=Color.WHITE.lerp(Color(trim),.67) if trim else Color.WHITE
	# Never tint the car's shared metal (hinges, exhaust or pedals).
	var hub:StandardMaterial3D=unit.car.metal
	if row.hub!="factory":
		hub=hub.duplicate()
		hub.albedo_color=Color(HUBS[row.hub][1])
		hub.metallic=.82
		hub.roughness=.36 if row.hub=="dark" else .24
	for part in unit.instances:
		if part.name in [&"HubL",&"HubR"]:part.material_override=hub
	unit.set_meta("appearance",row.duplicate())
