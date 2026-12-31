extends RefCounted
## One per scene, owned by CausalWorld. Ledger.tick is the only persisted time.
## The render loop samples it, including frames with zero or several physics steps.
const Ledger=preload("ledger.gd")
var source:Ledger
var frame:=-1

func bind(db:Ledger):
	source=db
	frame=-1

func step(physics_frame:int,dt:float)->bool:
	if physics_frame<=frame or not source or source.busy or not is_finite(dt) or dt<=0.: return false
	frame=physics_frame
	source.advance(dt)
	return true

func seconds()->float:
	return float(source.tick)/Ledger.HZ
