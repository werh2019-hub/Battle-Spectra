extends SceneTree

const Game=preload("res://match.gd")
# [maximum, regeneration, [ability, cost, cooldown]...]
const EXPECTED={
	"paladin":[100,0.5,["divine_revive",60,15]],
	"cleric":[30,0.5,["blessing",10,10]],
	"healer":[60,0.8,["great_blessing",15,10]],
	"battle_mage":[80,1.0,["lightning",20,10]],
	"archmage":[150,2.0,["chain_lightning",40,10],["water_ball",50,15]],
	"soul":[100,0.5,["possess",50,25]],
	"banshee":[80,0.8,["scream",35,18]],
	"necromancer":[100,1.0,["summon_undead",35,15]],
	"lich":[180,2.0,["lord_of_dead",50,12]],
	"high_vampire":[80,0.7,["mist",30,20]],
	"elf_leader":[100,0.8,["arrow_hail",35,15],["leader_shot",15,10]],
	"blade_dancer":[60,0.5,["shadow_step",15,8]],
	"shadow_blade":[80,0.7,["shadow_cloak",25,12]],
	"elf_druid":[80,1.0,["elf_roots",20,10]],
	"high_druid":[120,1.5,["summon_ent",45,20],["elf_roots",20,10]],
	"nature_lord":[200,2.5,["summon_ent",60,20],["forest_heal",35,15],["elf_roots",30,10]],
	"wind_caster":[100,1.2,["wind_cover",30,15],["wind_gust",20,10]],
	"wolf":[40,0.3,["wolf",20,14]],
	"spider":[60,0.5,["spider",15,9]],
	"bear":[150,1.0,["bear",35,10]],
	"wood":[80,1.2,["wood",25,9]],
	"undead":[100,1.0,["undead",40,10]],
	"ogre":[60,0.5,["ogre",20,12]],
	"harpy":[60,0.5,["harpy",20,9]],
	"dragon":[250,3.0,["dragon",50,14]],
	"griffin":[60,0.6,["griffin",20,10]],
	"elder_tree":[250,3.0,["elder_tree",60,12]],
	"toad":[60,0.5,["toad",15,8]],
	"flytrap":[60,0.6,["flytrap",15,7]],
	"hydra":[300,3.5,["hydra",25,5]],
	"fungus":[80,0.8,["fungus",20,8]],
	"basilisk":[100,1.0,["basilisk",30,9]],
	"leviathan":[400,4.0,["leviathan",45,7]],
}
var checks=0
var failures=0

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL MANA: ",label)

func _initialize():call_deferred("run")

func fight():
	var g=Game.new(0,Game.MODE_LAB)
	g.phase=Game.BATTLE
	g.elapsed=30
	g.rng.seed=1234
	return g

func cast(g,a,b):
	match int(a.d.faction):
		0:Game.HumanRules.cast(g,a)
		2:
			if a.d.has("summonPool"):g.advance_summoning(a)
			elif a.d.has("mistDuration"):g.update_mist(a)
			else:g.skills(a,b,a.pos.distance_to(b.pos))
		3:
			if "shadow_step" in a.d.skills:Game.ElfRules.advance_dash(g,a)
			else:Game.ElfRules.cast(g,a)
		4:g.enemy_skills(a,b,a.pos.distance_to(b.pos))

func test_ability(unit,entry,regen,side):
	var g=fight()
	var a=g.spawn(unit,side,Vector2.ZERO)
	var b=g.spawn("farmer",1-side,Vector2(0,minf(1.5,a.d.range)))
	var ally=g.spawn("archmage",side,Vector2.RIGHT)
	b.hp=1000
	b.cool=1000
	a.cool=1000
	a.hp=a.d.hp*0.4
	ally.mana=7
	ally.hp=0 if unit in ["paladin","undead"] else 1
	ally.cool=1000
	var id=entry[0]
	var cost=float(entry[1])
	var delay=float(entry[2])
	for key in a.human_cool:a.human_cool[key]=300.0
	for key in a.elf_cool:a.elf_cool[key]=300.0
	if Game.HUMAN_TIMERS.has(id):a.human_cool[Game.HUMAN_TIMERS[id]]=0.0
	if Game.ELF_TIMERS.has(id):a.elf_cool[Game.ELF_TIMERS[id]]=0.0
	var label=unit+"/"+id
	check(g.ability_duration(a.d,id)==delay,label+" configured cooldown")
	g.elapsed=1.95
	cast(g,a,b)
	check(g.ability_cooldown(a,id)==0 and a.mana==a.d.maxMana,label+" warmup")
	g.elapsed=2
	a.mana=cost-regen*Game.STEP/2
	var before=a.mana
	cast(g,a,b)
	check(a.mana==before and g.ability_cooldown(a,id)==0,label+" insufficient mana")
	a.stun=1
	g.advance(Game.STEP)
	check(is_equal_approx(a.mana,before+regen*Game.STEP),label+" fractional regen while stunned")
	a.stun=0
	before=a.mana
	cast(g,a,b)
	check(is_equal_approx(a.mana,before-cost),label+" debit once at activation")
	check(is_equal_approx(g.ability_cooldown(a,id),delay),label+" timer starts on cast")
	a.mana=a.d.maxMana
	check(not g.can_use_ability(a,id),label+" cooldown blocks at full mana")
	if unit in ["paladin","undead"]:
		check(ally.hp>0 and ally.mana==7,label+" restores HP and preserves remaining mana")

