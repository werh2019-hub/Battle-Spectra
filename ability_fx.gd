extends Node3D
const Builder=preload("res://lowpoly.gd")
var bursts=[]
var last_event=0
var time=0.0
var speed=0.75
var mists=[]
var mist_mesh
const COLORS={"lifesteal":"ff163e","cast_summon":"ba7bea","summon_undead":"bd88ed","frost_hit":"88dfff","scream":"b489f0","rot":"96b84b","plague":"80b22e","howl":"bedde4","roar":"e9c47a","rage":"e77745","nature":"86b65b","heal":"9ada7b","curse":"a474dc","possess":"6ad3da","revive":"c794eb","summon":"b3d58c","split":"a2d94b","charge_hit":"f1cb73","charge":"bcb28e","dive":"c0d8dd","web_shot":"deded2","fire":"ed973f"}

func material(color,alpha=0.65):
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.albedo_color=Color(color)
	mat.albedo_color.a=alpha
	mat.no_depth_test=false
	return mat

func reset():
	for b in bursts:
		b.node.queue_free()
	bursts.clear()
	last_event=0
	mists.clear()

func mesh(parent,shape,mat,at=Vector3.ZERO):
	var m=MeshInstance3D.new()
	m.mesh=shape
	m.material_override=mat
	parent.add_child(m)
	m.position=at
	return m

func ring(parent,mat):
	var shape=TorusMesh.new()
	shape.inner_radius=0.965
	shape.outer_radius=1.0
	shape.rings=82
	shape.ring_segments=4
	return mesh(parent,shape,mat)

func orb(parent,mat,size=0.14):
	var shape=SphereMesh.new()
	shape.radius=size
	shape.height=size*2
	shape.radial_segments=16
	shape.rings=8
	return mesh(parent,shape,mat)

func puff(model,plague):
	# One draw call per cloud. Deterministic billboards also work in Compatibility.
	if mist_mesh==null:
		var gradient=Gradient.new()
		gradient.set_color(0,Color(1,1,1,0.9))
		gradient.set_color(1,Color(1,1,1,0))
		var tex=GradientTexture2D.new()
		tex.gradient=gradient
		tex.fill=GradientTexture2D.FILL_RADIAL
		tex.fill_from=Vector2(0.5,0.5)
		tex.fill_to=Vector2(1,0.5)
		tex.width=32
		tex.height=32
		var mat=material("ffffff",0.9)
		mat.albedo_texture=tex
		mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
		mat.vertex_color_use_as_albedo=true
		mist_mesh=QuadMesh.new()
		mist_mesh.size=Vector2(1.05,1.05)
		mist_mesh.material=mat
	var smoke=MultiMeshInstance3D.new()
	smoke.name="RotMist"
	smoke.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=mist_mesh
	mm.instance_count=12 if plague else 8
	smoke.multimesh=mm
	model.add_child(smoke)
	mists.append({"node":smoke,"plague":plague,"phase":mists.size()*0.79})
	return smoke

func status(model,key,color):
	var node=Node3D.new()
	node.name=key
	model.add_child(node)
	var b=Builder.new()
	if key in ["Web","Roots"]:
		for i in 8:
			var a=i*TAU/8
			var x=Vector3(cos(a),0,sin(a))
			if key=="Web":
				b.tube(x*0.1+Vector3.UP*0.03,x*0.65+Vector3.UP*0.03,0.014,0.014,color,4)
			else:
				b.tube(x*0.50,x*0.24+Vector3.UP*0.40,0.03,0.017,color,5)
				b.tube(x*0.24+Vector3.UP*0.40,x*0.3+Vector3.UP*0.7,0.017,0.004,color,5)
		if key=="Web":
			b.ring(Vector3(0,0.03,0),0.4,color)
			b.ring(Vector3(0,0.03,0),0.62,color)
	elif key=="Stun":
		b.ring(Vector3.ZERO,0.33,"ba9755")
		for i in 3:
			var a=i*TAU/3
			var at=Vector3(cos(a)*0.34,0,sin(a)*0.34)
			for j in 10:
				var t=TAU*j/10+PI/2
				var u=TAU*(j+1)/10+PI/2
				var r=0.11 if j%2==0 else 0.045
				var q=0.11 if (j+1)%2==0 else 0.045
				b.tri(at,at+Vector3(cos(t)*r,sin(t)*r,0),at+Vector3(cos(u)*q,sin(u)*q,0),color)
	else:
		for i in 3:
			var a=i*TAU/3
			b.oval(Vector3(cos(a)*0.23,0,sin(a)*0.23),Vector3.ONE*0.055,color,5,2)
	var geometry=b.finish(node)
	if key=="Stun":
		geometry.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	return node

