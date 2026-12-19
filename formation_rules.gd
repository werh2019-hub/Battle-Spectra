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

static func arrange(game,spread=false,mirrored=false):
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
		if movement=="flank_left":wing=1 if mirrored else -1
		elif movement=="flank_right":wing=-1 if mirrored else 1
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
			if wing==0:
				cost+=absf(game.COLS.find(col))*0.01
				if spread and (col+row)%2==0:cost+=2.2
			if cost<best_cost:
				best_cost=cost
				best=cell
		game.board[best]=entry.slot

static func orders(game,level=-1,enemy={},mirrored=false):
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
		# AI retreats only behind a formed screen, rather than pulling away most of its fire line.
		var protected_shooter=frontline>=2 and (d.get("magic",false) or d.range>=24 or "pavise" in d.skills)
		var may_kite=level<0 or (level>0 and protected_shooter and enemy.get("ranged",0.0)<0.55)
		if may_kite and d.range>3 and not ("blessing" in d.skills or "great_blessing" in d.skills):
			movement="kite"
		elif level!=0 and r.flank and frontline>0:
			priority="ranged"
			var prefers_left=(cell%8<4)!=mirrored
			if abs(left-right)>=1:prefers_left=left<right
			movement="flank_left" if prefers_left else "flank_right"
			left+=int(prefers_left)
			right+=int(not prefers_left)
		if level>=2:
			if d.range>3 and not r.aura and enemy.get("air",0.0)>0.20:priority="strongest"
			elif r.flank and enemy.get("heal",0.0)+enemy.get("magic",0.0)>0.15:priority="ranged"
			elif d.range>3 and enemy.get("vampire",0.0)>0.22:priority="weakest"
		game.set_target_priority(cell,priority)
		game.set_movement_tactic(cell,movement,false)



static func formation_score(game,area_threat):
	var score=0.0
	for i in game.board.size():
		var slot=game.board[i]
		if slot==null:continue
		var d=game.db[slot.id]
		var coverage=5.0 if has_support_radius(d,"battle_banner","battle_order") else 15.0
		var support=role(d).aura or has_support_radius(d,"blessing","great_blessing")
		for j in range(i+1,game.board.size()):
			var other=game.board[j]
			if other==null:continue
			var distance=game.cell_pos(i).distance_to(game.cell_pos(j))
			if distance<1.6:score-=area_threat*4.0
		if support:
			for j in game.board.size():
				if j==i or game.board[j]==null:continue
				var ally=game.db[game.board[j].id]
				if "leader_aura" in d.skills and (ally.range<=3 or ally.get("magic",false)):continue
				if game.cell_pos(i).distance_to(game.cell_pos(j))<=coverage:score+=0.7
	return score

static func has_support_radius(d,first,second):
	return first in d.skills or second in d.skills

static func choose_formation(game,level,area_threat,mirrored):
	arrange(game,level>0 and area_threat>=0.35,mirrored)
	if level<3:return
	var baseline=game.board.duplicate()
	var score=formation_score(game,area_threat)
	arrange(game,area_threat<0.35,mirrored)
	if formation_score(game,area_threat)<=score:game.board=baseline
