extends SceneTree

const Game=preload("res://match.gd")
var checks=0
var failures=0

func _initialize():call_deferred("run")

func check(ok,message):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL MOVEMENT: ",message)

func battle():
	var game=Game.new(0,Game.MODE_LAB)
	game.phase=Game.BATTLE
	game.rng.seed=123
	return game

func fight_actor(game,id,side,pos,tactic,priority="nearest"):
	return game.spawn(id,side,pos,priority,true,tactic,true)

func test_flank(side,tactic):
	var game=battle()
	var forward=-1 if side==0 else 1
	var sign=Game.MovementRules.flank_sign(side,tactic)
	var attacker=fight_actor(game,"shadow_blade",side,Vector2(0,-forward*6),tactic,"ranged")
	attacker.elf_cool.cloak=100
	attacker.cool=100
	var screen=[]
	for column in range(-4,5):
		var enemy=fight_actor(game,"footman",1-side,Vector2(column,0),"hold")
		enemy.cool=100
		screen.append(enemy)
	var archer=fight_actor(game,"crossbowman",1-side,Vector2(0,forward*3),"hold")
	archer.cool=100
	var deepest=0.0
	var max_side=0.0
	var minimum_gap=100.0
	var speed_ok=true
	for i in 550:
		var before=attacker.pos
		game.step()
		max_side=maxf(max_side,attacker.pos.x*sign)
		if attacker.pos.y*forward>=0 and not attacker.maneuver.get("done",false):
			minimum_gap=minf(minimum_gap,attacker.pos.distance_to(screen[-1 if sign>0 else 0].pos))
		deepest=maxf(deepest,forward*attacker.pos.y)
		speed_ok=speed_ok and attacker.pos.distance_to(before)<=attacker.d.speed*game.STEP+0.0001
		if attacker.maneuver.get("done",false):break
	check(speed_ok,"%d %s respects speed" % [side,tactic])
	check(attacker.maneuver.get("done",false) and not attacker.maneuver.get("failed",false),"%d %s finishes bypass" % [side,tactic])
	check(max_side>=4.5 and max_side<=5 and deepest>=2.6 and minimum_gap>=0.45,"%d %s side, depth, clearance" % [side,tactic])
	check(is_same(game.target(attacker),archer),"flanking retains the ranged target priority")
	archer.hp=0
	game.step()
	check(attacker.maneuver.done,"a different target does not restart the flank")
	return max_side

func test_blocked():
	var game=battle()
	var a=fight_actor(game,"footman",0,Vector2.ZERO,"flank_left")
	a.cool=100
	for i in 12:
		var b=fight_actor(game,"footman",1,Vector2.RIGHT.rotated(i*TAU/12.0)*0.46,"hold")
		b.cool=100
	game.advance(2)
	check(a.maneuver.get("failed",false) and a.movementTactic=="flank_left","surrounded actor falls back without changing its order")
	check(a.pos.length()<0.01,"blocked actor cannot cross surrounding units")
	var other=battle()
	var slow=fight_actor(other,"footman",0,Vector2(0,Game.FIELD_MAX.y-1),"flank_right")
	slow.d=slow.d.duplicate()
	slow.d.speed=0.08
	var target=fight_actor(other,"footman",1,Vector2(0,Game.FIELD_MIN.y+1),"hold")
	target.cool=100
	other.advance(35.0)
	check(slow.maneuver.get("failed",false),"flank has an absolute timeout")

func test_hold():
	var game=battle()
	var a=fight_actor(game,"footman",0,Vector2(0,10),"hold","strongest")
	var distant=fight_actor(game,"paladin",1,Vector2(0,-10),"hold")
	game.advance(8)
	check(a.pos==Vector2(0,10) and distant.pos==Vector2(0,-10) and game.phase==Game.BATTLE,"mutual hold stays in battle without assigning a winner")
	var close=fight_actor(game,"footman",1,Vector2(0,9),"hold")
	close.cool=100
	game.advance(0.65)
	check(close.hp<close.d.hp and a.pos==Vector2(0,10),"hold attacks eligible enemies in reach despite a stronger distant enemy")
	a.gust_time=0.3
	a.gust_velocity=Vector2(3,0)
	game.advance(1.0)
	check(a.pos.x>0.8,"forced displacement still applies")
	var moved=Vector2(a.pos)
	game.advance(1.0)
	check(a.pos==moved,"holds the displaced position")

