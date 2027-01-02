extends RefCounted
## Opt-in only for a base built without Morozov resources and optionally road materials.
## A signed envelope is supplied by the build (or reviewed native host).
## The title never opens a URL or modifies save slots.
const District=preload("district.gd")
var cities:=District.Cities.required()
var terrain:=cities or OS.has_feature("corridors_pack") or bool(ProjectSettings.get_setting("winter/packs/corridors",false))
var required:=terrain or OS.has_feature("morozov_pack") or bool(ProjectSettings.get_setting("winter/packs/morozov",false))
var envelope:Dictionary={}
var delivery:Node
var trusted:=false

func setup(service:Node):
	delivery=service
	if not blocked():return
	var config=ProjectSettings.get_setting("winter/packs/envelope",{})
	if config is Dictionary: envelope=config
	var verified:Dictionary=delivery.store.policy.inspect(envelope)
	trusted=(not cities or verified.get("cities",false)) and verified.get("district",false) and (not terrain or verified.get("terrain",false))

func blocked()->bool:
	if cities:
		for id in District.Cities.GROUPS:
			if not District.mounted.has(id):return true
	return required and (District.resolved.is_empty() or (terrain and not District.mounted.has(District.ROADS)))

func action()->String:
	var state:String=delivery.store.state
	if state=="ready":return ""
	if state=="verify" or (delivery.store.restoring and state=="paused"):return ""
	if state=="downloading" or state=="queued":return "Пауза"
	if not trusted or not delivery.can_download():return ""
	if state=="paused":return "Продолжить загрузку"
	return "Повторить" if state=="failed" else "Загрузить ресурсы"

func message()->String:
	var dto:Dictionary=delivery.store.progress()
	if dto.state=="ready":return "Готово. Перезапустите игру."
	if dto.state=="verify":return "Проверено %d из %d КБ" % [dto.verified/1024,dto.total/1024]
	if dto.state=="failed" and dto.error=="space":return "Недостаточно места"
	if not trusted or not delivery.network_enabled:
		return "Нужны проверенные ресурсы городов" if cities else "Нужны проверенные ресурсы Морозова"
	if not delivery.online:return "Ожидание сети"
	if delivery.wifi_only and not delivery.wifi:return "Ожидание Wi-Fi"
	if dto.state=="failed":return "Загрузка прервана. Слот сохранён."
	if dto.total:return "Загружено %d из %d КБ" % [dto.bytes/1024,dto.total/1024]
	return "Сохранения останутся на устройстве"

func press():
	if not blocked() or action().is_empty():return
	match delivery.store.state:
		"downloading","queued":delivery.pause()
		"paused":delivery.run()
		_:delivery.request(envelope,District.CITY,false)
