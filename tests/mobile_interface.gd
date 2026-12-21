extends SceneTree
const Game=preload("res://match.gd")
const Journal=preload("res://ui/journal.gd")
const Card=preload("res://ui/bonus_card.gd")
const PATH="user://test-mobile-interface.cfg"
var app
var failures=0
var checks=0

func _initialize():call_deferred("run")

func verify(condition,reason):
	checks+=1
	if not condition:
		printerr("FAIL UI: ",reason)
		failures+=1

func click(title):
	var matches=app.buttons.filter(func(b):return is_instance_valid(b) and b.is_visible_in_tree() and b.text==title and not b.disabled)
	verify(matches.size()>0,title)
	if matches:matches[-1].pressed.emit()

func touch(id,point,pressed):
	var e=InputEventScreenTouch.new()
	e.index=id
	e.position=point
	e.pressed=pressed
	app._input(e)

func motion(id,point):
	var e=InputEventScreenDrag.new()
	e.index=id
	e.position=point
	app._input(e)

func slide(start,end):
	touch(0,start,true)
	motion(0,end)
	touch(0,end,false)

func center(i):
	return app.cell_buttons[i].get_global_rect().get_center()

func mouse(point,down):
	var e=InputEventMouseButton.new()
	e.position=point
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	root.push_input(e,true)

func mouse_shop():
	app.begin(2)
	await process_frame
	await process_frame
	var origin=app.shop_cards[0].get_global_rect().get_center()
	var target=center(4)
	var money=app.game.gold
	mouse(origin,true)
	var e=InputEventMouseMotion.new()
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	e.position=target
	e.relative=target-origin
	root.push_input(e,true)
	mouse(target,false)
	verify(app.game.gold==money-5 and app.game.board[4]!=null and app.selected==4,"mouse drag handled once")
	if app.game.board[4]:
		app.unit_info("mage",true)
		verify(app.hud_blocks_camera(target,app.hud),"upgrade modal captures board")
		app.close_overlay()
		app.switch_prep(0)
		await process_frame
		await process_frame
		mouse(origin,true)
		mouse(origin,false)
		verify(app.item=="bones" and not app.placing and app.game.gold==money-5,"mouse tap previews purchase")
		app.arm_purchase()
		mouse(target,true)
		mouse(target,false)
		verify(app.game.gold==money-5,"invalid mouse click is free")

func lab_controls():
	app.open_lab()
	for i in 2:
		var panel=app.hud.find_child("LabUnits%d" % i,true,false)
		var search=app.hud.get_node("LabSearch%d" % i)
		var units=panel.get_children().filter(func(b):return b is Button)
		verify(units.size()>40 and units.all(func(b):return b.visible) and not panel.get_child(-1).visible,"empty search shows all units")
		search.text_changed.emit(" ДРАКОН ")
		verify(units.any(func(b):return b.visible and b.get_meta("unit_id")=="dragon") and not units[0].visible,"search by name")
		search.text_changed.emit("###")
		verify(panel.get_child(-1).visible,"no results")
		search.text_changed.emit("")
		verify(units.all(func(b):return b.visible),"clearing search restores list")
		app.hud.get_node("LabRole%d" % i).item_selected.emit(4)
		verify(units.any(func(b):return b.visible) and units.all(func(b):return not b.visible or app.game.db[b.get_meta("unit_id")].get("boss",false)),"filter by boss")
		app.hud.get_node("LabRole%d" % i).item_selected.emit(0)
	app.lab_left="lich"
	app.lab_right="dragon"
	app.lab_count=[40,40]
	app.lab_picker()
	verify(app.lab_count==[1,1],"unique and boss limits")
	app.menu()

