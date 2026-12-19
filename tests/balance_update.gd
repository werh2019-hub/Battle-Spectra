extends "res://tests/faction_scene.gd"
func run():
 var game=load("res://match.gd").new(0)
 assert(game.buy(0,"crossbowman") and game.gold==40)
 var shooter=game.spawn("crossbowman",0,Vector2.ZERO)
 assert(shooter.d.hp==8 and shooter.d.damage==5 and shooter.d.armor==1)
 assert(shooter.d.rate==0.6 and shooter.d.speed==0.8 and shooter.d.range==20)
 var target=game.spawn("farmer",1,Vector2(0,10))
 target.d=target.d.duplicate(true)
 for armor in [0,1,100,1000]:
  target.d.armor=armor
  assert(game.attack_damage(shooter,target)==5)
 target.d.skills=["shield_ranged"]
 assert(game.attack_damage(shooter,target)==2.5)
 target.d.skills=[]
 game.strike(shooter,target)
 assert(is_equal_approx(shooter.cool,1.0/0.6) and target.hp==8)
 assert(game.visual_events[-1].kind=="arrow")
 game.elapsed=1.0
 game.process_hits()
 assert(target.hp==3)
 game=load("res://match.gd").new(2)
 game.elapsed=game.rules.initialAbilityDelay
 var zombie=game.spawn("zombie",0,Vector2.ZERO)
 assert(zombie.d.skills.is_empty())
 var plague=game.spawn("plague",0,Vector2(10,0))
 var near=game.spawn("farmer",1,Vector2(13,0))
 var far=game.spawn("farmer",1,Vector2(13.01,0))
 var ally=game.spawn("farmer",0,Vector2(12,0))
 var close=game.spawn("farmer",1,Vector2(1,0))
 zombie.pulse=0
 game.skills(zombie,close,1)
 assert(close.hp==8)
 for i in 3:
  plague.pulse=0
  game.skills(plague,near,3)
 assert(is_equal_approx(near.hp,5.9) and far.hp==8 and ally.hp==8)
 assert(game.ability_events[-1].radius==3)
 app=load("res://Main.tscn").instantiate()
 root.add_child(app)
 app.set_process(false)
 for d in app.game.rules.units:
  var model=app.world.figure(d.id,Vector2.ZERO)
  assert(model.get_meta("visual_style")=="low_poly")
  if d.id=="crossbowman":assert(model.has_node("Body/LeftArm/Hand/WeaponArm/Muzzle"))
  model.queue_free()
 assert(app.ability_text("zombie")=="Способностей нет.")
 assert(app.ability_text("plague").contains("0,7") and app.ability_text("plague").contains("3 м"))
 assert(app.ability_text("crossbowman").contains("игнорирует"))
 if DisplayServer.get_name()!="headless":
  for id in ["bones","footman","crossbowman","zombie","plague"]:
   await portrait(id)
   app.portrait_cache[id]=ImageTexture.create_from_image(Image.load_from_file("res://art3d/"+id+".png"))
  app.unit_sheet("crossbowman",0)
  await shot("crossbowman-card")
  app.unit_sheet("zombie",2)
  await shot("zombie-updated-card")
  app.unit_sheet("plague",2)
  await shot("plague-updated-card")
  app.begin(0)
  app.game.gold=100
  app.game.buy(0,"crossbowman")
  app.game.buy(1,"farmer")
  app.game.upgrade(1,"footman")
  app.game.start()
  app.show_fight()
  for i in 80:
   app.game.advance(0.05)
   app.draw_fight()
   await process_frame
  await shot("crossbowman-battle")
 print("BALANCE UPDATE: all Low Poly, crossbow purchase/stats/armor bypass/projectile, zombie and 3m plague aura OK")
 app.queue_free()
 await root.get_node("AudioManager").shutdown()
 quit()


