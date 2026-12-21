extends Node3D
const AbilityFX=preload("res://ability_fx.gd")
const BonesMotion=preload("res://models/bones_motion.gd")
const MilitiaMotion=preload("res://models/militia_motion.gd")
const FactionMotion=preload("res://models/faction_motion.gd")
const SkeletonKit=preload("res://models/skeleton_kit.gd")
const Humans=preload("res://models/human_units.gd")
const ElfScout=preload("res://models/elf_scout.gd")
const UnitMotion=preload("res://unit_motion.gd")
const LowpolyWorld=preload("res://lowpoly_world.gd")
const LowpolyUnits=preload("res://lowpoly_units.gd")
const LowpolyBuilder=preload("res://lowpoly.gd")
# All temporary models are made from meshes with flat faces.
const BATTLE_ANGLE=19.0
const DEPLOY_ANGLE=20.0
var camera = Camera3D.new()
var pieces = Node3D.new()
var landscape = Node3D.new()
var swamp:Node3D
const SurvivalArt=preload("res://survival_art.gd")
var mats = {}
var tiles = []
var deployed_models={}
var order_marker:MeshInstance3D
var models = []
var rng = RandomNumberGenerator.new()
var effects = []
var last_event = 0
var scene_time = 0.0
var sun:DirectionalLight3D
var quality_fx=1
var playback_speed = 0.75:
	set(value):
		if playback_speed==value:return
		playback_speed=value
		ability_fx.speed=value
		for model in models:
			if is_instance_valid(model) and model.has_meta("fall"):
				model.get_meta("fall").set_speed_scale(value)
var ability_fx=AbilityFX.new()
var follow_battle=false
var showcase=[]
var view_center=Vector3(0,0.9,0)
var view_size=18.8
var target_center=Vector3(0,0.9,0)

func _ready():
	add_child(ability_fx)
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	add_child(pieces)
	var light = DirectionalLight3D.new()
	add_child(light)
	sun=light
	light.rotation_degrees = Vector3(-54,-35,0)
	light.light_energy = 0.84
	light.shadow_opacity=0.62
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 72.0
	light.shadow_bias = 0.01
	light.shadow_normal_bias=1.0
	light.directional_shadow_blend_splits=true
	light.light_color = Color("fff3db")
	var rim=DirectionalLight3D.new()
	add_child(rim)
	rim.rotation_degrees=Vector3(-26,140,0)
	rim.light_color=Color("a7c7e0")
	rim.light_energy=0.18
	rim.shadow_enabled=false
	var env = Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b0c7ed")
	env.ambient_light_energy = 0.33
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("84999c")
	camera.environment = env
	add_child(landscape)
	LowpolyWorld.build(landscape)

const DEPLOY_CENTER = Vector3(0,0,4.7)
const DEPLOY_SIZE = 8.8
const MIN_ZOOM = 0.25
const MAX_ZOOM = 1.5
var field_bounds := Vector2(5,20)
var manual_camera = false
var camera_center: Vector3
var camera_goal_size: float

func reset_camera(in_battle: bool):
	manual_camera = false
	follow_battle = in_battle
	view_center = target_center if in_battle else DEPLOY_CENTER
	var initial_size = view_size if in_battle else DEPLOY_SIZE
	focus(view_center,initial_size,BATTLE_ANGLE if in_battle else DEPLOY_ANGLE)

func take_camera_control():
	if manual_camera:
		return
	manual_camera = true
	follow_battle = false
	camera_goal_size = camera.size

func zoom_camera(factor: float, in_battle: bool):
	take_camera_control()
	var initial_size = view_size if in_battle else DEPLOY_SIZE
	camera_goal_size = clampf(camera_goal_size * factor, initial_size * MIN_ZOOM, initial_size * MAX_ZOOM)

func pan_camera(delta: Vector2, in_battle: bool):
	take_camera_control()
	var scale_factor = camera.size / camera.get_viewport().get_visible_rect().size.y
	var angle = BATTLE_ANGLE if in_battle else DEPLOY_ANGLE
	var next = camera_center + Vector3(-delta.x,0,-delta.y / sin(deg_to_rad(angle))) * scale_factor
	next.x = clampf(next.x,-field_bounds.x,field_bounds.x)
	next.z = clampf(next.z,-field_bounds.y,field_bounds.y)
	focus(next,camera.size,angle)

