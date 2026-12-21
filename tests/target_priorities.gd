extends SceneTree
const Game=preload("res://match.gd")

func _initialize():call_deferred("run")

func run():
	var game=Game.new()
	var archer=game.spawn("archer",0,Vector2.ZERO)
	var close=game.spawn("footman",1,Vector2.RIGHT)
	var weak=game.spawn("crossbowman",1,Vector2(4,0))
	var strong=game.spawn("bear",1,Vector2(6,0))
	weak.hp=1
	strong.hp=2
	for pair in [["nearest",close],["weakest",weak],["strongest",strong],["melee",close],["ranged",weak]]:
		archer.targetPriority=pair[0]
		assert(is_same(game.target(archer),pair[1]))
		assert(is_same(game.target(archer,true),close))
	archer.targetPriority="ranged"
	weak.invisible=5
	assert(is_same(game.target(archer),close))
	weak.invisible=0
	weak.control=3
	assert(is_same(game.target(archer),close))
	weak.control=0
	weak.flight=3
	var melee=game.spawn("bones",0,Vector2.ZERO,"ranged")
	assert(is_same(game.target(melee),close))
	assert(is_same(game.target(archer),weak))
	game.incoming_damage[weak.actor_id]=weak.hp
	assert(is_same(game.target(archer),close))
	assert(Game.get_target_priority({"weakest":true})=="weakest")
	assert(Game.get_target_priority({"weakest":false})=="nearest")
	assert(game.spawn("wood",0,Vector2.ZERO).targetPriority=="nearest")
	strong.hp=close.hp
	weak.hp=0
	archer.targetPriority="weakest"
	assert(is_same(game.target(archer),close))
	for mode in [Game.MODE_PVE,Game.MODE_DUEL,Game.MODE_SURVIVAL]:
		var round=Game.new(2,mode,0,47)
		round.gold=200
		assert(round.buy(0,"bones") and round.board[0].targetPriority=="nearest")
		assert(round.set_target_priority(0,"ranged"))
		assert(round.upgrade(0,"mage"))
		round.board[1]={"id":"bones","weakest":true}
		round.start()
		assert(round.actors[0].targetPriority=="ranged" and round.actors[1].targetPriority=="weakest")
		assert(not round.set_target_priority(0,"melee"))
		round.phase=Game.RESULT
		round.next_round()
		round.start()
		assert(round.actors[0].targetPriority=="ranged")
	var bonus=Game.new(2,Game.MODE_SURVIVAL)
	bonus.wave=10
	bonus.survival.bonus=true
	bonus.board[0]={"id":"mage","targetPriority":"ranged"}
	bonus.start()
	assert(bonus.actors[0].targetPriority=="ranged" and bonus.actors[1].targetPriority=="nearest")
	var final=Game.new(2)
	final.round_no=int(final.rules.rounds)+1
	final.board[0]={"id":"mage","targetPriority":"melee"}
	final.start()
	assert(final.final_round() and final.actors[0].targetPriority=="melee")
	var app=load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	app.begin(2)
	assert(app.game.buy(0,"bones"))
	app.cell_clicked(0)
	app.switch_prep(2)
	var option=app.hud.get_node("TargetPriority")
	assert(option.item_count==5 and option.selected==0 and option.size.y>=44)
	assert(option.mouse_filter==Control.MOUSE_FILTER_STOP)
	option.select(2)
	option.item_selected.emit(2)
	app.cell_clicked(1)
	app.switch_prep(2)
	assert(app.game.board[0]==null and app.game.board[1].targetPriority=="strongest")
	assert(app.hud.get_node("TargetPriority").selected==2)
	app.start_battle()
	app.inspect_fighter(app.game.actors[0])
	assert(app.fight_inspector_text.text.contains("Сильнейшая") and not app.hud.has_node("TargetPriority"))
	app.queue_free()
	await root.get_node("AudioManager").shutdown()
	print("PASS five priorities, eligibility, overkill, legacy slots, rounds, movement and HUD")
	quit()
