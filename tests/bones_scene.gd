extends SceneTree
const Game=preload("res://match.gd")
func _initialize():call_deferred("run")
func run():
	var app=load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	var arena=app.world
	assert(arena.showcase[2].clip=="Idle")
	app.begin(2)
	assert(app.game.buy(3,"bones"))
	app.draw_board()
	var deployed=arena.pieces.get_children().filter(func(n):return not n.is_queued_for_deletion() and n.has_method("set_fallen"))
	assert(deployed.size()==1)
	assert(app.game.buy(4,"bones") and app.game.upgrade(4,"archer"))
	app.start_battle()
	var m=arena.models[0]
	assert(m.clip=="Idle" and not arena.models[1].has_method("set_fallen"))
	var skull=m.rig.find_bone("Skull")
	var alive_y=m.rig.get_bone_global_pose(skull).origin.y
	assert(alive_y>1.3)
	app.game.actors[0].hp=0
	app.draw_fight()
	assert(m.visible and m.clip=="Collapse" and not m.marker.visible)
	assert(not app.hp_bars[0].visible)
	m.advance_collapse(1.43)
	assert(m.rig.get_bone_global_pose(skull).origin.y<0.4)
	m.advance_collapse(1.2)
	assert(not m.visible)
	app.game.actors[0].hp=2.5
	app.game.ability_visual("revive",app.game.actors[0])
	app.draw_fight()
	assert(m.visible and m.marker.visible and not m.fallen and m.clip=="Idle")
	assert(m.rig.get_bone_global_pose(skull).origin.y>1.3)
	app.open_lab()
	app.lab_right="farmer"
	app.start_lab()
	for tick in 650:
		app._process(0.05)
		arena._process(0.05)
		if app.page=="lab_result":break
	assert(app.page=="lab_result" and arena.models[0].death_time>=1.46)
	print("PASS skeleton: menu, deployment, upgrade, death, revive, lab result")
	app.queue_free()
	await root.get_node("AudioManager").shutdown()
	quit()
