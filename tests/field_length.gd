extends SceneTree
const Game=preload("res://match.gd")

func _initialize():call_deferred("run")

func run():
	assert(Game.FIELD_MAX-Game.FIELD_MIN==Vector2(10,40))
	var full=Game.new(0,Game.MODE_DUEL,0,123)
	for i in 40:
		full.board[i]={"id":"farmer","weakest":false}
		full.bot.board[i]=full.board[i].duplicate()
	full.start()
	assert(full.actors.size()==80)
	for i in 40:
		var p=full.actors[i].pos
		assert(p.y>=11 and p.y<=16 and absf(p.x)<5)
		assert(full.actors[i+40].pos==Vector2(p.x,-p.y))
	for id in ["archer","elf_archer","elf_sniper","elf_leader","crossbowman"]:
		for mode in [Game.MODE_DUEL,Game.MODE_PVE]:
			var faction=3 if id.begins_with("elf_") else (0 if id=="crossbowman" else 2)
			var g=Game.new(faction,mode,0,123)
			g.board[3]={"id":id,"weakest":false}
			if mode==Game.MODE_DUEL:
				g.bot.board.fill(null)
				g.bot.board[3]={"id":"farmer","weakest":false}
			g.start()
			var a=g.actors[0]
			var start=a.pos
			var gap=start.y-g.actors[1].pos.y
			for tick in 1200:
				g.step()
				if not g.visual_events.is_empty():break
			print(id," ",mode," gap=",gap," moved=",snappedf(start.distance_to(a.pos),0.01)," time=",snappedf(g.elapsed/g.rules.battleSpeed,0.01))
			assert(gap==(22 if mode==Game.MODE_DUEL else 24))
			assert(not g.visual_events.is_empty())
			if a.d.range<gap:assert(start.distance_to(a.pos)>0.1)
			assert(g.visual_events[0].kind=="arrow" and g.visual_events[0].actor==0)
	for mode in [Game.MODE_DUEL,Game.MODE_PVE]:
		var g=Game.new(0,mode,0,123)
		g.board[3]={"id":"footman"}
		if g.bot:
			g.bot.board.fill(null)
			g.bot.board[3]={"id":"footman"}
		g.start()
		for tick in 400:
			g.step()
			if not g.visual_events.is_empty():break
		assert(not g.visual_events.is_empty() and g.elapsed/g.rules.battleSpeed<19.0)
	var app=load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	app.game=full
	app.show_fight()
	assert(app.world.camera.rotation_degrees.x < -28.9 and app.world.camera.rotation_degrees.x > -29.1)
	for model in app.world.models:
		var feet=app.world.camera.unproject_position(model.position)
		var head=app.world.camera.unproject_position(model.position+Vector3.UP*model.get_meta("health_height",2.0))
		assert(feet.x>=20 and feet.x<=1260 and feet.y<=590 and head.y>=84,"All starting ranks inside battle HUD margins")
	app.queue_free()
	await root.get_node("AudioManager").shutdown()
	print("PASS: battle deployment")
	quit()