func economy():
	app.begin(2)
	await process_frame
	await process_frame
	var g=app.game
	var money=g.gold
	var start=app.shop_cards[0].get_global_rect().get_center()
	slide(start,Vector2(15,248))
	verify(g.gold==money and g.board.count(null)==40,"canceled drag")
	slide(start,center(0))
	verify(g.gold==money-5 and g.board[0]!=null,"drop on free cell")
	if not g.board[0]:return
	app.switch_prep(0)
	await process_frame
	await process_frame
	start=app.shop_cards[0].get_global_rect().get_center()
	slide(start,center(0))
	verify(g.gold==money-5,"occupied drop")
	slide(start,start-Vector2(125,0))
	verify(g.gold==money-5 and app.item=="","horizontal scroll")
	app.pick("zombie")
	verify(not app.placing and g.gold==money-5,"viewing spends nothing")
	app.arm_purchase()
	app.cell_clicked(1)
	verify(g.gold==money-25,"tap purchase")
	var bones=g.board[0]
	var zombie=g.board[1]
	g.set_target_priority(0,"strongest")
	g.set_movement_tactic(1,"hold")
	slide(center(0),center(1))
	verify(is_same(g.board[0],zombie) and is_same(g.board[1],bones),"swap identity")
	slide(center(0),center(6))
	verify(g.board[0]==null and g.board[6].movementTactic=="hold","move with orders")
	touch(0,center(1),true)
	touch(1,center(3),true)
	motion(1,center(4))
	touch(1,center(4),false)
	touch(0,center(2),false)
	verify(is_same(g.board[1],bones) and g.board[2]==null,"camera cancels drag")
	app.reset_camera()
	app.select_slot(1)
	app.unit_info("mage",true)
	click("Улучшить · 20 зол.")
	verify(g.board[1].id=="mage" and g.board[1].goldInvested==25,"upgrade on board")
	app.switch_prep(2)
	app.hud.get_node("OrderScope").entries[2].pressed.emit()
	app.hud.get_node("MovementTactic").entries[4].pressed.emit()
	click("Применить")
	verify(bones.targetPriority=="strongest" and bones.movementTactic=="kite" and zombie.movementTactic=="hold","scope and compatibility")
	app.switch_prep(3)
	click("Отменить действие")
	click("Авторасстановка")
	click("Автоприказы")
	verify(g.gold==money-45,"automation does not spend")
	app.select_slot(g.board.find(bones))
	app.confirm_sale(app.selected)
	var button=app.sell_overlay.find_children("*","Button",true,false).filter(func(b):return b.text=="Продать")[0]
	button.pressed.emit()
	button.pressed.emit()
	verify(g.gold==money-45+12 and g.board.count(null)==39,"double confirmation")
	app.fold_prep()
	verify(app.folded and not app.hud.has_node("Shop"),"collapse")
	app.fold_prep()

func battle():
	for mode in [Game.MODE_DUEL,Game.MODE_PVE,Game.MODE_SURVIVAL,Game.MODE_LAB]:
		if mode==Game.MODE_LAB:
			app.lab_left="high_druid"
			app.lab_right="knight"
			app.lab_count=[3,4]
			app.open_lab()
			app.start_lab()
			verify(app.game.actors.size()==7,"lab groups")
		else:
			app.begin(3,mode)
			app.game.gold=500
			app.game.buy(2,"elf_druid")
			app.game.upgrade(2,"high_druid")
			app.start_battle()
		var g=app.game
		var a=g.actors[0]
		app._process(0.3)
		app.inspect_fighter(a)
		for tab in 3:app.inspect_tab(tab)
		app.inspect_fighter(g.actors[-1])
		verify(app.inspected_actor.side==1,"inspect opposition")
		app.open_game_menu()
		verify(app.overlay.z_index>app.fight_inspector.z_index and app.world.playback_speed==0,"menu above inspector")
		app.close_overlay()
		app.close_fight_inspector()
		a.mana=44.3
		a.elf_cool.ent=4.0
		var before=[g.elapsed,g.accumulator,a.pos,a.mana,a.elf_cool.ent,g.actors.size(),g.gold]
		app.toggle_pause()
		app._process(6)
		var old_pos=app.world.camera_center
		app.world.pan_camera(Vector2(30,15),true)
		app._process(2.0)
		verify(old_pos!=app.world.camera_center and app.world.playback_speed==0,"camera while paused")
		app.open_game_menu()
		click("Настройки")
		app.options(2)
		app.leave_settings()
		click("Продолжить")
		verify(app.paused and app.world.ability_fx.speed==0,"menu preserves paused state")
		app.toggle_pause()
		app.open_game_menu()
		app._process(3.1)
		click("Покинуть сражение")
		click("Отмена")
		verify(not app.paused and app.world.playback_speed>0,"cancel exit")
		for i in 4:app.change_speed()
		verify(before==[g.elapsed,g.accumulator,a.pos,a.mana,a.elf_cool.ent,g.actors.size(),g.gold],"pause and speed preserve state")
		app._process(0.1)
		verify(g.elapsed-before[0]<0.15 and g.elapsed>before[0],"no catchup")
		app.inspect_fighter(a)
		a.hp=0
		app.draw_fight()
		verify(app.inspected_actor==null,"dead inspector closes")
		if mode==Game.MODE_LAB:
			app.start_lab()
			verify(app.game.actors.size()==7,"lab repeat")
			var matches=Journal.read(app.settings,"matches",0)
			app.game.advance(100)
			app.lab_result()
			verify(Journal.read(app.settings,"matches",0)==matches,"no lab profile progress")
		app.menu()

