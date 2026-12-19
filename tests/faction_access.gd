extends SceneTree
const Game=preload("res://match.gd")
const Rules=Game.FactionRules

func _initialize():
	call_deferred("run")

func run():
	assert(Rules.playable()==[0,2,3])
	var rng=RandomNumberGenerator.new()
	rng.seed=1234
	var seen={}
	for i in 10000:
		var side=Rules.opponent(-1,rng)
		assert(side in [0,2,3])
		seen[side]=true
	assert(seen.size()==3)
	var app=load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	for mode in [Game.MODE_PVE, Game.MODE_DUEL]:
		app.bot_selected_side=1
		app.choose(mode)
		var before=app.game
		app.begin(1,mode)
		assert(app.game==before)
		var denied=Game.new(1,mode)
		assert(not denied.buy(0,"orc"))
		denied.start()
		assert(denied.phase==Game.PREP)
		if mode==Game.MODE_DUEL:
			assert(app.bot_selected_side==-1)
			var menu=app.hud.get_children().filter(func(c):return c is OptionButton)[0]
			assert(menu.item_count==4)
			for i in 3:
				menu.item_selected.emit(i+1)
				assert(app.bot_selected_side==[0,2,3][i])
		var tree=app.buttons.filter(func(b):return b.text=="Древо развития")
		assert(tree.size()==1)
		tree[0].pressed.emit()
		assert(app.page=="roster" and app.game.db.has("orc"))
		for side in Rules.playable():
			var g=Game.new(side,mode,1,123)
			assert(g.faction==side and g.bot_faction!=1)
	app.open_lab()
	app.lab_select("orc",0)
	app.lab_select("orc",1)
	assert(app.lab_left!="orc" and app.lab_right!="orc" and app.game.lab_allowed("boar"))
	app.queue_free()
	for player in root.get_node("AudioManager").get_children():
		if player is AudioStreamPlayer:player.stop()
	await create_timer(0.3).timeout
	print("PASS faction access, tree, lab, duel, PvE, 10000 AI choices")
	quit()