func test_priorities():
	for unit in ["archmage","elf_leader","high_druid","nature_lord","wind_caster"]:
		var g=fight()
		var a=g.spawn(unit,0,Vector2.ZERO)
		a.hp-=6
		var b=g.spawn("farmer",1,Vector2(0,1.5))
		b.hp=1000
		for key in a.human_cool:a.human_cool[key]=0.0
		for key in a.elf_cool:a.elf_cool[key]=0.0
		var first=EXPECTED[unit][2]
		a.mana=first[1]
		cast(g,a,b)
		check(a.mana==0 and g.ability_cooldown(a,first[0])==first[2],unit+" highest priority")
		for entry in EXPECTED[unit].slice(3):
			check(g.ability_cooldown(a,entry[0])==0,unit+" independent timer "+entry[0])
			a.mana=entry[1]
			cast(g,a,b)
			check(a.mana==0 and g.ability_cooldown(a,entry[0])==entry[2],unit+" fallback "+entry[0])

func test_compound():
	var g=fight()
	var lich=g.spawn("lich",0,Vector2.ZERO)
	var enemy=g.spawn("footman",1,Vector2(0,1.5))
	enemy.hp=1000
	g.advance_summoning(lich)
	for i in 40:g.advance_summoning(lich)
	check(lich.mana==130 and g.actors.size()==4 and lich.summon_cool==12,"cast completion summons twice without second debit")
	var boss=g.spawn("elder_tree",1,Vector2.ZERO)
	g.enemy_skills(boss,lich,0)
	var spirits=g.actors.filter(func(a):return a.d.id=="wood")
	check(boss.mana==190 and spirits.size()==2 and spirits.all(func(a):return a.mana==80),"boss pays once, spirits spawn at full mana")
	var healer=g.spawn("healer",0,Vector2.ZERO)
	var patient=g.spawn("footman",0,Vector2.ZERO)
	patient.hp=5
	patient.poison=3
	healer.human_cool.heal=0
	Game.HumanRules.cast(g,healer)
	check(patient.hp==13 and patient.poison==0 and healer.mana==45,"heal and cleanse cost 15 total")
	healer.human_cool.heal=0
	patient.hp=patient.d.hp
	Game.HumanRules.cast(g,healer)
	check(healer.mana==45 and healer.human_cool.heal==0,"no healing target, no mana or cooldown")
	patient.fear=3
	Game.HumanRules.cast(g,healer)
	check(patient.fear==0 and healer.mana==30,"cleanse-only cast charges once")
	var mage=g.spawn("necromancer",0,Vector2.ZERO)
	mage.mana=0
	var before=enemy.hp
	g.resolve_strike(mage,enemy)
	check(enemy.hp<before and mage.mana==0 and enemy.chill>0,"magic attack and passive slow work without mana")
	var vampire=g.spawn("high_vampire",0,Vector2.ZERO)
	vampire.hp=10
	g.resolve_strike(vampire,enemy)
	check(vampire.mana==80 and vampire.hp>10,"lifesteal is free")
	var boar=g.spawn("boar",1,Vector2.ZERO)
	g.enemy_skills(boar,patient,0)
	check(not boar.has("mana") and boar.ability==10 and boar.charging==1,"boar charge remains free")
	var spider=g.spawn("spider",1,Vector2.ZERO)
	g.enemy_skills(spider,lich,0)
	check(spider.mana==60 and spider.ability==0,"immune target does not consume mana")
	var hidden=g.spawn("shadow_blade",0,Vector2.ZERO)
	hidden.mana=0
	hidden.invisible=5
	check(Game.ElfRules.attack_profile(g,hidden).multiplier==3,"shadow strike passive is free")

func test_summon_cap_during_cast():
	var g=Game.new(2,Game.MODE_SURVIVAL)
	g.survival.bonus=true
	g.survival.cfg.bonus.summonLimit=1
	g.elapsed=2
	var lich=g.spawn("lich",0,Vector2.ZERO)
	lich.board_unit=true
	g.spawn("troll",1,Vector2.RIGHT)
	check(g.advance_summoning(lich) and lich.mana==130,"paid at the beginning of a valid cast")
	g.spawn("bones",0,Vector2.ZERO,false,false)
	for i in 40:g.advance_summoning(lich)
	check(lich.mana==180 and lich.summon_cool==0 and g.actors.size()==3,"refund when the bonus summon pool fills during windup")


