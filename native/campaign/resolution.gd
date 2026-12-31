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