func vampire_status(model,a):
	var hidden=a.get("mist",false) and a.hp>0
	var thirst=preload("res://faction_rules.gd").thirsty(a)
	var cloud=model.get_node_or_null("BloodMist")
	if cloud==null and not (hidden or thirst):return
	if cloud==null:
		cloud=Node3D.new()
		cloud.name="BloodMist"
		model.add_child(cloud)
		var smoke=material("251627",0.68)
		for i in 7:
			orb(cloud,smoke,0.37)
		var aura=ring(model,material("ee1439",0.9))
		aura.name="Thirst"
		aura.position.y=0.08
	for part in ["Body","LeftLeg","RightLeg"]:
		model.get_node(part).visible=not hidden
	cloud.visible=hidden
	model.get_node("Thirst").visible=thirst and not hidden
	model.get_node("Thirst").scale=Vector3.ONE*(0.52+sin(time*10)*0.06)
	if hidden:
		cloud.rotation.y=time*2.7
		for i in cloud.get_child_count():
			var angle=i*2.4
			cloud.get_child(i).position=Vector3(cos(angle)*0.22,0.34+i*0.16+sin(time*5+i)*0.09,sin(angle)*0.22)

func update_unit(model,a):
	if a.d.id=="high_vampire":vampire_status(model,a)
	if a.d.id=="shadow_blade":
		var hidden=a.get("invisible",0)>0 and a.hp>0
		if model.get_meta("elf_hidden",false)!=hidden:
			model.set_meta("elf_hidden",hidden)
			for geometry in model.find_children("*","MeshInstance3D",true,false):
				var source=geometry.get_active_material(0) if geometry.mesh and geometry.mesh.get_surface_count()>0 else null
				if source is StandardMaterial3D:
					var mat=source.duplicate()
					mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA if hidden else BaseMaterial3D.TRANSPARENCY_DISABLED
					mat.albedo_color.a=0.22 if hidden else 1.0
					geometry.material_override=mat
	if a.d.id=="boar":
		var dust=model.get_node_or_null("ChargeDust")
		if dust==null:
			dust=Node3D.new()
			dust.name="ChargeDust"
			model.add_child(dust)
			var mat=material("b49a6c",0.30)
			for i in 4:
				orb(dust,mat,0.12)
		dust.visible=a.charging==2 and a.hp>0
		for i in 4:
			var age=fposmod(time*2.7+i*0.25,1.0)
			var puff_node=dust.get_child(i)
			puff_node.position=Vector3(sin(i*3.0)*0.17,0.08+age*0.12,-0.5-age*0.8)
			puff_node.scale=Vector3.ONE*(0.4+age)
	if ("rot" in a.d.skills or "plague" in a.d.skills) and not model.has_node("RotMist"):
		puff(model,"plague" in a.d.skills)
	if model.has_node("RotMist"):
		model.get_node("RotMist").visible=a.hp>0
	var conditions={"Web":a.root>0 and a.roots<=0,"Roots":a.roots>0,"Stun":a.stun>0 or a.daze>0,"Poison":a.poison>0,"Curse":a.weaken>0 or a.curse>0 or a.shout>0,"Control":a.control>0,"Buff":a.buff>0 or a.rage>0 or (a.d.faction==1 and a.hp>0 and a.hp<a.d.hp*0.5),"Frost":a.get("frost",0)>0 or a.get("chill",0)>0,"Casting":a.get("cast_left",0)>0}
	var palette={"Web":"d7d2c4","Roots":"8a6c45","Stun":"edd075","Poison":"8dbd46","Curse":"b28ad6","Control":"6edbde","Buff":"eb9a58","Frost":"83dbff","Casting":"c289ed"}
	conditions.Buff=conditions.Buff or a.get("aura_damage",1)>1 or a.get("aura_armor",0)>0
	for key in conditions:
		var node=model.get_node_or_null(key)
		if conditions[key] and node==null:
			node=status(model,key,palette[key])
		if node:
			node.visible=conditions[key] and a.hp>0
			if key not in ["Web","Roots"]:
				node.position.y=model.get_meta("health_height",1.9)+(-0.08 if key=="Stun" else -0.25)
				node.rotation.y=time*2.7
			elif key=="Roots":
				node.scale.y=0.9+0.1*sin(time*3)

