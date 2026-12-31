extends "res://tools/country/landing.gd"
## The original gate is in seconds of walking. Keep every assertion and run
## its complete path at the existing user-facing walk setting (5 m/s).
func _initialize():
	var options=preload("res://native/interface/options.gd")
	options.load_once()
	options.values.autosprint=0
	super._initialize()
