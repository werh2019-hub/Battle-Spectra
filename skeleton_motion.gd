extends RefCounted
# Poses the imported rig without editing mesh, skin or actor movement.
const STRIDE = 0.9
var model: Node3D
var rig: Skeleton3D
var joints = {}
var feet = {}
var floor_y = 0.0
var phase = 0.0
var weight = 0.0

func _init(character):
	model = character
	rig = character.skeleton
	floor_y = character.body.position.y
	for name in ["pelvis", "spine_01", "spine_02", "head", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r"]:
		joints[name] = rig.find_bone(name)
	for side in ["l", "r"]:
		feet[side] = bone_position("foot_" + side)

func to_model() -> Transform3D:
	return model.global_transform.affine_inverse() * rig.global_transform

func bone_position(name: String) -> Vector3:
	return to_model() * rig.get_bone_global_pose(joints[name]).origin

func parent_rotation(bone: int) -> Quaternion:
	var parent = rig.get_bone_parent(bone)
	return rig.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY

func rotate_in_model(name: String, axis: Vector3, angle: float):
	var bone: int = joints[name]
	if bone < 0 or absf(angle) < 0.00001:
		return
	var parent = parent_rotation(bone)
	var rig_axis = (to_model().basis.inverse() * axis).normalized()
	var local_axis = parent.inverse() * rig_axis
	rig.set_bone_pose_rotation(bone, Quaternion(local_axis, angle) * rig.get_bone_pose_rotation(bone))

func point_bone(name: String, child: String, target: Vector3):
	var bone: int = joints[name]
	var inverse = to_model().affine_inverse()
	var start = rig.get_bone_global_pose(bone).origin
	var direction = rig.get_bone_global_pose(joints[child]).origin - start
	var desired = inverse * target - start
	if direction.length_squared() < 0.000001 or desired.length_squared() < 0.000001:
		return
	var delta = Quaternion(direction.normalized(), desired.normalized())
	var parent = parent_rotation(bone)
	rig.set_bone_pose_rotation(bone, parent.inverse() * delta * parent * rig.get_bone_pose_rotation(bone))

func solve_leg(side: String, target: Vector3):
	var thigh = "thigh_" + side
	var calf = "calf_" + side
	var foot = "foot_" + side
	var hip = bone_position(thigh)
	var knee = bone_position(calf)
	var ankle = bone_position(foot)
	var upper = hip.distance_to(knee)
	var lower = knee.distance_to(ankle)
	var foot_rotation = rig.get_bone_global_pose(joints[foot]).basis.get_rotation_quaternion()
	var delta = target - hip
	var distance = clampf(delta.length(), absf(upper - lower) + 0.001, upper + lower - 0.001)
	var direction = delta.normalized()
	var along = (upper * upper - lower * lower + distance * distance) / (2.0 * distance)
	var bend = Vector3.FORWARD * -1.0
	bend = (bend - direction * bend.dot(direction)).normalized()
	var middle = hip + direction * along + bend * sqrt(maxf(upper * upper - along * along, 0.0))
	point_bone(thigh, calf, middle)
	point_bone(calf, foot, hip + direction * distance)
	var bone: int = joints[foot]
	rig.set_bone_pose_rotation(bone, parent_rotation(bone).inverse() * foot_rotation)

func update(distance: float, dt: float):
	phase = fposmod(phase + maxf(distance, 0.0) / STRIDE * TAU, TAU)
	weight = lerpf(weight, 1.0 if distance > 0.00001 else 0.0, 1.0 - exp(-14.0 * dt))
	model.walking = weight
	model.gait = phase
	model.body.position.y = floor_y - 0.025 * weight + (1.0 - cos(phase * 2.0)) * 0.009 * weight
	rotate_in_model("spine_01", Vector3.RIGHT, 0.045 * weight)
	rotate_in_model("spine_02", Vector3.UP, sin(phase) * 0.045 * weight)
	rotate_in_model("upperarm_l", Vector3.RIGHT, -sin(phase) * 0.30 * weight)
	rotate_in_model("upperarm_r", Vector3.RIGHT, sin(phase) * 0.30 * weight)
	if model.attack_time < 0.48:
		var t = clampf(model.attack_time / 0.48, 0.0, 1.0)
		var strike = 1.0 - smoothstep(0.10, 1.0, t)
		rotate_in_model("spine_02", Vector3.UP, -0.15 * strike)
		rotate_in_model("upperarm_r", Vector3.RIGHT, -0.95 * strike)
		rotate_in_model("upperarm_r", Vector3.UP, 0.20 * strike)
		rotate_in_model("lowerarm_r", Vector3.RIGHT, -0.28 * strike)
		rotate_in_model("upperarm_l", Vector3.RIGHT, -0.22 * strike)
	for side in ["l", "r"]:
		var step_phase = fposmod(phase + (PI if side == "r" else 0.0), TAU)
		var z = 0.0
		var lift = 0.0
		if step_phase < PI:
			z = lerpf(STRIDE * 0.25, -STRIDE * 0.25, step_phase / PI)
		else:
			var t = (step_phase - PI) / PI
			z = lerpf(-STRIDE * 0.25, STRIDE * 0.25, t)
			lift = sin(t * PI) * 0.10
		if weight > 0.001:
			solve_leg(side, feet[side] + Vector3(0, lift, z) * weight)