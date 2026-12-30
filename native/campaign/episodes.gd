extends RefCounted
## Ordered identifiers are stable save keys. A goal is a request to the
## existing game. The director validates the resulting object state.
const ORDER := ["spool","breach","rooms","passenger","receiver",
	"reader","coach","catalogue","archive",
	"lantern","crossing","express","shift",
	"press","mirror","peal","rift","answer","credits"]
const TITLES := {
	"spool":"Две кружки","breach":"По ту сторону стены","rooms":"Вторая сторона ленты",
	"passenger":"Место у окна","receiver":"Один поезд семь раз",
	"reader":"Правка на полях","coach":"Петля Биржи","catalogue":"Чужая рука","archive":"Весь город слышит",
	"lantern":"Смена у воды","crossing":"На том берегу","express":"Окна гаснут по одному","shift":"Лишнее место",
	"press":"След под латунью","mirror":"У часов нет тени","peal":"Пустой удар","rift":"22:37",
	"answer":"Кто открыл дверь","credits":"Обратный билет","free":"После рейса"
}
const PEOPLE := {"courier":"Курьер","lika":"Лика","father":"Отец","semyon":"Семён","vera":"Вера",
	"jun":"Цзюнь","ruta":"Рута","roll":"Обратный билет","runner":"Подмастерье"}
const ACTS := ["Морозов","Аурелия","Синьхай","Ноктис"]
const OPTIONAL := ["Магазин Северного · запасная лента","Медный квартал · кафе","Павильон · звон с воды","Звонница · письмо отца"]
const CHOICES := {
	"spool":["Дважды стукнуть","Слушать молча"],
	"under":["Запомнить первый голос"],"breach":["Сверить до и после"],
	"window":["Прочесть седьмую строку"],
	"listen":["Приложить билет к стеклу"],
	"compare":["Имя под штампом","Штамп под именем"],
	"flat":["Запомнить два стука"],"shop":["Послушать оборот"],"work":["Снять оттиск жетона"],
	"rooms":["Ехала Лика","Ехал её голос"],
	"passenger":["Назвать Лику","Оставить Семёна","Промолчать"],
	"receiver":["Семь разных рейсов","Один в семи петлях"],
	"reader":["Защитить свидетеля","Открыть каталог"],
	"coach":["Оставить объявление","Вывести стук в эфир"],
	"model":["Открыть корешок"],"late":["Разобрать эхо"],"coffee":["Подшить расписку"],
	"catalogue":["Сравнить с билетом","Сравнить с оттиском"],
	"archive":["Подтвердить передачу","Вернуть ленту Лике"],
	"sent":["Проверить приём"],"sealed":["Проверить пломбу"],
	"lantern":["Объявить посадку","Светить с берега"],
	"crossing":["Взять смену на борт","Вести с причала"],
	"water":["Запомнить частоту"],
	"beacon":["Сверить огни с воды"],"signal":["Один долгий","Два коротких"],
	"ink":["Поднять печать к свету"],
	"amend":["Передать копию без имени"],"count":["Назвать тех, кто остался"],
	"express":["Сначала Сады","Сначала Верфь"],
	"rescue":["Сверить списки"],"lost":["Взять оба берега"],
	"shift":["Место Лике","Место смене"],
	"walk":["Послушать курьера"],"press":["Читать от фонаря","Читать от пресса"],
	"mirror":["Отразить запись"],"letter":["Оставить письмо"],
	"peal":["Фонарь","Часы","Пресс"],
	"rift":["Отпустить поезд","Оставить вечер","Третья частота"],
	"depart":["Спросить про стук"],"stay":["Сесть у окна"],"chorus":["Сосчитать голоса"],
	"knock_back":["Первый стук"],"answer":["Передать ответ"],"credits":["В свободный мир"]
}

static func act(id: String) -> int:
	var pos := ORDER.find(id)
	if pos<0: return 3
	return int(pos>=5)+int(pos>=9)+int(pos>=13)

static func next(id: String) -> String:
	var pos := ORDER.find(id)+1
	return ORDER[pos] if pos>0 and pos<ORDER.size() else "free"
