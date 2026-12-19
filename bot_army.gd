extends RefCounted
# Purchases use the same shop, upgrades, unit limits and gold deductions as the player.
# No access to the opposing board is needed for shopping decisions.
static func prepare_legacy(agent,round_number,seed_value):
	var upgrades=0
	agent.rng.seed=seed_value+round_number*3019
	for decision in 128:
		var options=[]
		var count=40-agent.board.count(null)
		var front=agent.board.filter(func(slot):return slot!=null and agent.db[slot.id].range<=3).size()
		var empty=agent.board.find(null)
		if empty>=0:
			for d in agent.rules.units:
				if not d.shop or d.faction!=agent.faction or d.cost>agent.gold or not agent.army_limit_available(d.id):continue
				var weight=3.0 if count<4 else 0.8
				if front<2:weight*=3.0 if d.range<=3 else 0.3
				options.append({"cell":empty,"id":d.id,"buy":true,"weight":weight})
		for i in 40:
			if agent.board[i]==null:continue
			for id in agent.db[agent.board[i].id].next:
				if agent.db[id].cost<=agent.gold and agent.army_limit_available(id):
					options.append({"cell":i,"id":id,"buy":false,"weight":0.4 if count<4 else 1.8})
		if options.is_empty():break
		var total=0.0
		for choice in options:total+=choice.weight
		var pick=agent.rng.randf()*total
		var action=options[-1]
		for choice in options:
			pick-=choice.weight
			if pick<=0:
				action=choice
				break
		var success=agent.buy(action.cell,action.id) if action.buy else agent.upgrade(action.cell,action.id)
		if not success:break
		upgrades+=int(not action.buy)
	agent.arrange()
	return upgrades

const LEVELS=["Лёгкий","Средний","Сложный","Эксперт"]
const PROFILES=[
	{"noise":0.30,"counter":0.0,"history":0.0,"future":0.08},
	{"noise":0.16,"counter":0.30,"history":0.0,"future":0.25},
	{"noise":0.09,"counter":0.52,"history":0.12,"future":0.44},
	{"noise":0.045,"counter":0.70,"history":0.17,"future":0.62},
]
const AOE=["cleave","chain_lightning","water_ball","arrow_hail","plague","scream"]
const CONTROL=["possess","elf_roots","wind_gust","scream","battle_hammer","poison_arrows"]
const AURAS=["battle_banner","battle_order","leader_aura","wind_cover"]
const HEAL=["blessing","great_blessing","forest_heal"]
const ABILITY_VALUE={
	"divine_revive":13.0,"blessing":5.0,"great_blessing":10.0,"forest_heal":11.0,
	"lightning":8.0,"chain_lightning":16.0,"water_ball":14.0,"summon_undead":14.0,"lord_of_dead":22.0,
	"summon_ent":14.0,"possess":13.0,"scream":8.0,"mist":9.0,
	"elf_roots":8.0,"wind_cover":9.0,"wind_gust":6.0,"arrow_hail":13.0,"leader_shot":8.0,
	"shadow_cloak":9.0,"shadow_step":6.0,"battle_banner":8.0,"battle_order":9.0,"leader_aura":9.0,
	"cleave":8.0,"poison_arrows":5.0,"double_arrow":5.0,"sniper_shot":6.0,
	"cold_breath":4.0,"icy_dread":6.0,"death_strike":6.0,"curse":4.0,"plague":5.0,
	"battle_hammer":5.0,"fast_blades":4.0,"armor_piercing":6.0,"long_spear":4.0,
}
const THEMES={0:["line","fire","magic","support"],2:["line","summon","vampire","control"],3:["fire","flank","summon","control"]}
const DAMAGE_WINDOW=23.0

static func has_any(skills,list):
	for skill in list:
		if skill in skills:return true
	return false

