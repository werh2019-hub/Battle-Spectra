extends SceneTree

func _initialize():call_deferred("run")

func run():
	var app=load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	app.open_lab()
	app.lab_left="elf_druid"
	app.lab_right="knight"
	app.lab_picker()
	assert(not app.hud.has_node("EntPreview"))
	for id in ["high_druid","nature_lord"]:
		for side in 2:
			app.lab_left=id if side==0 else "knight"
			app.lab_right=id if side==1 else "knight"
			app.lab_picker()
			app.hud.get_node("EntPreview").pressed.emit()
			var g=app.game
			var caster=g.actors[side]
			assert(app.lab_ent_preview)
			for tick in 39:g.step()
			assert(g.actors.size()==2)
			g.step()
			app.draw_fight()
			assert(g.actors.size()==3)
			var ent=g.actors[2]
			assert(ent.d.id==("small_ent" if id=="high_druid" else "ancient_ent"))
			assert(ent.side==side and ent.summoned and app.world.models[2].visible)
			assert(caster.mana==caster.d.maxMana-caster.d.manaCosts.summon_ent)
			assert(g.ability_cooldown(caster,"summon_ent")==20.0)
			app.buttons.filter(func(b):return b.text=="Повторить")[0].pressed.emit()
			assert(app.game.actors[side].elf_cool.ent==0)
			app.start_lab()
			g=app.game
			assert(not app.lab_ent_preview and g.actors[side].elf_cool.ent==20)
			# Keep the fixture alive, without overriding any ability timers.
			g.actors[1-side].hp=5000
			g.actors[1-side].stun=50
			for tick in 399:g.step()
			assert(g.actors.size()==2)
			g.step()
			assert(g.actors.size()==3 and g.actors[2].d.id==ent.d.id)
			for tick in 400:g.step()
			assert(g.actors.size()==4 and g.actors[3].d.id==ent.d.id)
	print("PASS both druids, both sides, preview and repeat, normal summons at 20/40 seconds")
	app.queue_free()
	await root.get_node("AudioManager").shutdown()
	quit()
