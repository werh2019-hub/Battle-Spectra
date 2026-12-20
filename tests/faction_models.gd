extends SceneTree

const Game=preload("res://match.gd")
func _initialize():call_deferred("run")

func run():
	var app=load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	var arena=app.world
	arena.set_process(false)
	var game=Game.new(2,Game.MODE_LAB)
	game.phase=Game.BATTLE
	app.game=game
	var roster=[]
	for d in game.rules.units:
		if int(d.faction) not in [2,3]:continue
		roster.append(game.spawn(d.id,0,Vector2(roster.size()%8,roster.size()/8.0)))
	assert(roster.size()==28)
	var enemy=game.spawn("ogre",1,Vector2(0,-7))
	app.show_fight()
	arena.playback_speed=1
	var ranged=0
	for a in roster:
		var m=arena.models[a.actor_id]
		assert(m.get_meta("unit_id")==a.d.id and app.portrait(a.d.id) is ViewportTexture)
		assert(m.has_method("set_fallen"))
		m.animate_motion(0.13,0.12)
		assert(m.walking>0)
		game.strike(a,enemy)
		if a.d.range>3:
			assert(m.muzzle!=null)
			ranged+=1
		if a.d.id=="shadow_blade":
			a.invisible=1
			arena.ability_fx.update_unit(m,a)
			assert(m.weapon.material_override.albedo_color.a<0.3)
			a.invisible=0
			arena.ability_fx.update_unit(m,a)
			assert(m.weapon.material_override.albedo_color.a==1)
	app.draw_fight()
	for a in roster:
		var m=arena.models[a.actor_id]
		m.attack_time=0
		m.animate_motion(0,0.15)
		var time=m.attack_time
		m.animate_motion(0,0.05,false,true)
		assert(time==m.attack_time)
		if a.d.id=="archer":
			assert(m.arrow.visible and m.arrow.position.z < -0.55)
			var fingers=m.rig.get_bone_global_pose(m.arm+2).origin+Vector3(0,-0.067,0.05)
			assert(fingers.distance_to(m.held.transform*m.arrow.position)<0.02)
		m.animate_motion(0,0.031)
		if a.d.id=="archer":assert(not m.arrow.visible)
	arena._process(0.182)
	var seen={}
	for effect in arena.effects:
		if effect.kind in ["arrow","magic"] and effect.launched:
			var model=arena.models[effect.source.actor_id]
			assert(model.muzzle.global_position.is_equal_approx(effect.from))
			seen[effect.source.actor_id]=true
	assert(seen.size()==ranged)
	for a in roster:
		var m=arena.models[a.actor_id]
		m.set_fallen(true)
		m.advance_collapse(3)
		assert(m.visible and m.fallen and not m.marker.visible)
		var at_rest=m.death_time
		m.advance_collapse(60)
		assert(m.death_time==at_rest)
		m.set_fallen(false)
		m.animate_motion(0,0.62)
		assert(m.visible and not m.fallen and m.marker.visible)
		for node in m.find_children("*","MeshInstance3D",true,false):
			assert(node.mesh!=null and node.global_transform.is_finite())
	print("PASS ",roster.size()," models, ",ranged," projectile origins, stun, stealth, remains, revival")
	app.queue_free()
	await root.get_node("AudioManager").shutdown()
	quit()
