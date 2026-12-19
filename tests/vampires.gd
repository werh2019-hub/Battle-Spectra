extends SceneTree
const Game=preload("res://match.gd")
var checks=0
var failures=0

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",label)

func _initialize():call_deferred("run")

func purchases():
	for mode in [Game.MODE_PVE,Game.MODE_DUEL,Game.MODE_SURVIVAL]:
		var g=Game.new(2,mode,2,47)
		g.gold=430
		check(not g.buy(0,"necromancer") and not g.buy(0,"high_vampire"),"upgrade only")
		for i in 2:
			check(g.buy(i,"bones") and g.upgrade(i,"mage") and g.upgrade(i,"necromancer"),"caster branch")
		check(g.upgrade(0,"lich") and g.gold==245,"lich price")
		check(not g.upgrade(1,"lich") and g.gold==245 and g.board[1].id=="necromancer","limit before payment")
		check(g.last_error=="Лич — уникальный юнит. Максимум 1 на армию","limit hint")
		for i in 2:
			check(g.buy(i+2,"vampire") and g.gold==210-i*85,"buy vampire")
			check(g.upgrade(i+2,"high_vampire") and g.gold==160-i*85,"upgrade vampire")
		check(g.lab_allowed("vampire") and g.lab_allowed("high_vampire"),"lab")
	var has_lich=false
	var seen=false
	for seed_value in 10:
		var bot=Game.new(2)
		bot.gold=6000
		Game.BotArmy.prepare(bot,10,seed_value)
		check(bot.board.filter(func(s):return s!=null and s.id=="lich").size()<=1,"AI limit")
		has_lich=has_lich or bot.board.any(func(s):return s!=null and s.id=="lich")
		seen=seen or bot.board.any(func(s):return s!=null and s.id=="high_vampire")
	check(has_lich,"AI reaches lich")
	check(seen,"AI buys and upgrades vampires")

func healing(id,side):
	var g=Game.new(2)
	var a=g.spawn(id,side,Vector2.ZERO)
	var b=g.spawn("footman",1-side,Vector2.RIGHT)
	var ratio=0.3 if id=="vampire" else 0.5
	a.hp=10.0
	b.d=b.d.duplicate()
	b.d.resist=0.25
	var loss=a.d.damage*0.75/(1+g.rules.armorFactor*b.d.armor)
	g.resolve_strike(a,b)
	check(is_equal_approx(a.hp,10+loss*ratio),"mitigation")
	check(Game.FactionRules.immune_to_debuffs(a),"undead")
	var hp=a.hp
	g.resolve_strike(a,b,{"active":true})
	g.ability_damage(a,b,1)
	g.deal_damage(a,b,0.5,"ability")
	g.resolve_strike(a,b,{"base_damage":0})
	g.resolve_strike(a,g.spawn("farmer",side,Vector2.ZERO))
	check(a.hp==hp,"no skill, periodic, zero or friendly healing")
	var ghost=g.spawn("ghost",1-side,Vector2.RIGHT)
	g.rng.seed=1234
	for i in 50:
		ghost.hp=100
		a.hp=10
		g.resolve_strike(a,ghost)
		if ghost.hp==100:break
	check(ghost.hp==100 and a.hp==10,"dodge")
	b.hp=1
	g.resolve_strike(a,b)
	check(is_equal_approx(a.hp,10+ratio),"overkill")
	a.hp=a.d.hp-0.01
	b.hp=10
	g.resolve_strike(a,b)
	check(a.hp==a.d.hp,"HP cap")

func mist(side):
	var g=Game.new(2)
	g.phase=Game.BATTLE
	var a=g.spawn("high_vampire",side,Vector2.ZERO)
	var b=g.spawn("archer",1-side,Vector2.RIGHT)
	a.hp=22.49
	for i in 3:check(is_equal_approx(g.attack_speed_factor(a),1.3),"thirst no stacking")
	g.heal_unit(a,a,0.01)
	check(is_equal_approx(g.attack_speed_factor(a),1.0),"exact half")
	a.hp=20
	g.elapsed=2.70
	a.cool=10
	b.cool=10
	g.strike(b,a)
	for i in 5:g.step()
	check(not a.mist and g.pending_hits[0].launched,"delay and projectile in flight")
	g.strike(a,b)
	g.step()
	check(a.mist and g.pending_hits.size()==1,"pending swing cancelled")
	var hp=b.hp
	g.strike(a,b)
	g.resolve_strike(a,b)
	a.cool=0
	a.poison=1
	a.poison_dps=8
	var ally=g.spawn("farmer",side,Vector2.ZERO)
	ally.cool=10
	g.pending_spells.append({"source":b,"target":ally,"position":a.pos,"side":1-side,"due":g.elapsed})
	for i in 39:g.step()
	check(ally.hp<ally.d.hp and a.hp==20 and b.hp==hp and a.mist and g.pending_hits.is_empty(),"projectile, splash, DOT and attack lock")
	g.step()
	check(not a.mist and not g.pending_hits.is_empty(),"attack resumes at two seconds")
	g.deal_damage(b,a,1)
	check(a.hp==19,"vulnerable again")
	g.elapsed=22.95
	g.update_mist(a)
	check(not a.mist,"cooldown")
	g.elapsed=23
	g.update_mist(a)
	check(a.mist,"ready after 20 seconds")

func run():
	purchases()
	for side in 2:
		healing("vampire",side)
		healing("high_vampire",side)
		mist(side)
	var app=load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	app.begin(2)
	check(app.ability_text("lich").contains("Уникальный юнит — максимум 1 на армию"),"unique label")
	for id in ["vampire","high_vampire"]:
		check(app.portrait(id)!=null and app.ability_text(id).contains("Мёртвое тело"),"portrait and trait")
		app.unit_sheet(id,2)
	var g=app.game
	g.gold=120
	g.buy(0,"vampire")
	g.upgrade(0,"high_vampire")
	g.buy(1,"vampire")
	app.start_battle()
	var a=g.actors[0]
	var m=app.world.models[0]
	check(m.has_node("Body/RightArm/Hand/WeaponArm"),"sword")
	m.animate_motion(0.08,0.05)
	check(m.walking>0,"walking")
	a.hp=10
	g.resolve_strike(a,g.actors[2])
	app.draw_fight()
	check(app.world.ability_fx.bursts.any(func(effect):return effect.kind=="lifesteal"),"healing FX")
	a.mist=true
	app.draw_fight()
	check(m.get_node("BloodMist").visible and not m.get_node("Body").visible,"fog")
	a.mist=false
	app.draw_fight()
	check(m.get_node("Thirst").visible and m.get_node("Body").visible,"thirst aura")
	a.hp=0
	app.draw_fight()
	check(m.has_meta("fall"),"fall")
	await create_timer(0.5).timeout
	check(not m.visible,"fall finished")
	g.revive_unit(a,a,20)
	app.draw_fight()
	check(m.visible and not m.has_meta("fall") and is_zero_approx(m.rotation.x),"revival")
	app.queue_free()
	for player in root.get_node("AudioManager").get_children():
		if player is AudioStreamPlayer:player.stop()
	await create_timer(0.3).timeout
	print("VAMPIRES ",checks," checks, ",failures," failures")
	quit(int(failures>0))
