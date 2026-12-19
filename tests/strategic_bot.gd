extends SceneTree
const Game=preload("res://match.gd")
const AI=Game.BotArmy

func _initialize():call_deferred("run")

func worth(g,id):
	var d=g.db[id]
	var total=int(d.cost)
	while not d.shop:
		var parents=g.rules.units.filter(func(u):return d.id in u.next)
		assert(not parents.is_empty())
		d=parents[0]
		total+=int(d.cost)
	return total

func run():
	var signatures={}
	for faction in Game.FactionRules.playable():
		for level in 4:
			var a=Game.new(faction)
			var b=Game.new(faction)
			a.gold=620
			b.gold=620
			AI.prepare(a,11,721,level)
			AI.prepare(b,11,721,level)
			assert(a.board==b.board and a.gold==b.gold)
			var spent=0
			for slot in a.board:
				if slot==null:continue
				assert(a.db[slot.id].faction==faction and slot.movementTactic!="hold")
				spent+=worth(a,slot.id)
				var d=a.db[slot.id]
				if d.get("armyLimit",0)>0:
					assert(a.board.filter(func(entry):return entry!=null and entry.id==d.id).size()<=d.armyLimit)
				assert(slot.movementTactic!="kite" or d.range>3)
			assert(spent+a.gold==620 and a.gold>=0)
			signatures[str(a.board)]=true
	assert(signatures.size()>=8)
	var packed=Game.new(2)
	packed.gold=150
	for cell in 40:packed.board[cell]={"id":"bones"}
	var start=Time.get_ticks_usec()
	var result=AI.prepare(packed,11,721,3)
	assert(packed.board.count(null)==0 and result.upgrades>0 and packed.gold>=0)
	print("EXPERT full-board planning: ",(Time.get_ticks_usec()-start)/1000.0," ms")
	var g=Game.new(0)
	var armor_heavy={"armor":8.0,"ranged":0.0,"magic":0.0,"heal":0.0,"summon":0.0,"aoe":0.0,"vampire":0.0,"mobile":0.0,"large":0.0,"small":0.0,"air":0.0}
	assert(AI.counter(AI.traits(g,g.db.crossbowman),armor_heavy)>AI.counter(AI.traits(g,g.db.footman),armor_heavy))
	var first=Game.new(0,Game.MODE_DUEL,2,47,3)
	var second=Game.new(0,Game.MODE_DUEL,2,47,3)
	for cell in 40:first.board[cell]={"id":"archmage"}
	for game in [first,second]:
		game.round_no=2
		game.bot.gold+=40
		game.prepare_bot()
	assert(first.bot.board==second.bot.board)
	var hard=Game.new(0,Game.MODE_DUEL,2,47,2)
	hard.board[3]={"id":"crossbowman","movementTactic":"hold"}
	hard.start()
	for unit in hard.actors:
		if unit.side==0:unit.hp=0
	hard.step()
	assert(hard.phase==Game.RESULT and hard.bot_history.size()==1)
	assert(hard.bot_history[0].threat.ranged==1.0)
	assert(AI.intelligence(hard.bot_history,0).threat.ranged==0.0)
	assert(AI.intelligence(hard.bot_history,1).threat.ranged==1.0)
	var app=load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	app.choose(Game.MODE_DUEL)
	assert(app.hud.get_node("BotDifficulty").item_count==4)
	app.bot_difficulty=3
	app.begin(0,Game.MODE_DUEL)
	assert(app.game.bot_difficulty==3)
	app.queue_free()
	await root.get_node("AudioManager").shutdown()
	print("PASS four difficulties, budget and caps, counter evaluation, combat observations, hidden-board isolation and UI")
	quit()