func consistency():
	var expected=[]
	for rate in app.SPEEDS:
		var g=Game.new(3,Game.MODE_DUEL,2,572,1)
		g.board[0]={"id":"nature_lord"}
		g.board[8]={"id":"elf_leader"}
		g.start()
		for i in 5000:
			g.advance(0.1*rate)
			if g.phase==Game.RESULT:break
		var state=[g.elapsed,g.gold,g.reward,g.won,g.combat_totals,g.actors.size()]
		verify(g.phase==Game.RESULT and (expected.is_empty() or state==expected),"fixed-step outcome at "+str(rate))
		expected=state

func history():
	var initial=app.crystals
	app.begin(0)
	var g=app.game
	g.round_no=int(g.rules.rounds)+1
	g.buy(0,"farmer")
	g.start()
	for a in g.actors:
		if a.side==1:a.hp=0
	g.step()
	app.result()
	app.result()
	verify(app.crystals==initial+g.reward and app.crystals>initial and Journal.history(app.settings).size()==1,"final paid once")
	app.show_statistics()
	app.show_statistics(true,"heal")
	app.close_overlay()
	var saved=app.settings.get_value("journal","matches")
	app.begin(0,Game.MODE_SURVIVAL)
	g=app.game
	g.start()
	g.step()
	app.result()
	verify(g.survival.lives==4 and Journal.history(app.settings).size()==1,"round not a match")
	app.proceed()
	verify(g.wave==1,"retry")
	g.wave=10
	g.survival.bonus=true
	g.buy(0,"farmer")
	g.start()
	var a=g.actors[0]
	for b in g.actors:
		if b.side==1:g.deal_damage(a,b,10000)
	g.advance(0.25)
	g.deal_damage(g.actors[-1],a,10000)
	g.step()
	verify(g.phase==Game.RESULT and g.cleared_groups==1,"bonus group")
	app.result()
	var snap=g.result_snapshot
	verify(snap.kills>0 and snap.coins>0 and snap.records.size()==3,"bonus records")
	verify(g.survival.lives==4 and Journal.read(app.settings,"matches",0)==saved,"bonus economy")
	var path="user://test-bonus.png"
	verify(app.card_image!=null and app.card_image.save_png(path)==OK,"export")
	verify(Image.load_from_file(path).get_size()==Card.SIZE,"valid PNG")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	app.proceed()
	verify(g.wave==11 and not g.survival.bonus and snap.units.size()>1,"snapshot survives reset")
	for i in 22:
		g=Game.new(2,Game.MODE_SURVIVAL)
		g.survival.lives=1
		g.start()
		g.step()
		app.game=g
		Journal.settle(app)
	verify(Journal.history(app.settings).size()==20 and Journal.read(app.settings,"matches",0)==23,"bounded history")
	app.menu()
	app.profile(true)
	app.profile()
	app.hud.get_node("Nickname").text="Командир"
	click("Сохранить имя")
	app.options(1)
	app.hud.get_node("Setting_graphics").choose(0)
	app.hud.get_node("Setting_shadows").choose(0)
	verify(not app.world.sun.shadow_enabled and root.msaa_3d==Viewport.MSAA_DISABLED,"render preferences")
	app.options(2)
	app.hud.get_node("Setting_speed").choose(3)
	app.options(3)
	app.hud.get_node("Setting_mana").choose(0)
	app.options(4)
	var previous=app.crystals
	var reloaded=load("res://Main.tscn").instantiate()
	reloaded.save_path=PATH
	root.add_child(reloaded)
	verify(reloaded.preferences.speed==3 and not reloaded.preferences.mana and reloaded.crystals==previous and reloaded.nickname=="Командир","reload")
	reloaded.queue_free()
	app.ask_restore(4)
	click("Сбросить")
	verify(app.preferences.speed==1 and app.preferences.mana and app.crystals==previous and Journal.history(app.settings).size()==20,"safe reset")
	app.menu()

func run():
	root.get_node("AudioManager").settings_path="res://.godot/test-mobile-audio.cfg"
	var legacy=ConfigFile.new()
	legacy.set_value("profile","name","Легион")
	legacy.set_value("profile","crystals",37)
	legacy.save(PATH)
	app=load("res://Main.tscn").instantiate()
	app.save_path=PATH
	root.add_child(app)
	app.set_process(false)
	verify(app.nickname=="Легион" and app.crystals==37 and app.preferences.speed==1,"legacy profile")
	await mouse_shop()
	await economy()
	lab_controls()
	battle()
	consistency()
	history()
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	await root.get_node("AudioManager").shutdown()
	print("MOBILE INTERFACE ",checks," checks, ",failures," failures")
	quit(int(failures!=0))
