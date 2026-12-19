extends SceneTree
func _initialize():call_deferred("run")
func run():
 var arena=load("res://arena.gd").new()
 root.add_child(arena)
 for id in ["bones","footman","crossbowman"]:
  var model=arena.figure(id,Vector2.ZERO)
  assert(model.get_meta("visual_style")=="low_poly")
  var position=model.position
  for frame in 24:model.animate_motion(0.015,0.02)
  assert(model.walking>0.9 and model.position==position)
  if id=="bones":
   assert(model.clip=="Walk" and model.rig.get_bone_count()==32)
   assert(model.rig.find_bone("Skull")>=0)
  else:assert(absf(model.get_node("LeftLeg/Shin").rotation.x)>0.001)
  for frame in 35:model.animate_motion(0,0.02)
  assert(model.walking<0.001)
  model.play_attack("arrow" if id=="crossbowman" else "slash")
  for frame in 10:model.animate_motion(0,0.02)
  if id=="bones":
   assert(model.clip=="Attack" and model.player.current_animation_position>0.43)
  else:assert(model.get_node("Body/RightArm").transform.is_finite())
  var time=model.attack_time
  model.animate_motion(0.1,0.05,false,true)
  assert(model.attack_time==time)
  assert(model.position==position)
 arena.queue_free()
 await process_frame
 print("LOW POLY MOTION: skeleton, footman, crossbowman walk, attack, stun OK")
 quit()
