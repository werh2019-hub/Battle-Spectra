extends SceneTree
var checks=0
func _initialize():call_deferred("run")
func run():
 var manager=root.get_node("AudioManager")
 assert(manager.tracks.size()==30)
 var text=manager.credits_text()
 for track in manager.tracks.values():
  assert(ResourceLoader.exists(track.path))
  assert(text.contains(track.title) and text.contains(track.source_url))
  checks+=3
 assert(text.contains("By Attribution 4.0"))
 var app=load("res://Main.tscn").instantiate()
 root.add_child(app)
 app.set_process(false)
 app.about()
 app.music_credits()
 assert(app.hud.get_children().any(func(node):return node is RichTextLabel and node.text.contains("Strength of the Titans") and node.text.contains("Skye Cuillin")))
 checks+=3
 app.queue_free()
 await root.get_node("AudioManager").shutdown()
 print("AUDIO EXPORT METADATA/CREDITS CHECKS ",checks," failures 0")
 quit()
