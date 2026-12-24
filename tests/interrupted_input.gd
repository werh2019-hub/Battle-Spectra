extends SceneTree
# No platform or OS fields are changed. A window losing focus can interrupt a gesture.
var failures=0
var checks=0

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",label)

func _initialize():call_deferred("run")

func run():
	var app=load("res://Main.tscn").instantiate()
	app.save_path="user://input-regression.cfg"
	root.add_child(app)
	app.set_process(false)
	app.begin(2)
	await process_frame
	await process_frame
	var g=app.game
	var budget=g.gold
	var slot=app.cell_buttons[3].get_global_rect().get_center()
	var tap=InputEventScreenTouch.new()
	tap.index=0
	tap.position=app.shop_cards[0].get_global_rect().get_center()
	tap.pressed=true
	app._input(tap)
	var motion=InputEventScreenDrag.new()
	motion.index=0
	motion.position=slot
	app._input(motion)
	check(app.drag.get("mode")=="move","card lifted")
	app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(app.drag.is_empty() and app.field_touches.is_empty(),"lost focus clears drag and touches")
	app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	tap.position=slot
	tap.pressed=false
	app._input(tap)
	check(g.gold==budget and g.board[3]==null,"late release cannot spend gold")
	app.ui_touches[4]=true
	app.camera_mouse_drag=true
	app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	app._process(2)
	check(g.remaining==g.rules.prepare,"suspension preserves preparation")
	check(not app.camera_mouse_drag and app.ui_touches.is_empty(),"suspension clears UI and camera pointers")
	app.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	app._process(0.5)
	check(g.remaining==g.rules.prepare-0.5,"preparation resumes without a jump")
	g.buy(0,"bones")
	app.start_battle()
	app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	app._process(2)
	check(g.elapsed==0 and app.world.playback_speed==0,"suspension freezes local combat and animation")
	app.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	app._process(0.1)
	check(g.elapsed>0 and g.elapsed<0.15,"fight resumes at its original speed")
	app.toggle_pause()
	app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	app.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(app.paused and app.world.playback_speed==0,"manual pause survives backgrounding")
	app.queue_free()
	await root.get_node("AudioManager").shutdown()
	print("INPUT ",checks," checks, ",failures," failures")
	quit(int(failures>0))
