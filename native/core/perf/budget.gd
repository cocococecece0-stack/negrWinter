extends Resource
## Optional settings host. The saved native quality index stays in native/quality.gd.
signal changed_by_user
const MODES := ["Низкие", "Баланс", "Mobile High"]
const SCALE_FLOOR := [0.70, 0.8, 0.9]
const SCALE_CAP := [0.8, 1.0, 1.0]
const CACHE_MIB := [24, 36, 48]
const BACKGROUND_HZ := [1, 3, 5]
var tier := 1
var adaptive := false
var target := 30
var floor_scale := 0.8
var ceiling_scale := 1.0
var slow := 0
var fast := 0
var reason := "fixed"

func configure(mode: int, dynamic: bool, hz: int, minimum: float, maximum: float):
	tier = clampi(mode, 0, 2)
	adaptive = dynamic
	target = 60 if hz == 60 else 30
	ceiling_scale = clampf(maximum, SCALE_FLOOR[tier], SCALE_CAP[tier])
	floor_scale = clampf(minimum, SCALE_FLOOR[tier], ceiling_scale)
	slow = 0
	fast = 0
	reason = "sampling" if dynamic else "fixed"
	changed_by_user.emit()

# Feed 250 ms windows of presentation time. Skip transitions and suspended time.
func recommend(scale: float, frame_ms: float, mobile: bool) -> float:
	if not adaptive or not mobile or frame_ms <= 0.0: return scale
	var budget_ms := 1000.0 / target
	slow = slow + 1 if frame_ms > budget_ms * 1.12 else 0
	fast = fast + 1 if frame_ms < budget_ms * 0.84 else 0
	if slow >= 3:
		scale -= 0.05
		slow = 0
		reason = "over budget"
	elif fast >= 12:
		scale += 0.02
		fast = 0
		reason = "headroom"
	return clampf(scale, floor_scale, ceiling_scale)
