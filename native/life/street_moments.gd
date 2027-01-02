extends RefCounted
## Directions on already walked paths. No clocks, rewards, transforms or new
## save objects. The short invitation and its optional reply are separate
## reversible records on the resident's normal meeting_v1 key.
const LINES := {
	"shelter":["Пойти вместе до остановки","Идёмте. Я подожду, если вы отстанете.","Посмотреть расписание вместе","Вот и наша остановка. Здесь можно переждать снег.",&"hail"],
	"walk":["Пройтись вместе по Северной","До угла? Хорошо. Отойдём от остановки.","Попрощаться у поворота","Дальше я сам. Спасибо за компанию.",&"hail"],
	"glass":["Укрыться вместе в галерее","Сюда, за стеклянные двери. Там сухо.","Понаблюдать за дождём","Из-за стекла совсем тихо. Давайте ещё немного постоим.",&"survey"],
	"arcade":["Спросить дорогу к витрине","За мной, через стеклянные двери. У витрины остановимся.","Разглядеть витрину вместе","Изнутри видно всю площадь. А с улицы в стекле одно небо.",&"survey"],
	"tea":["Выбрать место у чайного стола","Давайте с другого края. Оттуда виден сад.","Задержаться за чаем","Слышите, как вода стучит о камни? Здесь хорошо помолчать.",&"survey"],
	"rain":["Переждать ливень у чая","Отойдём от края. Под навесом суше.","Послушать ливень вместе","С крыши льёт ручьём. А здесь даже чай не остыл.",&"demur"],
	"clock":["Прислушаться к ходу часов","Обойдём прилавок с краю. Там лучше слышно.","Подать знак часовщику","Вот теперь ровно. Слышите, как совпали удары?",&"adjust"],
	"book":["Подойти к книгам вместе","С этого края тиснение ловит свет. Давайте покажу.","Рассмотреть переплёт","Видите тонкую линию у корешка? Книгу уже однажды спасли.",&"survey"]
}

static func offer(site:Dictionary,actor,life)->String:
	match site.role:
		"commuter":
			if actor.global_position.distance_squared_to(site.work)>9.: return "shelter"
			if life.climate.snowfall<.72: return "walk"
		"visitor":
			var path:float=life.scene.districts.chapter.flow.state[11].x
			if path<1.95: return "glass" if life.climate.rainfall>=.6 else "arcade"
		"tea": return "rain" if life.climate.rainfall>.6 else "tea"
		"artisan": return "clock"
		"reader": return "book"
	return ""

static func begin(record:Dictionary,kind:String,site:Dictionary,actor):
	if kind.is_empty(): return
	record.walk_v1=kind
	record.shared=false
	# Reference ends of the existing aisle rather than serialized world XYZ.
	record.to_work=kind!="walk"
	if kind in ["clock","tea","rain","book"]:
		var at:Vector3=actor.global_position
		record.to_work=at.distance_squared_to(site.work)>=at.distance_squared_to(site.home)

static func current(memory:Dictionary,now:float)->String:
	var kind=memory.get("walk_v1","")
	if not kind is String or not LINES.has(kind) or not memory.get("to_work") is bool: return ""
	var t=memory.get("time")
	if not (t is float or t is int) or t>now: return ""
	var lifetime:=9. if memory.get("shared",false) else (64. if kind in ["arcade","glass"] else 42.)
	return kind if now-t<lifetime else ""

static func target(site:Dictionary,memory:Dictionary)->Vector3:
	return site.work if memory.to_work else site.home

static func there(at:Vector3,dest:Vector3)->bool:
	return absf(at.y-dest.y)<.6 and Vector2(at.x-dest.x,at.z-dest.z).length_squared()<.44*.44