func smooth_camera(dt: float, in_battle: bool):
	if not manual_camera or is_equal_approx(camera.size,camera_goal_size):
		return
	var size = lerpf(camera.size,camera_goal_size,1.0-exp(-16.0*dt))
	if absf(size-camera_goal_size)<0.001:
		size = camera_goal_size
	focus(camera_center,size,BATTLE_ANGLE if in_battle else DEPLOY_ANGLE)

func focus(center:Vector3, height:float, angle:float):
	camera_center = center
	camera.size = height
	camera.rotation_degrees = Vector3(-angle,0,0)
	camera.position = center + camera.basis.z*(42 if follow_battle else 26)

func material_for(color):
	if not mats.has(color):
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(color)
		mat.roughness = 1.0
		mats[color] = mat
	return mats[color]

func mesh(parent, shape, at, color):
	var obj = MeshInstance3D.new()
	obj.mesh = shape
	obj.material_override = material_for(color)
	parent.add_child(obj)
	obj.position = at
	return obj

func box(parent,x,y,z,w,h,d,color):
	var shape = BoxMesh.new()
	shape.size = Vector3(w,h,d)
	return mesh(parent,shape,Vector3(x,y,z),color)

func cone(parent,x,y,z,b,t,h,color,sides=7):
	var shape = CylinderMesh.new()
	shape.radial_segments = maxi(sides,16)
	shape.rings = 0
	shape.height = h
	shape.bottom_radius = b
	shape.top_radius = t
	return mesh(parent,shape,Vector3(x,y,z),color)

func set_location(game):
	var wet=game.survival!=null and game.survival.location(game.wave).theme=="swamp"
	if wet and swamp==null:
		swamp=Node3D.new()
		add_child(swamp)
		SurvivalArt.build_swamp(swamp)
	if swamp!=null:swamp.visible=wet
	landscape.visible=not wet

func clear():
	order_marker=null
	if swamp!=null:swamp.visible=false
	landscape.visible=true
	showcase.clear()
	follow_battle=false
	ability_fx.reset()
	for e in effects:
		e.node.queue_free()
	effects.clear()
	last_event = 0
	for child in pieces.get_children():
		child.queue_free()
	tiles.clear()
	deployed_models.clear()
	models.clear()

func figure(id,pos,side=0):
	var model
	if Humans.KITS.has(id):
		model=Humans.create(id)
	elif id=="elf_scout":
		model=Humans.PEASANT.instantiate()
		model.set_script(ElfScout)
		model.equip()
	elif FactionMotion.supports(id):
		model=Humans.PEASANT.instantiate()
		model.set_script(FactionMotion)
		model.outfit(id)
	elif id in SkeletonKit.UNITS:
		model=SkeletonKit.new()
	else:
		model=Node3D.new()
		model.set_script(BonesMotion if id=="bones" else UnitMotion)
	pieces.add_child(model)
	model.position=Vector3(pos.x,0.055,pos.y)
	model.set_meta("visual_style","low_poly")
	if model is SkeletonKit:
		model.mount_kit(id)
	elif id=="bones":
		model.mount()
	elif id in ["slime","tiny","boar","wolf","pup","bear","cub","spider","dragon","harpy"]:
		LowpolyUnits.creature(model,id)
	elif not model is MilitiaMotion:
		LowpolyUnits.build(model,id)
	var marker=LowpolyBuilder.new()
	marker.ring(Vector3(0,0.006,0),0.42,"b85b4b" if side else "67aaa7")
	var ring=marker.finish(model)
	if model is BonesMotion or model is MilitiaMotion:model.marker=ring
	var heights={"commander":2.35,"knight":2.35,"paladin":2.2,"slime":0.7,"tiny":0.7,"wolf":1.2,"boar":1.4,"pup":1.2,"bear":1.25,"cub":1.25,"spider":0.8,"dragon":1.55,"harpy":1.55}
	model.set_meta("base_scale",model.scale)
	model.set_meta("health_height",heights.get(id,2.1)*model.scale.y+0.16)
	model.animate_motion(0,0)
	return model

