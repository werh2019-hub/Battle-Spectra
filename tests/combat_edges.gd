extends SceneTree
const Game=preload("res://match.gd")
var failures=0
var checks=0

func check(condition,label):
	checks+=1
	if not condition:
		failures+=1
		printerr("FAIL: ",label)

func battle():
	var game=Game.new(2,Game.MODE_LAB)
	game.phase=Game.BATTLE
	game.rng.seed=1
	return game

func flying_melee():
	var g=battle()
	var left=g.spawn("harpy",0,Vector2(0,4))
	var right=g.spawn("harpy",1,Vector2(0,-4))
	check(is_same(g.target(left),right),"flying melee can acquire airborne opponents")
	g.advance(45.0)
	check(g.phase==Game.RESULT and g.reward==0,"harpy mirror finishes without rewards")
	check(g.combat_totals[0].attack>0 and g.combat_totals[1].attack>0,"airborne melee impacts land")
	g=battle()
	var ground=g.spawn("footman",0,Vector2.ZERO)
	var flyer=g.spawn("harpy",1,Vector2.RIGHT)
	check(g.target(ground)==null,"ground melee still cannot attack a flying target")
	flyer.flight=0
	g.strike(ground,flyer)
	flyer.flight=5
	g.elapsed=0.25
	g.process_hits()
	check(flyer.hp==flyer.d.hp and g.pending_hits.is_empty(),"takeoff evades a ground strike during windup")

func inside(a):
	return a.pos==a.pos.clamp(Game.FIELD_MIN,Game.FIELD_MAX)

func boundaries():
	for id in ["ogre","harpy","wolf","slime"]:
		var g=battle()
		g.elapsed=3
		var edge=Vector2(Game.FIELD_MAX.x,Game.FIELD_MIN.y)
		var a=g.spawn(id,1,edge+Vector2(0,1) if id!="slime" and id!="wolf" else edge)
		var b=g.spawn("footman",0,edge)
		b.hp=1000
		if id=="slime":
			a.hp=0
			g.step()
		else:g.enemy_skills(a,b,a.pos.distance_to(b.pos))
		if id in ["wolf","slime"]:check(g.actors.size()>2,id+" spawns children")
		check(g.actors.all(inside),id+" respects arena bounds")

func root_targets():
	for id in ["elf_druid","nature_lord"]:
		var g=battle()
		g.elapsed=3
		var caster=g.spawn(id,0,Vector2.ZERO)
		caster.elf_cool.ent=20
		var flyer=g.spawn("harpy",1,Vector2(0,1))
		var immune=g.spawn("bones",1,Vector2(0,2))
		var targets=[]
		for i in 4:targets.append(g.spawn("footman",1,Vector2(0,i+3)))
		Game.ElfRules.cast(g,caster)
		var limit=3 if id=="nature_lord" else 1
		check(immune.root==0 and flyer.root==0,"ignore immune targets")
		check(targets.filter(func(a):return a.root>0)==targets.slice(0,limit),id+" roots nearest eligible enemies")
		check(caster.combat_stats.casts==1 and caster.mana==caster.d.maxMana-caster.d.manaCosts.elf_roots,"roots paid once")

func charge_interruption():
	var g=battle()
	var boar=g.spawn("boar",1,Vector2.RIGHT)
	var hunter=g.spawn("elf_hunter",0,Vector2.ZERO)
	g.elapsed=3
	g.enemy_skills(boar,hunter,1)
	g.advance(boar.charge_left)
	check(boar.charging==2,"reached charge impact step")
	boar.hp=0.01
	Game.ElfRules.on_hit(g,hunter,boar)
	g.step()
	check(boar.hp<=0 and hunter.hp==hunter.d.hp and hunter.daze==0,"fatal poison cancels charge before impact")

func pending_spell():
	var g=Game.new(0,Game.MODE_SURVIVAL)
	g.survival.bonus=true
	var wizard=g.spawn("archmage",0,Vector2.ZERO)
	var troll=g.spawn("troll",1,Vector2.ONE)
	g.pending_spells.append({"source":wizard,"target":troll,"position":troll.pos,"side":0,"due":0.8})
	troll.hp=0
	var next=g.spawn("troll",1,troll.pos)
	g.elapsed=0.8
	Game.HumanRules.process_spells(g)
	check(next.hp==next.d.hp-4,"new troll in splash area only takes area damage")

func _initialize():
	flying_melee()
	boundaries()
	root_targets()
	charge_interruption()
	pending_spell()
	print("COMBAT EDGES ",checks," checks, ",failures," failures")
	quit(int(failures>0))
