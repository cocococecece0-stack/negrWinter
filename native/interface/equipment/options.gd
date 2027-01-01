extends RefCounted
## Stable IDs, never catalog offsets. Only materials on the original rims change.
const COLORS={"factory":["Заводской",""],"graphite":["Графит","343d49"],"pearl":["Жемчуг","e6dfcb"],"claret":["Гранат","863340"],"pine":["Хвоя","235857"],"amber":["Янтарь","cc8538"]}
const COATS={"gloss":"Глянец","satin":"Сатин","metal":"Металлик"}
const HUBS={"factory":["Заводские",""],"dark":["Графит","434a53"],"bronze":["Бронза","b39773"],"alloy":["Сплав","c2c7ca"]}
const TRIMS={"factory":["Заводская",""],"cognac":["Коньяк","b06e4c"],"night":["Индиго","5b718d"],"linen":["Лён","d6c4a6"]}
const DEFAULT={"paint":"factory","coat":"gloss","hub":"factory","trim":"factory"}

static func valid(row) -> bool:
	return row is Dictionary and row.size()==4 and COLORS.has(row.get("paint")) and COATS.has(row.get("coat")) and HUBS.has(row.get("hub")) and TRIMS.has(row.get("trim"))