static func traits(agent,d):
	var skills=d.skills
	var formation=agent.FormationRules.role(d)
	var ranged=d.range>3
	var mage=d.get("magic",false) or has_any(skills,["lightning","chain_lightning","water_ball"])
	var heal=has_any(skills,HEAL)
	var summon=d.has("summonPool") or "summon_ent" in skills
	var control=has_any(skills,CONTROL) or d.has("coldSlow")
	var shield=has_any(skills,["shield","shield_ranged","pavise"])
	var stats={"armor":d.armor,"ranged":ranged,"magic":mage,"heal":heal,"summon":summon,"control":control,
		"aoe":has_any(skills,AOE),"aura":has_any(skills,AURAS),"shield":shield,"flank":formation.flank,
		"vampire":d.get("lifesteal",0.0)>0,"front":not ranged and not formation.flank and not heal and not summon,
		"pierce":mage or "armor_piercing" in skills,
		"air":d.id in ["griffin","harpy","dragon"],"mobile":d.speed>=1.35 or formation.flank,
		"large":d.hp>=32 or d.get("boss",false),"small":d.hp<=10}
	var durability=d.hp*(1.0+agent.rules.armorFactor*d.armor*0.72)
	if shield:durability*=1.14
	if "heavy_armor" in skills:durability*=1.13
	if d.faction==2:durability*=1.09
	if d.faction==3:durability*=1.13
	if "spirit" in skills:durability*=1.28
	var ability=0.0
	for skill in skills:
		var value=float(ABILITY_VALUE.get(skill,0))
		var cost=d.get("manaCosts",{}).get(skill,0)
		if cost>0:
			var possible=(d.maxMana+d.manaRegen*DAMAGE_WINDOW)/cost
			var opportunities=1.0+DAMAGE_WINDOW/maxf(1,agent.ability_duration(d,skill))
			value*=clampf(possible/opportunities,0.25,1.0)
		ability+=value
	stats.base=durability*0.52+d.damage*d.rate*(4.8+minf(d.range,24)*0.12)+d.speed*2.0+ability
	stats.base+=d.get("lifesteal",0.0)*d.damage*d.rate*2.8
	return stats

static func counter(t,enemy):
	return (
		(1.6*enemy.armor if t.pierce else 0.0)
		+(8.0*enemy.ranged if t.shield or t.flank else 0.0)
		+(9.0*(enemy.small+enemy.summon) if t.aoe else 0.0)
		+(10.0*(enemy.heal+enemy.magic+enemy.summon) if t.flank else 0.0)
		+(8.0*(enemy.vampire+enemy.mobile+enemy.large) if t.control else 0.0)
		+(18.0*enemy.air if t.ranged else 0.0)
		+(5.0*enemy.mobile if t.front else 0.0)
		+(6.0*enemy.large if t.pierce or t.ranged else 0.0))

const THREATS=["armor","ranged","magic","heal","summon","aoe","vampire","mobile","large","small","air"]

# Called once from completed battles. No reference to the current opposing board is kept.
static func observe(game,opponent_side=0):
	var threat={}
	for key in THREATS:threat[key]=0.0
	var count=0
	var damage=0.0
	var own={}
	var spawned=0
	var summon_damage=0.0
	var front=0
	var early_front=0
	var own_damage=0.0
	var healing=0.0
	var ranged_damage=0.0
	var failed_flanks=0
	for a in game.actors:
		var output=a.combat_stats.attack+a.combat_stats.ability
		if a.side==opponent_side:
			var t=traits(game,a.d)
			var weight=1.0+minf(output/maxf(10.0,game.elapsed),1.0)*0.5
			count+=1
			damage+=weight
			for key in THREATS:threat[key]+=float(t[key])*weight
		elif a.get("board_unit",false):
			var early=a.get("first_death",INF)<minf(13.0,game.elapsed*0.5)
			var record=own.get(a.d.id,Vector3.ZERO)
			record+=Vector3(1.0,output+a.combat_stats.heal*0.8,int(early))
			own[a.d.id]=record
			own_damage+=output
			healing+=a.combat_stats.heal
			if a.d.range>3:ranged_damage+=output
			if traits(game,a.d).front:
				front+=1
				early_front+=int(early)
			if a.get("maneuver",{}).get("failed",false):failed_flanks+=1
		else:
			spawned+=1
			summon_damage+=output
	for key in THREATS:threat[key]/=maxf(1.0,damage)
	return {"threat":threat,"own":own,"count":count,"lost":game.won if opponent_side==0 else not game.won and not game.drawn,
		"damage":own_damage,"healing":healing,"spawned":spawned,"ranged":ranged_damage,
		"summon_damage":summon_damage,"early_front":float(early_front)/maxi(front,1),"failed_flanks":failed_flanks}

