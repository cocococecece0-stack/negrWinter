extends RefCounted
## UI vocabulary only. Names and clues are provided by the campaign.
const O=preload("options.gd")
const TERMS={
	"Морозов":"Morozov","Синьхай":"Xinhai","Ноктис":"Noctis","Аурелия":"Aurelia",
	"Все места":"All places","Районы":"Districts","Транспорт":"Transit","Сохранённые":"Saved","Недавние":"Recent",
	"Город":"City","Пешком":"Walk","Поиск":"Find","Нет совпадений":"No results","Назад":"Back","Весь":"Fit","Я":"Me","План":"Top","Угол":"Tilt",
	"Паром":"Ferry","Монорельс":"Monorail","Экспресс":"Express","Маршрут":"Route","Сохранить":"Save","Убрать":"Remove",
	"Атлас городов":"City connections","К заданию":"Objective","Места и районы":"Places and districts","Уровень":"Level","Обзор города":"City overview","Коснитесь места":"Tap a destination",
	"Моя отметка":"My waypoint","Смените город в Атласе":"Change city in Atlas","Венец закрыт":"Crown locked","Лифт ещё закрыт":"Lift locked","Башня закрыта":"Tower locked","Проверьте мост и ярус":"Check bridge and floor","Вода или преграда":"Water or obstacle","Проход закрыт":"No accessible path","За пределами города":"Outside city limits","Выйдите на улицу":"Exit to the street","В пути":"Aboard",
	"Лифт":"Lift","Подъёмник":"Lift","Спуск с венца":"Crown descent","Западная арка":"West arch","Монорельс · кольцо":"Monorail · loop","Паром · причал":"Ferry · pier",
	"ПРЕДМЕТЫ":"ITEMS","ЖУРНАЛ":"JOURNAL","ПАУЗА":"PAUSE","КОНТРОЛЬНАЯ ТОЧКА":"CHECKPOINT","ОТКАТ СЕКТОРА":"REWIND SECTOR",
	"Настройки":"Settings","Продолжить":"Resume","Правша":"Right hand","Левша":"Left hand","К контрольной точке":"Load checkpoint","В Час прилива":"Tide Hour","Запомнить состояние":"Set checkpoint","Откат сектора":"Rewind sector","Отмена":"Cancel","Восстановить":"Restore",
	"Откат улики":"Rewind clue","Прочитано":"Mark read","К сюжету":"Story","Открыть улику":"Open clue","Вести к поручению":"Track task",
	"Остановись для выхода":"Stop to exit","Нет места для выхода":"Exit obstructed","Дверь открыта":"Door open","Выйти":"Exit","Сесть в машину":"Enter car","Закрыть":"Close","Баня":"Bathhouse",
	"Погода":"Weather","Время суток":"Time","Музыка":"Music","Меню  ·  Слоты":"Menu  ·  Saves","Ошибка записи":"Write failed",
	"GPS   •   Золото — переправы и линии   /   Синий — вода   /   Зелёный — сады":"GPS   •   Gold — transit   /   Blue — water   /   Green — gardens",
	"Нет доступного пути":"No accessible route","×  Ещё раз по метке, чтобы убрать":"Tap the waypoint to remove it",
	"Вернуть состояние объектов? Изменения после контрольной точки будут потеряны.":"Restore objects? Changes since the checkpoint will be lost.",
	"Откат возвращает последнее изменение выбранного предмета.":"Rewind undoes the last change to the selected object.",
	"Откат сектора возвращает изменения всех предметов с контрольной точки.":"Rewind sector restores every object to its checkpoint state."
}
static func ui(s:String) -> String:
	if not O.values.language: return s
	if TERMS.has(s): return TERMS[s]
	if s.ends_with("  ›"): return TERMS.get(s.trim_suffix("  ›"),s.trim_suffix("  ›"))+"  ›"
	return s.replace("Чувствительность","Sensitivity").replace("Прозрачность","Opacity").replace("Размер","Size").replace("Ярус   все","All levels").replace("Ярус   ","Level   ").replace("Жест или колесо","Pinch or scroll").replace(" км/ч"," km/h").replace(" м"," m") if s.begins_with("Чувствительность") or s.begins_with("Прозрачность") or s.begins_with("Размер") or s.begins_with("Ярус") or s.begins_with("Жест") or s.ends_with(" км/ч") else s
