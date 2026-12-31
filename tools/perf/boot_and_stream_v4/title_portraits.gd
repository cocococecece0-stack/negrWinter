extends SceneTree
func _initialize(): call_deferred("run")
func frames(n:int):
    for i in n:await process_frame
func shot(name:String):
    RenderingServer.force_draw(false)
    RenderingServer.force_sync()
    var pic=root.get_texture().get_image()
    assert(pic and not pic.is_empty())
    assert(pic.save_png(OS.get_environment("MENU_OUT")+"/"+name+".png")==OK)
func run():
    assert(OS.get_cmdline_user_args().has("--disposable") and OS.get_environment("XDG_DATA_HOME").contains("menu-qa-"))
    RenderingServer.render_loop_enabled=false
    assert(change_scene_to_file("res://native/core/boot/BootShell.tscn")==OK)
    await frames(3)
    var shell=current_scene
    RenderingServer.force_draw(false)
    RenderingServer.force_sync()
    await frames(10)
    assert(shell.phase==shell.Phase.MENU and is_instance_valid(shell.front))
    var front=shell.front
    assert(shell.loaded.is_empty() and shell.pending.is_empty() and not is_instance_valid(shell.world))
    print("MENU_LIVE ",root.size," draws ",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," preview children ",front.preview_world.get_child_count())
    shot("01-title")
    front.choose("settings")
    await frames(6)
    var surface=front.surface
    assert(surface.active=="picture" and surface.items.has("quality1"))
    shot("02-settings")
    surface.choose("quality1")
    surface.choose("apply")
    assert(preload("res://native/interface/options.gd").values.quality==1)
    surface.choose("controls")
    await frames(2)
    shot("03-controls")
    surface.choose("general")
    surface.choose("back")
    await frames(3)
    assert(front.page=="title")
    front.choose("new")
    await frames(2)
    shot("04-new")
    assert(front.selected_slot>=0)
    print("MENU_SETTINGS_PASS")
    quit()