func lineup():
	clear()
	focus(Vector3(0,0.7,0),6.2,21)
	for i in 3:
		var x = [-0.26,1.98,4.12][i]
		var z = [0.0,1.0,-0.15][i]
		cone(pieces,x,0.08,z,1.15,1.08,0.32,"38494d",8)
		cone(pieces,x,0.25,z,1.08,1.08,0.08,"d5a555",8)
		cone(pieces,x,0.33,z,1.08,1.04,0.12,"667a74",8)
		var m = figure(["farmer","orc","bones"][i],Vector2(x,z))
		m.position.y = 0.41
		m.scale *= 1.65
		m.rotation.y = [0.53,0.32,-0.54][i]

func menu_scene():
	clear()
	landscape.visible=false
	focus(Vector3(0,1.9,0),6.2,15)
	var decor=LowpolyBuilder.new()
	decor.box(Vector3(0,-0.16,0),Vector3(26,0.25,22),"202938")
	decor.box(Vector3(0,3,-3),Vector3(26,6,0.4),"172131")
	for x in range(-9,10,2):
		decor.box(Vector3(x,2.4,-2.65),Vector3(0.38,4.8,0.55),"344154")
		decor.box(Vector3(x,4.8,-2.65),Vector3(0.64,0.18,0.7),"a58a58")
	for x in range(-8,9):
		decor.box(Vector3(x,0,-0.1),Vector3(0.018,0.013,10),"49515c")
	for z in range(-3,6):
		decor.box(Vector3(0,0,z),Vector3(20,0.013,0.018),"49515c")
	for i in 3:
		var x=[0.28,2.07,3.86][i]
		var z=[-0.2,0.85,-0.2][i]
		var tint=["387ab4","369177","8461b3"][i]
		decor.tube(Vector3(x,0,z),Vector3(x,0.16,z),0.86,0.82,"354158",20)
		decor.ring(Vector3(x,0.17,z),0.81,tint)
		decor.tube(Vector3(x-0.64,0,-1.55),Vector3(x-0.64,3.82,-1.55),0.022,0.022,"8797ae",12)
		decor.drape(Vector3(x-0.62,3.77,-1.53),Vector3(x+0.6,3.77,-1.53),Vector3(x+0.6,1.45,-1.53),Vector3(x-0.62,1.65,-1.53),Vector3(0,0,0.22),tint)
		var m=figure(["footman","elf_scout","bones"][i],Vector2(x,z))
		m.position.y=0.20
		m.scale*=1.62 if i==1 else 1.42
		m.rotation.y=[0.20,-0.2,-0.42][i]
		showcase.append(m)

	decor.finish(pieces)

func unit_figure(data,pos,side=0):
	var model=figure(data.get("model",data.id),pos,side)
	if data.has("model"):
		SurvivalArt.monster_details(model,data.id)
		model.scale=model.get_meta("base_scale",model.scale)
	model.set_meta("unit_id",data.id)
	return model

func figure_bounds(model,space=Transform3D.IDENTITY):
	var bounds=AABB()
	var first=true
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		var box=space*mesh.global_transform*mesh.get_aabb()
		bounds=box if first else bounds.merge(box)
		first=false
	return bounds

func duel_preview(left,right,db={}):
	clear()
	focus(Vector3(0,0.25,0),7.45,22)
	for side in 2:
		var x=-1.69 if side==0 else 1.69
		var pedestal=LowpolyBuilder.new()
		pedestal.tube(Vector3(x,0.03,0),Vector3(x,0.14,0),0.70,0.66,"586168",10)
		pedestal.ring(Vector3(x,0.15,0),0.66,"84bab7" if side==0 else "c98573")
		pedestal.finish(pieces)
		var id=left if side==0 else right
		var data=db.get(id,{"id":id})
		var m=unit_figure(data,Vector2(x,0),side)
		m.position.y=0.18
		m.rotation.y=0.40 if side==0 else -0.40
		# Fit only the preview to the space above the orders, including tall weapons.
		var frame=Transform3D(camera.basis,m.global_position).affine_inverse()
		var bounds=figure_bounds(m,frame)
		var half_width=maxf(absf(bounds.position.x),absf(bounds.end.x))
		m.scale*=minf(1.0,minf(1.57/maxf(0.01,bounds.end.y),1.48/maxf(0.01,half_width)))
		m.set_meta("base_scale",m.scale)
		showcase.append(m)