func consume(game,models):
	for event in game.ability_events:
		if event.seq<=last_event:
			continue
		var tip=null
		if event.kind in ["lightning","water_ball"] and event.actor>=0 and event.actor<models.size():
			tip=models[event.actor].get("muzzle")
		emit_ability(event,tip)
		var caster=event.get("caster",-1)
		if caster>=0 and caster<models.size() and game.actors[caster].hp>0:
			models[caster].play_ability("resurrection" if event.kind=="revive" else "blessing")
		if event.kind!="lifesteal" and event.actor>=0 and event.actor<models.size() and game.actors[event.actor].hp>0:
			models[event.actor].play_ability(event.kind)
		last_event=event.seq

func emit_ability(event,tip=null):
	while bursts.size()>=96:
		var old=bursts.pop_front()
		old.node.queue_free()
	var kind={"elf_roots":"nature","wind_cover":"nature","wind_gust":"possess","shadow_step":"dive","shadow_cloak":"purify","poison_hit":"heal"}.get(event.kind,event.kind)
	var node=Node3D.new()
	add_child(node)
	node.position=Vector3(event.to.x,0.45,event.to.y) if kind=="charge_hit" else Vector3(event.from.x,0.035,event.from.y)
	var human_colors={"lightning":"8cbfff","water_ball":"57c9f2","water_splash":"57c9f2","purify":"d2a0ff","cleave":"f1cd83"}
	var mat=material(human_colors.get(kind,COLORS.get(kind,"ceb1e7")))
	var parts=[]
	if kind=="lightning":
		var origin=node.to_local(tip.global_position) if tip else Vector3.UP*1.2
		var target=Vector3(event.to.x,1.2,event.to.y)-node.position
		for i in 8:
			var t=float(i)/8
			var u=float(i+1)/8
			var start=origin.lerp(target,t)+Vector3.UP*sin(i*2.4)*0.14
			var end=origin.lerp(target,u)+Vector3.UP*sin((i+1)*2.4)*0.14
			var shape=CylinderMesh.new()
			shape.height=start.distance_to(end)
			shape.top_radius=0.025
			shape.bottom_radius=0.025
			shape.radial_segments=4
			var segment=mesh(node,shape,mat,(start+end)*0.5)
			segment.quaternion=Quaternion(Vector3.UP,(end-start).normalized())
	elif kind=="water_ball":
		node.position=to_local(tip.global_position) if tip else node.position+Vector3.UP*1.1
		parts.append(orb(node,mat,0.25))
	elif kind in ["purify","cleave","water_splash"]:
		if kind=="cleave":node.position=Vector3(event.to.x,0.035,event.to.y)
		parts.append(ring(node,mat))
	elif kind in ["scream","rot","plague","howl","roar","rage","nature","cast_summon"]:
		for i in (3 if kind in ["scream","roar"] else 1):
			parts.append(ring(node,mat))
	elif kind in ["charge","charge_hit","dive","split","summon","summon_undead","frost_hit","revive","heal","lifesteal","fire"]:
		for i in (14 if kind=="fire" else 8):
			parts.append(orb(node,mat,0.14 if kind=="fire" else 0.08))
	elif kind in ["web_shot","curse","possess"]:
		for i in 9:
			parts.append(orb(node,mat,0.055))
	bursts.append({"node":node,"kind":kind,"parts":parts,"mat":mat,"age":0.0,"duration":1.2 if kind in ["fire","scream"] else 0.8,"radius":event.radius,"from":event.from,"to":event.to})

