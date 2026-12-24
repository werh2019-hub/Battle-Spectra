extends RefCounted

static func description(d):
	var parts=PackedStringArray()
	if d.has("regen"):
		parts.append("Регенерация · пассивная\nВосстанавливает %s HP/с, пока здоровье не заполнено." % d.regen)
	if d.has("bleed"):
		parts.append("Кровотечение · пассивная\nПопадания вызывают кровотечение: %s урона/с на %s с. Повторное попадание обновляет длительность." % d.bleed)
	if d.has("drain"):
		parts.append("Кровопийца · пассивная\nВосстанавливает здоровье на %d%% фактически нанесённого атакой урона." % roundi(d.drain*100))
	if d.has("slow"):
		parts.append("Увязание · пассивная\nПопадания снижают скорость передвижения цели на %d%% на %s с." % [roundi(d.slow[0]*100),d.slow[1]])
	if d.has("resist"):
		parts.append("Плотное тело · пассивная\nСнижает физический урон обычных атак на %d%%." % roundi(d.resist*100))
	if d.has("cast"):
		var c=d.cast
		var detail=""
		match d.id:
			"griffin":
				detail="Пикирование\nВ воздухе недоступен наземным бойцам ближнего боя. Пикирует на цель, наносит %s урона и остаётся на земле %s с." % [c.hit,c.ground]
			"elder_tree":
				detail="Сила леса\nОбездвиживает врагов в радиусе %s м на %s с, лечится на %s HP и призывает %s лесных духов. Одновременно — до %s духов." % [c.radius,c.root,c.heal,c.summon,c.limit]
			"toad":detail="Длинный язык\nПритягивает противника на %s м." % c.pull
			"flytrap":detail="Захват\nОбездвиживает цель на %s с." % c.hold
			"basilisk":detail="Окаменение\nПолностью оглушает цель на %s с." % c.hold
			"hydra":detail="Ядовитый залп\nПоражает до %s целей: %s урона и яд на %s с по %s урона/с." % [c.targets,c.hit,c.poison[1],c.poison[0]]
			"fungus":detail="Ядовитые споры\nПоражает всех врагов в радиусе %s м от цели: %s урона и яд на %s с по %s урона/с." % [c.radius,c.hit,c.poison[1],c.poison[0]]
			"leviathan":detail="Болотный вихрь\nНаносит %s урона врагам в радиусе %s м и притягивает цель на %s м. Оставляет зону радиусом %s м на %s с: %s урона/с." % [c.hit,c.radius,c.pull,c.zoneRadius,c.zoneTime,c.zoneDps]
		if not detail.is_empty():
			parts.append(detail+"\nАктивная · %s маны · дальность %s м · перезарядка %s с." % [d.manaCosts.get(d.id,0),c.reach,c.cooldown])
	return "\n\n".join(parts) if not parts.is_empty() else "Способностей нет."

static func tick(g,a):
	if a.d.has("regen") and a.hp<a.d.hp:
		g.heal_unit(a,a,a.d.regen*g.STEP)
	if a.d.id=="griffin" and a.flight<=0 and a.ability<=a.d.cast.cooldown-a.d.cast.ground:
		a.flight=99999.0
	if a.get("slow_time",0)>0:
		a.aura_move*=1.0-a.slow_factor
		a.slow_time-=g.STEP
	if a.get("bleed",0)>0:
		var dt=minf(a.bleed,g.STEP)
		g.deal_damage(g.actors[a.bleed_source],a,a.bleed_dps*dt,"ability",a.bleed_side)
		a.bleed-=dt

static func on_hit(g,a,b,loss):
	if a.d.has("drain") and a.hp>0:g.heal_unit(a,a,loss*a.d.drain)
	if b.hp<=0:return
	if a.d.has("bleed") and g.apply_debuff(b,"bleed",a.d.bleed[1]):
		b.bleed_source=a.actor_id
		b.bleed_side=g.team(a)
		b.bleed_dps=a.d.bleed[0]
		g.mark(b,"Кровотечение")
	if a.d.has("slow") and g.apply_debuff(b,"slow_time",a.d.slow[1]):
		b.slow_factor=a.d.slow[0]
		g.mark(b,"Замедление")

static func pull(g,a,b,distance):
	if g.FactionRules.immune_to_debuffs(b) or "spirit" in b.d.skills:return
	b.pos=b.pos.move_toward(a.pos,minf(distance,maxf(0,b.pos.distance_to(a.pos)-1)))
	g.ability_visual("web_shot",a,b)
	g.mark(b,"Притягивание")