func deploy(game,selected,preserve_camera=false):
	field_bounds = game.FIELD_MAX
	# Preserve meshes when switching tabs or adjusting orders on a full board.
	if tiles.is_empty():clear()
	set_location(game)
	if not preserve_camera:reset_camera(false)
	for i in game.board.size():
		var p=game.cell_pos(i)
		var tint="3f9792" if i==selected else ["527a69","628775"][(i+i/8)%2]
		if i==tiles.size():tiles.append(box(pieces,p.x,-0.03,p.y,1.19,0.12,1.19,tint))
		else:tiles[i].material_override=material_for(tint)
		var id=game.board[i].id if game.board[i] else ""
		var existing=deployed_models.get(i)
		if existing!=null:
			if existing.id==id:continue
			existing.node.hide()
			existing.node.queue_free()
			deployed_models.erase(i)
		if not id.is_empty():
			var model=figure(id,p)
			model.rotation.y=-0.5
			deployed_models[i]={"id":id,"node":model}
	if selected>=0 and game.board[selected]!=null:
		show_order(game.cell_pos(selected),game.get_movement_tactic(game.board[selected]))
	elif is_instance_valid(order_marker):
		order_marker.hide()
		order_marker.queue_free()
		order_marker=null

func show_order(position_on_board,tactic):
	if is_instance_valid(order_marker):
		order_marker.hide()
		order_marker.queue_free()
	var builder=LowpolyBuilder.new()
	var base=Vector3(position_on_board.x,0.08,position_on_board.y)
	var color="a1ebff"
	if tactic=="hold":
		builder.ring(base,0.55,color)
	elif tactic=="kite":
		builder.ring(base,0.55,color)
		for height in [0.83,1.08]:
			order_segment(builder,base+Vector3(-0.25,0,-height),base+Vector3(0.25,0,-height),color)
	else:
		var lateral=0.0
		if tactic=="flank_left":lateral=-1.05
		if tactic=="flank_right":lateral=1.05
		var curve=Curve3D.new()
		curve.add_point(base+Vector3(0,0,-0.5),Vector3.ZERO,Vector3(lateral*0.55,0,-0.36))
		curve.add_point(base+Vector3(lateral,0,-1.85),Vector3(0,0,0.66))
		for distance in range(0,int(curve.get_baked_length()*100)-12,23):
			order_segment(builder,curve.sample_baked(distance/100.0),curve.sample_baked((distance+12)/100.0),color)
		var tip=curve.sample_baked(curve.get_baked_length())
		var back=(curve.sample_baked(curve.get_baked_length()-0.25)-tip).normalized()
		for angle in [-0.55,0.55]:
			order_segment(builder,tip,tip+back.rotated(Vector3.UP,angle)*0.28,color)
	order_marker=builder.finish(pieces)
	order_marker.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED

func order_segment(builder,from,to,color):
	var width=Vector3.UP.cross(to-from).normalized()*0.03
	builder.quad(from+width,to+width,to-width,from-width,color)


func battle_view():
	clear()
	view_center=Vector3(0,0.9,0)
	view_size=18.8
	target_center=view_center
	reset_camera(true)

