extends "res://models/militia_motion.gd"

const KIT = preload("res://models/elf_scout.res")
const TIP := Vector3(0, 0.636, -0.189)
var upper_string: MeshInstance3D
var lower_string: MeshInstance3D
var arrow: MeshInstance3D
var quiver: MeshInstance3D

static func part(key: String) -> Mesh:
	return KIT.get_item_mesh(KIT.find_item_by_name(key))

static func attach(parent: Node3D, label: String, key: String) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.mesh = part(key)
	parent.add_child(piece)
	return piece

# Equip before entering the scene tree so the common rig binds the bow hand.
func equip():
	stance = "bow"
	set_meta("unit_id", "elf_scout")
	$Body.mesh = part("coat")
	$Body/Head.mesh = part("head")
	for side in ["Left", "Right"]:
		var suffix = side.left(1)
		get_node(side + "Leg").mesh = part("leg" + suffix)
		var arm = get_node("Body/" + side + "Arm")
		arm.mesh = part("arm" + suffix)
		arm.get_node("Forearm").mesh = part("bracer" + suffix)
	attach($Body, "Cloak", "coat_cloak").position = Vector3(0, 0.596, -0.183)
	quiver = attach($Body, "Quiver", "quiver")
	$Body/RightArm/Hand/WeaponArm.free()
	var bow := attach($Body/LeftArm/Hand, "WeaponArm", "bow")
	upper_string = attach(bow, "StringUpper", "thread")
	lower_string = attach(bow, "StringLower", "thread")
	arrow = attach(bow, "NockedArrow", "arrow")
	var rest := Marker3D.new()
	rest.name = "Muzzle"
	rest.position = Vector3(0, 0.085, 0.1)
	bow.add_child(rest)

static func thread(segment: Node3D, end: Vector3, nock: Vector3):
	var delta := nock - end
	segment.position = (nock + end) * 0.5
	segment.basis = Basis(Quaternion(Vector3.UP, delta.normalized())).scaled_local(Vector3(1, delta.length(), 1))

func draw_string(nock: Vector3):
	thread(upper_string, TIP, nock)
	thread(lower_string, Vector3(0, -TIP.y, TIP.z), nock)

static func bow_aim(time: float) -> float:
	return smoothstep(0, 0.15, time) * (1.0 - smoothstep(0.25, 0.52, time))

static func bow_nock(time: float) -> Vector3:
	var pull := smoothstep(0.025, CONTACT, time) * (1.0 - smoothstep(CONTACT, 0.23, time))
	return Vector3(0, 0.085, -0.21 - 0.442 * pull)

static func reload_weight(time: float) -> float:
	return smoothstep(0.31, 0.5, time) * (1.0 - smoothstep(0.52, 0.72, time))

func standing_pose():
	super.standing_pose()
	if stance != "bow":return
	quiver.position.z = 0
	var aim := bow_aim(attack_time)
	var load_next := reload_weight(attack_time)
	var turn := 0.18 + 1.03 * aim
	body.rotation.y = turn
	head.rotation.y = -turn
	var grip := Vector3(0.174 - 0.306 * aim, -0.224 + 0.315 * aim, 0.308 + 0.122 * aim)
	var angle := Vector3(0.24 - 0.35 * aim, -turn - 0.59 * (1.0 - aim), 0.69 * (1.0 - aim))
	left.pose(grip, angle)
	var nock := bow_nock(attack_time)
	var draw_hand := left.shoulder.position - right.shoulder.position + grip + Basis.from_euler(angle) * nock
	right.pose(draw_hand.lerp(Vector3(0.125, 0.182, -0.228), load_next), Vector3.ZERO)
	arrow.visible = attack_time < CONTACT or attack_time >= 0.72
	arrow.position = nock
	draw_string(nock)

func advance_collapse(dt: float):
	if not fallen or dt <= 0 or death_time >= COLLAPSE_DURATION:return
	super.advance_collapse(dt)
	if stance != "bow":return
	var settle := smoothstep(0.18, 0.69, death_time)
	quiver.position.z = 0.23 * settle
	arrow.hide()
	draw_string(Vector3(0, 0, TIP.z))
	# Let the bow land beside the left arm with both tips above ground.
	weapon.position = Vector3(-0.235, 0, -0.013) * settle
	weapon.rotation = Vector3(0, -1.05, 0) * settle

func set_fallen(dead: bool):
	if not dead and fallen:weapon.rotation = Vector3.ZERO
	super.set_fallen(dead)
