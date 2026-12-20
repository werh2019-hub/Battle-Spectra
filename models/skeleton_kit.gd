extends "res://models/bones_motion.gd"

const Scout = preload("res://models/elf_scout.gd")
const Gear = preload("res://models/faction_motion.gd")
const UNITS = ["warrior","archer","mage","necromancer","lich"]
var unit: String
var helm: MeshInstance3D
var cloak: MeshInstance3D
var mantle: MeshInstance3D
var held: MeshInstance3D
var shield: MeshInstance3D
var arrow: MeshInstance3D
var upper: MeshInstance3D
var lower: MeshInstance3D
var muzzle: Marker3D
var cast_time := 10.0
var skull: int
var chest: int
var arm: int
var offhand: int
var drop_from: Transform3D
var guard_from: Transform3D

func attach_mesh(mesh: Mesh) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.name = mesh.resource_name
	rig.add_child(piece)
	return piece

func mount_kit(id: String):
	mount()
	unit = id
	set_meta("unit_id",id)
	rig.find_child("Knife",true,false).hide()
	skull = rig.find_bone("Skull")
	chest = rig.find_bone("Chest")
	arm = rig.find_bone("UpperArm.L")
	offhand = rig.find_bone("UpperArm.R")
	helm = attach_mesh(Gear.gear(id+"_helm"))
	mantle = attach_mesh(Gear.gear(id+"_mantle"))
	if id in ["necromancer","lich"]:
		cloak = attach_mesh(Gear.gear(id+"_cloak"))
	if id=="warrior":
		held = attach_mesh(Gear.gear("rust"))
		shield = attach_mesh(Gear.gear("crypt"))
	elif id=="archer":
		held = attach_mesh(Scout.part("bow"))
		upper = Scout.attach(held,"StringUpper","thread")
		lower = Scout.attach(held,"StringLower","thread")
		arrow = Scout.attach(held,"NockedArrow","arrow")
	else:
		held = attach_mesh(Gear.gear(id+"_staff"))
	if not shield:
		muzzle = Marker3D.new()
		muzzle.name = "Muzzle"
		muzzle.position = Vector3(0,0.085,0.1) if arrow else Vector3(0,0.947,0)
		held.add_child(muzzle)
	dress()

func play_ability(kind):
	super.play_ability(kind)
	if kind=="cast_summon":cast_time=0.0

func sample_clip(next: String, seconds: float):
	if next=="Attack" and unit!="warrior":
		super.sample_clip("Idle",fposmod(pose_time,2.0))
	else:super.sample_clip(next,seconds)

# The rig's two arm chains have consecutive upper, forearm and hand bones.
# Solve against the real lengths to keep the fingers on the weapon.
func reach(index: int, target: Vector3, side: float) -> Vector3:
	var root := rig.get_bone_global_pose(index)
	var elbow := rig.get_bone_global_pose(index+1)
	var wrist := rig.get_bone_global_pose(index+2)
	var a := elbow.origin-root.origin
	var b := wrist.origin-elbow.origin
	var delta := target-root.origin
	var axis := delta.normalized()
	var length := clampf(delta.length(),0.13,a.length()+b.length()-0.001)
	var along := (a.length_squared()-b.length_squared()+length*length)/(2*length)
	var pole := Vector3(side,-0.65,-1).slide(axis).normalized()
	var bend := axis*along+pole*sqrt(maxf(0,a.length_squared()-along*along))
	root.basis = Basis(Quaternion(a.normalized(),bend.normalized()))*root.basis
	rig.set_bone_global_pose(index,root)
	elbow.origin = root.origin+bend
	elbow.basis = Basis(Quaternion(b.normalized(),(axis*length-bend).normalized()))*elbow.basis
	rig.set_bone_global_pose(index+1,elbow)
	rig.set_bone_global_pose(index+2,Transform3D(rig.get_bone_global_rest(index+2).basis,root.origin+axis*length))
	return root.origin+axis*length

func draw(nock: Vector3):
	Scout.thread(upper,Scout.TIP,nock)
	Scout.thread(lower,Vector3(0,-Scout.TIP.y,Scout.TIP.z),nock)

func wear():
	var head_pose := rig.get_bone_global_pose(skull)
	helm.transform = Transform3D(head_pose.basis*rig.get_bone_global_rest(skull).basis.inverse(),head_pose.origin)
	var torso := rig.get_bone_global_pose(chest)
	mantle.transform = Transform3D(torso.basis*rig.get_bone_global_rest(chest).basis.inverse(),torso.origin)

	if cloak:
		# Pin the collar to the chest, letting the long hem trail behind the stride.
		var sway := sin(moving_distance*TAU/STRIDE)*0.044*float(walking)
		var angles := Vector3(0.085*float(walking),mantle.rotation.y,sway)
		cloak.transform = Transform3D(Basis.from_euler(angles),mantle.position)

