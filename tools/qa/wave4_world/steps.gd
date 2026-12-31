extends "res://native/tests/test_surface_contacts.gd"
func _initialize():
	var options=preload("res://native/interface/options.gd")
	options.load_once()
	options.values.autosprint=0
	super._initialize()
