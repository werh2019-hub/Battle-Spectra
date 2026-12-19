extends SceneTree
const Game=preload("res://match.gd")
var checks=0
var errors=0
func check(ok,label):
	checks+=1
	if not ok:
		errors+=1
		printerr("FAIL FACTION: ",label)
func _initialize():
	call_deferred("run")
func run():
	for victory in [true,false]:
		var g=Game.new(0)
		g.phase=Game.BATTLE
		var own=g.spawn("farmer",0,Vector2.ZERO)
		var enemy=g.spawn("boar",1,Vector2(0,5))
		if victory:enemy.hp=0
		else:own.hp=0
		var before=g.gold
		g.step()
		check(g.phase==Game.RESULT and g.reward==(40 if victory else 30),"human reward "+str(victory))
		check(g.gold==before+g.reward,"tax credited")
		g.step()
		check(g.gold==before+g.reward,"tax once per round")
	var g=Game.new(0)
	g.phase=Game.BATTLE
	g.round_no=11
	g.spawn("farmer",0,Vector2.ZERO)
	g.spawn("boar",1,Vector2(0,5)).hp=0
	var gold=g.gold
	g.step()
	check(g.reward==g.rules.crystals and g.gold==gold,"no gold tax on crystal final")
	g=Game.new(1)
	var orc=g.spawn("orc",1,Vector2.ZERO)
	check(g.attack_speed_factor(orc)==1,"orc full health")
	orc.hp=orc.d.hp*0.5
	check(g.attack_speed_factor(orc)==1,"exactly half does not activate")
	orc.hp-=0.01
	check(g.attack_speed_factor(orc)==1.25,"below half grants 25 percent")
	orc.hp=orc.d.hp*0.5
	check(g.attack_speed_factor(orc)==1,"healing removes passive")
	for d in g.rules.units:
		if d.faction!=2:continue
		check(not "dead" in d.skills,"no personal dead skill "+d.id)
		var unit=g.spawn(d.id,0,Vector2.ZERO)
		for key in ["fear","poison","weaken","curse","root","roots","stun","daze","control","shout","chill","frost"]:
			check(not g.apply_debuff(unit,key,5) and unit[key]==0,"faction immunity "+d.id+" / "+key)
	g=Game.new()
	var n=g.spawn("necromancer",0,Vector2.ZERO)
	var foe=g.spawn("ogre",1,Vector2(0,5))
	check(n.d.hp==17 and n.d.damage==5 and n.d.armor==1 and n.d.rate==1 and n.d.speed==1 and n.d.range==20 and n.d.magic,"necromancer card stats")
	var health=foe.hp
	g.resolve_strike(n,foe)
	check(foe.hp==health-5 and foe.chill==5,"ice magic damage and five second slow")
	check(is_equal_approx(g.attack_speed_factor(foe),0.7),"30 percent attack slow")
	var lich=g.spawn("lich",0,Vector2(1,0))
	check(lich.d.hp==30 and lich.d.damage==7 and lich.d.armor==3 and lich.d.rate==1 and lich.d.speed==1 and lich.d.range==20 and lich.d.magic,"lich card stats")
	g.resolve_strike(lich,foe)
	check(is_equal_approx(g.attack_speed_factor(foe),0.5),"50 percent attack slow")
	g.resolve_strike(n,foe)
	check(is_equal_approx(g.attack_speed_factor(foe),0.5),"weaker slow never stacks with stronger")
	foe.frost=0
	check(is_equal_approx(g.attack_speed_factor(foe),0.7),"weaker remaining slow becomes active")
	foe.chill=0
	check(g.attack_speed_factor(foe)==1,"expired slow restores attack speed")
	var immune=g.spawn("ghost",1,Vector2(0,1))
	immune.hp=100
	g.resolve_strike(n,immune)
	check(immune.hp==95 and immune.chill==0,"undead takes ice damage but resists slow")
	for id in ["necromancer","lich"]:
		g=Game.new()
		g.phase=Game.BATTLE
		g.rng.seed=42
		var caster=g.spawn(id,0,Vector2.ZERO)
		g.spawn("dragon",1,Vector2(0,-10))
		g.elapsed=1.999
		check(not g.advance_summoning(caster),"initial two second delay "+id)
		g.elapsed=2
		check(g.advance_summoning(caster) and caster.cast_left==2 and caster.summon_cool==caster.d.summonCooldown and g.actors.size()==2,"cast starts without instant summons "+id)
		for tick in 39:g.advance_summoning(caster)
		check(g.actors.size()==2,"no summons before two seconds "+id)
		g.advance_summoning(caster)
		check(g.actors.size()==4 and caster.cast_left==0,"exactly two summons after two seconds "+id)
		for unit in g.actors.slice(2):check(unit.d.id in caster.d.summonPool and unit.side==0,"correct summon pool and team "+id)
		check(caster.summon_cool==caster.d.summonCooldown,"cooldown not reset after completion "+id)
		check(not g.advance_summoning(caster),"cooldown blocks repeat "+id)
		caster.summon_cool=0
		check(g.advance_summoning(caster),"ready cooldown allows repeat "+id)
	g=Game.new()
	g.gold=200
	check(not g.buy(0,"necromancer"),"necromancer is upgrade only")
	check(g.buy(0,"bones") and g.upgrade(0,"mage") and g.gold==175,"mage for 20")
	check(g.upgrade(0,"necromancer") and g.gold==145,"necromancer for 30")
	check(g.upgrade(0,"lich") and g.gold==70 and g.board[0].id=="lich","upgrade to lich for 75")
	check(not g.buy(1,"lich"),"lich is upgrade only")
	# A dead summoner must never finish its outstanding cast.
	g=Game.new()
	g.phase=Game.BATTLE
	g.elapsed=2
	var caster=g.spawn("necromancer",0,Vector2.ZERO)
	g.spawn("boar",1,Vector2(0,-10))
	g.advance_summoning(caster)
	caster.hp=0
	g.step()
	check(caster.cast_left==0 and g.actors.size()==2,"death cancels summoning")
	print("FACTION CHECKS ",checks,"; failures ",errors)
	quit(int(errors>0))