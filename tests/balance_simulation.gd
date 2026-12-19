extends SceneTree
const Game=preload("res://match.gd")
const SEEDS=[137,719,1729,4099,8123]
func _initialize():
 call_deferred("run")
func roster(agent):
 var ids={}
 for slot in agent.board:
  if slot!=null:ids[slot.id]=ids.get(slot.id,0)+1
 return ids
func run():
 var out=[]
 var number=0
 for mode in [Game.MODE_PVE,Game.MODE_DUEL]:
  for side in Game.FactionRules.playable():
   for enemy in (Game.FactionRules.playable() if mode==Game.MODE_DUEL else [-1]):
    for seed_value in SEEDS:
     number+=1
     var g=Game.new(side,mode,enemy,seed_value+313)
     for r in range(1,12):
      Game.BotArmy.prepare(g,r,seed_value)
      var army=roster(g)
      var enemy_army=roster(g.bot) if g.bot!=null else g.opposition()
      var before=g.gold
      g.start()
      g.advance(180)
      var status="timeout" if g.phase!=Game.RESULT else ("draw" if g.drawn else ("win" if g.won else "loss"))
      var stats=g.get("combat_totals")
      out.append({"match":number,"mode":mode,"faction":side,"opponent":enemy,"seed":seed_value,"round":r,"wave":g.wave,"status":status,"seconds":snappedf(g.elapsed,0.01),"army":army,"enemy_army":enemy_army,"gold_before":before,"gold_after":g.gold,"kill_gold":int(g.get("kill_gold")) if g.get("kill_gold")!=null else 0,"combat":stats if stats!=null else []})
      if status=="timeout" or r==11:break
      g.next_round()
     if number%10==0:print("SIM matches ",number," rounds ",out.size())
 var args=OS.get_cmdline_user_args()
 var path=args[0] if not args.is_empty() else "res://tests/balance_simulation.json"
 var file=FileAccess.open(path,FileAccess.WRITE)
 if file==null:
  printerr("Cannot open report ",path)
  quit(1)
  return
 file.store_string(JSON.stringify(out," "))
 file.close()
 print("SIM complete matches ",number," rounds ",out.size()," report ",path)
 quit()