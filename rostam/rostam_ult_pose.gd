extends RefCounted
# Rostam's ult, posed in code (no animation clip needed).
#
# Timeline (seconds from cast), matching arena.gd:
#   0.00 .. 0.25  dash in (ULT_DASH)
#   0.75 + 0.5*i  hit i (i = 0..6), ULT_INTERVAL = 0.5
#   wind-up 0.25 s before each hit, recover 0.2 s after it
#
# Each keyframe is [time, {bone_name: Vector3(pitch_x, yaw_y, roll_z)}] in degrees,
# an offset from the bone's rest pose. The values are first estimates taken from
# the reference video (compressed to the in-game timing). Tune them by changing
# the numbers below; they are the only place to edit.

const BONES := [
	"DEF-spine", "DEF-spine.002", "DEF-spine.004",
	"DEF-upper_arm.R", "DEF-forearm.R", "DEF-upper_arm.L", "DEF-forearm.L",
	"DEF-thigh.R", "DEF-shin.R", "DEF-thigh.L", "DEF-shin.L",
]
const DASH_T := 0.25
const HIT_T0 := 0.75     # ULT_DASH + ULT_INTERVAL
const HIT_GAP := 0.5     # ULT_INTERVAL
const HITS := 7          # ULT_HITS
const END_T := 4.1       # settle back to rest


# builds the whole ult as a sorted keyframe list
static func build() -> Array:
	var k: Array = []
	k.append([0.0, _pose({})])
	# dash in: lean forward, arm reaching ahead, back leg kicked out
	k.append([DASH_T, _pose({
		"DEF-spine": Vector3(18, 0, 0),
		"DEF-spine.004": Vector3(12, 0, 0),
		"DEF-upper_arm.R": Vector3(70, 0, -20),
		"DEF-forearm.R": Vector3(15, 0, 0),
		"DEF-thigh.L": Vector3(35, 0, 0),
		"DEF-shin.L": Vector3(-25, 0, 0),
	})])
	# seven strikes, alternating sides; the last one is the big finisher
	for i in HITS:
		var t: float = HIT_T0 + HIT_GAP * i
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var big: float = 1.5 if i == HITS - 1 else 1.0
		k.append([t - 0.25, _hit_windup(side, big)])
		k.append([t, _hit_strike(side, big)])
		k.append([t + 0.2, _hit_recover(side)])
	k.append([END_T, _pose({})])
	return k


# blends the keyframes at time t and returns one pose dictionary
static func sample(keys: Array, t: float) -> Dictionary:
	if t <= keys[0][0]:
		return keys[0][1]
	for i in range(keys.size() - 1):
		var t0: float = keys[i][0]
		var t1: float = keys[i + 1][0]
		if t >= t0 and t < t1:
			var f: float = smoothstep(0.0, 1.0, (t - t0) / maxf(t1 - t0, 0.0001))
			var out := {}
			for b in BONES:
				out[b] = keys[i][1][b].lerp(keys[i + 1][1][b], f)
			return out
	return keys[keys.size() - 1][1]


# writes a pose onto the skeleton (local rotation = rest rotation * offset)
static func apply(skel: Skeleton3D, pose: Dictionary) -> void:
	for b in pose:
		var idx: int = skel.find_bone(b)
		if idx < 0:
			continue
		var rest_q: Quaternion = skel.get_bone_rest(idx).basis.get_rotation_quaternion()
		var deg: Vector3 = pose[b]
		skel.set_bone_pose_rotation(idx, rest_q * Quaternion.from_euler(deg * PI / 180.0))


# ---------- strike poses ----------
# side = +1 strikes with the right arm, -1 with the left (mirrored values)
# big scales the swing for the finisher

static func _hit_windup(side: float, big: float) -> Dictionary:
	var a := _arm(side)
	var b := _leg(side)
	return _pose({
		"DEF-spine.004": Vector3(0, -25 * side * big, 0),
		"DEF-spine.002": Vector3(0, -10 * side, 0),
		a.upper: Vector3(-60, 0, 20 * side),
		a.fore: Vector3(-35, 0, 0),
		b.thigh: Vector3(10, 0, 0),
	})


static func _hit_strike(side: float, big: float) -> Dictionary:
	var a := _arm(side)
	var b := _leg(side)
	return _pose({
		"DEF-spine.004": Vector3(12 * big, 35 * side * big, 0),
		"DEF-spine.002": Vector3(6, 15 * side, 0),
		a.upper: Vector3(65, 0, -25 * side),
		a.fore: Vector3(20, 0, 0),
		b.thigh: Vector3(-20, 0, 0),
		b.shin: Vector3(25, 0, 0),
	})


static func _hit_recover(side: float) -> Dictionary:
	var a := _arm(side)
	return _pose({
		"DEF-spine.004": Vector3(4, 10 * side, 0),
		a.upper: Vector3(20, 0, -5 * side),
		a.fore: Vector3(5, 0, 0),
	})


# which arm and leg lead for this side (keys are bone names)
static func _arm(side: float) -> Dictionary:
	var s := "R" if side > 0.0 else "L"
	return {"upper": "DEF-upper_arm." + s, "fore": "DEF-forearm." + s}


static func _leg(side: float) -> Dictionary:
	var s := "L" if side > 0.0 else "R"
	return {"thigh": "DEF-thigh." + s, "shin": "DEF-shin." + s}


# fills every bone so neighbouring keys always blend cleanly (missing = rest)
static func _pose(d: Dictionary) -> Dictionary:
	var out := {}
	for b in BONES:
		out[b] = d.get(b, Vector3.ZERO)
	return out
