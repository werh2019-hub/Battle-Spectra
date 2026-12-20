extends RefCounted

# Both scenes use the peasant skeleton. A kit only swaps shared meshes before
# _ready builds the arm solvers. No resource is modified by an individual actor.
const PEASANT = preload("res://models/peasant.tscn")
const FOOTMAN = preload("res://models/footman.tscn")
const EQUIPMENT = preload("res://models/human_equipment.res")
const KITS = {
	"farmer": {"stance":"fork"},
	"footman": {"stance":"sword", "shield":true},
	"spearman": {"stance":"spear", "head":"kettle", "coat":"warden", "sleeve":"sleeve", "weapon":"spear"},
	"shield_spearman": {"stance":"spear", "shield":true, "weapon":"spear"},
	"halberdier": {"stance":"axe", "head":"kettle", "coat":"marshal_mail", "weapon":"halberd", "greaves":true},
	"standard_bearer": {"stance":"banner", "coat":"order", "weapon":"standard"},
	"commander": {"stance":"sword", "head":"marshal", "coat":"command", "weapon":"sabre", "shield":true, "greaves":true},
	"knight": {"stance":"sword", "head":"knight", "coat":"order", "weapon":"greatsword", "shield":true, "greaves":true},
	"paladin": {"stance":"hammer", "head":"seraph", "coat":"sanctum", "weapon":"warhammer", "shield":true, "greaves":true},
	"crossbowman": {"stance":"crossbow", "head":"gambeson_hood", "coat":"bowcoat", "sleeve":"sleeve", "weapon":"arbalest"},
	"heavy_crossbowman": {"stance":"crossbow", "head":"kettle", "weapon":"windlass", "greaves":true},
	"cleric": {"stance":"staff", "head":"silver_hood", "coat":"surplice", "sleeve":"linen", "weapon":"crozier"},
	"healer": {"stance":"staff", "head":"sage", "coat":"verdant", "sleeve":"jade", "weapon":"lotus"},
	"battle_mage": {"stance":"staff", "head":"mage", "coat":"tempest", "sleeve":"dusk", "weapon":"arc"},
	"archmage": {"stance":"staff", "head":"royal", "coat":"starfall", "sleeve":"dusk", "weapon":"astral"}
}

static func part(key: String) -> Mesh:
	return EQUIPMENT.get_item_mesh(EQUIPMENT.find_item_by_name(key))

static func attach(parent: Node3D, key: String) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = key.capitalize()
	mesh.mesh = part(key)
	parent.add_child(mesh)
	return mesh

static func create(id: String):
	var kit: Dictionary = KITS[id]
	var model = (PEASANT if id == "farmer" else FOOTMAN).instantiate()
	model.stance = kit.stance
	model.set_meta("unit_id", id)
	if id in ["farmer", "footman"]:return model
	var body = model.get_node("Body")
	var left = body.get_node("LeftArm/Hand")
	var weapon = body.get_node("RightArm/Hand/WeaponArm")
	weapon.mesh = part(kit.weapon)
	if kit.has("coat"):
		body.mesh = part(kit.coat)
		var cloak_id := EQUIPMENT.find_item_by_name(kit.coat + "_cloak")
		if cloak_id >= 0:
			var cloak := MeshInstance3D.new()
			cloak.name = "Cloak"
			cloak.mesh = EQUIPMENT.get_item_mesh(cloak_id)
			cloak.position = Vector3(0, 0.596, -0.183)
			body.add_child(cloak)
	if kit.has("head"):body.get_node("Head").mesh = part(kit.head)
	if kit.has("sleeve"):
		body.get_node("LeftArm").mesh = part(kit.sleeve + "L")
		body.get_node("RightArm").mesh = part(kit.sleeve + "R")
	if kit.get("greaves", false):
		model.get_node("LeftLeg/Shin").mesh = part("greaveL")
		model.get_node("RightLeg/Shin").mesh = part("greaveR")
	if not kit.get("shield", false):
		left.get_node("Shield").free()
	elif id == "paladin":
		left.get_node("Shield").mesh = part("sacred_shield")

	if kit.stance == "crossbow":
		weapon.owner = null
		weapon.reparent(left, false)
		attach(weapon, "bolt")
		if id == "heavy_crossbowman":
			var pavise := attach(body, "pavise")
			pavise.position = Vector3(-0.49, -0.15, 0.19)
			pavise.rotation.y = -0.44
	if kit.stance in ["staff", "crossbow"]:
		var muzzle := Marker3D.new()
		muzzle.name = "Muzzle"
		muzzle.position = Vector3(0, 0.089, 0.48) if kit.stance == "crossbow" else Vector3(0, 1.02, 0)
		weapon.add_child(muzzle)
	return model
