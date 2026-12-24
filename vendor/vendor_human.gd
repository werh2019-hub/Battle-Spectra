extends "res://vendor/vendor_skeleton.gd"
# Original Algumacoisaqq body and fitted LOD0 plate pieces on one animated rig.
const HUMAN=preload("res://vendor/algumacoisaqq/Humans/Models/Human_Body.fbx")
const PLATE=preload("res://vendor/algumacoisaqq/Humans/Models/Human_Cloth_Plate.fbx")
const Builder=preload("res://lowpoly.gd")
var human_id="footman"

func build():
	body=Node3D.new()
	body.name="Body"
	add_child(body)
	source_model=HUMAN.instantiate()
	body.add_child(source_model)
	skeleton=source_model.get_node("HumanRig/Skeleton3D")
	var config=JSON.parse_string(FileAccess.get_file_as_string("res://vendor/algumacoisaqq/Humans/Data/human_face_config.json"))
	var shape_weights={}
	for build_info in config.builds:
		if build_info.tag=="MSlim":
			for key in build_info.keys:shape_weights[key.key]=key.w
	for node in source_model.find_children("*","MeshInstance3D",true,false):
		if str(node.name) not in ["Body","Head"]:node.free()
		else:
			for shape in node.mesh.get_blend_shape_count():
				var shape_name=str(node.mesh.get_blend_shape_name(shape))
				node.set_blend_shape_value(shape,shape_weights.get(shape_name,0.0))
			if node.name=="Body":source_mesh=node
			var skin=StandardMaterial3D.new()
			skin.albedo_color=Color("bd916e")
			skin.roughness=0.85
			node.material_override=skin
	var armor=PLATE.instantiate()
	source_model.add_child(armor)
	for node in armor.find_children("*","MeshInstance3D",true,false):
		if not str(node.name).ends_with("_MSlim"):
			node.free()
			continue
		node.skeleton=node.get_path_to(skeleton)
		var material=StandardMaterial3D.new()
		material.albedo_color=Color("2a4d81" if "Doublet" in str(node.name) else "9faab5")
		material.metallic=0.0 if "Doublet" in str(node.name) else 0.65
		material.roughness=0.65 if "Doublet" in str(node.name) else 0.4
		node.material_override=material
	# Reuse the author's Idle clip with the same rig paths.
	var idle_scene=IDLE_SOURCE.instantiate()
	var idle=idle_scene.get_node("AnimationPlayer").get_animation("Faces").duplicate(true)
	idle.loop_mode=Animation.LOOP_LINEAR
	for i in range(idle.get_track_count()-1,-1,-1):
		var path=idle.track_get_path(i)
		if path.get_subname_count()>0 and skeleton.find_bone(str(path.get_subname(0)))<0:idle.remove_track(i)
	idle_scene.free()
	player=AnimationPlayer.new()
	source_model.add_child(player)
	player.root_node=NodePath("..")
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var library=AnimationLibrary.new()
	library.add_animation("Idle",idle)
	player.add_animation_library("",library)
	for i in skeleton.get_bone_count():
		rest_positions.append(skeleton.get_bone_rest(i).origin)
		rest_rotations.append(skeleton.get_bone_pose_rotation(i))
	prepare_build_offsets("MSlim")
	player.play("Idle")
	advance_idle(0)
	var bounds=AABB()
	var first=true
	var original=source_mesh
	for node in source_model.find_children("*","MeshInstance3D",true,false):
		source_mesh=node
		var part_bounds=skinned_bounds()
		bounds=part_bounds if first else bounds.merge(part_bounds)
		first=false
	source_mesh=original
	var factor=1.85/bounds.size.y
	source_model.scale*=factor
	body.position.y=-bounds.position.y*factor
	attach_equipment("hand_r",false)
	attach_equipment("hand_l",true)
	set_meta("health_height",2.05)
	set_meta("unit_id",human_id)
	set_meta("vendor","Algumacoisaqq / Daniel Gruginski")
	set_meta("visual_style","original_author_human")
	set_meta("base_scale",scale)
	motion=RigMotion.new(self)

func attach_equipment(bone_name,is_shield):
	var attachment=BoneAttachment3D.new()
	skeleton.add_child(attachment)
	attachment.bone_name=bone_name
	var holder=Node3D.new()
	attachment.add_child(holder)
	# Author rig hand axes: equipment is oriented in character space at rest.
	holder.basis=(global_basis.inverse()*attachment.global_basis).inverse().orthonormalized()
	holder.scale=Vector3.ONE/source_model.scale.y
	var b=Builder.new()
	if is_shield:
		b.bevel(Vector3(0,0,0.12),Vector3(0.52,0.72,0.12),"c8ae70",0.2)
		b.bevel(Vector3(0,0,0.19),Vector3(0.43,0.62,0.035),"244b7d",0.2)
		b.box(Vector3(0,0,0.22),Vector3(0.055,0.4,0.025),"e5ca86")
		b.box(Vector3(0,0.06,0.22),Vector3(0.26,0.05,0.025),"e5ca86")
	else:
		b.tube(Vector3(0,-0.15,0),Vector3(0,0.08,0),0.03,0.03,"644732")
		b.box(Vector3(0,0.09,0),Vector3(0.29,0.045,0.07),"c8ae70")
		b.box(Vector3(0,0.46,0),Vector3(0.085,0.7,0.035),"cad5df")
		b.tri(Vector3(-0.042,0.81,0.018),Vector3(0,0.96,0.018),Vector3(0.042,0.81,0.018),"eef0e9")
	b.finish(holder)
