extends RefCounted
## One decision table for route preview, commit, legacy tickets and free roam.
## The return ticket keeps its original three routes and their physical tasks.
const TITLES={
	"warm_morning":"Тёплое утро", "memory_price":"Цена памяти",
	"city_shadow":"Свой человек в тени","cold_truth":"Холодная правда","echo_loop":"Петля Эхо"}
const EPILOGUES={
	"warm_morning":["В окне напротив поставили чайник. Здесь тебя ждут и без билета.","У печки две чашки. Вторую переставили поближе к твоей."],
	"memory_price":["Лика помнит вечер. Семён снова спрашивает, как тебя зовут.","На обороте снимка новый почерк. «Напомни, как мы впервые встретились?»"],
	"city_shadow":["Твоё место в бюро теперь за матовым стеклом. Вера унесла пустую папку.","«Ты добился места на рейсе. Почему я узнаю об этом от дежурного?»"],
	"cold_truth":["Запись теперь у всех. Имя Веры печатают в каждом выпуске, её стол пустует.","На кухне выключили радио. «Я за правду. Только ей теперь некуда вернуться»."],
	"echo_loop":["07:10. Ты ещё не звонил, а в трубке уже звучит твоё предупреждение.","В детской тетради две одинаковые даты. Кто-то нарисовал между ними дверь."]}
const HINTS={
	"warm_morning":"Шесть голосов останутся в городе. Встречи будут помнить по обе стороны.",
	"memory_price":"Удержишь вечер. Тот, кто встретил тебя первым, может тебя не узнать.",
	"city_shadow":"Скрытая запись даёт место в бюро. За молчание придётся отвечать перед Верой.",
	"cold_truth":"Публичная запись назовёт источник. Веру уже не укрыть за чужим именем.",
	"echo_loop":"Письмо останется у отца. Завтра ты услышишь свой голос до первого звонка."}

static func choose(data:Dictionary,route:int=-1)->String:
	var decisions:Dictionary=data.get("choices",{})
	if route<0: route=int(decisions.get("rift",-1))
	match route:
		0: return "city_shadow" if decisions.get("archive")==1 else "cold_truth"
		1: return "echo_loop" if decisions.has("letter") and data.get("flags",{}).get("echo",false) else "memory_price"
		2: return "warm_morning"
	return ""

static func committed(data:Dictionary)->String:
	if data.get("episode","") not in ["credits","free"]: return ""
	return choose(data)

static func reaction(data:Dictionary,household:bool)->String:
	var key:=committed(data)
	return EPILOGUES[key][int(household)] if key in EPILOGUES else ""

static func preview(data:Dictionary,route:int)->String:
	var key:=choose(data,route)
	return HINTS.get(key,"")

static func describe(data:Dictionary)->Dictionary:
	var key:=committed(data)
	return {"finale_id":key,"title":TITLES.get(key,""),"free":data.get("episode")=="free",
		"route":data.get("paths",{}).get("ending",""),"consequence":reaction(data,false)}

# A witness must actually have been revisited after the credits. No actor
# affinity, relationship, cinematic marker or synthetic progress flag.
const RETURN={
	"warm_morning":["Утром у пекарни собираются все шестеро. Что оставить на столе?",
		"Поставить чайник","Когда остынет чай, по очереди расскажем про рейс. За столом опять шумно.",
		"Открыть окно","Семён прислушался к улице. «Вот теперь узнаю свой город». Разговор отложили."],
	"memory_price":["Семён протягивает руку для знакомства. Он не узнал тебя.",
		"Назвать своё имя","Уже завтра в кармане его пальто найдётся записка с твоим именем.",
		"Дать ему время","Вместо имени Семён записал на обороте билета два стука."],
	"city_shadow":["У тебя пропуск в бюро. В пустой папке Веры остался чистый лист.",
		"Вернуть пропуск","На месте пропуска лежит свёрток. Вера оставила тебе копию письма.",
		"Оставить у себя","У дверей бюро тебя узнают. Вера теперь здоровается только кивком."],
	"cold_truth":["На столе Веры лежит утренняя газета. Она спрашивает, кто ответит за подпись.",
		"Ответить открыто","Редакция напечатала твоё письмо. Вера вернулась забрать чашку.",
		"Поговорить наедине","Разговор остался между вами. Нового выпуска у двери так и нет."],
	"echo_loop":["Из завтра пришла запись с твоим голосом. Ты ещё можешь не посылать её.",
		"Передать два стука","Вчерашний пассажир поднял голову. В начале ленты снова два стука.",
		"Сохранить тишину","В конце ленты целая минута тишины. За ней кто-то тихо рассмеялся."]}

static func after_visit(life,m:Dictionary,ctx:Dictionary,key:String):
	var flags:Dictionary=ctx.story.get("flags",{})
	var seen:=false
	for i in 4:
		if flags.has("visit_"+str(i)): seen=true
	if not seen or not key in RETURN: return
	var turn:Dictionary=life.event("ticket",key)
	var script:Array=RETURN[key]
	if turn:
		if turn.amount not in [0,1]: return
		var copy:String=script[turn.amount*2+2]
		life.row(m,"events","life.return."+key,TITLES[key],copy)
		if ctx.home: life.row(m,"notes","life.letter."+key,"Под чашкой",copy)
	elif ctx.online:
		for option in 2:
			life.card(m,"messages","ticket","after"+str(option),"reply",TITLES[key],script[0],key,option,[],{"button":script[option*2+1]})
