extends "res://unit_motion.gd"

# All human kits share the peasant rig. The forward axis is +Z.
const GROUND_HEIGHT := 0.012
const STRIDE := 0.84
const CONTACT := 0.18
const COLLAPSE_DURATION := 0.92
const HIP := Vector3(0, 0.81, 0)
const THIGH := 0.395
const SHIN := 0.315

@onready var body: Node3D = $Body
@onready var cloak: Node3D = get_node_or_null("Body/Cloak")
@onready var head: Node3D = $Body/Head
@onready var eyes: Node3D = $Body/Head/Eyes
var stance := ""
var cast_time := 10.0
@onready var weapon: Node3D = $Body/LeftArm/Hand/WeaponArm if stance in ["crossbow", "bow"] else $Body/RightArm/Hand/WeaponArm
@onready var muzzle: Marker3D = weapon.get_node_or_null("Muzzle")
@onready var bolt: MeshInstance3D = weapon.get_node_or_null("Bolt")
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
	if stance.is_empty():stance = "sword" if soldier else "fork"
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
	if cloak:
		cloak.scale.z = 1.0
		cloak.rotation.x = 0.045 * (walking + cycle) + 0.1 * hit
	weapon.position = Vector3.ZERO
	var cast := smoothstep(0, 0.21, cast_time) * (1.0 - smoothstep(0.35, 0.76, cast_time))
	match stance:
		"crossbow":
			aim_crossbow(draw, hit, follow, cycle)
		"staff":
			left.pose(Vector3(-0.115 + 0.18 * cast, -0.41 + 0.45 * cast + 0.21 * hit,
				0.10 - 0.13 * cycle + 0.33 * cast + 0.18 * hit), Vector3(-0.4 * cast, 0, 0.28 * cast))
			right.pose(Vector3(0.15 - 0.08 * hit, -0.31 + 0.13 * draw + 0.27 * hit + 0.37 * cast,
				0.223 + 0.062 * cycle + 0.19 * hit), Vector3(0.05 - 0.28 * draw + 0.87 * hit - 0.13 * cast, 0.16 * hit, -0.05 - 0.27 * cast))
		"spear", "axe", "banner":
			if soldier or stance == "banner":
				if soldier:raise_shield(draw, hit, cycle)
				else:left.pose(Vector3(-0.13, -0.42, 0.12 - 0.18 * cycle - 0.19 * hit), Vector3.ZERO)
				right.pose(Vector3(0.147 - 0.088 * hit, -0.32 + 0.15 * draw + 0.178 * hit,
					0.23 + 0.04 * cycle - 0.20 * draw + 0.21 * hit),
					Vector3(0.07 + 0.12 * walking + 0.65 * draw + 1.43 * hit, 0.11 * hit, -0.05))
			else:
				swing_polearm(draw, hit, follow, cycle)
		"hammer":
			raise_shield(draw, hit, cycle)
			right.pose(Vector3(0.174 - 0.136 * hit, -0.27 + 0.53 * draw + 0.21 * hit - 0.15 * follow + 0.53 * cast,
				0.274 + 0.065 * cycle - 0.14 * draw + 0.151 * hit), Vector3(0.22 - 1.06 * draw + 1.21 * hit + 0.48 * follow, 0.16 * hit, -0.281 + 0.13 * hit - 0.14 * cast))
		"sword":
			raise_shield(draw, hit, cycle)
			right.pose(Vector3(0.15 + 0.09 * draw - 0.22 * hit, -0.29 + 0.40 * draw + 0.17 * hit - 0.13 * follow,
				0.28 + 0.07 * cycle - 0.09 * draw + 0.15 * hit),
				Vector3(0.29 - 0.72 * draw + 1.05 * hit + 0.55 * follow, 0.18 * hit, -0.20 - 0.84 * draw + 0.45 * hit))
		"fork":
			left.pose(Vector3(-0.143 - 0.10 * hit, -0.43 + 0.10 * hit, 0.105 - 0.18 * cycle - 0.20 * hit), Vector3.ZERO)
			right.pose(Vector3(0.143 + 0.065 * draw - 0.035 * hit, -0.341 + 0.15 * draw + 0.14 * hit,
				0.247 + 0.045 * cycle - 0.16 * draw + 0.17 * hit),
				Vector3(0.02 + 0.24 * walking * (1.0 - hit) + 0.66 * draw + 1.42 * hit + 0.08 * follow, 0.05 * hit, 0.07 * hit))

func raise_shield(draw: float, hit: float, cycle: float):
	left.pose(Vector3(-0.06, -0.19 + 0.05 * draw, 0.35 - 0.025 * cycle - 0.10 * hit),
		Vector3(0.04, -0.20 - 0.14 * hit, 0.06 * cycle))

