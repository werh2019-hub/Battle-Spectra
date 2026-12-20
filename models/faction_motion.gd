extends "res://models/elf_scout.gd"

const GEAR = preload("res://models/faction_equipment.res")
const BOWS = ["elf_archer", "elf_hunter", "elf_sniper", "elf_leader"]
const WEAPONS = {
	"elf_warrior":"thorn", "forest_guard":"lance", "blade_dancer":"sickle", "shadow_blade":"night",
	"elf_druid":"elf_druid_staff", "high_druid":"high_druid_staff",
	"nature_lord":"nature_lord_staff", "wind_caster":"wind_caster_staff",
	"vampire":"fang", "high_vampire":"blood"
}
const SPIRITS = ["ghost", "soul", "banshee"]
const TREES = ["small_ent", "ancient_ent"]
const ZOMBIES = ["zombie", "plague"]
var unit: String
var second_blade: Node3D

static func supports(id: String) -> bool:
	return id in BOWS or id in WEAPONS or id in SPIRITS or id in TREES or id in ZOMBIES

static func gear(key: String) -> Mesh:
	return GEAR.get_item_mesh(GEAR.find_item_by_name(key))

func piece(parent: Node3D, label: String, key: String) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = label
	mesh.mesh = gear(key)
	parent.add_child(mesh)
	return mesh

func outfit(id: String):
	unit = id
	var bow := id in BOWS
	if bow:super.equip()
	set_meta("unit_id", id)
	var hand = $Body/LeftArm/Hand
	var blade = $Body/RightArm/Hand.get_node_or_null("WeaponArm")
	if id.begins_with("elf_") or id in ["forest_guard","blade_dancer","shadow_blade","high_druid","nature_lord","wind_caster"]:
		$Body.mesh = gear(id+"_coat")
		$Body/Head.mesh = gear(id+"_head")
		for side in ["Left","Right"]:
			get_node("Body/"+side+"Arm").mesh = gear(id+"_arm"+side.left(1))
		if bow:
			$Body/Cloak.mesh = gear(id+"_cape")
			hand.get_node("WeaponArm").mesh = gear(id+"_bow")
			return
		piece($Body, "Cloak", id+"_cape").position = Vector3(0,0.596,-0.183)
		for side in ["Left","Right"]:
			var arm = get_node("Body/"+side+"Arm")
			arm.get_node("Forearm").mesh = part("bracer"+side.left(1))
			get_node(side+"Leg").mesh = part("leg"+side.left(1))
	else:
		$Body.mesh = gear(id+"_body")
		$Body/Head.mesh = gear(id+"_face")
		$Body/Head/Eyes.hide()
		if id in SPIRITS or id in ["vampire","high_vampire"]:
			piece($Body, "Cloak", id+"_body_cloak").position = Vector3(0,0.596,-0.183)
		for side in ["Left","Right"]:
			var arm = get_node("Body/"+side+"Arm")
			arm.mesh = gear(id+"_arm"+side.left(1))
			arm.get_node("Forearm").mesh = gear(id+"_fore"+side.left(1))
			arm.get_node("Hand").mesh = gear(id+"_hand")
			var leg = get_node(side+"Leg")
			if id in SPIRITS:leg.hide()
			else:
				leg.mesh = gear(id+"_leg")
				leg.get_node("Shin").mesh = gear(id+"_shin")
				leg.get_node("Shin/Foot").mesh = gear(id+"_foot")
	if id in TREES:scale = Vector3.ONE * (0.8 if id=="small_ent" else 1.35)
	if not WEAPONS.has(id):
		stance = "unarmed"
		blade.hide()
		return
	blade.mesh = gear(WEAPONS[id])
	stance = "sword"
	if WEAPONS[id].ends_with("_staff"):
		stance = "staff"
		var tip := Marker3D.new()
		tip.name = "Muzzle"
		tip.position.y = 0.947
		blade.add_child(tip)
	elif id == "forest_guard":
		stance = "spear"
		piece(hand,"Shield","grove")
	elif id in ["blade_dancer","shadow_blade"]:
		second_blade = piece(hand,"SecondBlade",WEAPONS[id])

func play_ability(kind):
	super.play_ability(kind)
	if kind in ["scream","possess","elf_roots","wind_cover","wind_gust","nature","shadow_step"]:
		cast_time = 0.0

func standing_pose():
	super.standing_pose()
	if stance in ["staff","bow","spear"]:return
	var hit := smoothstep(0,CONTACT,attack_time)*(1.0-smoothstep(0.23,0.57,attack_time))
	var reach := smoothstep(0,0.18,cast_time)*(1.0-smoothstep(0.38,0.83,cast_time))
	var swing: float = sin(gait)*walking
	if stance == "sword":
		if second_blade:
			var cut := smoothstep(0.13,0.31,attack_time)*(1.0-smoothstep(0.32,0.61,attack_time))
			body.rotation.y += 0.51*cut
			left.pose(Vector3(-0.15+0.22*cut,-0.28+0.27*cut,0.23+0.23*cut),Vector3(0.25+1.24*cut,0.13,0.53-0.8*cut))
		else:left.pose(Vector3(-0.11,-0.41,0.13-0.13*swing),Vector3.ZERO)
		return
	var spirit := unit in SPIRITS
	if spirit:
		body.position.y += 0.103+0.058*sin(pose_time*3.3)+0.089*reach
		body.rotation.x += 0.15*walking-0.21*reach
		head.rotation.x -= 0.26*reach
	elif unit in ZOMBIES:
		body.rotation.x += 0.18
		body.rotation.z += 0.075+0.09*swing
		head.rotation.z -= 0.29
	var raised := 0.21 if spirit else (0.12 if unit in ZOMBIES else -0.13)
	left.pose(Vector3(-0.13-0.19*reach,-0.25+raised+0.38*reach,0.23+0.1*swing+0.11*hit),Vector3(-0.6,0,0.2))
	right.pose(Vector3(0.14+0.18*reach,-0.26+raised+0.31*hit+0.36*reach,0.24-0.1*swing+0.24*hit),Vector3(-0.68+0.89*hit,0,-0.22))

func advance_collapse(dt: float):
	if not fallen or dt<=0 or death_time>=COLLAPSE_DURATION:return
	super.advance_collapse(dt)
	var settle := smoothstep(0.35,COLLAPSE_DURATION,death_time)
	if unit in SPIRITS:
		body.position.y -= 0.13*settle
		var fade := smoothstep(0.2,COLLAPSE_DURATION,death_time)
		body.scale = Vector3.ONE.lerp(Vector3(0.65,0.86,0.18),fade)

	elif stance=="staff":
		body.position.y += 0.046*settle
	elif stance=="sword":
		weapon.position.z += 0.027*settle
	elif stance=="spear":
		weapon.position.z += 0.036*settle
	if unit in ["elf_sniper","wind_caster","blade_dancer","shadow_blade"]:head.position.z = 0.039*settle

func set_fallen(dead: bool):
	if not dead and fallen:
		head.position.z = 0
		body.scale = Vector3.ONE
	super.set_fallen(dead)
