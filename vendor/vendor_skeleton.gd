extends Node3D
# Visual adapter only. Author's mesh, weights, bind poses, UVs and textures remain intact.
const SOURCE=preload("res://vendor/algumacoisaqq/Humans/Models/Human_Cloth_Undead.fbx")
const IDLE_SOURCE=preload("res://vendor/algumacoisaqq/Humans/Animation/Clips/Human@Idle.fbx")
const RigMotion=preload("res://vendor/skeleton_motion.gd")
static var bone_material:ShaderMaterial
static var glow_material:StandardMaterial3D
static var shared_idle:Animation
static var cached_bounds=AABB()
static var cached_offsets=[]
var skeleton:Skeleton3D
var player:AnimationPlayer
var source_model:Node3D
var body:Node3D
var source_mesh:MeshInstance3D
var offsets=[]
var rest_positions=[]
var rest_rotations=[]
var pose_time=0.0
var walking=0.0
var gait=0.0
var ability_kind=""
var ability_time=10.0
var attack_kind="slash"
var attack_time=10.0
var motion

func build():
	body=Node3D.new()
	body.name="Body"
	add_child(body)
	source_model=SOURCE.instantiate()
	body.add_child(source_model)
	skeleton=source_model.get_node("HumanRig/Skeleton3D")
	for node in source_model.find_children("*","MeshInstance3D",true,false):
		if node.name=="Cloth_Skeleton_MUndead":
			source_mesh=node
		else:
			node.free()
	assert(source_mesh!=null)
	if bone_material==null:
		bone_material=ShaderMaterial.new()
		bone_material.shader=preload("res://vendor/vendor_bone.gdshader")
		bone_material.set_shader_parameter("pattern",load("res://vendor/algumacoisaqq/Humans/Textures/T_Cloth_Bone.png"))
		bone_material.set_shader_parameter("bone_color",Color("#d8cfb4"))
		glow_material=StandardMaterial3D.new()
		glow_material.albedo_color=Color.BLACK
		glow_material.emission_enabled=true
		glow_material.emission=Color("#7ee0d4")
		glow_material.emission_energy_multiplier=2.5
		glow_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	source_mesh.set_surface_override_material(0,bone_material)
	source_mesh.set_surface_override_material(1,glow_material)
	if shared_idle==null:
		var idle_scene=IDLE_SOURCE.instantiate()
		shared_idle=idle_scene.get_node("AnimationPlayer").get_animation("Faces").duplicate(true)
		shared_idle.loop_mode=Animation.LOOP_LINEAR
		for i in range(shared_idle.get_track_count()-1,-1,-1):
			var path=shared_idle.track_get_path(i)
			if path.get_subname_count()>0 and skeleton.find_bone(str(path.get_subname(0)))<0:
				shared_idle.remove_track(i)
		idle_scene.free()
	player=AnimationPlayer.new()
	player.name="OriginalIdle"
	source_model.add_child(player)
	player.root_node=NodePath("..")
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var lib=AnimationLibrary.new()
	lib.add_animation("Idle",shared_idle)
	player.add_animation_library("",lib)
	for i in skeleton.get_bone_count():
		rest_positions.append(skeleton.get_bone_rest(i).origin)
		rest_rotations.append(skeleton.get_bone_pose_rotation(i))
	prepare_build_offsets()
	player.play("Idle")
	advance_idle(0)
	if cached_bounds.size==Vector3.ZERO:
		cached_bounds=skinned_bounds()
	var factor=1.8/cached_bounds.size.y
	source_model.scale*=factor
	body.position.y=-cached_bounds.position.y*factor
	set_meta("health_height",1.94)
	set_meta("vendor","Algumacoisaqq / Daniel Gruginski")
	set_meta("original_mesh",source_mesh.mesh)
	set_meta("source_triangles",8460)
	set_meta("unit_id","bones")
	set_meta("visual_style","original_author_skeleton")
	set_meta("base_scale",scale)
	motion=RigMotion.new(self)

func skinned_bounds():
	var transforms=[]
	for bind in source_mesh.skin.get_bind_count():
		var bone=skeleton.find_bone(source_mesh.skin.get_bind_name(bind))
		if bone<0:
			bone=source_mesh.skin.get_bind_bone(bind)
		transforms.append(skeleton.get_bone_global_pose(bone)*source_mesh.skin.get_bind_pose(bind))
	var bounds=AABB()
	var first=true
	var to_self=global_transform.affine_inverse()*skeleton.global_transform
	for surface in source_mesh.mesh.get_surface_count():
		var arrays=source_mesh.mesh.surface_get_arrays(surface)
		var verts=arrays[Mesh.ARRAY_VERTEX]
		var bones=arrays[Mesh.ARRAY_BONES]
		var weights=arrays[Mesh.ARRAY_WEIGHTS]
		var influences=bones.size()/verts.size()
		for i in verts.size():
			var vertex=Vector3.ZERO
			for k in influences:
				var at=i*influences+k
				vertex+=(transforms[bones[at]]*verts[i])*weights[at]
			vertex=to_self*vertex
			bounds=AABB(vertex,Vector3.ZERO) if first else bounds.expand(vertex)
			first=false
	return bounds

func prepare_build_offsets(build_tag="MUndead"):
	if build_tag=="MUndead" and not cached_offsets.is_empty():
		offsets=cached_offsets
		return
	var config=JSON.parse_string(FileAccess.get_file_as_string("res://vendor/algumacoisaqq/Humans/Data/human_face_config.json"))
	var rig=JSON.parse_string(FileAccess.get_file_as_string("res://vendor/algumacoisaqq/Humans/Data/human_rig.json"))
	var weights={}
	for build in config.builds:
		if build.tag==build_tag:
			for key in build.keys:
				weights[key.key]=key.w
	var deltas={}
	for key in rig.keys:
		if not weights.has(key.key):
			continue
		for entry in key.bones:
			var v=Vector3(entry.d[0],entry.d[1],entry.d[2])*weights[key.key]
			deltas[entry.bone]=deltas.get(entry.bone,Vector3.ZERO)+v
	for i in skeleton.get_bone_count():
		var name=skeleton.get_bone_name(i)
		var parent=skeleton.get_bone_parent(i)
		var delta=deltas.get(name,Vector3.ZERO)
		if parent>=0:
			delta-=deltas.get(skeleton.get_bone_name(parent),Vector3.ZERO)
		offsets.append(skeleton.get_bone_global_rest(parent).basis.inverse()*delta if parent>=0 else delta)
	if build_tag=="MUndead":cached_offsets=offsets

func advance_idle(dt):
	for i in skeleton.get_bone_count():
		skeleton.set_bone_pose_position(i,rest_positions[i])
		skeleton.set_bone_pose_rotation(i,rest_rotations[i])
	player.advance(dt)
	for i in skeleton.get_bone_count():
		skeleton.set_bone_pose_position(i,skeleton.get_bone_pose_position(i)+offsets[i])

func animate_motion(distance,dt,_flying=false,stunned=false,dazed=false):
	if dt<=0 or stunned:
		return
	pose_time+=dt
	attack_time+=dt/(3.0 if dazed else 1.0)
	ability_time+=dt
	advance_idle(dt)
	motion.update(distance,dt)
func play_attack(kind):
	attack_kind=kind
	attack_time=0
func play_ability(kind):
	ability_kind=kind
	ability_time=0