static func poison(g,a,v,c):
	if g.apply_debuff(v,"poison",c.poison[1]):
		v.poison_dps=c.poison[0]
		v.poison_source=a.actor_id
		v.poison_side=g.team(a)
		g.mark(v,"Яд")

static func cast(g,a,b,dist):
	var c=a.d.cast
	var id=a.d.id
	if dist>c.reach or not g.can_use_ability(a,id):return
	var foes=g.actors.filter(func(v):return v.hp>0 and g.team(a)!=g.team(v) and v.invisible<=0)
	var immune=g.FactionRules.immune_to_debuffs(b)
	var spirit_count=0
	match id:
		"toad":
			if immune or "spirit" in b.d.skills or dist<=1:return
		"flytrap","basilisk":
			if immune:return
		"elder_tree":
			spirit_count=g.actors.filter(func(v):return v.d.id=="wood" and v.hp>0).size()
			var can_summon=spirit_count<int(c.limit) and g.spawn_slot("wood",a.side,false)!=-2
			var can_root=foes.any(func(v):return a.pos.distance_to(v.pos)<=c.radius and not g.FactionRules.immune_to_debuffs(v))
			if not can_summon and not can_root and a.hp>=a.d.hp:return
	if not g.activate_ability(a,id):return
	match a.d.id:
		"griffin":
			g.ability_visual("dive",a,b)
			a.flight=0.0
			a.pos=a.pos.move_toward(b.pos,maxf(0,dist-1))
			g.ability_damage(a,b,c.hit)
			g.mark(a,"Пикирование")
		"elder_tree":
			g.ability_visual("nature",a,b,c.radius)
			for v in foes:
				if a.pos.distance_to(v.pos)<=c.radius and g.apply_debuff(v,"root",c.root):
					g.mark(v,"Корни")
			g.heal_unit(a,a,c.heal)
			for i in mini(int(c.summon),int(c.limit)-spirit_count):
				var at=(a.pos+Vector2(-1 if i%2==0 else 1,1)).clamp(g.FIELD_MIN,g.FIELD_MAX)
				var spirit=g.spawn("wood",a.side,at,false,false)
				if spirit!=null:
					g.record_action(a,"summons")
					g.ability_visual("summon",spirit)
		"toad":pull(g,a,b,c.pull)
		"flytrap","basilisk":
			var stone=a.d.id=="basilisk"
			if g.apply_debuff(b,"stun" if stone else "root",c.hold):
				g.mark(b,"Окаменение" if stone else "Захват")
				g.ability_visual("frost_hit" if stone else "web_shot",a,b)
		"hydra","fungus":
			var hydra=a.d.id=="hydra"
			var center=a.pos if hydra else b.pos
			var radius=c.reach if hydra else c.radius
			foes.sort_custom(func(x,y):return x.pos.distance_squared_to(center)<y.pos.distance_squared_to(center))
			var left=int(c.get("targets",foes.size()))
			g.ability_visual("plague",a if hydra else b,null,radius)
			for v in foes:
				if left<=0 or v.pos.distance_to(center)>radius:break
				g.ability_damage(a,v,c.hit)
				poison(g,a,v,c)
				left-=1
		"leviathan":
			g.ability_visual("roar",a,null,c.radius)
			for v in foes:
				if v.pos.distance_to(a.pos)<=c.radius:g.ability_damage(a,v,c.hit)
			pull(g,a,b,c.pull)
			g.survival.zones.append({"center":b.pos,"source":a,"left":c.zoneTime,"pulse":0.0})

static func tick_zones(g,zones):
	for i in range(zones.size()-1,-1,-1):
		var zone=zones[i]
		var a=zone.source
		var c=a.d.cast
		if zone.pulse<=0:
			g.ability_visual("plague",a,null,c.zoneRadius)
			g.ability_events[-1].from=zone.center
			zone.pulse=0.75
		for v in g.actors:
			if v.hp>0 and g.team(v)!=g.team(a) and v.pos.distance_to(zone.center)<=c.zoneRadius and not g.FactionRules.immune_to_debuffs(v):
				g.deal_damage(a,v,c.zoneDps*minf(g.STEP,zone.left),"ability")
		zone.pulse-=g.STEP
		zone.left-=g.STEP
		if zone.left<=0.00001:zones.remove_at(i)
