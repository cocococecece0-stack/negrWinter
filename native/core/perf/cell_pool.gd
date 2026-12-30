extends RefCounted
## One pool per effect mesh and cell. The owner keeps transforms cell-local.
## Logical handles never identify a swapped or recycled instance.
var batch := MultiMesh.new()
var _ids := PackedInt32Array()
var _dense := PackedInt32Array()
var _until := PackedInt64Array()
var _generation := PackedInt64Array()
var _free := PackedInt32Array()
var _available := 0
var _next := 0
var _step := 333

func _init(mesh: Mesh, capacity: int, hz := 3):
	assert(capacity > 0 and capacity <= 65535)
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = capacity
	batch.visible_instance_count = 0
	_step = 1000 / clampi(hz,1,5)
	_available = capacity
	for i in capacity:
		_free.append(capacity-1-i)
		_dense.append(-1)
		_ids.append(-1)
		_generation.append(0)
		_until.append(0)

func spawn(pose: Transform3D, ttl_ms: int, now: int) -> int:
	if not _available or ttl_ms <= 0: return -1
	_available -= 1
	var i := _free[_available]
	_generation[i] += 1
	var index := batch.visible_instance_count
	_ids[index] = i
	_dense[i] = index
	_until[i] = now+ttl_ms
	batch.set_instance_transform(index,pose)
	batch.visible_instance_count += 1
	return (_generation[i]<<16) | i

func release(handle: int) -> bool:
	var i := handle & 65535
	if i >= _dense.size() or _dense[i] < 0 or _generation[i] != (handle >> 16): return false
	var index := _dense[i]
	var last := batch.visible_instance_count-1
	if index != last:
		batch.set_instance_transform(index,batch.get_instance_transform(last))
		_ids[index] = _ids[last]
		_dense[_ids[index]] = index
	batch.visible_instance_count = last
	_dense[i] = -1
	_free[_available] = i
	_available += 1
	return true

func tick(now: int, near: bool):
	if not near and now < _next: return
	_next = now+_step
	for index in range(batch.visible_instance_count-1,-1,-1):
		var i := _ids[index]
		if now >= _until[i]: release((_generation[i]<<16)|i)

func reset():
	while batch.visible_instance_count:
		var i := _ids[batch.visible_instance_count-1]
		release((_generation[i]<<16)|i)
	_next = 0