func dress():
	# Turn side-on during the draw but keep the skull looking at the target.
	if arrow:
		var torso := rig.get_bone_global_pose(chest)
		var facing := rig.get_bone_global_pose(skull).basis
		torso.basis = Basis(Vector3.UP,0.17+0.92*Scout.bow_aim(attack_time))*torso.basis
		rig.set_bone_global_pose(chest,torso)
		var look := rig.get_bone_global_pose(skull)
		look.basis = facing
		rig.set_bone_global_pose(skull,look)
	wear()
	var origin := mantle.position
	if arrow:
		var aim := Scout.bow_aim(attack_time)
		var nock := Scout.bow_nock(attack_time)
		var grip := origin+Vector3(-0.355+0.373*aim,0.015+0.206*aim,0.33+0.36*aim)
		held.rotation = Vector3(0.13,-0.39,0.63)*(1.0-aim)
		held.position = reach(offhand,grip-Vector3(0,-0.08,0.052),-1)+Vector3(0,-0.08,0.052)
		var fingers := (held.transform*nock).lerp(origin+Vector3(0.38,0.4,-0.17),Scout.reload_weight(attack_time))
		reach(arm,fingers-Vector3(0,-0.067,0.05),1)
		arrow.visible = attack_time<Scout.CONTACT or attack_time>=0.72
		arrow.position = nock
		draw(nock)
	elif shield:
		var hand := rig.get_bone_global_pose(arm+2)
		held.transform = hand*rig.get_bone_global_rest(arm+2).affine_inverse()*Transform3D(Basis(Vector3.RIGHT,0.32),rig.get_bone_global_rest(arm+3).origin)
		shield.position = reach(offhand,origin+Vector3(-0.37,-0.01,0.36),-1)+Vector3(0,-0.04,0.09)
		shield.rotation = Vector3(0,-0.28,0)
	else:
		var hit := smoothstep(0,Scout.CONTACT,attack_time)*(1.0-smoothstep(0.23,0.6,attack_time))
		var cast := smoothstep(0,0.25,cast_time)*(1.0-smoothstep(0.43,0.84,cast_time))
		held.position = reach(arm,origin+Vector3(0.44,-0.16+0.24*hit+0.36*cast,0.24+0.19*hit),1)+Vector3(0,-0.074,0.06)
		held.rotation = Vector3(0.03+0.82*hit,0,-0.08-0.18*cast)
		reach(offhand,origin+Vector3(-0.41,-0.19+0.52*cast,0.16+0.18*hit),-1)

func animate_motion(distance,dt,flying=false,stunned=false,dazed=false):
	if dt<=0 or fallen or stunned:return
	cast_time+=dt
	super.animate_motion(distance,dt,flying,stunned,dazed)
	if rise_from==0:dress()

func set_fallen(dead: bool):
	if dead and not fallen:
		cast_time = 10.0
		drop_from = held.transform
		if shield:guard_from = shield.transform
	super.set_fallen(dead)

func collapse_pose(seconds: float):
	super.collapse_pose(seconds)
	wear()
	var t := smoothstep(0.04,0.72,seconds)
	if arrow:
		arrow.hide()
		draw(Vector3(0,0,Scout.TIP.z))
	var side := -1.0 if arrow else 1.0
	var rest := Transform3D(Basis.from_euler(Vector3(-PI/2,side*0.26,0)),Vector3(side*0.72,0.045,0.13))
	if arrow:rest = Transform3D(Basis(Vector3.FORWARD,PI/2),Vector3(-0.49,0.015,0.51))
	var settle := smoothstep(0.28,0.93,seconds)
	# The mantle folds under the ribs. The detached helmet settles beside the skull.
	mantle.transform = mantle.transform.interpolate_with(Transform3D(Basis(Vector3.RIGHT,-PI/2).scaled_local(Vector3(1,1,0.22)),Vector3(0,0.042,-0.12)),settle)
	if cloak:
		var flat := Basis(Vector3.RIGHT,-PI/2).scaled_local(Vector3(1,1,0.07))
		cloak.transform = cloak.transform.interpolate_with(Transform3D(flat,Vector3(0,0.039,-0.39)),settle)
	helm.transform = helm.transform.interpolate_with(Transform3D(Basis(Vector3.UP,-0.45),Vector3(-0.48,-helm.mesh.get_aabb().position.y,-0.55)),settle)
	held.transform = drop_from.interpolate_with(rest,t)
	if shield:
		shield.transform = guard_from.interpolate_with(Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3(-0.66,0.015,0.12)),t)
