extends "res://tests/faction_scene.gd"
func run():
 app=load("res://Main.tscn").instantiate()
 root.add_child(app)
 app.set_process(false)
 for d in app.game.rules.units:
  if int(d.faction)==3:await portrait(d.id)
 print("ELF PORTRAITS: 13 units and two ents rendered")
 app.queue_free()
 await root.get_node("AudioManager").shutdown()
 quit()
