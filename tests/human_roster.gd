extends "res://tests/faction_scene.gd"
const Game=preload("res://match.gd")
const Human=preload("res://human_rules.gd")
var checks=0
var failures=0
func check(ok,label):
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL HUMAN ROSTER: ",label)
func run():
 var g=Game.new(0)
 var units=g.rules.units.filter(func(d):return d.faction==0)
 check(units.size()==15,"fifteen human units")
 check(units.filter(func(d):return d.shop).size()==3,"three base units")
 var expected={"spearman":[12,4,2,1,1,2,25],"standard_bearer":[12,4,2,1,1,2,30],"shield_spearman":[15,4,4,1,1,2,30],"halberdier":[15,6,2,0.8,1,2,30],"knight":[25,6,5,1,0.8,1,35],"commander":[15,4,3,1,1,1,35],"paladin":[35,8,6,1,0.8,1,60],"crossbowman":[8,5,1,0.6,0.8,20,20],"heavy_crossbowman":[12,7,3,0.6,0.6,20,30],"cleric":[6,3,0,0.8,1,15,20],"healer":[10,4,1,0.8,1,15,35],"battle_mage":[8,5,0,0.9,1,20,35],"archmage":[15,7,2,1,1,25,60]}
 for id in expected:
  var d=g.db[id]
  var actual=[d.hp,d.damage,d.armor,d.rate,d.speed,d.range,d.cost]
  for i in 7:check(is_equal_approx(float(actual[i]),float(expected[id][i])),"card stats "+id+" / "+str(i))
 for path in [["farmer","footman","commander"],["farmer","footman","knight","paladin"],["farmer","spearman","shield_spearman"],["farmer","spearman","standard_bearer"],["farmer","spearman","halberdier"],["crossbowman","heavy_crossbowman"],["cleric","healer"],["cleric","battle_mage","archmage"]]:
  var game=Game.new(0)
  game.gold=1000
  check(game.buy(0,path[0]),"purchase root "+path[0])
  for i in range(1,path.size()):check(game.upgrade(0,path[i]),"upgrade "+path[i])
 for id in ["commander","standard_bearer","paladin"]:
  var game=Game.new(0)
  game.gold=1000
  game.board[0]={"id":id,"weakest":false}
  game.board[1]={"id":"spearman" if id=="standard_bearer" else ("knight" if id=="paladin" else "footman"),"weakest":false}
  var gold=game.gold
  check(not game.upgrade(1,id) and game.gold==gold and game.board[1].id!=id,"unique limit no gold spent "+id)
  check(not game.last_error.is_empty(),"visible limit reason "+id)
 g=Game.new(0)
 var banner=g.spawn("standard_bearer",0,Vector2.ZERO)
 var commander=g.spawn("commander",0,Vector2.ZERO)
 var ally=g.spawn("farmer",0,Vector2(5,0))
 var outside=g.spawn("farmer",0,Vector2(5.01,0))
 var enemy=g.spawn("farmer",1,Vector2(1,0))
 Human.refresh_auras(g)
 check(ally.aura_damage==1.2 and ally.aura_rate==1.2 and ally.aura_armor==2 and ally.aura_move==1.2,"both auras at five metres")
 check(outside.aura_damage==1 and enemy.aura_damage==1,"no outside or enemy buff")
 check(is_equal_approx(g.attack_speed_factor(ally),1.2),"banner affects actual attack speed")
 var second=g.spawn("standard_bearer",0,Vector2.ZERO)
 Human.refresh_auras(g)
 check(ally.aura_damage==1.2,"banner cannot stack")
 banner.hp=0
 second.hp=0
 commander.hp=0
 Human.refresh_auras(g)
 check(ally.aura_damage==1 and ally.aura_armor==0,"dead providers remove auras")
 g=Game.new(0)
 var spear=g.spawn("spearman",0,Vector2.ZERO)
 var boss=g.spawn("bear",1,Vector2(0,2))
 var regular=g.spawn("farmer",1,Vector2(0,2))
 regular.d=regular.d.duplicate(true)
 regular.d.armor=boss.d.armor
 check(is_equal_approx(g.attack_damage(spear,boss),2*g.attack_damage(spear,regular)),"double damage against large target")
 var knight=g.spawn("knight",1,Vector2(0,1))
 var plain=knight.duplicate(true)
 plain.d.skills=[]
 check(is_equal_approx(g.attack_damage(spear,knight),g.attack_damage(spear,plain)*0.75),"heavy armor melee resistance")
 var mage=g.spawn("mage",0,Vector2.ZERO)
 check(g.attack_damage(mage,knight)==2.5 and g.attack_damage(mage,plain)==5,"heavy armor does not reduce magic, shield does")
 var heavy=g.spawn("heavy_crossbowman",1,Vector2(0,5))
 var shooter=g.spawn("crossbowman",0,Vector2.ZERO)
 check(is_equal_approx(g.attack_damage(shooter,heavy),1.5),"pavise reduces bolt by seventy percent")
 check(is_equal_approx(g.attack_damage(heavy,plain),7),"heavy bolt ignores armor")
 g=Game.new(0)
 var halberd=g.spawn("halberdier",0,Vector2.ZERO)
 var primary=g.spawn("farmer",1,Vector2(0,2))
 var splash=g.spawn("farmer",1,Vector2(1.5,2))
 var far=g.spawn("farmer",1,Vector2(1.51,2))
 var friendly=g.spawn("farmer",0,Vector2(0.5,2))
 var hp=splash.hp
 g.resolve_strike(halberd,primary)
 check(is_equal_approx(hp-splash.hp,g.attack_damage(halberd,splash)*0.5),"cleave damage at boundary")
 check(far.hp==8 and friendly.hp==8,"cleave no distant or friendly damage")
 g=Game.new(0)
 g.elapsed=10
 var cleric=g.spawn("cleric",0,Vector2.ZERO)
 var patient=g.spawn("footman",0,Vector2(15,0))
 patient.hp=5
 cleric.human_cool.heal=0
 Human.cast(g,cleric)
 check(patient.hp==8 and cleric.human_cool.heal==10,"cleric heals three")
 Human.cast(g,cleric)
 check(patient.hp==8,"heal respects cooldown")
 var healer=g.spawn("healer",0,Vector2.ZERO)
 var severe=g.spawn("paladin",0,Vector2(2,0))
 severe.hp=1
 g.apply_debuff(severe,"poison",5)
 g.apply_debuff(severe,"fear",5)
 g.apply_debuff(severe,"weaken",5)
 healer.human_cool.heal=0
 Human.cast(g,healer)
 check(severe.hp==9 and patient.hp==8,"healer selects most wounded and heals eight")
 check(severe.poison==0 and severe.fear==0 and severe.weaken==0,"purify removes multiple debuffs")
 severe.hp=1
 severe.control=5
 healer.human_cool.heal=0
 Human.cast(g,healer)
 check(severe.hp==9 and severe.control==0,"purify restores controlled original ally")
 var paladin=g.spawn("paladin",0,Vector2.ZERO)
 var dead=g.spawn("knight",0,Vector2(10,0))
 dead.hp=0
 paladin.human_cool.revive=0
 Human.cast(g,paladin)
 check(dead.hp==12.5 and paladin.human_cool.revive==15,"paladin revives half health")
 g=Game.new(0)
 g.elapsed=10
 var battle_mage=g.spawn("battle_mage",0,Vector2.ZERO)
 var victim=g.spawn("ogre",1,Vector2(0,20))
 var before=victim.hp
 battle_mage.human_cool.lightning=0
 Human.cast(g,battle_mage)
 check(victim.hp==before-8,"lightning deals eight magic at range")
 g=Game.new(0)
 g.elapsed=15
 var arch=g.spawn("archmage",0,Vector2.ZERO)
 var targets=[]
 for i in 4:targets.append(g.spawn("ogre",1,Vector2(0,5+i*0.2)))
 arch.human_cool.lightning=0
 Human.cast(g,arch)
 check(targets.filter(func(v):return v.hp==v.d.hp-8).size()==3,"chain selects three distinct enemies")
 check(g.pending_spells.size()==1 and arch.human_cool.water==15 and arch.mana==60,"both abilities ready, one projectile, shared mana")
 var health=[]
 for v in targets:health.append(v.hp)
 Human.cast(g,arch)
 check(targets[0].hp==health[0],"water ball waits for visible flight")
 g.elapsed+=0.8
 Human.process_spells(g)
 var total=0.0
 for i in 4:total+=health[i]-targets[i].hp
 check(total==24,"water ball twelve plus three splashes of four")
 g.elapsed=1.9
 arch.human_cool.lightning=0
 arch.human_cool.water=0
 before=targets[0].hp
 Human.cast(g,arch)
 check(targets[0].hp==before,"initial global ability lock")
 g=Game.new(0)
 g.elapsed=5
 var pal=g.spawn("paladin",0,Vector2.ZERO)
 var foe=g.spawn("ogre",1,Vector2(0,1))
 foe.hp=100000
 var stuns=0
 g.rng.seed=7451
 for i in 1000:
  foe.stun=0
  g.resolve_strike(pal,foe)
  if foe.stun==1:stuns+=1
 check(stuns>150 and stuns<250,"hammer twenty percent proc")
 var bone=g.spawn("bones",1,Vector2(0,1))
 bone.hp=100000
 for i in 100:g.resolve_strike(pal,bone)
 check(bone.stun==0,"hammer respects undead immunity")
 if failures>0:
  print("HUMAN ROSTER CHECKS ",checks," failures ",failures)
  quit(1)
  return
 app=load("res://Main.tscn").instantiate()
 root.add_child(app)
 app.set_process(false)
 for d in app.game.rules.units:
  if d.faction!=0:continue
  check(not app.ability_text(d.id).contains("long_spear"),"translated skills "+d.id)
  var model=app.world.figure(d.id,Vector2.ZERO)
  for i in 4:model.animate_motion(0.02,0.05)
  model.play_attack("magic" if d.magic else ("arrow" if d.range>3 else "slash"))
  model.animate_motion(0,0.1)
  model.queue_free()
 if DisplayServer.get_name()!="headless":
  for d in app.game.rules.units:
   if d.faction!=0:continue
   await portrait(d.id)
   app.portrait_cache[d.id]=ImageTexture.create_from_image(Image.load_from_file("res://art3d/"+d.id+".png"))
  app.roster(0)
  await shot("humans-full-tree")
  for id in ["paladin","healer","archmage","heavy_crossbowman"]:
   app.unit_sheet(id,0)
   await shot("humans-card-"+id)
  app.begin(0)
  app.game.gold=10000
  for i in 15:app.game.board[i]={"id":units[i].id,"weakest":false}
  app.game.start()
  for actor in app.game.actors:
   if actor.side==1:actor.hp=5000
  app.show_fight()
  for i in 360:
   app.game.advance(0.05)
   app.draw_fight()
   await process_frame
  await shot("humans-abilities-battle")
 print("HUMAN ROSTER CHECKS ",checks," failures ",failures)
 app.queue_free()
 await root.get_node("AudioManager").shutdown()
 quit(int(failures>0))
