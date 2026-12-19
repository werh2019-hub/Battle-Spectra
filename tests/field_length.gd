extends SceneTree
const Game=preload("res://match.gd")

func _initialize():
	assert(Game.FIELD_MAX-Game.FIELD_MIN==Vector2(10,56))
	var full=Game.new(0,Game.MODE_DUEL,0,123)
	for i in 40:
		full.board[i]={"id":"farmer","weakest":false}
		full.bot.board[i]=full.board[i].duplicate()
	full.start()
	assert(full.actors.size()==80)
	for i in 40:
		var p=full.actors[i].pos
		assert(p.y>=19 and p.y<=24 and absf(p.x)<5)
		assert(full.actors[i+40].pos==Vector2(p.x,-p.y))
	for id in ["archer","elf_archer","elf_sniper","elf_leader","crossbowman"]:
		for mode in [Game.MODE_DUEL,Game.MODE_PVE]:
			var faction=3 if id.begins_with("elf_") else (0 if id=="crossbowman" else 2)
			var g=Game.new(faction,mode,0,123)
			g.board[3]={"id":id,"weakest":false}
			if mode==Game.MODE_DUEL:
				g.bot.board.fill(null)
				g.bot.board[3]={"id":"farmer","weakest":false}
			g.start()
			var a=g.actors[0]
			var start=a.pos
			var gap=start.y-g.actors[1].pos.y
			for tick in 1200:
				g.step()
				if not g.visual_events.is_empty():break
			print(id," ",mode," gap=",gap," moved=",snappedf(start.distance_to(a.pos),0.01)," time=",snappedf(g.elapsed/g.rules.battleSpeed,0.01))
			assert(gap==(38 if mode==Game.MODE_DUEL else 40))
			assert(start.distance_to(a.pos)>0.1 and not g.visual_events.is_empty())
			assert(g.visual_events[0].kind=="arrow" and g.visual_events[0].actor==0)
	print("PASS: battle deployment")
	quit()
