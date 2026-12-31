extends RefCounted
## Plain serializable values. Shot = seconds, focal length (mm), start, bend, end, look, look drift.
## Cue = seconds, speaker, subtitle/accessibility text, sound, light strength, gesture.
const CARDS = {
"arrival":{
"title":"Въезд в Морозов","anchor":"window","duration":20.,
"shots":[[0,34,[4,0,17],[3,.1,15],[2,.4,11],[0,0,0],[.2,.2,0]],
[6,46,[-3,.35,5],[-2,.28,4],[-1,.1,3],[0,0,0],[.4,0,0]],
[12,63,[1.3,-.1,2],[1,-.15,1.72],[.8,-.05,1.5],[0,.04,0],[-.18,0,0]]],
"cues":[[.3,"Эфир","Ветер в проводах","train",.2,""],[4,"Курьер","Северная. У окна ещё горит свет.","",.6,"aim"],
[8.2,"Радио","•   Стук","knock",1.2,""],[8.65,"Радио","•   •   Два стука","knock",1.4,"blink"],
[13,"Курьер","Две кружки. Одна у самого края.","",.42,""]]},
"breach":{
"title":"Под плитой","anchor":"morozov/north/demo/floor_00/section_00","duration":18.,
"shots":[[0,38,[-1.2,1.2,2],[-1,1,1.7],[-.5,.7,1.2],[0,0,0],[0,.08,0]],
[5,60,[.41,.33,.85],[.39,.35,.72],[.23,.3,.68],[0,0,0],[.08,0,0]],
[11,42,[1,.4,2],[1.4,.6,2.6],[1.9,.86,3.1],[0,.35,0],[0,.65,0]]],
"cues":[[.1,"Курьер","Под плитой осталась полоска бумаги.","",.26,"aim"],[5.3,"Запись","«Вагон пустой».","stone_echo",.82,"blink"],
[10,"Курьер","С той стороны стены свет падал иначе.","",.45,"turn"],[14,"Курьер","А кто тогда стучал?","",.1,""]]},
"signal":{
"title":"Сигнал на остановке","anchor":"semyon","duration":17.,
"shots":[[0,48,[-.66,.2,2.15],[-.49,.2,2],[-.32,.15,1.75],[0,0,0],[.13,0,0]],
[5,32,[.62,.1,1.03],[.82,.12,.94],[.92,.14,.76],[0,-.14,0],[-1.2,.28,-3.1]],
[10,58,[.94,.02,1.87],[.81,.05,1.62],[.58,.08,1.48],[0,0,0],[-.1,0,0]]],
"cues":[[.3,"Курьер","Слышишь?","",.1,"aim"],[5.6,"Остановка","◉   Далёкая вспышка","bell",2.1,"turn"],
[7.2,"Семён","Уже за поворотом.","",.2,"gesture"],[12,"Курьер","И всё же сигнал здесь.","",.2,"blink"]]},
"gate":{
"title":"Врата","anchor":"gate","duration":16.,
"shots":[[0,34,[-4,1,6],[-2,1.8,5],[0,2,4],[0,.4,0],[0,1,0]],
[5,26,[0,.6,3.7],[0,.2,2.8],[.1,.18,1.6],[0,0,0],[0,0,-3]],
[10,36,[2,2,4],[1.45,1.16,5],[.88,1,6],[0,0,0],[0,-.31,2]]],
"cues":[[0,"Курьер","Свет пробежал по раме.","",1.3,"aim"],[4.8,"Врата","Волна","core",2.4,"open"],
[9.8,"Курьер","За порогом — ветер.","wing",.26,"wings"]]},
"guardian":{
"title":"Пробуждение Стража","anchor":"boss","duration":19.,
"shots":[[0,46,[-12,-7,26],[-9,-5,22],[-8,-3,18],[0,0,0],[0,1,0]],
[6,60,[4,3,11],[2,2,9],[1,1,8],[0,0,0],[0,0,0]],
[12,30,[1,-4,14],[.1,-8,21],[-1,-11,28],[0,0,0],[0,-1,0]]],
"cues":[[.25,"Кузня","Низкий гул","core",.24,""],[6,"Страж","Секции стягиваются к ядру","core",2.1,"aim"],
[10.5,"Кузня","Вспышка","bell",2.45,"blink"],[14,"Курьер","Тихо.","",0,""]]},
"answer":{
"title":"22:37","anchor":"answer","duration":21.,
"shots":[[0,42,[-.48,.13,1.42],[-.4,.23,1.36],[-.3,.12,1.18],[0,0,0],[0,.11,0]],
[6,57,[.25,.19,.89],[.38,.17,.97],[.25,.19,.89],[0,0,0],[-.1,0,0]],
[12,36,[.56,.45,1.48],[.32,.54,1.61],[-.05,.64,1.78],[0,.05,0],[0,-.15,0]]],
"cues":[[.1,"Эфир","22:37   ·   Тишина","",0,""],[4.9,"Эхо","Свет возвращается по кругу","rewind",1.32,"blink"],
[9.9,"Ноктис","Отклик","bell",.92,"turn"],[13,"Курьер","","",.31,"gesture"]]}
}
const PRICE={"depart":"Лика осталась. У города остался голос Курьера.",
"stay":"Семь минут вернулись. Посадку помнит Лика.",
"chorus":"Шестеро помнят. Голос остался Орре."}
const ANCHORS={"depart":"exchange/rider","stay":"morozov/flat01","chorus":"tower/receiver"}

