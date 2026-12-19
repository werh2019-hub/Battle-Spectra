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
	if ("blessing" in skills or "great_blessing" in skills) and a.human_cool.heal<=0.00001:
		var allies=wounded(game,a)
		if "great_blessing" in skills:
			allies.sort_custom(func(x,y):return x.hp/x.d.hp<y.hp/y.d.hp)
		else:shuffle_with_rng(allies,game.rng)
		var patient=allies[0] if not allies.is_empty() else null
		if patient!=null:
			game.heal_unit(a,patient,8 if "great_blessing" in skills else 3)
			game.ability_visual("heal",patient)
			game.mark(patient,"Исцеление")
		if "purify" in skills:
			if patient==null:
				for v in game.actors:
					if v.hp>0 and (game.team(v)==game.team(a) or v.side==game.team(a)) and v.pos.distance_to(a.pos)<=15 and DEBUFFS.any(func(key):return v.get(key,0)>0):
						patient=v
						break
			if patient!=null:
				clear_debuffs(patient)
				game.ability_visual("purify",patient)
		if patient!=null:a.human_cool.heal=10.0
	if "divine_revive" in skills and a.human_cool.revive<=0.00001:
		var dead=game.actors.filter(func(v):return v.hp<=0 and v.side==game.team(a))
		if not dead.is_empty():
			var revived=dead[game.rng.randi_range(0,dead.size()-1)]
			game.revive_unit(a,revived,revived.d.hp*0.5)
			revived.revived=true
			revived.cast_left=0
			clear_debuffs(revived)
			game.ability_visual("revive",revived)
			a.human_cool.revive=15.0
	var enemies=game.actors.filter(func(v):return v.hp>0 and v.get("invisible",0)<=0 and game.team(v)!=game.team(a) and v.pos.distance_to(a.pos)<=a.d.range)
	if enemies.is_empty():return
	if ("lightning" in skills or "chain_lightning" in skills) and a.human_cool.lightning<=0.00001:
		shuffle_with_rng(enemies,game.rng)
		for i in mini(3 if "chain_lightning" in skills else 1,enemies.size()):
			game.ability_damage(a,enemies[i],8)
			game.ability_visual("lightning",a,enemies[i])
		a.human_cool.lightning=10.0
	if "water_ball" in skills and a.human_cool.water<=0.00001:
		var victim=game.target(a)
		if victim!=null and victim.pos.distance_to(a.pos)<=a.d.range:
			game.ability_visual("water_ball",a,victim,2.0)
			game.pending_spells.append({"source":a,"target":victim,"position":victim.pos,"side":game.team(a),"due":game.elapsed+0.8})
			a.human_cool.water=15.0

static func process_spells(game):
	for spell in game.pending_spells.duplicate():
		if game.elapsed+0.00001<spell.due:continue
		var victim=spell.target
		if victim.hp>0 and game.team(victim)!=spell.side:game.ability_damage(spell.source,victim,12)
		for enemy in game.actors:
			if enemy.actor_id!=victim.actor_id and enemy.hp>0 and game.team(enemy)!=spell.side and enemy.pos.distance_to(spell.position)<=2.0:game.ability_damage(spell.source,enemy,4)
		game.ability_visual("water_splash",spell.source,null,2.0)
		game.ability_events[-1].from=spell.position
		game.pending_spells.erase(spell)

static func shuffle_with_rng(items,rng):
	for i in range(items.size()-1,0,-1):
		var j=rng.randi_range(0,i)
		var temp=items[i]
		items[i]=items[j]
		items[j]=temp