# Grip points share one shaft. Turn the shoulders side-on to lunge and
# sweep past contact with the axe, without sliding the actor on the field.
func swing_polearm(draw: float, hit: float, follow: float, cycle: float):
	var sweep := follow if stance == "axe" else 0.0
	body.rotation.y = -0.19 + 0.43 * draw - 0.85 * hit - 0.46 * sweep - 0.05 * cycle
	head.rotation.y = -0.82 * body.rotation.y
	var grip := Vector3(0.152 + 0.084 * hit, -0.032 + 0.133 * draw - 0.065 * hit - 0.12 * sweep, 0.334 + 0.025 * cycle - 0.036 * draw + 0.085 * hit)
	var axis := Vector3(0.611 + 0.29 * draw + 0.30 * hit, 0.76 - 0.49 * draw - 0.82 * hit - 0.19 * sweep,
		0.14 + 0.16 * draw + 0.291 * hit).normalized()
	var angle := Vector3(atan2(axis.z, axis.y), 0, -asin(axis.x))
	right.pose(grip - Vector3(0.312, 0, 0), angle)
	left.pose(grip - 0.36 * axis + Vector3(0.312, 0, 0), angle)

func aim_crossbow(draw: float, hit: float, follow: float, cycle: float):
	var raise := smoothstep(0, CONTACT, attack_time) * (1.0 - smoothstep(0.29, 0.58, attack_time))
	var reload := smoothstep(0.32, 0.58, attack_time) * (1.0 - smoothstep(0.62, 0.88, attack_time))
	body.rotation.y = 0.09 + 0.04 * cycle - 0.08 * raise
	head.rotation.y = -body.rotation.y
	var grip := Vector3(-0.058, -0.16 + 0.17 * raise - 0.055 * reload, 0.343 + 0.03 * raise - 0.057 * follow + 0.018 * cycle)
	var angle := Vector3(0.31 - 0.44 * raise - 0.16 * follow + 0.085 * reload, -body.rotation.y, 0.08 * cycle - 0.26 * reload)
	var trigger := grip + Basis.from_euler(angle) * Vector3(0, -0.04, -0.242 + 0.21 * reload)
	left.pose(grip + Vector3(0.312, 0, 0), angle)
	right.pose(trigger - Vector3(0.312, 0, 0), Vector3(0.17 * draw, 0, -0.4))
	bolt.visible = attack_time < CONTACT or attack_time > 0.61

func play_ability(kind):
	if kind in ["lightning", "water_ball", "blessing", "resurrection"]:
		cast_time = 0.0
	if kind in ["revive", "summon"]:
		super.play_ability(kind)

func animate_motion(distance, dt, _flying=false, stunned=false, _dazed=false):
	if dt <= 0 or fallen or stunned:return
	pose_time += dt
	cast_time += dt
	ability_time += dt
	if ability_kind in ["revive", "summon"]:
		scale = get_meta("base_scale", Vector3.ONE) * lerpf(0.45, 1.0, smoothstep(0, 0.45, ability_time))
		if ability_time >= 0.45:ability_kind = ""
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
	if dead:
		attack_time = 10.0
		cast_time = 10.0
		ability_kind = ""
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
	right.pose(Vector3(0.14 + 0.22 * buckle, -0.32 + 0.14 * buckle, 0.24 + 0.08 * reach - 0.32 * settle),
		Vector3((0.14 if soldier else -0.42) * reach * (1.0 - drop) - 0.08 * drop, 0, (-0.34 if soldier else 0.05) * buckle))
	# Flatten the cloth under the back. A staff, hammer and stock settle at
	# different heights so that their thickest detail rests on the floor.
	if cloak:
		cloak.rotation.x = 0.0
		cloak.scale.z = 1.0 - 0.85 * drop
	if stance == "crossbow":
		left.pose(Vector3(-0.22 - 0.16 * buckle, -0.18, 0.21 - 0.24 * settle),
			Vector3(1.605 * drop, 0.0, 0.04 * buckle))
		weapon.position = Vector3(-0.23, -0.112, 0) * settle
	else:
		left.pose(Vector3(-0.16 - 0.15 * buckle, -0.33 + 0.11 * buckle, 0.18 + 0.18 * reach - 0.26 * settle),
			Vector3(0.10, -0.5 * settle, 0.31 * buckle))
		var rest := -0.09 if soldier else -0.156
		match stance:
			"hammer":rest = -0.019
			"staff":rest = -0.048
			"axe":rest = -0.091
			"banner", "spear":rest = -0.108
		weapon.position.z = rest * settle
	if t < 0.18:
		var blend := smoothstep(0.0, 0.18, t)
		for i in joints.size():
			joints[i].transform = fall_start[i].interpolate_with(joints[i].transform, blend)
	elif not fall_start.is_empty():
		fall_start.clear()
