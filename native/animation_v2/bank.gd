extends Node
## Four synchronized, in-place direction discs. The animation mixer writes
## intermediate local transforms only. The solver commits the final pose.
const Rig=preload("contract.gd")
const LIB:AnimationLibrary=preload("res://assets/animations/v2/courier.tres")
const MODES:=["walk","run","sprint","quiet"]
const KEYS:=["f","fl","l","bl","b","br","r","fr"]
var tree:=AnimationTree.new()
var channels:Array[Node3D]=[]
var gait:=""

func _ready():
	for label in Rig.STREET:
		var joint:=Node3D.new()
		joint.name=label
		channels.append(joint)
		add_child(joint)
	var player:=AnimationPlayer.new()
	player.name="Samples"
	player.add_animation_library("",LIB)
	add_child(player)
	var graph:=AnimationNodeBlendTree.new()
	var select:=AnimationNodeTransition.new()
	select.input_count=MODES.size()
	graph.add_node("Gait",select)
	for j in MODES.size():
		var key:String=MODES[j]
		select.set_input_name(j,key)
		var space:=AnimationNodeBlendSpace2D.new()
		space.sync=true
		for i in 8:
			var clip:=AnimationNodeAnimation.new()
			clip.animation=key+"_"+KEYS[i]
			space.add_blend_point(clip,Vector2.UP.rotated(-i*PI*.25),-1,KEYS[i])
		graph.add_node(key,space)
		graph.connect_node("Gait",j,key)
	var seek:=AnimationNodeTimeSeek.new()
	graph.add_node("Stride",seek)
	graph.connect_node("Stride",0,"Gait")
	graph.connect_node("output",0,"Stride")
	add_child(tree)
	tree.anim_player=tree.get_path_to(player)
	tree.tree_root=graph
	tree.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.active=true

func travel(mode:String,dir:Vector2,phase:float) -> Array:
	if mode!=gait:
		gait=mode
		tree.set("parameters/Gait/transition_request",mode)
		tree.advance(0.)
	tree.set("parameters/"+mode+"/blend_position",dir.normalized())
	tree.set("parameters/Stride/seek_request",fposmod(phase,1.))
	tree.advance(0.)
	var pose:=[]
	for channel in channels: pose.append(channel.quaternion.normalized())
	pose.append(channels[0].position)
	return pose

static func sample(name:StringName,time:float) -> Array:
	var clip:=LIB.get_animation(name)
	var at:=fposmod(time,clip.length) if clip.loop_mode else clampf(time,0.,clip.length)
	var pose:=[]
	for i in 13: pose.append(clip.rotation_track_interpolate(i,at).normalized())
	pose.append(clip.position_track_interpolate(13,at))
	return pose

static func mix_pose(old:Array,next:Array,alpha:float) -> Array:
	if old.is_empty(): return next.duplicate()
	var pose:=[]
	for i in 13: pose.append(old[i].slerp(next[i],alpha))
	pose.append(old[13].lerp(next[13],alpha))
	return pose