func test_kite():
	var game=battle()
	var a=fight_actor(game,"crossbowman",0,Vector2.ZERO,"kite","strongest")
	a.cool=1
	var threat=fight_actor(game,"footman",1,Vector2(0,-1.2),"hold")
	var chosen=fight_actor(game,"bear",1,Vector2(0,-12),"hold")
	chosen.cool=100
	threat.cool=100
	game.advance(0.4)
	check(a.pos.y>0.2 and is_same(game.target(a),chosen),"retreats from the closest threat while prioritizing a different target")
	game.advance(2)
	check(chosen.hp<chosen.d.hp,"kiting shooter still attacks")
	var deep=battle()
	var k=fight_actor(deep,"archmage",0,Vector2(0,Game.FIELD_MAX.y-0.2),"kite")
	var foe=fight_actor(deep,"footman",1,Vector2(0,Game.FIELD_MAX.y-1.2),"hold")
	k.cool=200
	foe.cool=200
	deep.advance(30)
	check(k.pos.y<=deep.FIELD_MAX.y and k.move_state!="retreat","arena edge breaks retreat without movement beyond the boundary")
	var budget=battle()
	var runner=fight_actor(budget,"elf_sniper",0,Vector2(0,-10),"kite")
	var chaser=fight_actor(budget,"footman",1,Vector2(0,-11),"direct")
	runner.cool=200
	chaser.cool=200
	budget.advance(32)
	check(runner.maneuver.get("budget",6.0)<=0.001 and runner.move_state!="retreat","finite retreat budget ends repeated kiting")

func test_specials():
	var game=battle()
	var dancer=fight_actor(game,"blade_dancer",0,Vector2(0,2),"hold")
	var enemy=fight_actor(game,"footman",1,Vector2(0,-1),"hold")
	dancer.elf_cool.dash=0
	game.elapsed=2
	game.advance(0.5)
	check(dancer.pos.y<1 and enemy.hp<enemy.d.hp,"blade dash overrides hold")
	var rooted=fight_actor(game,"footman",0,Vector2(4,4),"flank_left")
	rooted.root=5
	game.advance(0.6)
	check(rooted.pos==Vector2(4,4),"root blocks flank")
	var stunned=fight_actor(game,"crossbowman",0,Vector2(-3,4),"kite")
	stunned.stun=5
	game.advance(0.6)
	check(stunned.pos==Vector2(-3,4),"stun blocks retreat")
	for id in ["paladin","archmage","soul","lich","high_vampire","nature_lord"]:
		var g=battle()
		g.elapsed=20
		var caster=fight_actor(g,id,0,Vector2.ZERO,"hold")
		var victim=fight_actor(g,"footman",1,Vector2(0,3),"hold")
		victim.cool=100
		for spell in caster.human_cool:caster.human_cool[spell]=0
		for spell in caster.elf_cool:caster.elf_cool[spell]=0
		if id=="paladin":
			var ally=g.spawn("farmer",0,Vector2.ZERO)
			ally.hp=0
		if id=="high_vampire":
			caster.hp=10
			victim.pos=Vector2.RIGHT
		var mana=caster.mana
		g.advance(0.05)
		check(caster.pos==Vector2.ZERO and caster.mana<mana,id+" casts while holding")
	var charge=battle()
	var boar=fight_actor(charge,"boar",1,Vector2(0,-4),"hold")
	var anchor=fight_actor(charge,"footman",0,Vector2.ZERO,"hold")
	anchor.cool=100
	charge.elapsed=2
	charge.advance(1.2)
	check(boar.pos.y>-4.0 and anchor.hp<anchor.d.hp,"boar charge overrides hold")
	var flying=battle()
	var melee=fight_actor(flying,"footman",0,Vector2.ZERO,"hold")
	var air=fight_actor(flying,"harpy",1,Vector2.RIGHT,"hold")
	air.ability=100
	air.cool=100
	flying.advance(1)
	check(air.hp==air.d.hp and melee.pos==Vector2.ZERO,"holding melee cannot hit flying targets")