func test_modes():
	for mode in [Game.MODE_PVE,Game.MODE_DUEL,Game.MODE_SURVIVAL]:
		var g=Game.new(0,mode,2,47)
		g.board[3]={"id":"cleric","weakest":false}
		g.start()
		var a=g.actors[0]
		a.mana=1
		g.phase=Game.RESULT
		g.next_round()
		g.start()
		check(g.actors[0].mana==30 and not is_same(a,g.actors[0]),mode+" full mana in the next round")
	var g=Game.new(3,Game.MODE_SURVIVAL)
	g.wave=10
	g.survival.bonus=true
	g.board[3]={"id":"nature_lord","weakest":false}
	g.start()
	var a=g.actors[0]
	a.hp=100000
	a.mana=0
	a.stun=160
	a.cool=1000
	g.advance(10.1)
	check(is_equal_approx(a.mana,g.elapsed*2.5) and g.actors.size()==11,"bonus reinforcement does not refill mana")
	g.advance(120.0)
	check(g.phase==Game.BATTLE and g.actors.size()<=49 and a.mana==200 and g.survival.lives==5,"130-second bonus wave remains bounded, mana caps and lives stay intact")
	g.survival.cfg.bonus.summonLimit=0
	a.stun=0
	a.elf_cool.ent=0
	a.elf_cool.heal=100
	a.elf_cool.roots=100
	g.actors[1].pos=a.pos+Vector2.RIGHT
	Game.ElfRules.cast(g,a)
	check(a.mana==200 and a.elf_cool.ent==0,"blocked summon spends no mana or cooldown")

func test_ui():
	var app=load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	app.lab_left="archmage"
	app.lab_right="boar"
	app.open_lab()
	check(app.unit_ability_card(app.game.db.archmage).contains("40 маны") and app.mana_stats(app.game.db.archmage).contains("150"),"card shows mana and spell costs")
	app.start_lab()
	var a=app.game.actors[0]
	a.mana=75
	app.draw_fight()
	check(app.hp_bars[0].get_meta("mana_fill").size.x==21.5 and not app.hp_bars[1].has_meta("mana_fill"),"only mana users draw a proportionate blue bar")
	var tap=InputEventMouseButton.new()
	tap.button_index=MOUSE_BUTTON_LEFT
	tap.pressed=true
	tap.position=app.world.camera.unproject_position(app.world.models[0].position)
	root.push_input(tap,true)
	check(app.fight_inspector_text!=null,"battle HUD can select the unit")
	if app.fight_inspector_text!=null:
		check(app.fight_inspector_text.text.contains("75 / 150") and app.fight_inspector_text.text.contains("Цепная молния · 2 с"),"battle card shows live mana and cooldown")
		app.game.advance(1.001)
		app.draw_fight()
		check(app.fight_inspector_text.text.contains("77 / 150") and app.fight_inspector_text.text.contains("Цепная молния · 1 с"),"battle card updates in simulation time")
	app.queue_free()
	await root.get_node("AudioManager").shutdown()

func run():
	var g=Game.new()
	check(not Game.FactionRules.allowed(1),"orcs stay locked")
	check(EXPECTED.size()==33 and g.rules.initialAbilityDelay==2 and g.rules.battleSpeed==0.75,"roster, warmup and battle speed")
	for d in g.db.values():
		var a=g.spawn(d.id,0,Vector2.ZERO)
		check(a.has("mana")==EXPECTED.has(d.id),d.id+" mana eligibility")
		var abilities=d.get("manaCosts",{}).keys()
		for skill in ["rage","boar"]:
			if skill in d.skills or d.id==skill:abilities.append(skill)
		for ability in abilities:
			g.elapsed=1.95
			check(g.ability_cooldown(a,ability)==0 and not g.can_use_ability(a,ability),d.id+" initial gate "+ability)
			g.elapsed=2.0
			check(g.can_use_ability(a,ability),d.id+" ready at two seconds "+ability)
		if not EXPECTED.has(d.id):continue
		var expected=EXPECTED[d.id]
		check(a.mana==expected[0] and d.manaRegen==expected[1] and d.manaCosts.size()==expected.size()-2,d.id+" initial values")
		for entry in expected.slice(2):
			check(d.manaCosts[entry[0]]==entry[1],d.id+" configured cost")
			for side in 2:test_ability(d.id,entry,expected[1],side)
	test_priorities()
	test_compound()
	test_summon_cap_during_cast()
	test_modes()
	await test_ui()
	print("MANA ",checks," checks, ",failures," failures")
	quit(int(failures>0))
