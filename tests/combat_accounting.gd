extends SceneTree
const Game=preload("res://match.gd")
var failures=0
var checks=0
func check(ok,label):
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL COMBAT: ",label)
func _initialize():
 var g=Game.new()
 check(g.db.bones.cost==5 and g.db.bones.damage==1.5 and g.db.archer.cost==15,"new skeleton values")
 check(g.buy(0,"bones") and g.gold==55 and g.upgrade(0,"archer") and g.gold==40,"actual shop")
 if not g.has_method("deal_damage") or not g.has_method("heal_unit"):
  check(false,"central combat accounting")
  quit(1)
  return
 g.phase=Game.BATTLE
 var a=g.spawn("bones",0,Vector2.ZERO)
 var b=g.spawn("slime",1,Vector2.ZERO)
 var gold=g.gold
 g.deal_damage(a,b,100.0,"ability")
 check(g.gold==gold+1 and g.kill_gold==1,"slime bounty")
 check(is_equal_approx(g.combat_totals[0].ability,10.0),"actual damage excludes overkill")
 g.deal_damage(a,b,100.0,"ability")
 b.hp=3
 g.deal_damage(a,b,5.0,"ability")
 check(g.gold==gold+1,"no duplicate bounty after resurrection")
 var d=g.spawn("dragon",1,Vector2.ZERO)
 g.deal_damage(a,d,1000,"attack")
 check(g.kill_gold==11,"dragon ten gold")
 var tiny=g.spawn("tiny",1,Vector2.ZERO,false,false)
 g.deal_damage(a,tiny,10,"attack")
 check(g.kill_gold==11,"summon no bounty")
 var h=g.spawn("farmer",0,Vector2.ZERO)
 h.hp=7
 g.heal_unit(a,h,8.0)
 check(g.combat_totals[0].heal==1 and h.hp==8,"effective healing")
 check(g.combat_events[-1].source==a.actor_id and g.combat_events[-1].target==h.actor_id,"source and recipient")
 var p=Game.new(2,Game.MODE_DUEL,0,1)
 p.phase=Game.BATTLE
 p.deal_damage(p.spawn("bones",0,Vector2.ZERO),p.spawn("farmer",1,Vector2.ZERO),100,"attack")
 check(p.kill_gold==0 and p.gold==60,"PvP economy unchanged")
 var dot=Game.new(3)
 dot.phase=Game.BATTLE
 dot.elapsed=3
 var hunter=dot.spawn("elf_hunter",0,Vector2.ZERO)
 var slime=dot.spawn("slime",1,Vector2(0,3))
 slime.hp=0.04
 Game.ElfRules.on_hit(dot,hunter,slime)
 hunter.hp=0
 dot.spawn("elf_warrior",0,Vector2(0,10))
 dot.step()
 check(dot.kill_gold==1 and is_equal_approx(dot.combat_totals[0].ability,0.04),"poison kill credited after shooter death")
 check(dot.combat_events.any(func(e):return e.source==hunter.actor_id and e.target==slime.actor_id and e.kind=="ability"),"periodic damage attribution")
 var round_game=Game.new()
 round_game.buy(0,"bones")
 round_game.start()
 var victim=round_game.actors[1]
 round_game.deal_damage(round_game.actors[0],victim,100,"attack")
 check(round_game.kill_gold==1,"real PvE wave bounty")
 round_game.phase=Game.RESULT
 round_game.next_round()
 round_game.start()
 check(round_game.kill_gold==0 and round_game.combat_events.is_empty(),"round statistics reset")
 print("COMBAT CHECKS ",checks," failures ",failures)
 quit(int(failures>0))