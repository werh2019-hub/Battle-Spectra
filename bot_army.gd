extends RefCounted
# Purchases use the same shop, upgrades, unit limits and gold deductions as the player.
# No access to the opposing board is needed for shopping decisions.
static func prepare(agent,round_number,seed_value):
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
	agent.arrange()
