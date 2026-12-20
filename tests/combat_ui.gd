extends SceneTree
func _initialize():call_deferred("run")
func run():
 var app=load("res://Main.tscn").instantiate()
 root.add_child(app)
 app.set_process(false)
 app.begin(2)
 assert(app.game.buy(0,"bones"))
 app.game.start()
 app.show_fight()
 var a=app.game.actors[0]
 var b=app.game.actors[1]
 app.game.deal_damage(a,b,1.5,"attack")
 app.game.heal_unit(a,b,0.5)
 app.draw_fight()
 assert(app.combat_log.text.contains("Скелет") and app.combat_log.text.contains("Слизень"))
 assert(app.combat_summary.text.contains("1,5"))
 assert(app.combat_popups[b.actor_id].visible)
 assert(app.combat_popups[b.actor_id].text.contains("1,5"))
 app.game.deal_damage(a,b,100,"ability")
 app.draw_fight()
 assert(app.gold_label.text.contains("56"))
 assert(app.combat_summary.text.contains("Золото: +1"))
 assert(app.combat_popups[b.actor_id].visible)
 if DisplayServer.get_name()!="headless":
  for i in 5:await process_frame
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("res://tests/reports/combat-ui.png")
 print("COMBAT UI: damage, heal, source, target, kill bounty and live gold OK")
 app.queue_free()
 await root.get_node("AudioManager").shutdown()
 quit()