func update_fight(game):
	field_bounds = game.FIELD_MAX
	var low=Vector2(INF,INF)
	var high=Vector2(-INF,-INF)
	for a in game.actors:
		if a.hp>0:
			low=low.min(a.pos)
			high=high.max(a.pos)
	if low.x<INF:
		target_center=Vector3(clampf((low.x+high.x)*0.5,-1.5,1.5),0.9,(low.y+high.y)*0.5)
		# Fit the starting ranks once. Track movement without zooming as armies close.
		var first_frame=models.is_empty() and follow_battle
		if first_frame:
			var depth=(high.y-low.y)*sin(deg_to_rad(BATTLE_ANGLE))
			var width=(high.x-low.x)/camera.get_viewport().get_visible_rect().size.aspect()
			view_size=maxf(10.0,maxf(width+2.8,(depth+3.4)/0.68))
		# Center the formation in the visible area between y=84 and y=590.
		target_center.z+=view_size*(23.0/720.0)/sin(deg_to_rad(BATTLE_ANGLE))
		if first_frame:
			view_center=target_center
			focus(view_center,view_size,BATTLE_ANGLE)
	while models.size() < game.actors.size():
		var a = game.actors[models.size()]
		var model=unit_figure(a.d,a.pos,a.side)
		if model is MilitiaMotion:model.position.y=MilitiaMotion.GROUND_HEIGHT
		models.append(model)
		models[-1].rotation.y=PI if a.side==0 else 0.0
	ability_fx.consume(game,models)
	for event in game.visual_events:
		if event.seq > last_event:
			var actor_index=event.get("actor",-1)
			if actor_index>=0 and actor_index<models.size():
				models[actor_index].play_attack(event.kind)
			launch_effect(event)
			last_event = event.seq
	for i in models.size():
		var a = game.actors[i]
		var m = models[i]
		ability_fx.update_unit(m,a)
		if m is BonesMotion or m is MilitiaMotion:
			m.set_fallen(a.hp<=0)
			if a.hp<=0:continue
			m.windup_rate=game.attack_speed_factor(a)
		if a.d.has("lifesteal") and not m is MilitiaMotion:
			if a.hp<=0:
				if not m.has_meta("fall"):
					var fall=m.create_tween().set_speed_scale(playback_speed)
					m.set_meta("fall",fall)
					fall.tween_property(m,"rotation:x",-PI*0.48,0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
					fall.tween_callback(m.hide)
				continue
			if m.has_meta("fall"):
				m.get_meta("fall").kill()
				m.remove_meta("fall")
				m.rotation.x=0
		m.visible = a.hp > 0
		if not m.visible:
			continue
		var blend = clampf(game.accumulator/game.STEP,0,1)
		var rendered = a.previous_pos.lerp(a.pos,blend)
		var hover = 1.7 if a.flight>0 else 0.0
		var target_height = (MilitiaMotion.GROUND_HEIGHT if m is MilitiaMotion else 0.055)+hover
		var frame_dt = minf(get_process_delta_time(),0.1)
		var smooth = 1.0-exp(-14.0*frame_dt*playback_speed)
		var traveled=Vector2(m.position.x,m.position.z).distance_to(rendered)
		m.position.x = rendered.x
		m.position.z = rendered.y
		m.position.y = lerpf(m.position.y,target_height,smooth)
		var velocity = a.pos-a.previous_pos
		var desired_angle = m.rotation.y
		if velocity.length_squared()>0.000001:
			desired_angle = atan2(velocity.x,velocity.y)
		if a.aim != null and (a.hit>0 or a.move_state=="holding"):
			var aim_direction = a.pos.direction_to(a.aim)
			desired_angle = atan2(aim_direction.x,aim_direction.y)
		m.rotation.y = lerp_angle(m.rotation.y,desired_angle,smooth)
		m.animate_motion(traveled*(0.5 if a.charging==2 else 1.0),frame_dt*playback_speed,a.flight>0,a.stun>0,a.daze>0)
		if a.d.id=="boar":
			m.animate_charge(a.charging,a.charge_left)


func flame(obj):
	var mat = obj.material_override.duplicate()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	obj.material_override = mat
	return obj

func launch_effect(event):
	var node = Node3D.new()
	pieces.add_child(node)
	var kind = event.kind
	var ice=event.get("element","")=="ice"
	var nature=event.get("element","")=="nature"
	if kind == "arrow":
		box(node,0,0,0,0.025,0.025,0.50,"deb87a")
		var tip = cone(node,0,0,0.30,0.045,0,0.12,"86d65c" if event.get("source")!=null and event.source.d.id=="elf_hunter" else "d8e3e1",4)
		tip.rotation.x = PI/2
		box(node,0,0,-0.25,0.10,0.025,0.10,"ece4ca")
		if event.get("source")!=null and event.source.d.id in ["crossbowman","heavy_crossbowman"]:
			node.scale=Vector3(0.85,0.85,0.7)
	elif kind == "magic":
		var shape=SphereMesh.new()
		shape.radius=0.13
		shape.height=0.26
		shape.radial_segments=20
		shape.rings=10
		flame(mesh(node,shape,Vector3.ZERO,"83d8f4" if ice else ("83d96f" if nature else "af77e0")))
		var core=SphereMesh.new()
		core.radius=0.065
		core.height=0.13
		core.radial_segments=12
		core.rings=6
		flame(mesh(node,core,Vector3(0,0,0.08),"d4f5ff" if ice else ("dcffd0" if nature else "e4d7ff")))
		var tail=flame(cone(node,0,0,-0.25,0.045,0,0.48,"65b9db" if ice else ("68b755" if nature else "9d7bd4"),16))
		tail.rotation.x=PI/2
	else:
		flame(box(node,0,0,0,0.035,0.035,0.28,"ffe4ac")).rotation.y=PI/4
		flame(box(node,0,0,0,0.035,0.035,0.28,"fff2d6")).rotation.y=-PI/4
	var distance = event.from.distance_to(event.to)
	effects.append({"node":node,"from":event.from,"to":event.to,"kind":kind,"age":0.0,"delay":0.18+event.get("delay",0.0),"source":event.get("source"),"target":event.get("target"),"launched":false,"duration":clampf(distance/13.0,0.16,0.65) if kind!="slash" else 0.17,"impact":false})
	node.visible=false
	node.position = event.from if kind!="slash" else event.to
	if event.from.distance_squared_to(event.to)>0.0001:
		node.look_at_from_position(node.position,node.position+(event.to-event.from),Vector3.UP,true)

func spark(at,magic):
	if quality_fx==0:return
	var node = Node3D.new()
	pieces.add_child(node)
	node.position = at
	for i in (8 if quality_fx==2 else 5):
		var m = flame(box(node,0,0,0,0.035,0.035,0.34,"c88bff" if magic else "ffe8b1"))
		m.rotation = Vector3(i*0.9,i*1.1,i*0.65)
	effects.append({"node":node,"from":at,"to":at,"kind":"spark","age":0.0,"duration":0.18,"impact":true})

func collapse_in_progress():
	for model in models:
		if model is BonesMotion and model.fallen and model.death_time<BonesMotion.COLLAPSE_DURATION:return true
		if model is MilitiaMotion and model.fallen and model.death_time<MilitiaMotion.COLLAPSE_DURATION:return true
	return false

func _process(dt):
	for model in models:
		if (model is BonesMotion or model is MilitiaMotion) and model.fallen:
			model.advance_collapse(dt*playback_speed)
	ability_fx.speed=playback_speed
	if playback_speed<=0:
		return
	for model in showcase:
		model.animate_motion(0,dt)
	if follow_battle:
		var blend=1-exp(-1.6*dt)
		view_center=view_center.lerp(target_center,blend)
		focus(view_center,view_size,BATTLE_ANGLE)
	ability_fx.speed=playback_speed
	scene_time += dt*playback_speed
	for e in effects.duplicate():
		e.age += dt*playback_speed*(preload("res://faction_rules.gd").attack_speed_factor(e.source) if not e.get("launched",true) and e.get("source")!=null else 1.0)
		var delay=e.get("delay",0.0)
		if delay>0 and not e.launched:
			if e.source!=null and (e.source.hp<=0 or (e.target!=null and (1-e.source.side if e.source.control>0 else e.source.side)==(1-e.target.side if e.target.control>0 else e.target.side))):
				e.node.queue_free()
				effects.erase(e)
				continue
			if e.age>=delay:
				e.launched=true
				if e.kind in ["arrow","magic"] and e.source!=null:
					var model=models[e.source.actor_id]
					var path="Body/LeftArm/Hand/WeaponArm/Muzzle" if e.kind=="arrow" else "Body/LeftArm/Hand/Muzzle"
					var muzzle=model.muzzle if model is MilitiaMotion or model is SkeletonKit else model.get_node_or_null(path)
					if muzzle:
						e.from=muzzle.global_position
					if e.target!=null:
						e.to=Vector3(e.target.pos.x,0.9+(1.7 if e.target.flight>0 else 0.0),e.target.pos.y)
		e.node.visible=e.age>=delay
		if e.age<delay:
			continue
		var t = clampf((e.age-delay)/e.duration,0,1)
		if e.kind in ["arrow","magic"]:
			e.node.position = e.from.lerp(e.to,t)
			e.node.position.y += sin(t*PI)*(0.22 if e.kind=="arrow" else 0.08)
			var direction=(e.to-e.from).normalized()
			if e.kind=="arrow":
				direction.y+=cos(t*PI)*0.22*PI/maxf(e.from.distance_to(e.to),0.1)
			if direction.length_squared()>0.001:
				e.node.look_at(e.node.position+direction,Vector3.UP,true)
		elif e.kind=="slash":
			e.node.position=e.to
			e.node.scale=Vector3.ONE*(1.0-t*0.7)
		elif e.kind=="spark":
			e.node.scale = Vector3.ONE*(0.6+t)
		if t>=1:
			if not e.impact:
				spark(e.to,e.kind=="magic")
			e.node.queue_free()
			effects.erase(e)
