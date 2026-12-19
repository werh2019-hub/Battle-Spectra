extends SceneTree
const Game=preload("res://match.gd")
var checks=0
var errors=0
func check(ok,label):
 checks+=1
 if not ok:
  errors+=1
  printerr("FAIL DUEL: ",label)
func _initialize():call_deferred("run")
func cost(g,id):
 var value=int(g.db[id].cost)
 for d in g.rules.units:
  if id in d.next:return value+cost(g,d.id)
 return value
func army_value(agent):
 var total=0
 for slot in agent.board:
  if slot!=null:total+=cost(agent,slot.id)
 return total
func run():
 for own in Game.FactionRules.playable():
  for enemy in Game.FactionRules.playable():
   var g=Game.new(own,Game.MODE_DUEL,enemy,5321)
   check(g.bot_faction==enemy and g.bot.faction==enemy,"bot faction selected")
   check(g.gold==60 and g.bot.gold>=0,"same starting budget")
   check(army_value(g.bot)+g.bot.gold==60,"no hidden starting gold")
   check(g.opposition().size()>0,"bot purchases an army")
   var before=g.opposition().duplicate()
   var gold=g.bot.gold
   g.prepare_bot()
   check(g.opposition()==before and g.bot.gold==gold,"no shopping twice on redraw")
   var bot_budget=60
   var player_budget=60
   var root=["farmer","orc","bones","elf_scout"][own]
   check(g.buy(0,root),"player buys own units")
   var upgraded=false
   for round_number in range(1,12):
    check(g.round_no==round_number and g.final_round()==(round_number==11),"exactly eleven rounds")
    var board_before=g.board.duplicate(true)
    g.start()
    var hostile=g.actors.filter(func(a):return a.side==1)
    check(hostile.size()==g.opposition().size(),"army versus actual bot board")
    for unit in hostile:check(unit.d.faction==enemy,"no PvE creatures")
    check(g.actors[0].pos.y>=5 and hostile[0].pos.y<=-5,"mirrored deployment")
    var victory=round_number%2==1
    for a in g.actors:
     if a.side==(1 if victory else 0):a.hp=0
    var player_gold=g.gold
    var bot_gold=g.bot.gold
    g.step()
    check(g.phase==Game.RESULT and g.won==victory,"round outcome")
    if round_number<11:
     var own_reward=(30 if victory else 20)+(10 if own==0 else 0)
     var enemy_reward=(20 if victory else 30)+(10 if enemy==0 else 0)
     check(g.reward==own_reward and g.gold==player_gold+own_reward,"player win/loss plus tax")
     check(g.bot_reward==enemy_reward and g.bot.gold==bot_gold+enemy_reward,"bot paid by opposite result plus tax")
     bot_budget+=enemy_reward
     player_budget+=own_reward
     var paid=g.gold
     g.step()
     check(g.gold==paid,"no duplicate reward")
     g.next_round()
     check(g.phase==Game.PREP and g.remaining==90,"next round after either result")
     check(g.board==board_before,"persistent player army")
     check(g.bot.gold>=0 and army_value(g.bot)+g.bot.gold==bot_budget,"all bot spending funded by income")
     for d in g.rules.units:
      if d.get("armyLimit",0)>0:
       check(g.bot.board.filter(func(slot):return slot!=null and slot.id==d.id).size()<=d.armyLimit,"bot respects army limit")
     if g.bot.board.any(func(slot):return slot!=null and not g.bot.db[slot.id].shop):upgraded=true
    else:
     check(g.reward==g.rules.crystals and g.gold==player_gold,"final crystal prize, no new gold round")
     g.next_round()
     check(g.phase==Game.RESULT and g.round_no==11,"no twelfth round")
   check(g.score[0]==6 and g.score[1]==5,"score across eleven rounds")
   if enemy!=1:check(upgraded,"bot upgrades its army")
 var drawn=Game.new(2,Game.MODE_DUEL,2,31)
 drawn.buy(0,"bones")
 drawn.start()
 for a in drawn.actors:a.hp=0
 drawn.step()
 check(drawn.drawn and drawn.draws==1 and drawn.score==[0,0],"double knockout is draw")
 check(drawn.reward==20 and drawn.bot_reward==20,"draw pays loss income to both")
 drawn.next_round()
 check(drawn.round_no==2,"draw advances series")
 # Play real fights, including late-game healing, spells and persistent upgrades.
 for enemy in [0,2]:
  var g=Game.new(0,Game.MODE_DUEL,enemy,8733)
  for round_number in range(1,12):
   Game.BotArmy.prepare(g,round_number,1771)
   g.start()
   g.advance(240)
   check(g.phase==Game.RESULT,"real duel terminates "+str(enemy)+" / "+str(round_number))
   if g.phase!=Game.RESULT:break
   if round_number<11:g.next_round()
 print("DUEL CHECKS ",checks," failures ",errors)
 quit(int(errors>0))
