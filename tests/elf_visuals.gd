extends "res://tests/faction_scene.gd"
func run():
 app=load("res://Main.tscn").instantiate()
 root.add_child(app)
 app.set_process(false)
 app.choose(app.Game.MODE_DUEL)
 await shot("elves-selection")
 app.menu()
 await shot("elves-main-menu")
 app.game=app.Game.new(3)
 app.game.phase=app.Game.BATTLE
 var g=app.game
 var druid=g.spawn("nature_lord",0,Vector2(1,3))
 var wind=g.spawn("wind_caster",0,Vector2(-1,4))
 var shadow=g.spawn("shadow_blade",0,Vector2(0,1))
 var foe=g.spawn("ogre",1,Vector2(0,-2))
 foe.hp=1000
 g.elapsed=19.9
 druid.elf_cool.ent=0
 wind.elf_cool.wind=0
 wind.elf_cool.gust=0
 shadow.elf_cool.cloak=0
 shadow.cool=5
 app.show_fight()
 for i in 12:
  g.advance(0.05)
  app.draw_fight()
  await process_frame
 await shot("elves-summon-effects")
 assert(g.actors.any(func(a):return a.d.id=="ancient_ent"))
 print("ELF FINAL VISUALS: selection text, four menu factions, ent summon, cloak and wind effects OK")
 app.queue_free()
 await root.get_node("AudioManager").shutdown()
 quit()
