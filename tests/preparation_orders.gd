extends SceneTree

const Game=preload("res://match.gd")

func _initialize():call_deferred("run")

func put(g,cell,id):
	g.board[cell]={"id":id,"movementTactic":"direct","targetPriority":"nearest"}
	return g.board[cell]

func benchmark():
	var g=Game.new()
	for i in 40:put(g,i,["footman","shadow_blade","cleric","elf_sniper","lich"][i%5])
	var samples=[]
	for i in 30:
		var start=Time.get_ticks_usec()
		g.arrange(true)
		g.auto_orders()
		samples.append(Time.get_ticks_usec()-start)
	samples.sort()
	print("PREPARATION 40 units, median for formation + orders: ",samples[15]," us")

func run():
	for ids in [["footman"],["footman","footman","paladin"],["crossbowman","elf_sniper"],["lich","necromancer","archmage"],["paladin","cleric","footman","soul","crossbowman"]]:
		var g=Game.new()
		var refs=[]
		for i in ids.size():refs.append(put(g,39-i,ids[i]))
		refs[0].targetPriority="strongest"
		var gold=g.gold
		assert(g.arrange(true) and g.gold==gold and g.board.count(null)==40-refs.size())
		for slot in refs:assert(g.board.any(func(entry):return is_same(slot,entry)))
		assert(refs[0].targetPriority=="strongest")
		if ids.size()==1:assert(g.board[3]==refs[0] or g.board[4]==refs[0])
		if ids.has("cleric"):assert(g.board.find(refs[1])/8>g.board.find(refs[0])/8)
		assert(g.undo_preparation() and is_same(g.board[39],refs[0]))
	var g=Game.new(0)
	for i in 40:put(g,i,["footman","paladin","elf_sniper","lich"][i%4])
	assert(g.arrange(true) and g.board.count(null)==0)
	assert(g.undo_preparation())
	g=Game.new(0)
	put(g,0,"footman")
	put(g,5,"soul")
	put(g,6,"shadow_blade")
	put(g,8,"crossbowman")
	put(g,9,"crossbowman")
	var saved=g.board.duplicate(true)
	assert(g.auto_orders() and g.board[0].movementTactic=="direct" and g.board[8].movementTactic=="kite")
	assert(g.board[5].movementTactic!=g.board[6].movementTactic)
	assert(g.board[5].targetPriority=="ranged" and g.board[8].targetPriority=="strongest")
	assert(g.undo_preparation() and g.board==saved)
	assert(g.apply_order(8,"type","targetPriority","weakest")==Vector2i(2,0))
	assert(g.board[9].targetPriority=="weakest" and g.board[9].movementTactic=="direct")
	assert(g.apply_order(0,"all","movementTactic","kite")==Vector2i(2,3))
	assert(g.board[9].targetPriority=="weakest")
	assert(g.undo_preparation() and g.board[8].movementTactic=="direct" and g.board[8].targetPriority=="weakest")
	assert(g.apply_order(0,"all","movementTactic","hold")==Vector2i(5,0))
	g.gold=200
	assert(g.buy(1,"farmer") and not g.undo_preparation())
	assert(not g.set_movement_tactic(0,"hold",false))
	for mode in [Game.MODE_PVE,Game.MODE_DUEL,Game.MODE_SURVIVAL]:
		var m=Game.new(0,mode,2,47)
		put(m,3,"paladin").movementTactic="hold"
		if m.bot:
			m.bot.board.fill(null)
			put(m.bot,3,"bones").movementTactic="hold"
		m.start()
		if m.bot:assert(m.bot.board[3].movementTactic=="direct")
		assert(m.actors[0].movementTactic=="hold" and m.actors[1].movementTactic=="direct")
		assert(not m.arrange(true) and not m.auto_orders() and not m.undo_preparation())
		var initial=m.actors[1].pos.y
		m.advance(3)
		assert(m.actors[1].pos.y>initial)
		m.phase=Game.RESULT
		m.next_round()
		assert(m.board[3].movementTactic=="hold")
	var bonus=Game.new(0,Game.MODE_SURVIVAL)
	bonus.survival.bonus=true
	bonus.wave=10
	put(bonus,3,"paladin").movementTactic="hold"
	bonus.start()
	var troll=bonus.actors[1]
	var origin=troll.pos.y
	bonus.advance(3)
	assert(troll.movementTactic=="direct" and troll.pos.y>origin)
	var final=Game.new(0)
	final.round_no=int(final.rules.rounds)+1
	put(final,3,"paladin").movementTactic="hold"
	final.start()
	assert(final.final_round() and final.actors.slice(1).all(func(a):return a.movementTactic!="hold"))
	var lab=Game.new(0,Game.MODE_LAB)
	lab.phase=Game.BATTLE
	var anchor=lab.spawn("footman",0,Vector2(0,5),"nearest",true,"hold")
	var ai=lab.spawn("footman",1,Vector2(0,-5),"nearest",true,"hold")
	ai.movementTactic="hold"
	lab.advance(2)
	assert(ai.movementTactic=="direct" and ai.pos.y>-4 and anchor.pos.y==5)
	assert(lab.spawn("dragon",1,Vector2.ZERO,"nearest",true,"hold").movementTactic=="direct")
	var kiter=lab.spawn("crossbowman",1,Vector2.ZERO,"nearest",true,"kite")
	kiter.maneuver.budget=0.0
	lab.step()
	assert(kiter.movementTactic=="direct")
	var app=load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	app.begin(0)
	put(app.game,0,"footman")
	put(app.game,1,"crossbowman")
	app.cell_clicked(0)
	app.switch_prep(2)
	var option=app.hud.get_node("OrderScope")
	assert(option.selected==0 and option.size.y==44)
	option.item_selected.emit(2)
	app.hud.get_node("MovementTactic").item_selected.emit(4)
	assert(app.game.board[1].movementTactic=="direct")
	app.hud.get_node("ApplyOrders").pressed.emit()
	assert(app.game.board[1].movementTactic=="kite" and app.game.board[0].movementTactic=="direct")
	app.open_lab()
	assert(app.hud.get_node("LabMovement1").is_item_disabled(3))
	app.queue_free()
	await root.get_node("AudioManager").shutdown()
	benchmark()
	print("PASS formation, undo, scoped orders, offensive AI and preparation UI")
	quit()