static func intelligence(history,level):
	var enemy={}
	var own={}
	for key in THREATS:enemy[key]=0.0
	if history.is_empty() or level==0:return {"threat":enemy,"own":own,"pressure":false,"reinforce":0.0,"spell_return":0.0,"flank_risk":0.0}
	var rounds=history.slice(-1) if level==1 else history.slice(-3)
	var losses=0
	var reinforce=0.0
	var spell_return=0.0
	var flank_risk=0.0
	for round in rounds:
		for key in THREATS:enemy[key]+=round.threat[key]/rounds.size()
		losses+=int(round.lost)
		if level>=2:
			reinforce+=round.early_front/rounds.size()
			spell_return+=clampf((round.healing+round.summon_damage)/maxf(10.0,round.damage),0,1)/rounds.size()
			flank_risk+=minf(1.0,round.failed_flanks/3.0)/rounds.size()
			for id in round.own:own[id]=own.get(id,Vector3.ZERO)+round.own[id]
	return {"threat":enemy,"own":own,"pressure":losses*2>=rounds.size(),"reinforce":reinforce,"spell_return":spell_return,"flank_risk":flank_risk}

static func value(cache,id,counts,theme,intel,profile):
	var t=cache[id]
	var score=float(t.base)+profile.counter*counter(t,intel.threat)
	if t.front:
		score+=maxf(0,counts.size*0.38+1.6-counts.front)*4.0+intel.reinforce*5.0
	if t.ranged and counts.front>0:score+=minf(counts.front,5)*1.3
	if t.heal or t.aura:
		score+=minf(counts.front,6)*1.6-minf(counts.support,5)*2.6
	if t.summon:score+=minf(4.0,counts.front*1.6)-minf(counts.summon,4)*2.5
	if (theme=="line" and t.front) or (theme=="fire" and t.ranged and not t.magic) or (theme=="magic" and t.magic) or (theme=="support" and (t.heal or t.aura)) or (theme=="summon" and t.summon) or (theme=="vampire" and t.vampire) or (theme=="flank" and t.flank) or (theme=="control" and t.control):
		score+=minf(8.0,t.base*0.20)
	if t.heal or t.summon:score+=intel.spell_return*5.0
	if t.flank:score-=intel.flank_risk*4.0
	var observed=intel.own.get(id,Vector3.ZERO)
	if observed.x>=2:score+=profile.history*(clampf(observed.y/observed.x,0,45)-observed.z/observed.x*12)
	return maxf(1.0,score)