func test_orders():
	var game=Game.new(0)
	game.gold=1000
	game.buy(0,"farmer")
	check(game.get_movement_tactic(game.board[0])=="direct" and not game.set_movement_tactic(0,"kite"),"default and melee exclusion")
	game.set_movement_tactic(0,"flank_left")
	game.set_target_priority(0,"strongest")
	game.upgrade(0,"footman")
	check(game.board[0].movementTactic=="flank_left" and game.get_target_priority(game.board[0])=="strongest","upgrade retains both orders")
	var converted=Game.new(0)
	converted.gold=1000
	converted.board[0]={"id":"crossbowman","movementTactic":"kite"}
	converted.db.crossbowman.next=["footman"]
	check(converted.upgrade(0,"footman") and converted.board[0].movementTactic=="direct" and not converted.last_error.is_empty(),"incompatible upgrade resets the order with a notice")
	for mode in [Game.MODE_PVE,Game.MODE_DUEL,Game.MODE_SURVIVAL]:
		var match_game=Game.new(0,mode,2,47)
		match_game.board[0]={"id":"crossbowman","movementTactic":"kite"}
		match_game.start()
		var old=match_game.actors[0]
		check(old.movementTactic=="kite" and not match_game.set_movement_tactic(0,"hold"),mode+" battle order lock")
		old.maneuver.budget=0
		match_game.phase=Game.RESULT
		match_game.next_round()
		match_game.start()
		check(match_game.actors[0].movementTactic=="kite" and match_game.actors[0].maneuver.is_empty(),mode+" fresh maneuver after a round")
	var old=battle().spawn("footman",0,Vector2.ZERO,"nearest",true,"kite")
	check(old.movementTactic=="direct","invalid legacy kite order falls back")
	for tactic in Game.MovementRules.TACTICS:
		for priority in Game.TARGET_PRIORITIES:
			var g=battle()
			var shooter=fight_actor(g,"crossbowman",0,Vector2.ZERO,tactic,priority)
			g.spawn("footman",1,Vector2(0,-4))
			g.spawn("crossbowman",1,Vector2(1,-5))
			g.advance(0.5)
			check(shooter.movementTactic==tactic and shooter.targetPriority==priority,"independent orders "+tactic+"/"+priority)

func test_ui():
	var app=load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	app.begin(0)
	app.game.buy(0,"farmer")
	app.cell_clicked(0)
	app.switch_prep(2)
	var option=app.hud.get_node("MovementTactic")
	check(option.item_count==5 and option.is_item_disabled(4) and option.size.y>=44 and option.mouse_filter==Control.MOUSE_FILTER_STOP,"touch-sized movement buttons with melee restriction")
	option.select(3)
	option.item_selected.emit(3)
	check(app.game.board[0].movementTactic=="hold" and is_instance_valid(app.world.order_marker),"preparation saves and displays selected order")
	app.cell_clicked(1)
	app.switch_prep(2)
	check(app.game.board[0]==null and app.game.board[1].movementTactic=="hold" and app.hud.get_node("MovementTactic").selected==3,"moving the unit keeps the selection and order")
	app.start_battle()
	app.inspect_fighter(app.game.actors[0])
	check(app.fight_inspector_text.text.contains("Удержание позиции") and not app.hud.has_node("MovementTactic"),"battle inspection is read only")
	app.open_lab()
	app.lab_select("elf_sniper",0)
	app.hud.get_node("LabMovement0").item_selected.emit(4)
	app.start_lab()
	check(app.game.actors[0].movementTactic=="kite","lab can test a chosen tactic")
	app.queue_free()
	await root.get_node("AudioManager").shutdown()

func run():
	var direct=battle()
	var a=fight_actor(direct,"footman",0,Vector2.ZERO,"direct")
	direct.spawn("footman",1,Vector2(0,-8))
	direct.step()
	check(a.pos==Vector2(0,-0.05),"direct follows the original step")
	for tactic in ["flank_left","flank_right"]:
		var one=test_flank(0,tactic)
		var two=test_flank(1,tactic)
		check(is_equal_approx(one,two),tactic+" mirrors both teams")
	test_blocked()
	test_hold()
	test_kite()
	test_specials()
	test_orders()
	await test_ui()
	print("MOVEMENT ",checks," checks, ",failures," failures")
	quit(int(failures>0))
