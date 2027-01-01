extends "res://tools/life/encounters.gd"
## Reuse the actual bread encounter and its checks on a single bound save.
## Each alternative gets a separate disposable XDG directory from the runner.
func arrive_at(id:String,at:Vector3):
	await super.arrive_at(id,at)
	if id=="02":
		# The weather clock is now a reader. Advance its actual owner to
		# the opening interval, leaving the encounter and choices alone.
		demo.causal.db.advance(475.-fposmod(clock.seconds,720.))
		await ticks(10)

func _run():
	if not OS.is_debug_build() or "--life-test" not in OS.get_cmdline_user_args() or "--disposable" not in OS.get_cmdline_user_args() or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	await launch()
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(5)
	world=demo.world
	director=p.life.encounters
	clock=p.life.climate.clock
	world.transient=false
	branch=int("--share" in OS.get_cmdline_user_args())
	check(world.save_world(),"save active slot")
	await winter()
	print("WINTER_SHIFT slot=",world.save_slot," choices=",results," checks=",checks," issues=",issues)
	quit(int(not issues.is_empty() or results.size()!=2))
