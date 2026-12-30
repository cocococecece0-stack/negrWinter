extends RefCounted

static func rss_kib() -> int:
	if OS.get_name()!="Linux": return -1
	var file := FileAccess.open("/proc/self/status", FileAccess.READ)
	if not file: return -1
	for line in file.get_buffer(4096).get_string_from_ascii().split("\n"):
		if line.begins_with("VmRSS:"): return line.to_int()
	return -1

static func sample(tag: String):
	print("LIVE,",tag,",",rss_kib(),",",OS.get_static_memory_usage(),",",
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),",",
		Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),",",
		Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),",",
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
