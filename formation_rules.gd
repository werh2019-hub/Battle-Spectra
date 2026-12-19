extends RefCounted

static func role(d):
	var skills=d.skills
	var aura=skills.any(func(skill):return skill in ["battle_banner","battle_order","leader_aura"])
	var support=d.has("summonPool") or skills.any(func(skill):return skill in ["blessing","great_blessing","summon_ent","forest_heal","elf_roots","wind_cover","scream"])
	var shield=skills.any(func(skill):return skill in ["shield","shield_ranged","heavy_armor","pavise"])
	var flank=d.range<=3 and (d.get("cavalry",false) or skills.any(func(skill):return skill in ["shadow_step","shadow_cloak","possess","spirit"]) or (d.speed>=1.55 and not shield))
	var resilience=d.hp*(1.0+d.armor*0.16)*(1.25 if shield else 1.0)
	var tier=3 if support or d.get("magic",false) else (2 if d.range>3 else 0)
	if aura or flank:tier=1
	return {"tier":tier,"toughness":resilience,"flank":flank and not support,"aura":aura}

static func arrange(game):
	var ranked=[]
	for slot in game.board:
		if slot==null:continue
		var r=role(game.db[slot.id])
		ranked.append({"slot":slot,"role":r,"index":ranked.size()})
	ranked.sort_custom(func(a,b):
		if a.role.tier!=b.role.tier:return a.role.tier<b.role.tier
		if a.role.toughness!=b.role.toughness:return a.role.toughness>b.role.toughness
		return a.index<b.index)
	if ranked.is_empty():return
	game.board.fill(null)
	var has_front=ranked.any(func(unit):return unit.role.tier<2)
	var frontline=ranked.filter(func(unit):return unit.role.tier==0).size()
	var wing_counts=[0,0]
	for entry in ranked:
		var r=entry.role
		var movement=game.get_movement_tactic(entry.slot)
		var wing=0
		if movement=="flank_left":wing=-1
		elif movement=="flank_right":wing=1
		elif r.flank:wing=-1 if wing_counts[0]<=wing_counts[1] else 1
		if ranked.size()==1:wing=0
		if wing!=0:wing_counts[0 if wing<0 else 1]+=1
		var preferred_row=0
		if has_front:
			match r.tier:
				1:preferred_row=1 if frontline>0 and wing==0 else 0
				2:preferred_row=1 if frontline<=8 else 2
				3:preferred_row=2 if ranked.size()>=5 else 1
		elif r.tier==3 and ranked[0].role.tier==2:preferred_row=1
		var best=-1
		var best_cost=INF
		for cell in game.board.size():
			if game.board[cell]!=null:continue
			var row=cell/8
			var col=cell%8
			var desired=0.0 if wing<0 else (7.0 if wing>0 else 3.5)
			var cost=absf(row-preferred_row)*12.0+absf(col-desired)
			if wing==0:cost+=absf(game.COLS.find(col))*0.01
			if cost<best_cost:
				best_cost=cost
				best=cell
		game.board[best]=entry.slot

static func orders(game):
	var left=0
	var right=0
	var frontline=0
	for slot in game.board:
		if slot!=null and role(game.db[slot.id]).tier==0:frontline+=1
	for cell in game.board.size():
		var slot=game.board[cell]
		if slot==null:continue
		var d=game.db[slot.id]
		var r=role(d)
		var priority="nearest"
		var movement="direct"
		if d.id=="high_vampire" or "sniper_shot" in d.skills:priority="weakest"
		elif "armor_piercing" in d.skills:priority="strongest"
		elif "long_spear" in d.skills:priority="melee"
		if d.range>3 and not ("blessing" in d.skills or "great_blessing" in d.skills):
			movement="kite"
		elif r.flank and frontline>0:
			priority="ranged"
			var prefers_left=cell%8<4
			if abs(left-right)>=1:prefers_left=left<right
			movement="flank_left" if prefers_left else "flank_right"
			left+=int(prefers_left)
			right+=int(not prefers_left)
		game.set_target_priority(cell,priority)
		game.set_movement_tactic(cell,movement,false)

