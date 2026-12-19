extends SceneTree
const Game=preload("res://match.gd")
var checks=0
func check(ok):
 checks+=1
 assert(ok)
func _initialize():
 var seen=false
 for seed_value in range(1,51):
  var g=Game.new(3,Game.MODE_DUEL,-1,seed_value)
  check(g.bot_faction>=0 and g.bot_faction<4)
  if g.bot_faction==3:seen=true
 check(seen)
 var g=Game.new(3)
 g.phase=Game.BATTLE
 var caster=g.spawn("soul",0,Vector2.ZERO)
 var hidden=g.spawn("shadow_blade",1,Vector2(0,1))
 hidden.invisible=5
 g.elapsed=30
 check(g.target(caster)==null)
 g.skills(caster,hidden,1)
 check(hidden.control==0)
 var druid=g.spawn("nature_lord",0,Vector2.ZERO)
 for key in druid.elf_cool:druid.elf_cool[key]=0
 hidden.invisible=0
 g.elapsed=1.9
 Game.ElfRules.cast(g,druid)
 check(g.actors.size()==3 and hidden.root==0)
 g.elapsed=2
 Game.ElfRules.cast(g,druid)
 check(g.actors.size()==4 and hidden.root==5)
 var archer=g.spawn("elf_leader",0,Vector2.ZERO)
 Game.HumanRules.refresh_auras(g);Game.ElfRules.refresh_auras(g)
 check(is_equal_approx(g.attack_damage(archer,hidden,{"base_damage":10.0,"fixed":true,"active":true}),10.0/(1+g.rules.armorFactor*hidden.d.armor)))
 var dancer=g.spawn("blade_dancer",0,Vector2.ZERO)
 dancer.elf_cool.dash=0;dancer.root=3
 check(not Game.ElfRules.advance_dash(g,dancer))
 druid.wind_time=0.1
 Game.ElfRules.tick(druid,0.2)
 Game.HumanRules.refresh_auras(g);Game.ElfRules.refresh_auras(g)
 check(druid.aura_move==1 and druid.aura_rate==1)
 print("ELF EDGE CHECKS ",checks," failures 0")
 quit()
