extends Node3D
const Units=preload("res://lowpoly_units.gd")
# Poses use traveled distance, so feet do not run while the model is stationary.
var gait=0.0
var walking=0.0
var attack_time=10.0
var attack_kind="slash"
var pose_time=0.0
var moving_distance=0.0
var ability_kind=""
var ability_time=10.0

func play_ability(kind):
	if kind in ["rot","plague","heal","split"]:
		return
	ability_kind=kind
	ability_time=0.0

func play_attack(kind):
	attack_time=0.0
	attack_kind=kind

func leg_pose(node,phase,amount,dt):
	if node==null:
		return
	var angle=fposmod(phase,TAU)
	var forward=0.0
	var lift=0.0
	if angle<PI:
		forward=lerpf(0.18,-0.18,angle/PI)
	else:
		var t=(angle-PI)/PI
		forward=lerpf(-0.18,0.18,t)
		lift=sin(t*PI)*0.13
	forward*=amount
	lift*=amount
	var down=0.73-lift
	var length=clampf(Vector2(down,forward).length(),0.05,0.7599)
	var knee=acos(clampf((length*length-2*0.38*0.38)/(2*0.38*0.38),-1,1))
	var hip=atan2(-forward,down)-atan2(0.38*sin(knee),0.38+0.38*cos(knee))
	var blend=1-exp(-22*dt)
	node.rotation.x=lerpf(node.rotation.x,hip,blend)
	node.get_node("Shin").rotation.x=lerpf(node.get_node("Shin").rotation.x,knee,blend)

