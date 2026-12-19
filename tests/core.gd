extends SceneTree
const Game = preload("res://match.gd")
var errors = 0
var checks = 0
func check(ok, label):
	checks += 1
	if not ok:
		printerr("FAIL ",label)
		errors += 1

func _initialize():
	var g = Game.new()
	check(g.buy(0,"bones") and not g.buy(0,"bones"),"occupancy")
	check(not g.buy(2,"archer") and not g.buy(2,"farmer"),"store rules")
	check(g.upgrade(0,"archer") and g.gold == 40,"upgrade")
	g.arrange()
	check(g.board[3].id == "archer","auto")
	g.advance(90)
	check(g.phase == Game.BATTLE,"timer")
	g.actors[1].hp = 0
	g.advance(0.1)
	check(g.actors.size() == 6 and g.actors[4].d.id == "tiny","split once")
	g = Game.new()
	g.start()
	g.advance(1)
	check(not g.won and g.gold == g.rules.start + g.rules.loss,"loss")
	g.next_round()
	check(g.wave == 1 and g.round_no == 2,"retry")
	for f in Game.FactionRules.playable():
		g = Game.new(f)
		for r in 11:
			for i in 40:
				g.buy(i,["farmer","orc","bones","elf_scout"][f])
			g.arrange()
			g.start()
			var w = g.wave
			g.advance(80)
			check(g.phase == Game.RESULT and g.round_no == r+1,"termination")
			if r == 0:
				check(g.won,"first wave faction %s" % f)
			if r == 10:
				check(g.final_round() and g.reward == (g.rules.crystals if g.won else 0),"final")
			else:
				var clear = g.won
				g.next_round()
				check(g.wave == w + int(clear),"wave progress")
	for w in range(1,11):
		g = Game.new()
		g.wave = w
		g.buy(1,"bones")
		g.upgrade(1,"mage")
		g.start()
		g.advance(80)
		check(g.phase == Game.RESULT,"wave %s" % w)
	g = Game.new()
	g.elapsed = g.rules.initialAbilityDelay
	var orc = g.spawn("orc",0,Vector2.ZERO)
	var dummy = g.spawn("dragon",1,Vector2(1,0))
	dummy.cool = 20.0
	dummy.ability = 999.0
	for tick in 61:
		g.step()
	check(orc.hp==12 and orc.rage==0,"rage costs 3 HP")
	g = Game.new()
	var mage = g.spawn("mage",0,Vector2.ZERO)
	var foe = g.spawn("dragon",1,Vector2(5,0))
	g.resolve_strike(mage,foe)
	check(foe.hp==foe.d.hp-5 and foe.stacks==1,"magic and curse")
	g = Game.new()
	var zombie = g.spawn("zombie",0,Vector2.ZERO)
	var enemy = g.spawn("boar",1,Vector2(1.7,0))
	zombie.pulse = 0.0
	g.skills(zombie,enemy,1.7)
	check(enemy.hp==enemy.d.hp,"ordinary zombie has no damage aura")
	g = Game.new()
	g.elapsed = g.rules.initialAbilityDelay
	var soul = g.spawn("soul",0,Vector2.ZERO)
	var boss = g.spawn("bear",1,Vector2(1,0))
	g.skills(soul,boss,1.0)
	check(boss.control==0,"boss immunity")
	var prey = g.spawn("boar",1,Vector2(1,0))
	g.skills(soul,prey,1.0)
	check(g.team(prey)==0,"possession")
	var scream = g.spawn("banshee",0,Vector2.ZERO)
	var bones = g.spawn("bones",1,Vector2(2,0))
	var other = g.spawn("wolf",1,Vector2(3,0))
	g.skills(scream,other,3.0)
	check(bones.fear==0 and other.fear==3 and other.shout==10,"scream and immunity")
	for id in ["boar","wolf","spider","bear","wood","undead","ogre","harpy","dragon"]:
		g = Game.new()
		g.elapsed = g.rules.initialAbilityDelay
		var attacker = g.spawn(id,1,Vector2.ZERO)
		var victim = g.spawn("farmer",0,Vector2(0,0.5))
		victim.hp = 500
		var ally = g.spawn("cub",1,Vector2(0.5,0))
		ally.hp = 1
		var corpse = g.spawn("bones",1,Vector2(1,0))
		corpse.hp = 0
		g.enemy_skills(attacker,victim,0.5)
		check(attacker.ability>0 and attacker.fx_time>0,"enemy activation "+id)
		match id:
			"boar":
				check(victim.hp==500,"boar waits before impact")
				for tick in 9:
					g.advance_charge(attacker)
				check(victim.hp<500 and victim.daze>0,"boar collision damage and daze")
			"ogre","harpy":
				check(victim.hp<500,"enemy skill damage "+id)
			"wolf":
				check(g.actors.filter(func(v): return v.d.id=="pup").size()==3 and attacker.buff>0,"wolf summon and sprint")
				attacker.ability=0
				g.enemy_skills(attacker,victim,0.5)
				check(g.actors.filter(func(v): return v.d.id=="pup").size()==3,"summon once")
			"spider":
				check(victim.root>0,"web")
				g.resolve_strike(attacker,victim)
				check(victim.poison>0,"poison bite")
			"bear":
				check(victim.stun>0 and ally.buff>0,"boss stun and roar")
			"wood":
				check(victim.roots>0 and ally.hp>1,"roots and heal")
			"undead":
				check(victim.weaken>0 and corpse.hp>0,"curse and revive")
			"dragon":
				check(attacker.flight>0 and victim.hp<500,"dragon fire and flight")
				check(g.target(victim)==ally,"melee cannot hit airborne")
				var ranged=g.spawn("archer",0,Vector2(0,0.5))
				check(g.target(ranged)==attacker,"ranged can hit airborne")
	g = Game.new()
	var spider=g.spawn("spider",1,Vector2.ZERO)
	var immune=g.spawn("bones",0,Vector2(0,0.5))
	g.resolve_strike(spider,immune)
	g.enemy_skills(spider,immune,0.5)
	check(immune.poison==0 and immune.root==0,"dead poison web immunity")
	g = Game.new()
	g.elapsed = g.rules.initialAbilityDelay
	var bear=g.spawn("bear",1,Vector2.ZERO)
	var skeleton=g.spawn("bones",0,Vector2(0,0.5))
	g.enemy_skills(bear,skeleton,0.5)
	check(skeleton.stun==0,"undead faction is immune to stun")
	g = Game.new()
	check(g.buy(0,"bones") and g.upgrade(0,"warrior"),"warrior upgrade")
	check(g.gold==30 and g.board[0].id=="warrior","warrior upgrade cost")
	check(not g.buy(1,"warrior"),"warrior not sold directly")
	check(g.db.warrior.hp==10 and g.db.warrior.damage==4 and g.db.warrior.armor==3,"warrior card stats")
	check(g.db.warrior.rate==1 and g.db.warrior.speed==1 and g.db.warrior.range==1,"warrior speed range")
	var shielded = g.spawn("warrior",0,Vector2.ZERO)
	var bowman = g.spawn("archer",1,Vector2(0,2))
	g.resolve_strike(bowman,shielded)
	check(absf(shielded.hp-(10.0-4.0/1.36*0.5))<0.0001,"shield reduces ranged physical damage")
	shielded.hp=10
	var caster = g.spawn("mage",1,Vector2(0,2))
	g.resolve_strike(caster,shielded)
	check(shielded.hp==5,"magic ignores shield and armor")
	check(shielded.stacks==0,"warrior dead body immune to armor curse")
	shielded.hp=10
	var melee = g.spawn("bones",1,Vector2(0,1))
	g.resolve_strike(melee,shielded)
	check(absf(shielded.hp-(10.0-1.5/1.36))<0.0001,"shield does not halve melee")
	shielded.hp=10
	g.ability_damage(caster,shielded,3)
	check(shielded.hp==7,"shield does not halve skills")
	g.gold=24
	g.board[1]={"id":"bones","weakest":false}
	check(not g.upgrade(1,"warrior") and g.board[1].id=="bones" and g.gold==24,"failed upgrade preserves unit and gold")
	check(Game.new().rules.battleSpeed==0.75,"default speed 0.75")
	g=Game.new()
	g.wave=2
	check(g.opposition()==["boar","boar","boar"],"three boars in second wave")
	for enemy_id in ["boar","wolf","spider","bear","wood","undead","ogre","harpy","dragon"]:
		g=Game.new()
		var enemy_caster=g.spawn(enemy_id,1,Vector2.ZERO)
		var warmup_target=g.spawn("farmer",0,Vector2(0,0.5))
		warmup_target.hp=500
		g.elapsed=2.999
		g.enemy_skills(enemy_caster,warmup_target,0.5)
		check(enemy_caster.ability==0 and enemy_caster.fx_time==0 and warmup_target.hp==500,"warmup blocks "+enemy_id)
		g.elapsed=3.0
		g.enemy_skills(enemy_caster,warmup_target,0.5)
		check(enemy_caster.ability>0,"warmup expires "+enemy_id)
	for caster_id in ["orc","banshee","soul"]:
		g=Game.new()
		var own_caster=g.spawn(caster_id,0,Vector2.ZERO)
		var own_target=g.spawn("boar",1,Vector2(0,0.5))
		g.elapsed=2.999
		g.skills(own_caster,own_target,0.5)
		check(own_caster.ability==0,"own warmup "+caster_id)
		g.elapsed=3.0
		g.skills(own_caster,own_target,0.5)
		check(own_caster.ability>0,"own warmup expires "+caster_id)
	g=Game.new()
	var normal=g.spawn("farmer",0,Vector2.ZERO)
	var before=g.spawn("boar",1,Vector2(0,1))
	g.resolve_strike(normal,before)
	check(before.hp<before.d.hp,"normal attacks during warmup")
	g.phase=Game.RESULT
	g.next_round()
	g.start()
	check(g.elapsed==0 and not g.abilities_ready(),"warmup resets every battle")
	for firing_id in ["bones","archer","mage"]:
		g=Game.new()
		var firing=g.spawn(firing_id,0,Vector2.ZERO)
		var receiving=g.spawn("bear",1,Vector2(0,3))
		var initial_hp=receiving.hp
		g.strike(firing,receiving)
		check(receiving.hp==initial_hp,"no damage before windup "+firing_id)
		check(absf(firing.cool-1.0/firing.d.rate)<0.0001,"attack rate unchanged "+firing_id)
		g.elapsed=0.17
		g.process_hits()
		check(receiving.hp==initial_hp,"no early impact "+firing_id)
		g.elapsed=0.19
		g.process_hits()
		check((receiving.hp<initial_hp)==(firing_id=="bones"),"melee hits after windup, projectile still flying "+firing_id)
		g.elapsed=1.0
		g.process_hits()
		check(receiving.hp<initial_hp and g.pending_hits.is_empty(),"projectile impact "+firing_id)
	g=Game.new()
	var cancelled=g.spawn("archer",0,Vector2.ZERO)
	var unhurt=g.spawn("bear",1,Vector2(0,3))
	g.strike(cancelled,unhurt)
	cancelled.hp=0
	g.elapsed=0.1
	g.process_hits()
	check(g.pending_hits.is_empty() and unhurt.hp==unhurt.d.hp,"dead before shot cancels windup")
	g=Game.new()
	var launched=g.spawn("archer",0,Vector2.ZERO)
	var hit_target=g.spawn("bear",1,Vector2(0,3))
	g.strike(launched,hit_target)
	g.elapsed=0.19
	g.process_hits()
	launched.hp=0
	g.elapsed=1.0
	g.process_hits()
	check(hit_target.hp<hit_target.d.hp,"released arrow continues after shooter dies")
	g=Game.new()
	var one=g.spawn("bones",0,Vector2.ZERO)
	var two=g.spawn("bones",0,Vector2(0,0.2))
	var fragile=g.spawn("tiny",1,Vector2(0,1))
	fragile.hp=g.attack_damage(one,fragile)
	var another=g.spawn("boar",1,Vector2(0,3))
	g.strike(one,fragile)
	check(g.target(two)==another,"avoid overkill during windup")
	one.hp=0
	g.elapsed=0.1
	g.process_hits()
	check(g.target(two)==fragile and g.incoming_damage.get(fragile.actor_id,0)==0,"cancelled shot frees target reservation")
	g=Game.new()
	var grounded=g.spawn("bones",0,Vector2.ZERO)
	var flying=g.spawn("dragon",1,Vector2(0,1))
	g.strike(grounded,flying)
	flying.flight=3.0
	g.elapsed=0.3
	g.process_hits()
	check(flying.hp==flying.d.hp,"melee cannot hit dragon that takes flight during windup")
	print("Battle Spectra checks: ", checks, ", failures: ", errors)
	quit(int(errors > 0))

