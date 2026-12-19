extends "res://unit_motion.gd"

const MODEL = preload("res://models/BS_Skeleton.glb")
const FRAME = 1.0 / 30.0 # Blender actions begin at frame one
const STRIDE = 0.74
var player: AnimationPlayer
var rig: Skeleton3D
var marker: MeshInstance3D
var clip := ""
var fallen := false
var death_time := 0.0
var windup_rate := 1.0

func mount():
	var visual = MODEL.instantiate()
	add_child(visual)
	player = visual.find_children("*","AnimationPlayer",true,false)[0]
	rig = visual.find_children("*","Skeleton3D",true,false)[0]
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	set_meta("unit_id","bones")
	sample_clip("Idle",0.0)

func sample_clip(next: String, seconds: float):
	if next != clip:
		rig.reset_bone_poses()
		player.play(next)
		clip = next
	player.seek(minf(seconds + FRAME,player.current_animation_length),true)
	player.advance(0.0)

func set_fallen(dead: bool):
	if dead == fallen:return
	fallen = dead
	death_time = 0.0
	marker.visible = not dead
	scale = get_meta("base_scale",Vector3.ONE)
	attack_time = 10.0
	moving_distance = 0.0
	walking = 0.0
	visible = true
	sample_clip("Collapse" if dead else "Idle",0.0)

func advance_collapse(dt: float):
	if not fallen or not visible or dt<=0:return
	death_time += dt
	if death_time<1.46:
		sample_clip("Collapse",death_time)
	elif death_time>2.5:
		visible=false

func animate_motion(distance,dt,_flying=false,stunned=false,_dazed=false):
	if dt<=0 or fallen or stunned:return
	pose_time+=dt
	ability_time+=dt
	if ability_kind in ["summon","revive"]:
		scale=get_meta("base_scale",Vector3.ONE)*lerpf(0.45,1.0,smoothstep(0,0.45,ability_time))
	moving_distance+=distance
	walking=lerpf(walking,1.0 if distance>0.00001 else 0.0,1.0-exp(-14*dt))
	if attack_time<0.58:
		# The original clip reaches contact at 54%. Match the game's 0.18 s windup.
		attack_time+=dt*(windup_rate if attack_time<0.18 else 1.0)
		var seconds=0.432*minf(attack_time/0.18,1.0)+0.368*clampf((attack_time-0.18)/0.4,0,1)
		sample_clip("Attack",seconds)
	elif distance>0.00001:
		sample_clip("Walk",fposmod(moving_distance/STRIDE,1.0))
	else:
		sample_clip("Idle",fposmod(pose_time,2.0))
