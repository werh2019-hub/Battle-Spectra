extends "res://tests/faction_scene.gd"
func run():
 app=load("res://Main.tscn").instantiate()
 root.add_child(app)
 app.set_process(false)
 app.play_modes()
 assert(app.buttons.any(func(b):return b.text=="Один на один с ботом"))
 await shot("duel-mode-menu")
 app.choose(app.Game.MODE_DUEL)
 await shot("duel-faction-selection")
 app.bot_selected_side=2
 app.begin(0,app.Game.MODE_DUEL)
 assert(app.game.mode==app.Game.MODE_DUEL and app.game.bot_faction==2)
 assert(app.game.buy(0,"farmer"))
 assert(app.game.upgrade(0,"footman"))
 assert(app.game.buy(8,"cleric"))
 app.setup()
 await shot("duel-placement")
 app.show_bot_army()
 await shot("duel-bot-army")
 app.setup()
 app.game.start()
 app.show_fight()
 for i in 100:
  app.game.advance(0.05)
  app.draw_fight()
  await process_frame
 await shot("duel-armies-battle")
 app.game=app.Game.new(0,app.Game.MODE_DUEL,2,312)
 app.game.buy(0,"farmer")
 app.game.start()
 for a in app.game.actors:
  if a.side==1:a.hp=0
 app.game.step()
 app.result()
 assert(app.game.reward==40)
 await shot("duel-round-result")
 app.proceed()
 assert(app.game.round_no==2 and app.game.bot_prepared_round==2)
 app.game.round_no=11
 app.game.phase=app.Game.RESULT
 app.game.won=false
 app.game.reward=0
 app.result()
 assert(app.buttons.any(func(b):return b.text=="В главное меню"))
 await shot("duel-final-result")
 print("DUEL SCENE: mode selection, factions, shopping, bot inspection, armies, next round and final OK")
 app.queue_free()
 await root.get_node("AudioManager").shutdown()
 quit()
