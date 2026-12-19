extends SceneTree
# Run with: godot --headless --path . --script tests/strategy_comparison.gd
const Game=preload("res://match.gd")
const PAIRS=[[-1,0],[-1,1],[0,1],[1,2],[2,3]]

func _initialize():call_deferred("run")

func purchased_value(g):
	var total=0
	for slot in g.board:
		if slot==null:continue
		var d=g.db[slot.id]
		total+=int(d.cost)
		while not d.shop:
			var parents=g.rules.units.filter(func(u):return d.id in u.next)
			if parents.is_empty():break
			d=parents[0]
			total+=int(d.cost)
	return total

func prepare(agent,stage,seed_value,level,history,side):
	if level>=0:return Game.BotArmy.prepare(agent,stage,seed_value,level,history,side==1)
	var before=agent.gold
	var upgrades=Game.BotArmy.prepare_legacy(agent,stage,seed_value)
	return {"spent":before-agent.gold,"upgrades":upgrades}

func run():
	for pair in PAIRS:
		var result={"levels":pair,"wins":[0,0],"draws":0,"timeouts":0,"rounds":0,"seconds":0.0,
			"survivors":[0,0],"spent":[0,0],"damage":[0.0,0.0],"upgrades":[0,0],
			"tactics":[{},{}],"failed":[0,0],"ms":[0.0,0.0],"compositions":[{},{}]}
		for faction in Game.FactionRules.playable():
			for mirror in 2:
				var g=Game.new(faction,Game.MODE_DUEL,faction,137)
				g.board.fill(null)
				g.bot.board.fill(null)
				var history=[[],[]]
				var order=[mirror,1-mirror]
				var agents=[g,g.bot]
				var budgets=[60,60]
				# Three checkpoints compress ten rounds of income. Both sides receive the same base grants and faction tax.
				for stage in [1,5,11]:
					for side in 2:
						var index=order[side]
						var agent=agents[side]
						agent.phase=Game.PREP
						agent.gold=budgets[side]-purchased_value(agent)
						var since=Time.get_ticks_usec()
						var outcome=prepare(agent,stage,137,pair[index],history[side],side)
						result.ms[index]+=(Time.get_ticks_usec()-since)/1000.0
						result.spent[index]+=outcome.spent
						result.upgrades[index]+=outcome.upgrades
						var comp=[]
						for slot in agent.board:
							if slot==null:continue
							comp.append(slot.id)
							var order_id=agent.get_movement_tactic(slot)
							result.tactics[index][order_id]=result.tactics[index].get(order_id,0)+1
						comp.sort()
						result.compositions[index]["/".join(comp)]=true
					g.round_no=stage
					g.bot_prepared_round=stage
					g.start()
					g.advance(120.001)
					result.rounds+=1
					result.seconds+=g.elapsed
					if g.phase!=Game.RESULT:result.timeouts+=1
					elif g.drawn:result.draws+=1
					else:result.wins[order[0 if g.won else 1]]+=1
					for side in 2:
						var index=order[side]
						result.damage[index]+=g.combat_totals[side].attack+g.combat_totals[side].ability
						result.survivors[index]+=g.actors.filter(func(a):return a.side==side and a.hp>0).size()
						result.failed[index]+=g.actors.filter(func(a):return a.side==side and a.get("maneuver",{}).get("failed",false)).size()
						if g.phase==Game.RESULT:history[side].append(Game.BotArmy.observe(g,1-side))
						budgets[side]+= (4 if stage==1 else 6)*(25+(10 if faction==0 else 0))
		for side in 2:
			result.compositions[side]=result.compositions[side].size()
		print(JSON.stringify(result))
	quit()