func animate_motion(distance,dt,flying=false,stunned=false,dazed=false):
	if dt<=0 or stunned:
		return
	dt=minf(dt,0.1)
	pose_time+=dt
	attack_time+=dt/(3.0 if dazed else 1.0)
	ability_time+=dt
	var moving=distance>0.00001 and not stunned
	moving_distance+=distance
	gait+=distance/0.72*TAU
	walking=lerpf(walking,1.0 if moving else 0.0,1-exp(-14*dt))
	var style=get_meta("motion_style","humanoid")
	var id=get_meta("unit_id","bones")
	var body=get_node_or_null("Body")
	if body==null:
		return
	var cycle=sin(gait)
	body.scale=Vector3.ONE
	scale=get_meta("base_scale",Vector3.ONE)
	body.position.y=0.0
	body.rotation=Vector3.ZERO
	var attack=0.0
	var windup=0.0
	if attack_time<0.18:
		windup=smoothstep(0.0,0.18,attack_time)
	elif attack_time<0.34:
		windup=1.0-smoothstep(0.18,0.34,attack_time)
		attack=sin((attack_time-0.18)/0.16*PI*0.5)
	elif attack_time<0.66:
		attack=1.0-smoothstep(0.34,0.66,attack_time)
	if stunned:
		attack=0.0
		windup=0.0
	if style=="humanoid":
		leg_pose(get_node_or_null("LeftLeg"),gait,walking,dt)
		leg_pose(get_node_or_null("RightLeg"),gait+PI,walking,dt)
		body.rotation.z=cycle*0.025*walking
		body.rotation.y=cycle*0.035*walking + (0.12*windup-0.14*attack if attack_kind=="slash" else 0)
		body.position.y=(1-cos(gait*2))*0.009*walking+sin(pose_time*2.0)*0.007*(1-walking)
		body.rotation.x=0.11 if id in ["zombie","plague"] else 0.02*walking
		body.rotation.x+=attack*0.07
	elif style=="spirit":
		body.position.y=0.04*sin(pose_time*2.0)
		body.rotation.x=-0.08*windup+0.12*attack
	elif style in ["beast","spider"]:
		for i in (8 if style=="spider" else 4):
			var limb=get_node_or_null("Limb"+str(i))
			if limb:
				var phase=gait+(PI if i in [1,2,4,7] else 0)
				limb.rotation.x=sin(phase)*0.42*walking
				limb.position=limb.get_meta("rest")+Vector3(0,maxf(0,sin(phase))*0.06*walking,0)
		body.rotation.x=-0.13*windup+0.22*attack
		body.position.y=0.015*sin(gait*2)*walking
	elif style=="winged":
		for i in 2:
			var leg=get_node_or_null("Limb"+str(i))
			if leg:
				leg.rotation.x=lerpf(leg.rotation.x,0.35 if flying else sin(gait+i*PI)*0.4*walking,1-exp(-14*dt))
		for side in [-1,1]:
			var wing=body.get_node_or_null("LeftWing" if side<0 else "RightWing")
			if wing:
				wing.rotation.z=side*sin(pose_time*5.5)*(0.40 if flying else 0.10)
		body.rotation.x=-0.08*windup+0.14*attack
	elif style=="slime":
		var squash=sin(gait*1.7)*0.08*walking
		body.scale=Vector3(1-squash*0.5,1+squash,1-squash*0.5)
		body.rotation.x=-0.10*windup+0.16*attack
	var right=body.get_node_or_null("RightArm")
	var left=body.get_node_or_null("LeftArm")
	if right and left:
		Units.pose_arm(right,right.get_meta("rest_hand"))
		Units.pose_arm(left,left.get_meta("rest_hand"))
		var shamble=id in ["zombie","plague"]
		var rest=-0.65 if shamble else 0.0
		right.rotation.x=rest-cycle*0.30*walking
		left.rotation.x=rest+cycle*0.30*walking
		right.rotation.z=-0.06
		left.rotation.z=0.06
		if id=="archer" or id in Units.Elves.BOWS:
			left.rotation=Vector3.ZERO
			right.rotation=Vector3.ZERO
			Units.pose_arm(left,Vector3(-0.19,1.12,0.42)-left.position)
			Units.pose_arm(right,Vector3(-0.13,1.13,0.24-0.18*windup)-right.position)
			var bow=left.get_node("Hand/WeaponArm")
			bow.rotation=Vector3.ZERO
			var middle=Vector3(0,0,-0.18-0.18*windup)
			for pair in [["StringUpper",Vector3(0,0.58,-0.18)],["StringLower",Vector3(0,-0.58,-0.18)]]:
				var thread=bow.get_node(pair[0])
				var delta=middle-pair[1]
				thread.position=(middle+pair[1])*0.5
				thread.basis=Basis(Quaternion(Vector3.UP,delta.normalized()))*Basis.from_scale(Vector3(1,delta.length(),1))
			bow.get_node("NockedArrow").visible=attack_time<0.18 or attack_time>0.72
			bow.get_node("NockedArrow").position.z=-0.18*windup
		elif id in ["crossbowman","heavy_crossbowman"]:
			left.rotation=Vector3.ZERO
			right.rotation=Vector3.ZERO
			Units.pose_arm(left,Vector3(-0.08,1.08,0.42-attack*0.055)-left.position)
			Units.pose_arm(right,Vector3(0.05,1.04,0.14-attack*0.055)-right.position)
		elif id in ["spearman","shield_spearman","standard_bearer","halberdier","forest_guard"]:
			right.rotation=Vector3(-0.3-attack*0.7,0,0)
		elif attack_kind=="magic":
			right.rotation=Vector3(-0.10,0,0)
			left.rotation=Vector3.ZERO
			var reach=clampf(windup+attack,0,1)
			Units.pose_arm(left,left.get_meta("rest_hand").lerp(Vector3(-0.16,1.18,0.46)-left.position,reach))
		elif shamble or style=="spirit":
			right.rotation.x+=0.35*windup-0.65*attack
			left.rotation.x+=0.25*windup-0.40*attack
		else:
			right.rotation.x+=-1.6*windup+0.65*attack
			right.rotation.z+=-0.25*windup+0.15*attack
			left.rotation.x-=0.20*windup
		if attack_kind!="arrow" or attack_time>=0.66:
			right.rotation.y=0
			left.rotation.y=0
		var weapon=right.get_node_or_null("Hand/WeaponArm")
		if weapon:
			weapon.rotation.x=-right.rotation.x if id in Units.Elves.CASTERS or id in ["mage","undead","wood","necromancer","lich"] else 0.0

	# Special casts have their own poses, independent of ordinary attacks.
	if ability_kind=="cast_summon" and ability_time<2.0 and not stunned:
		var raising=smoothstep(0.0,0.3,ability_time)*(1.0-smoothstep(1.7,2.0,ability_time))
		if left:
			left.rotation.x=-1.1*raising
		if right:
			right.rotation.x=-0.65*raising
	if ability_time<0.9 and not stunned:
		var strength=sin(clampf(ability_time/0.9,0,1)*PI)
		if ability_kind in ["summon","revive"]:
			scale=get_meta("base_scale",Vector3.ONE)*lerpf(0.45,1.0,smoothstep(0,0.45,ability_time))
		elif ability_kind=="scream":
			body.rotation.x-=0.18*strength
			if right and left:
				right.rotation.x=-1.8*strength
				left.rotation.x=-1.8*strength
				right.rotation.z=-0.3*strength
				left.rotation.z=0.3*strength
		elif ability_kind in ["roar","howl"]:
			body.rotation.x-=0.22*strength
		elif ability_kind in ["curse","possess","nature","web_shot","fire","lightning","water_ball"]:
			body.rotation.x-=0.12*strength
			if left:
				left.rotation.x=-1.2*strength
		elif ability_kind=="rage":
			body.scale=Vector3.ONE*(1.0+0.035*strength)


func animate_charge(state,left):
	var body=get_node("Body")
	if state==1:
		var t=1-clampf(left/0.3,0,1)
		body.rotation.x=0.18*t
		body.position.y=-0.08*t
	elif state==2:
		body.rotation.x=0.13
		body.position.y=absf(sin(pose_time*19))*0.035
		for i in 4:
			var leg=get_node_or_null("Limb"+str(i))
			if leg:
				leg.rotation.x=sin(pose_time*19+(PI if i in [0,2] else 0))*0.65
