extends "res://tools/interior_world/routes.gd"
func inspect(expected: String):
	await super.inspect(expected)
	await preload("audit.gd").cases(self,expected)

func morozov():
	demo.get_node("Weather").set_weather(2)
	await super.morozov()