static func build(key:String, qualifier:String, ending:String, decision:int) -> Dictionary:
	if not CARDS.has(key): return wave(key)
	var track: Dictionary=CARDS[key].duplicate(true)
	if key=="answer":
		if not PRICE.has(ending): return {}
		track.anchor=ANCHORS[ending]
		track.cues[-1][2]=PRICE[ending]
	if key=="signal":
		track.cues[2][2]=["Слышишь, Лика?","Я здесь.","…"][clampi(decision,0,2)]
		track.cues[2][5]="turn" if decision==2 else "gesture"
	if key=="breach" and qualifier=="restored":
		track.cues[0][2]="Стена на месте."
		track.cues[1][2]="Из-за стены — два стука."
	if qualifier in ["echo","macro"]:
		track.duration=5.2
		track.shots=[track.shots[0]]
		track.cues=[[.1,"Эхо" if qualifier=="echo" else "Откат",PRICE.get(ending,"След остался."),"rewind",.65,"turn"]]
	return track

# Presentation IDs only. No relation flag, quest reduction or ending selection.
# Each camera path is an offset from the live anchor supplied by the caller.
const CUES = {
	"winter_entry":"arrival", "door_14":"door", "blizzard_stop":"signal",
	"cloud_gate":"gate", "titan_forge":"guardian", "first_rewind":"seam"
}
const FINALS = {
	"warm_morning":["Тёплое утро","home", "heat","Дом","На стекле проступает солнце.", "Курьер","Поставлю чайник."],
	"memory_price":["Цена памяти","keepsake","stone_echo","Курьер","Я помню эту царапину.", "Курьер","А кто держал её в руках?"],
	"city_shadow":["Свой человек в тени","window","train","Улица","Шум последнего поезда.", "Курьер","В окне напротив уже темно."],
	"cold_truth":["Холодная правда","table","knock","Курьер","Я расскажу, как всё было.", "Комната","Стук остывающей батареи."],
	"echo_loop":["Петля Эхо","receiver","rewind","Телефон","Новое сообщение. Завтра, 07:10.", "Эхо","Северная. У окна ещё горит свет."]
}
const INSERTS = {
	"door":{"title":"Северная, 12 · Квартира 14","anchor":"door14","duration":12.,
		"shots":[[0,37,[-1,.2,1.8],[-.9,.25,1.25],[-.55,.1,.87],[0,.13,0],[0,-.18,0]],
			[5,57,[.34,-.02,.55],[.28,-.05,.52],[.22,.02,.48],[0,0,0],[0,.07,0]]],
		"cues":[[.2,"Подъезд","Дверь № 14","door",.2,"turn"],[4.2,"Курьер","На конверте моё имя.","",.36,"letter"],
			[7.6,"Щиток","Щелчок реле","switch",.7,"blink"],[9.3,"Курьер","Свет ещё есть.","",.18,""]]},
	"seam":{"title":"Первый Откат","anchor":"seam","duration":9.,
		"shots":[[0,32,[-1.42,.59,3.25],[-1.11,.38,2.84],[-.77,.24,2.27],[.32,-.12,0],[-.24,.21,0]],
			[3.7,40,[-1.58,.19,1.84],[-1.97,.26,1.51],[-2.44,.34,1.33],[.15,.02,-.4],[-.11,.08,.4]]],
		"cues":[[.3,"Откат","Звук обрывается","rewind",.8,"blink"],[2.8,"Курьер","Только что здесь…","",.1,"turn"],
			[5.8,"Откат","Звук возвращается","stone_echo",.35,"gesture"]]}
}

static func wave(id:String) -> Dictionary:
	if id in INSERTS: return INSERTS[id].duplicate(true)
	if id not in FINALS: return {}
	var card:Array=FINALS[id]
	var index:=FINALS.keys().find(id)
	var height:float=[.52,.11,.05,.24,.18][index]
	var side:float=[1.,-.5,-1.3,.84,-.38][index]
	var end:float=[2.5,.53,3.2,1.63,.64][index]
	return {"title":card[0],"anchor":card[1],"duration":14.,
		"shots":[[0,32,[side*1.55,height+.3,2.8],[side*1.17,height,1.9],[side,height,1.3],[0,0,0],[0,.11,0]],
			[6,57,[-side*.61,height,1.13],[-side*.54,.14,1.25],[-side*.42,.07,end],[0,0,0],[.06,0,0]]],
		"cues":[[.2,card[0],"", "",.15,""],[2.3,card[3],card[4],card[2],.36,"turn"],
			[7.4,card[5],card[6],"",.16,"blink"],[11.4,"","","",.04,""]]}