func _process(dt):
	dt*=speed
	time+=dt
	for cloud in mists:
		if not is_instance_valid(cloud.node):
			continue
		var mm=cloud.node.multimesh
		for i in mm.instance_count:
			var life=fposmod(time/2.2+float(i)/mm.instance_count+cloud.phase,1.0)
			var angle=i*2.399+cloud.phase+life*0.8
			var radius=(0.35+life*0.35)*(1.2 if cloud.plague else 1.0)
			var pos=Vector3(cos(angle)*radius,0.25+life*1.25,sin(angle)*radius)
			var size=0.7+life*0.7
			mm.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),pos))
			var tint=Color("91e135" if cloud.plague else "c3d84a")
			tint.a=sin(life*PI)*0.72
			mm.set_instance_color(i,tint)
	for b in bursts.duplicate():
		b.age+=dt
		var t=clampf(b.age/b.duration,0,1)
		b.mat.albedo_color.a=0.65*(1-t)
		var direction=b.to-b.from
		var forward=direction.normalized() if direction.length()>0.01 else Vector2(0,-1)
		for i in b.parts.size():
			var part=b.parts[i]
			var a=i*TAU/maxi(1,b.parts.size())
			if b.kind=="water_ball":
				part.position=(Vector3(b.to.x,1.1,b.to.y)-b.node.position)*t+Vector3.UP*sin(t*PI)*0.3
				part.scale=Vector3.ONE*(0.8+t*0.4)
			elif b.kind in ["purify","cleave","water_splash"]:
				part.scale=Vector3.ONE*maxf(0.01,b.radius*t)
				part.position.y=t*1.3 if b.kind=="purify" else 0.15
			elif b.kind in ["scream","rot","plague","howl","roar","rage","nature","cast_summon"]:
				var wave=clampf(t*1.35-i*0.16,0,1)
				part.scale=Vector3.ONE*maxf(0.01,b.radius*wave)
				part.position.y=0.02+i*0.025
			elif b.kind=="charge":
				part.position=Vector3(cos(a)*0.35,0.04,sin(a)*0.35)
				part.scale=Vector3.ONE*(0.6+t)
			elif b.kind=="dive":
				var along=float(i)/maxi(1,b.parts.size()-1)
				part.position=Vector3(direction.x*along,0.10+sin(t*PI)*0.28,direction.y*along)
				part.scale=Vector3.ONE*(0.6+t)
			elif b.kind=="fire":
				var progress=fposmod(t*1.6+i*0.065,1.0)
				var lateral=sin(i*2.7)*progress*1.5
				part.position=Vector3(forward.x*b.radius*progress-forward.y*lateral,1.35*(1-progress)+0.12,forward.y*b.radius*progress+forward.x*lateral)
				part.scale=Vector3.ONE*(0.5+progress*2.0)
			elif b.kind in ["web_shot","curse","possess"]:
				var progress=clampf(t*2.0-float(i)*0.045,0,1)
				part.position=Vector3(direction.x*progress,1.1+sin(progress*PI)*0.25,direction.y*progress)
				if b.kind=="possess":
					part.position.y+=sin(time*7+i)*0.08
			elif b.kind in ["charge_hit","split","summon","summon_undead","frost_hit","revive","heal","lifesteal"]:
				var radius=0.9-t*0.75 if b.kind=="lifesteal" else 0.25+t*0.65
				part.position=Vector3(cos(a)*radius,sin(t*PI)*(0.5 if b.kind=="split" else 1.0)+0.1,sin(a)*radius)
				part.scale=Vector3.ONE*(1-t*0.7)
		if t>=1:
			b.node.queue_free()
			bursts.erase(b)
