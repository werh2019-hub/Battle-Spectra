extends "res://tests/faction_scene.gd"
func run():
 app=load("res://Main.tscn").instantiate()
 root.add_child(app)
 app.set_process(false)
 app.menu()
 assert(app.FACTIONS.size()==4)
 await shot("elves-main-menu")
 app.choose(app.Game.MODE_DUEL)
 assert(app.buttons.any(func(b):return b.text=="Эльфы"))
 await shot("elves-selection")
 app.roster(3)
 var count=0
 for b in app.buttons:
  if b.has_meta("unit_id"):count+=1
 assert(count==13)
 assert(root.get_node("AudioManager").requested_stage=="faction_elves")
 await create_timer(3.0).timeout
 assert(root.get_node("AudioManager").current_stage=="faction_elves")
 await shot("elves-tree")
 for id in ["elf_scout","elf_leader","blade_dancer","shadow_blade","elf_druid","high_druid","nature_lord","wind_caster","forest_guard"]:
  assert(app.portrait(id)!=null)
  assert(not app.ability_text(id).contains("\nelf_"))
  app.unit_sheet(id,3)
  await shot("elves-card-"+id)
 app.bot_selected_side=3
 app.begin(3,app.Game.MODE_DUEL)
 assert(app.game.faction==3 and app.game.bot_faction==3)
 app.game.gold=1000
 app.game.buy(3,"elf_warrior")
 app.game.upgrade(3,"blade_dancer")
 app.game.upgrade(3,"shadow_blade")
 app.game.buy(11,"elf_scout")
 app.game.upgrade(11,"elf_archer")
 app.game.buy(12,"elf_druid")
 app.game.upgrade(12,"high_druid")
 app.game.upgrade(12,"nature_lord")
 app.game.buy(13,"elf_druid")
 app.game.upgrade(13,"wind_caster")
 app.setup()
 await shot("elves-duel-placement")
 app.game.start()
 app.show_fight()
 for i in 470:
  if app.game.phase!=app.Game.BATTLE:break
  app.game.advance(0.05)
  app.draw_fight()
  await process_frame
 await shot("elves-battle")
 app.open_lab()
 app.lab_filters=[4,5]
 app.lab_picker()
 await shot("elves-lab")
 print("ELF SCENE: four factions, 13 tree units, nine detailed cards, theme, duel, effects and lab OK")
 app.queue_free()
 await root.get_node("AudioManager").shutdown()
 quit()
