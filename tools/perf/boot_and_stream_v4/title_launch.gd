extends SceneTree
func _initialize():call_deferred("run")
func frame_wait(maximum:int,check:Callable)->bool:
    for i in maximum:
        if check.call():return true
        await process_frame
    return false
func run():
    assert(OS.get_cmdline_user_args().has("--disposable") and OS.get_environment("XDG_DATA_HOME").contains("menu-qa-"))
    root.disable_3d=true
    assert(change_scene_to_file("res://native/core/boot/BootShell.tscn")==OK)
    assert(await frame_wait(220,func():return current_scene and current_scene.name=="BootShell" and current_scene.phase==current_scene.Phase.MENU))
    var shell=current_scene
    var front=shell.front
    assert(shell.loaded.is_empty() and not is_instance_valid(shell.world))
    assert(front.active_record.state=="empty")
    front.choose("new")
    assert(front.selected_slot==0)
    front.choose("confirm")
    assert(not shell.has_node("TitleFront"))
    assert(await frame_wait(2000,func():return current_scene and current_scene.name!="BootShell" and current_scene.get("ready_to_play")==true))
    await process_frame
    await process_frame
    var game=current_scene
    assert(game.ui.menu=="")
    assert(not is_instance_valid(front))
    print("NEW_ENTRY_PASS ",game.name," valid ",game.ready_to_play)
    game.queue_free()
    for i in 5:await process_frame
    quit()