static func prepare(agent,round_number,seed_value,level=0,history=[],mirrored=true):
	if agent.phase!=agent.PREP or not agent.FactionRules.allowed(agent.faction):return {}
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value+round_number*3019
	level=clampi(level,0,3)
	var profile=PROFILES[level]
	var intel=intelligence(history,level)
	var themes=THEMES.get(agent.faction,["line"])
	var theme=themes[posmod(seed_value,themes.size())]
	if level>=2 and intel.pressure:
		if intel.threat.armor>2.5 and agent.faction==0:theme="magic"
		elif intel.threat.ranged>0.45:theme="flank"
		elif intel.reinforce>0.5:theme="line"
	var cache={}
	var roots=[]
	var upgrades=0
	var purchases=0
	var initial_gold=agent.gold
	for d in agent.rules.units:
		if int(d.faction)!=agent.faction:continue
		cache[d.id]=traits(agent,d)
		if d.shop:roots.append(d.id)
	var final=round_number>agent.rules.rounds
	# Keep a small reserve only if a useful branch will become affordable next round.
	var next_income=int(agent.rules.loss)+(10 if agent.faction==0 else 0)
	var reserve=int(next_income*[0.0,0.25,0.36,0.45][level])
	for decision in 96:
		var counts={"size":0,"front":0,"support":0,"summon":0}
		var copies={}
		for slot in agent.board:
			if slot==null:continue
			var t=cache[slot.id]
			counts.size+=1
			counts.front+=int(t.front)
			counts.support+=int(t.heal or t.aura)
			counts.summon+=int(t.summon)
			copies[slot.id]=copies.get(slot.id,0)+1
		var ranked=[]
		var empty=agent.board.find(null)
		var future_upgrade=false
		for cell in range(-1,agent.board.size()):
			var slot=agent.board[cell] if cell>=0 else null
			if (cell<0 and empty<0) or (cell>=0 and slot==null):continue
			var candidates=roots if cell<0 else agent.db[slot.id].next
			var replaced=0.0 if cell<0 else value(cache,slot.id,counts,theme,intel,profile)
			for id in candidates:
				var d=agent.db[id]
				if d.get("armyLimit",0)>0 and copies.get(id,0)>=d.armyLimit:continue
				var cost=int(d.cost)
				var gain=value(cache,id,counts,theme,intel,profile)-replaced
				if cell>=0 and gain>4.0 and cost>agent.gold and cost<=agent.gold+next_income:future_upgrade=true
				if gain<=0 or cost>agent.gold:continue
				var potential=0.0
				if not final:
					for child in d.next:
						var delta=maxf(0,cache[child].base-cache[id].base)
						potential=maxf(potential,delta/maxf(1.0,agent.db[child].cost))
				var score=gain/pow(maxi(1,cost),0.72)+profile.future*potential
				if cell<0:
					score*=0.72 if counts.size>maxi(4,4+round_number/2) else (1.43 if counts.size<3 else 1.0)
					score/=1.0+copies.get(id,0)*(0.18 if level>0 else 0.14)
				else:
					score*=1.20 if counts.size>=4 else 0.72
				score*=rng.randf_range(1.0-profile.noise,1.0+profile.noise)
				ranked.append({"score":score,"gain":gain,"cost":cost,"id":id,"cell":empty if cell<0 else cell,"buy":cell<0})
		if ranked.is_empty():break
		ranked.sort_custom(func(a,b):return a.score>b.score)
		var action=ranked[0]
		if not final and not intel.pressure and counts.size>=4 and future_upgrade and action.buy and agent.gold-action.cost<reserve:
			break
		if level==3 and ranked.size()>1:
			# Compare the leading decisions with a bounded estimate of the next legal spend.
			var best=-INF
			for candidate in ranked.slice(0,4):
				var extra=0.0
				var funds=agent.gold-candidate.cost+(0 if final else next_income)
				for next in ranked.slice(0,8):
					if next.cost<=funds and (next.cell!=candidate.cell or (candidate.buy and next.buy and counts.size<39 and agent.db[next.id].get("armyLimit",0)==0)):
						extra=maxf(extra,next.score)
				var combined=candidate.score+0.19*extra
				if combined>best:
					best=combined
					action=candidate
		var ok=agent.buy(action.cell,action.id) if action.buy else agent.upgrade(action.cell,action.id)
		if not ok:break
		purchases+=int(action.buy)
		upgrades+=int(not action.buy)
	agent.FormationRules.arrange(agent,false,mirrored)
	agent.FormationRules.orders(agent,level,intel.threat,mirrored)
	agent.FormationRules.choose_formation(agent,level,intel.threat.aoe,mirrored)
	return {"purchases":purchases,"upgrades":upgrades,"spent":initial_gold-agent.gold,"strategy":theme}
