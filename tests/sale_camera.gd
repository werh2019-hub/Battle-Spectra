extends SceneTree

const Game=preload("res://match.gd")

func _initialize():
	call_deferred("run")

func test_economy():
	for mode in [Game.MODE_PVE,Game.MODE_DUEL,Game.MODE_SURVIVAL]:
		var game=Game.new(2,mode)
		game.gold=300
		assert(game.buy(0,"bones") and game.sale_quote(0)==2)
		var base=game.board[0]
		assert(game.sell(0,base,"bones",2) and game.gold==297)
		assert(not game.sell(0,base,"bones",2))
		assert(game.buy(0,"bones") and game.upgrade(0,"mage") and game.sale_quote(0)==12)
		assert(game.upgrade(0,"necromancer") and game.sale_quote(0)==27)
		assert(game.upgrade(0,"lich") and game.sale_quote(0)==65)
		var lich=game.board[0]
		assert(not game.army_limit_available("lich"))
		assert(game.arrange(true))
		var cell=game.board.find(lich)
		assert(game.sale_quote(cell)==65 and lich.goldInvested==130)
		game.start()
		assert(not game.sell(cell,lich,"lich",65))
		game.phase=Game.RESULT
		game.next_round()
		assert(game.sale_quote(cell)==65 and game.sell(cell,lich,"lich",65))
		assert(game.army_limit_available("lich") and game.board[cell]==null)
		assert(not game.undo_preparation())
		game.board[cell]={"id":"necromancer"}
		assert(game.sale_quote(cell)==27)
		game.board[cell]={"id":"elf_scout"}
		assert(game.sale_quote(cell)==-1)
		game.board[cell]={"id":"bones","summoned":true}
		assert(game.sale_quote(cell)==-1)
	var lab=Game.new(2,Game.MODE_LAB)
	lab.board[0]={"id":"bones"}
	assert(lab.sale_quote(0)==-1)

func touch(app,index,position,pressed):
	var event=InputEventScreenTouch.new()
	event.index=index
	event.position=position
	event.pressed=pressed
	app._input(event)

func test_controls(app):
	app.begin(2)
	app.game.gold=100
	assert(app.game.buy(7,"bones"))
	app.draw_board()
	var world=app.world
	var original=world.camera.size
	var field=Vector2(350,240)
	var wheel=InputEventMouseButton.new()
	wheel.pressed=true
	wheel.button_index=MOUSE_BUTTON_WHEEL_UP
	wheel.position=Vector2(990,230)
	app._input(wheel)
	assert(not world.manual_camera)
	wheel.position=field
	app._input(wheel)
	world.smooth_camera(1,false)
	assert(world.camera.size<original)
	var zoom=world.camera.size
	var right=InputEventMouseButton.new()
	right.position=field
	right.button_index=MOUSE_BUTTON_RIGHT
	right.pressed=true
	app._input(right)
	var motion=InputEventMouseMotion.new()
	motion.position=field+Vector2(28,15)
	motion.relative=Vector2(28,15)
	motion.button_mask=MOUSE_BUTTON_MASK_RIGHT
	var initial_center=world.camera_center
	app._input(motion)
	assert(world.camera_center!=initial_center)
	right.pressed=false
	app._input(right)
	app.cell_clicked(7)
	assert(is_equal_approx(world.camera.size,zoom))
	assert(app.cell_buttons[7].get_global_rect().get_center().is_equal_approx(world.camera.unproject_position(world.tiles[7].position)))
	app.confirm_sale(7)
	assert(app.hud_blocks_camera(field,app.hud))
	var gold=app.game.gold
	app.close_sale()
	assert(app.game.gold==gold and app.game.board[7]!=null)
	var start=world.camera_center
	touch(app,0,field,true)
	touch(app,1,field+Vector2(100,0),true)
	var drag=InputEventScreenDrag.new()
	drag.index=1
	drag.position=field+Vector2(155,20)
	app._input(drag)
	touch(app,1,drag.position,false)
	touch(app,0,field,false)
	assert(world.camera_center!=start and world.camera_goal_size<zoom)
	assert(app.selected==7 and app.game.board.count(null)==39 and app.game.gold==gold)
	world.zoom_camera(0.0001,false)
	assert(is_equal_approx(world.camera_goal_size,original*0.25))
	world.zoom_camera(10000.0,false)
	assert(is_equal_approx(world.camera_goal_size,original*1.5))
	app.reset_camera()
	assert(world.camera.size==original and not world.manual_camera)
	app.confirm_sale(7)
	app.sell_overlay.find_children("*","Button",true,false).filter(func(b):return b.text=="Продать")[0].pressed.emit()
	assert(app.game.board[7]==null and app.game.gold==gold+2 and app.selected==-1)
	app.lab_left="high_druid"
	app.lab_right="knight"
	app.open_lab()
	app.start_lab()
	var battle_size=world.camera.size
	wheel.position=field
	app._input(wheel)
	world.smooth_camera(1,true)
	assert(not world.follow_battle and world.camera.size<battle_size)
	var center=world.camera_center
	world.pan_camera(Vector2(100000,100000),true)
	assert(world.camera_center!=center and world.camera_center.x==Game.FIELD_MIN.x and world.camera_center.z==Game.FIELD_MIN.y)
	app.reset_camera()
	assert(world.follow_battle and not world.manual_camera and world.camera.size==battle_size)

func run():
	test_economy()
	var app=load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	test_controls(app)
	print("PASS sale accounting, confirmation, formation, modes, camera projection and touch routing")
	app.queue_free()
	await root.get_node("AudioManager").shutdown()
	quit()
