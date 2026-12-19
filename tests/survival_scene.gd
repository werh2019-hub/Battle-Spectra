extends SceneTree
const Game=preload("res://match.gd")
func _initialize():call_deferred("run")

func run():
	var app=load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	app.play_modes()
	app.buttons.filter(func(b):return b.text=="Выживание")[0].pressed.emit()
	var old=app.game
	app.begin(1,Game.MODE_SURVIVAL)
	assert(app.game==old)
	app.buttons.filter(func(b):return b.text=="Люди")[0].pressed.emit()
	var g=app.game
	assert(g.survival!=null and g.buy(3,"crossbowman"))
	for wave in range(1,21):
		assert(g.wave==wave and g.phase==Game.PREP)
		assert(app.world.landscape.visible==(wave<=10))
		app.start_battle()
		assert(app.world.models.size()==g.actors.size())
		var zoom=app.world.camera.size
		g.advance(0.25)
		app.draw_fight()
		assert(app.world.camera.size==zoom)
		for a in g.actors:
			if a.side==1:a.hp=0
			a.split=true
		g.step()
		app.result()
		if wave==20:assert(g.survival.cleared)
		app.proceed()
		if wave==10:
			assert(g.survival.bonus and g.phase==Game.BATTLE)
			g.advance(11)
			app.draw_fight()
			assert(app.world.models.size()==11)
			g.advance(180)
			assert(g.phase==Game.RESULT and g.survival.lives==5)
			app.result()
			app.proceed()
	app.begin(2,Game.MODE_SURVIVAL)
	app.game.survival.lives=1
	app.game.start()
	app.game.step()
	app.result()
	assert(app.game.final_round() and not app.game.won)
	app.proceed()
	app.queue_free()
	for player in root.get_node("AudioManager").get_children():
		if player is AudioStreamPlayer:player.stop()
	await create_timer(0.3).timeout
	print("PASS survival UI, 20 waves, bonus reinforcements, locations and endings")
	quit()
