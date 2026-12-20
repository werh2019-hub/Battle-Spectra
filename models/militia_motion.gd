extends "res://unit_motion.gd"

# Peasant and Footman share the same articulated model. The forward axis is +Z.
const GROUND_HEIGHT := 0.012
const STRIDE := 0.84
const CONTACT := 0.18
const COLLAPSE_DURATION := 0.92
const HIP := Vector3(0, 0.81, 0)
const THIGH := 0.395
const SHIN := 0.315

@onready var body: Node3D = $Body
@onready var head: Node3D = $Body/Head
@onready var eyes: Node3D = $Body/Head/Eyes
@onready var weapon: Node3D = $Body/RightArm/Hand/WeaponArm
@onready var soldier := has_node("Body/LeftArm/Hand/Shield")
var marker: MeshInstance3D
var windup_rate := 1.0
var fallen := false
var death_time := 0.0
var fall_start: Array[Transform3D] = []
var joints: Array[Node3D] = []

# The meshes are in bind pose with the elbows already bent. Keep the two
# original segment vectors to rotate each sleeve about its own pivot.
class Arm:
	var shoulder: Node3D
	var elbow: Node3D
	var hand: Node3D
	var upper: Vector3
	var lower: Vector3
	var pole: Vector3

	func _init(node: Node3D, side: float):
		shoulder = node
		elbow = node.get_node("Forearm")
		hand = node.get_node("Hand")
		upper = elbow.position
		lower = hand.position - upper
		pole = Vector3(0.52 * side, -0.65, -1.0)

	func pose(target: Vector3, grip: Vector3):
		var length := clampf(target.length(), 0.13, upper.length() + lower.length() - 0.001)
		var direction := target.normalized()
		var bend := pole.slide(direction).normalized()
		var along := (upper.length_squared() - lower.length_squared() + length * length) / (2.0 * length)
		var joint := direction * along + bend * sqrt(maxf(0, upper.length_squared() - along * along))
		var wrist := direction * length
		shoulder.basis = Basis(Quaternion(upper.normalized(), joint.normalized()))
		var inverse := shoulder.basis.transposed()
		elbow.basis = inverse * Basis(Quaternion(lower.normalized(), (wrist - joint).normalized()))
		hand.transform = Transform3D(inverse * Basis.from_euler(grip), inverse * wrist)

var left: Arm
var right: Arm

func _ready():
	left = Arm.new($Body/LeftArm, -1.0)
	right = Arm.new($Body/RightArm, 1.0)
	joints = [body, head, left.shoulder, left.elbow, left.hand, right.shoulder, right.elbow,
		right.hand, weapon, $LeftLeg, $LeftLeg/Shin, $LeftLeg/Shin/Foot,
		$RightLeg, $RightLeg/Shin, $RightLeg/Shin/Foot]
	standing_pose()

# Solve hip and knee against a planted foot. The travel distance determines
# the step phase, so the stride also works with slows and playback changes.
func place_leg(leg: Node3D, side: float, forward: float, lift: float, toe: float, spread: float):
	leg.position = body.position + Vector3(side * 0.157, 0, 0)
	var down := leg.position.y - 0.10 - lift
	var distance := clampf(Vector2(forward, down).length(), 0.09, THIGH + SHIN)
	var knee := acos(clampf((distance * distance - THIGH * THIGH - SHIN * SHIN) / (2.0 * THIGH * SHIN), -1, 1))
	var hip := -atan2(forward, down) - atan2(SHIN * sin(knee), THIGH + SHIN * cos(knee))
	leg.rotation = Vector3(hip, side * spread, 0)
	leg.get_node("Shin").rotation.x = knee
	leg.get_node("Shin/Foot").rotation.x = toe - hip - knee

func step_leg(leg: Node3D, side: float, phase: float, strike: float):
	var step := fposmod(phase, TAU) / PI
	var swing := maxf(0, step - 1.0)
	var forward := STRIDE * 0.25 * (1.0 - 2.0 * step if step < 1 else 2.0 * smoothstep(0, 1, swing) - 1.0)
	var lift: float = sin(swing * PI) * walking
	place_leg(leg, side, forward * walking - side * (0.045 + 0.075 * strike) - body.position.z,
		0.115 * lift, 0.30 * sin(swing * TAU) * walking, 0.09)

