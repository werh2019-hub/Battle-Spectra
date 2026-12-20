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
			app.buttons.filter(func(b):return b.text=="Начать проверку")[0].pressed.emit()
			var g=app.game
			var caster=g.actors[side]
			assert(caster.elf_cool.ent==0 and caster.mana==caster.d.maxMana)
			for tick in 39:g.step()
			assert(g.actors.size()==2)
			g.step()
			app.draw_fight()
			assert(g.actors.size()==3)
			var ent=g.actors[2]
			assert(ent.d.id==("small_ent" if id=="high_druid" else "ancient_ent"))
			assert(ent.side==side and ent.summoned and app.world.models[2].visible)
			assert(caster.mana==caster.d.maxMana-caster.d.manaCosts.summon_ent-caster.d.manaCosts.elf_roots)
			assert(g.ability_cooldown(caster,"summon_ent")==20.0)
			app.buttons.filter(func(b):return b.text=="Повторить")[0].pressed.emit()
			assert(app.game.actors[side].elf_cool.ent==0)
			g=app.game
			g.actors[1-side].hp=5000
			g.actors[1-side].stun=50
			for tick in 439:g.step()
			assert(g.actors.size()==3)
			g.step()
			assert(g.actors.size()==4 and g.actors[3].d.id==ent.d.id)
	print("PASS both druids, both sides, normal lab launch and repeat, summons at 2/22 seconds")
	app.queue_free()
	await root.get_node("AudioManager").shutdown()
	quit()
