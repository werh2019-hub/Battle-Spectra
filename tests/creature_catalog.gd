extends SceneTree
const Game=preload("res://match.gd")

func _initialize():call_deferred("run")

func run():
	for id in ["troll","mantis","elder_tree","leviathan"]:
		var g=Game.new(0,Game.MODE_LAB)
		g.phase=Game.BATTLE
		g.elapsed=5
		var monster=g.spawn(id,1,Vector2.ZERO)
		monster.hp-=20
		var hp=monster.hp
		var victim=g.spawn("farmer",0,Vector2(0,5))
		victim.hp=100
		g.enemy_skills(monster,victim,5)
		g.resolve_strike(monster,victim)
		Game.Survival.Monsters.tick(g,monster)
		match id:
			"troll":assert(monster.hp>hp)
			"mantis":assert(victim.bleed>0)
			"elder_tree":assert(victim.root>0 and g.actors.size()==4)
			"leviathan":
				var before=victim.hp
				g.survival.tick(g)
				assert(g.survival.zones.size()==1 and victim.hp<before)
	var app=load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	var saved=app.game
	var config=JSON.parse_string(FileAccess.get_file_as_string("res://Survival.json"))
	assert(saved.survival==null)
	app.roster(Game.FactionRules.CREATURES)
	for id in config.monsters:
		assert(saved.db.has(id) and saved.lab_allowed(id))
		assert(app.buttons.any(func(b):return b.get_meta("unit_id","")==id))
		assert(app.portrait(id)!=null)
		assert(app.ability_text(id)!="Способностей нет.")
		app.unit_sheet(id,Game.FactionRules.CREATURES)
		assert(app.page=="unit_sheet")
		app.buttons.filter(func(b):return b.text=="← К существам")[0].pressed.emit()
		assert(app.page=="roster")
	app.check_creature("leviathan")
	assert(app.lab_right=="leviathan" and app.game.mode==Game.MODE_LAB)
	for side in 2:
		app.lab_filter(5,side)
		for id in config.monsters:
			app.lab_select(id,side)
			assert((app.lab_left if side==0 else app.lab_right)==id)
			assert(app.world.showcase[side].get_meta("unit_id")==id)
			app.start_lab()
			var g=app.game
			assert(g.survival!=null)
			g.advance(4)
			app.draw_fight()
			assert(app.world.models.size()==g.actors.size())
			var coins=g.gold
			for a in g.actors:
				if a.side==1:a.hp=0
			g.pending_hits.clear()
			g.pending_spells.clear()
			g.step()
			assert(g.phase==Game.RESULT and g.reward==0 and g.gold==coins)
			app.lab_result()
			app.lab_picker()
	app.menu()
	assert(app.game==saved and app.game.survival==null)
	app.queue_free()
	await root.get_node("AudioManager").shutdown()
	print("PASS creature catalogue: 14 cards, portraits, descriptions, both lab sides, battles and saved match")
	quit()
