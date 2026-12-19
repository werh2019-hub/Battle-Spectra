extends SceneTree
const Game=preload("res://match.gd")
func _initialize():
 if not Game.FactionRules.allowed(1):
  print("Orc mirror probe skipped: faction locked")
  quit()
  return
 for count in [1,4,8,16]:
  for reverse_order in [false,true]:
   var g=Game.new(1,Game.MODE_DUEL,1,1)
   g.board.fill(null)
   g.bot.board.fill(null)
   for i in count:
    g.board[i]={"id":"orc","weakest":false}
    g.bot.board[i]={"id":"orc","weakest":false}
   g.arrange()
   g.bot.arrange()
   g.start()
   if reverse_order:
    g.actors.reverse()
    for i in g.actors.size():g.actors[i].actor_id=i
   g.advance(180)
   print("MIRROR orc count=",count," reverse=",reverse_order," result=",("timeout" if g.phase!=Game.RESULT else ("draw" if g.drawn else ("side0" if g.won else "side1")))," time=",g.elapsed)
 quit()