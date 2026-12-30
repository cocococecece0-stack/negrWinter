extends RefCounted
## On-demand public data. No node handles in responses, no extra route timers.
const Passage=preload("passage.gd")
const Exchange=preload("exchange.gd")

static func read(city) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	if not city.active: return result
	match city.district:
		8:
			var a=city.chapter
			var clock: float=a.clock
			var phase:=fposmod(clock,Exchange.CYCLE)
			result.append({"id":"exchange","stops":[a.HUB+Exchange.ENTRY],"platform":a.HUB+Exchange.GATE,
				"direction":"north" if fposmod(clock,2.*Exchange.CYCLE)<Exchange.CYCLE else "south",
				"period":Exchange.CYCLE,"dwell":Exchange.DWELL,"door":Exchange.aperture(clock),
				"next_dock":0. if phase<Exchange.DWELL else Exchange.CYCLE-phase,
				"aboard":a.direction==Exchange.RIDING,"cancel":a.direction==Exchange.RIDING and clock<a.exchange.arrival and clock-a.exchange.began>1.8 and a.exchange.release<0.})
		9:
			var line=city.line
			if not is_instance_valid(line): return result
			var stops: Array[Vector3]=[]
			for z in line.STOPS: stops.append(line.to_global(Vector3(4.6,.91,z)))
			result.append({"id":"express","stops":stops,"names":line.TITLES.duplicate(),"station":line.station,
				"to":line.destination,"aboard":line.aboard,"moving":line.moving(),
				"door":Passage.gates(line.elapsed),"remaining":line.TIME-line.elapsed if line.moving() else 0.})
			for i in 4:
				var tile=city.tiles.get(Vector2i(119+i,0))
				var boat=tile.get_node_or_null("Port") if tile else null
				var centre: Vector3=city.canal.HUB+Vector3((i-1)*100+26,0,0)
				var row:={"id":"ferry_%d"%i,"name":city.canal.Port.NAMES[i],"on_demand":true,
					"stops":[centre+Vector3(0,.91,12),centre+Vector3(0,.91,-12)],"resident":boat!=null}
				if boat:
					row.merge({"aboard":boat.aboard,"moving":boat.moving,"bank":boat.from_side,
						"door":1.-Passage.ramp(boat.elapsed),"remaining":boat.DURATION-boat.elapsed if boat.moving else 0.})
				result.append(row)
			for yard in line.yards:
				result.append({"id":"hx07" if yard.bit==2 else "works","console":yard.to_global(yard.DESK),
					"powered":yard.powered,"running":yard.running,"phase":yard.clock,"reversing":yard.reverse_time>0.})
		10:
			var night=city.night_city
			if night and night.tower:
				var tower=night.tower
				var s:=minf(tower.elapsed,tower.TRIP-tower.elapsed)
				result.append({"id":"tower","available":night.progress>=1 and night.court==1,
					"stops":[tower.to_global(tower.LAND),tower.to_global(tower.LAND+Vector3.UP*tower.UP)],
					"aboard":tower.riding,"high":tower.high,"height":tower.lift.position.y,
					"remaining":tower.TRIP-tower.elapsed if tower.riding else 0.,
					"door":smoothstep(0.,.27,s)*(1.-smoothstep(.91,tower.gates.HOLD,s)) if tower.riding else 0.})
		_:
			var bus=city.bus
			var marks: Array[Vector3]=[]
			for i in 8: marks.append(bus.curb(i))
			var fleet=bus.fleet
			var resident: bool=fleet.visible and fleet.district==city.district
			var door: float=bus.aperture if bus.riding else 0.
			if resident and not bus.riding: door=smoothstep(0.,.45,fleet.wait)*(1.-smoothstep(3.32,3.8,fleet.wait))
			result.append({"id":"relay_bus","stops":marks,"names":city.NAMES.slice(0,8),"near":bus.nearby(),
				"waiting":bus.waiting,"aboard":bus.riding,"station":city.district,"resident":resident,
				"to":bus.destination if bus.riding or bus.waiting else -1,"door":door,
				"remaining":bus.TOTAL-bus.elapsed if bus.riding else 0.})
	return result