func standing_pose():
	var cycle: float = cos(gait) * walking
	var breath: float = sin(pose_time * 2.6) * (1.0 - walking)
	var draw := smoothstep(0.0, 0.09, attack_time) * (1.0 - smoothstep(0.09, CONTACT, attack_time))
	var hit := smoothstep(0.09, CONTACT, attack_time) * (1.0 - smoothstep(0.23, 0.61, attack_time))
	var follow := smoothstep(CONTACT, 0.29, attack_time) * (1.0 - smoothstep(0.29, 0.57, attack_time))
	var turn := -0.09 * cycle + 0.30 * draw - 0.37 * hit
	body.position = HIP + Vector3(0, -0.012 - 0.028 * pow(cos(gait), 2) * walking - 0.035 * hit,
		-0.045 * draw + 0.086 * hit)
	body.rotation = Vector3(0.018 * breath + 0.07 * walking + 0.13 * hit - 0.08 * draw, turn, sin(gait) * walking * 0.04)
	head.rotation = Vector3(-0.02 * breath - 0.08 * hit, -0.78 * turn, -0.025 * cycle)
	step_leg($LeftLeg, -1, gait, hit)
	step_leg($RightLeg, 1, gait + PI, hit)
	weapon.position = Vector3.ZERO
	if soldier:
		# Lead with the shield, cut diagonally across the opponent and recover.
		left.pose(Vector3(-0.06, -0.19 + 0.05 * draw, 0.35 - 0.025 * cycle - 0.10 * hit),
			Vector3(0.04, -0.20 - 0.14 * hit, 0.06 * cycle))
		right.pose(Vector3(0.15 + 0.09 * draw - 0.22 * hit, -0.29 + 0.40 * draw + 0.17 * hit - 0.13 * follow,
			0.28 + 0.07 * cycle - 0.09 * draw + 0.15 * hit),
			Vector3(0.29 - 0.72 * draw + 1.05 * hit + 0.55 * follow, 0.18 * hit, -0.20 - 0.84 * draw + 0.45 * hit))
	else:
		# Lower the tines into a straight thrust. The haft stays in the grip.
		left.pose(Vector3(-0.143 - 0.10 * hit, -0.43 + 0.10 * hit, 0.105 - 0.18 * cycle - 0.20 * hit), Vector3.ZERO)
		right.pose(Vector3(0.143 + 0.065 * draw - 0.035 * hit, -0.341 + 0.15 * draw + 0.14 * hit,
			0.247 + 0.045 * cycle - 0.16 * draw + 0.17 * hit),
			Vector3(0.02 + 0.24 * walking * (1.0 - hit) + 0.66 * draw + 1.42 * hit + 0.08 * follow, 0.05 * hit, 0.07 * hit))

func animate_motion(distance, dt, _flying=false, stunned=false, _dazed=false):
	if dt <= 0 or fallen or stunned:return
	pose_time += dt
	ability_time += dt
	if ability_kind in ["revive", "summon"] and ability_time <= 0.6:
		scale = get_meta("base_scale", Vector3.ONE) * lerpf(0.45, 1.0, smoothstep(0, 0.45, ability_time))
	attack_time += dt * (windup_rate if attack_time < CONTACT else 1.0)
	moving_distance += distance
	gait = fposmod(moving_distance / STRIDE, 1.0) * TAU
	walking = lerpf(walking, 1.0 if distance > 0.00001 else 0.0, 1.0 - exp(-14.0 * dt))
	standing_pose()

func set_fallen(dead: bool):
	if dead == fallen:return
	fallen = dead
	death_time = 0.0
	if marker:marker.visible = not dead
	if dead:attack_time = 10.0
	walking = 0.0
	moving_distance = 0.0
	gait = 0.0
	scale = get_meta("base_scale", Vector3.ONE)
	fall_start.clear()
	if dead:
		for joint in joints:
			fall_start.append(joint.transform)
	else:
		eyes.scale.y = 1.0
		standing_pose()

# Only the visual joints fall. The simulation owns the actor, its position
# and revival. At rest no new object or physics body is needed for a corpse.
func advance_collapse(dt: float):
	if not fallen or dt <= 0 or death_time >= COLLAPSE_DURATION:return
	death_time = minf(death_time + dt, COLLAPSE_DURATION)
	var t := death_time
	var buckle := smoothstep(0, 0.33, t)
	var drop := pow(clampf((t - 0.16) / 0.46, 0, 1), 2.0)
	var bounce := sin(PI * smoothstep(0.62, 0.79, t))
	var settle := smoothstep(0.48, COLLAPSE_DURATION, t)
	var reach := smoothstep(0.0, 0.30, t) * (1.0 - settle)
	var height := 0.795 - 0.17 * buckle - 0.396 * drop + 0.04 * bounce + 0.04 * drop * (1.0 - settle)
	body.position = Vector3(0, height, -0.12 * buckle - 0.20 * drop)
	body.rotation = Vector3(0.14 * buckle - 1.64 * drop + 0.06 * bounce, 0.12 * buckle, -0.09 * buckle)
	head.rotation = Vector3(-0.13 * reach + 0.16 * settle, (-0.48 if soldier else 0.58) * settle, 0.06 * buckle)
	eyes.scale.y = 1.0 - 0.86 * smoothstep(0.04, 0.22, t)
	place_leg($LeftLeg, -1, 0.05 + 0.12 * buckle + 0.43 * drop, 0.032 * drop, -1.03 * drop, 0.25 * buckle)
	place_leg($RightLeg, 1, -0.05 + 0.12 * buckle + 0.625 * drop, 0.037 * drop, -1.41 * drop, 0.13 * buckle)
	left.pose(Vector3(-0.16 - 0.15 * buckle, -0.33 + 0.11 * buckle, 0.18 + 0.18 * reach - 0.26 * settle),
		Vector3(0.10, -0.5 * settle, 0.31 * buckle))
	right.pose(Vector3(0.14 + 0.22 * buckle, -0.32 + 0.14 * buckle, 0.24 + 0.08 * reach - 0.32 * settle),
		Vector3((0.14 if soldier else -0.42) * reach * (1.0 - drop) - 0.08 * drop, 0, (-0.34 if soldier else 0.05) * buckle))
	weapon.position.z = (-0.09 if soldier else -0.156) * settle
	if t < 0.18:
		var blend := smoothstep(0.0, 0.18, t)
		for i in joints.size():
			joints[i].transform = fall_start[i].interpolate_with(joints[i].transform, blend)
	elif not fall_start.is_empty():
		fall_start.clear()
