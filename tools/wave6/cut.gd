extends SceneTree
## Only run from cuts.py. The parent kills this disposable writer after a
## named production write boundary. Each recovery is a new engine process.
const S=preload("res://native/interface/session.gd")
const W=S.World
const C=W.CausalDisk.C
const Entry=preload("res://native/core/boot/entry.gd")

func _initialize():
	var args:=OS.get_cmdline_user_args()
	if args.size()!=4 or args[0]!="--cut-qa" or not OS.get_environment("XDG_DATA_HOME").contains("campaign-qa-cut-"):
		quit(2)
		return
	var phase:=args[1]
	var pass_id:=int(args[2])
	var first:=pass_id>=100
	var slot:=pass_id%S.MAX_SLOTS
	var w:=W.new()
	w.save_slot=S.slot(slot)
	var file:=S.path(slot)
	var cfg:=ConfigFile.new()
	var reward:=C.command("balance","shop.02","ATLAS","sale.1",15+pass_id)
	var ticket:=C.command("item","ticket.01","ATLAS","admit")
	if args[3]=="write":
		assert(S.select(slot))
		cfg.set_value("run","stage",1)
		cfg.set_value("run","xp",10+pass_id)
		if not first: assert(S.DiskProfile.write(cfg,file)==OK)
		w.causal_enabled=pass_id%2==0
		w.progress={"mail":{"read":false},"unknown":pass_id}
		w.extra_fields.resume_scene_v5="ATLAS"
		if not first: assert(w.save_world())
		w.causal_enabled=true
		assert(w.causal.transaction([ticket,reward]).ok and w.causal.pin("ticket.01"))
		w.causal.mark()
		w.progress.mail.read=true
		cfg.set_value("run","stage",2)
		cfg.set_value("run","xp",25+pass_id)
		var stop:=func(label:String):
			if label==phase:
				print("CUT ",label)
				while true: OS.delay_msec(100)
		S.Journey.commit(w,cfg,file,stop)
		push_error("Did not reach "+phase)
		quit(1)
		return
	if first and phase in ["prepare","stage"]:
		assert(not FileAccess.file_exists(file) and not FileAccess.file_exists(w._save_path()))
		var result:=S.inspect(slot)
		if phase=="prepare":
			assert(result.state=="empty" and not S.load_profile(cfg))
		else:
			assert(result.state=="backup" and result.source==file+S.Journey.STAGED)
			var recovered:=S.recover(result)
			assert(recovered>=0 and recovered!=slot and S.select(recovered) and S.load_profile(cfg))
			w.save_slot=S.slot(recovered)
			assert(w.load_world() and cfg.get_value("run","xp")==25+pass_id)
			assert(w.causal.transaction([ticket,reward]).duplicate)
		w.free()
		print("CUT_RECOVERED ",phase," ",pass_id," explicit recovery only")
		quit()
		return
	var committed:=phase=="commit" or phase.begins_with("profile_")
	var stage:=2 if committed else 1
	var header:=Entry.active_header()
	assert(header.error==OK and header.slot==slot and header.state=="ok" and not header.world)
	assert(S.inspect(slot).stage==stage and S.load_profile(cfg) and S.active==slot)
	assert(cfg.get_value("run","stage")==stage and cfg.get_value("run","xp")==stage*15-5+pass_id)
	assert(w.load_world() and w.progress.mail.read==committed and w.progress.unknown==pass_id)
	assert(w.causal.anchors.size()==int(committed))
	assert(w.causal.get_projection("balance","shop.02").get("value",0)==(15+pass_id if committed else 0))
	w.causal_enabled=true
	assert(w.causal.transaction([ticket,reward]).duplicate==committed)
	assert(S.Journey.commit(w,cfg,file) and w.load_world())
	assert(w.causal.transaction([ticket,reward]).duplicate)
	assert(w.causal.get_projection("item","ticket.01").value==1)
	assert(w.causal.get_projection("balance","shop.02").value==15+pass_id)
	assert(S.load_profile(cfg) and cfg.get_value("run","stage")==stage)
	w.free()
	print("CUT_RECOVERED ",phase," ",pass_id," stage=",stage)
	quit()
