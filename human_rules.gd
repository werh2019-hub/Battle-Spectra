extends RefCounted
# Human abilities stay separate from rendering and work with either army.
const DEBUFFS=["chill","frost","daze","control","fear","shout","curse","root","stun","poison","roots","weaken","bleed","slow_time"]

static func shield_factor(a):
	return 0.3 if "pavise" in a.d.skills else (0.5 if "shield_ranged" in a.d.skills or "shield" in a.d.skills else 1.0)

static func large(a):
	return a.d.get("boss",false) or a.d.get("large",false) or a.d.get("cavalry",false) or a.d.id in ["bear","ogre","dragon"]

static func refresh_auras(game):
	for a in game.actors:
		a.aura_damage=1.0
		a.aura_rate=1.0
		a.aura_armor=0.0
		a.aura_move=1.0
	for source in game.actors:
		if source.hp<=0:continue
		var banner="battle_banner" in source.d.skills
		var order="battle_order" in source.d.skills
		if not banner and not order:continue
		for ally in game.actors:
			if ally.actor_id==source.actor_id or ally.hp<=0 or game.team(ally)!=game.team(source) or ally.pos.distance_to(source.pos)>5.0:continue
			if banner:
				ally.aura_damage=1.2
				ally.aura_rate=1.2
			if order:
				ally.aura_armor=2.0
				ally.aura_move=1.2

static func clear_debuffs(a):
	for key in DEBUFFS:a[key]=0.0
	a.stacks=0
	a.poison_dps=0.0
	a.root_dps=0.0
	a.push_velocity=Vector2.ZERO
	a.charging=0

static func wounded(game,a):
	return game.actors.filter(func(v):return v.hp>0 and (game.team(v)==game.team(a) or ("purify" in a.d.skills and v.side==game.team(a))) and v.hp<v.d.hp and v.pos.distance_to(a.pos)<=15)

static func tick(a,dt):
	for key in a.human_cool.keys():a.human_cool[key]=maxf(0,a.human_cool[key]-dt)

static func cast(game,a):
	if not game.abilities_ready() or a.stun>0 or a.daze>0 or a.fear>0:return
	var skills=a.d.skills
	var great="great_blessing" in skills
	var heal_id="great_blessing" if great else "blessing"
	if (great or "blessing" in skills) and game.can_use_ability(a,heal_id):
		var allies=wounded(game,a)
		if great:
			allies.sort_custom(func(x,y):return x.hp/x.d.hp<y.hp/y.d.hp)
		else:shuffle_with_rng(allies,game.rng)
		var patient=allies[0] if not allies.is_empty() else null
		var heal=patient!=null
		var purify="purify" in skills
		if purify and patient==null:
			for v in game.actors:
				if v.hp>0 and (game.team(v)==game.team(a) or v.side==game.team(a)) and v.pos.distance_to(a.pos)<=15 and DEBUFFS.any(func(key):return v.get(key,0)>0):
					patient=v
					break
		if patient!=null and game.activate_ability(a,heal_id):
			if heal:
				game.heal_unit(a,patient,8 if great else 3)
				game.ability_visual("heal",patient)
				game.mark(patient,"Исцеление")
			if purify:
				clear_debuffs(patient)
				game.ability_visual("purify",patient)
			# A combined heal and cleanse has a single casting gesture.
			game.ability_events[-1].caster=a.actor_id
	if "divine_revive" in skills and game.can_use_ability(a,"divine_revive"):
		var dead=game.actors.filter(func(v):return v.hp<=0 and v.side==game.team(a))
		if not dead.is_empty() and game.activate_ability(a,"divine_revive"):
			var revived=dead[game.rng.randi_range(0,dead.size()-1)]
			game.revive_unit(a,revived,revived.d.hp*0.5)
			revived.revived=true
			revived.cast_left=0
			clear_debuffs(revived)
			game.ability_visual("revive",revived)
			game.ability_events[-1].caster=a.actor_id
	var chain="chain_lightning" in skills
	var lightning_id="chain_lightning" if chain else "lightning"
	if (chain or "lightning" in skills) and game.can_use_ability(a,lightning_id):
		var enemies=game.actors.filter(func(v):return v.hp>0 and v.get("invisible",0)<=0 and game.team(v)!=game.team(a) and v.pos.distance_to(a.pos)<=a.d.range)
		if not enemies.is_empty() and game.activate_ability(a,lightning_id):
			shuffle_with_rng(enemies,game.rng)
			for i in mini(3 if chain else 1,enemies.size()):
				game.ability_damage(a,enemies[i],8)
				game.ability_visual("lightning",a,enemies[i])
	if "water_ball" in skills and game.can_use_ability(a,"water_ball"):
		var victim=game.target(a,true)
		if victim!=null and victim.pos.distance_to(a.pos)<=a.d.range and game.activate_ability(a,"water_ball"):
			game.ability_visual("water_ball",a,victim,2.0)
			game.pending_spells.append({"source":a,"target":victim,"position":victim.pos,"side":game.team(a),"due":game.elapsed+0.8})

static func process_spells(game):
	for spell in game.pending_spells.duplicate():
		if game.elapsed+0.00001<spell.due:continue
		var victim=spell.target
		if victim.hp>0 and game.team(victim)!=spell.side:game.ability_damage(spell.source,victim,12)
		for enemy in game.actors:
			# Reinforcements can reuse a dead target's slot while the ball is in flight.
			if not is_same(enemy,victim) and enemy.hp>0 and game.team(enemy)!=spell.side and enemy.pos.distance_to(spell.position)<=2.0:
				game.ability_damage(spell.source,enemy,4)
		game.ability_visual("water_splash",spell.source,null,2.0)
		game.ability_events[-1].from=spell.position
		game.pending_spells.erase(spell)

static func shuffle_with_rng(items,rng):
	for i in range(items.size()-1,0,-1):
		var j=rng.randi_range(0,i)
		var temp=items[i]
		items[i]=items[j]
		items[j]=temp
