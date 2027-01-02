extends RefCounted
## The 4.7.2 GDScript linker must remain on the main thread (see shell.gd).
## Yield between real dependency subtrees. An individual engine load is atomic.
const Order=preload("link_order.gd")
const SLICE_US=6200
var roots:Array
var completed:=0
var pins:Array[Script]=[]
var slowest_us:=0

func begin(paths:Array):
	clear()
	roots=paths

func step()->Error:
	var start:=Time.get_ticks_usec()
	while completed<roots.size():
		var before:=Time.get_ticks_usec()
		var path:String=roots[completed]
		var script:=ResourceLoader.load(path) as Script
		if not script or not script.can_instantiate():return ERR_CANT_CREATE
		pins.append(script)
		completed+=1
		slowest_us=maxi(slowest_us,Time.get_ticks_usec()-before)
		if Time.get_ticks_usec()-start>=SLICE_US:break
	return OK if completed==roots.size() else ERR_BUSY

func clear():
	roots=[]
	pins.clear()
	completed=0
	slowest_us=0
