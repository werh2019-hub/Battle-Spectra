extends "res://unit_motion.gd"

const MODEL = preload("res://models/skeleton.scn")
const FRAME = 1.0 / 30.0 # Blender actions begin at frame one
const COLLAPSE_DURATION := 1.40
const RISE_DURATION := 0.55
const STRIDE = 0.74
var player: AnimationPlayer
var rig: Skeleton3D
var marker: MeshInstance3D
var clip := ""
var fallen := false
var death_time := 0.0
var rise_from := 0.0
var rise_time := 0.0
var fall_start: Array[Transform3D] = []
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

# Blend from the actual strike or stride. Never snap upright on a fatal hit.
func collapse_pose(seconds: float):
	sample_clip("Collapse", seconds)
	if seconds < 0.14:
		var weight := smoothstep(0, 0.14, seconds)
		for i in fall_start.size():
			rig.set_bone_pose(i, fall_start[i].interpolate_with(rig.get_bone_pose(i), weight))

func set_fallen(dead: bool):
	if dead == fallen:return
	fallen = dead
	rise_from = 0.0 if dead else death_time
	rise_time = 0.0
	death_time = 0.0
	marker.visible = not dead
	scale = get_meta("base_scale", Vector3.ONE)
	attack_time = 10.0
	moving_distance = 0.0
	walking = 0.0
	ability_kind = ""
	if dead:
		fall_start.clear()
		for i in rig.get_bone_count():fall_start.append(rig.get_bone_pose(i))
		collapse_pose(0.0)
	elif rise_from == 0.0:
		sample_clip("Idle", 0.0)

func advance_collapse(dt: float):
	if not fallen or death_time >= COLLAPSE_DURATION or dt <= 0:return
	death_time = minf(COLLAPSE_DURATION, death_time + dt)
	collapse_pose(death_time)
	if death_time >= 0.14:fall_start.clear()

func play_ability(kind):
	if kind in ["summon", "summon_undead"]:
		super.play_ability(kind)

func animate_motion(distance,dt,_flying=false,stunned=false,_dazed=false):
	if dt<=0 or fallen or stunned:return
	pose_time+=dt
	ability_time+=dt
	# Retrace only the part of the fall that actually played. Combat can
	# interrupt the recovery immediately, with no change to attack timing.
	if rise_from > 0:
		rise_time += dt
		var duration := RISE_DURATION * rise_from / COLLAPSE_DURATION
		if rise_time < duration and attack_time >= 0.58:
			collapse_pose(rise_from * (1.0 - smoothstep(0, duration, rise_time)))
			return
		rise_from = 0.0
		fall_start.clear()
	if ability_kind in ["summon", "summon_undead"]:
		scale=get_meta("base_scale",Vector3.ONE)*lerpf(0.45,1.0,smoothstep(0,0.45,ability_time))
		if ability_time >= 0.45:ability_kind = ""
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
