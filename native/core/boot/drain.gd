extends RefCounted
## Consume a superseded loader ticket without retaining a scene owner.
static func finish(tree:SceneTree, path:String):
	while ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await tree.process_frame
	if ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_LOADED:
		ResourceLoader.load_threaded_get(path)
