extends RefCounted
## Native flight camera. Heading is a movement reference; temporary look is
## cosmetic and never feeds back into steering or straight-line glide.
var look_offset := Vector2.ZERO
var look_hold := 0.0
var cancel_until_ground := false
var falling_time := 0.0


func reset() -> void:
	look_offset = Vector2.ZERO
	look_hold = 0.0
	cancel_until_ground = false
	falling_time = 0.0


func follow(yaw: float, pitch: float, velocity: Vector3, dt: float) -> Vector2:
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed <= 3.0:
		return Vector2(yaw, pitch)
	var heading := atan2(-velocity.x, -velocity.z)
	var grade := clampf(atan2(velocity.y, speed) * 0.30 - 0.045, -0.24, 0.27)
	return Vector2(lerp_angle(yaw, heading, 1.0 - exp(-6.8 * dt)),
		lerpf(pitch, grade, 1.0 - exp(-3.3 * dt)))


func nudge(delta: Vector2) -> void:
	look_offset = (look_offset + delta).clamp(Vector2(-0.62, -0.30), Vector2(0.62, 0.30))
	look_hold = 0.28


func view_angles(base: Vector2, dt: float, tracking: bool) -> Vector2:
	if not tracking:
		look_hold = 0.0
		look_offset = Vector2.ZERO
		return base
	look_hold = maxf(0.0, look_hold - dt)
	if look_hold == 0.0:
		look_offset = look_offset.lerp(Vector2.ZERO, 1.0 - exp(-4.8 * dt))
	return base + look_offset


func cancel_auto() -> void:
	cancel_until_ground = true
	falling_time = 0.0


func should_unfold(dt: float, grounded: bool, deployed: bool, tethered: bool, vy: float, clearance: float) -> bool:
	if grounded:
		cancel_until_ground = false
	if grounded or deployed or tethered or cancel_until_ground or vy > -6.0 or clearance < 7.0:
		falling_time = 0.0
		return false
	falling_time += dt
	if falling_time >= 0.14 and vy < -9.0:
		falling_time = 0.0
		return true
	return false
