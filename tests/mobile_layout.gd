extends SceneTree
# Optionally capture actual rendered frames with BS_SCREENSHOTS pointing at a writable directory.
const Game=preload("res://match.gd")
const SIZES=[Vector2i(1280,720),Vector2i(1920,1080),Vector2i(1792,828),Vector2i(2400,1080)]
var app
var checks=0
var failures=0
var capture=OS.get_environment("BS_SCREENSHOTS")
var visited=0

func _initialize():call_deferred("run")

func verify(ok,description):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL LAYOUT ",root.size," ",description)

func check_screen(tag):
	await process_frame
	await process_frame
	visited+=1
	var controls=[]
	var bounds=app.safe_rect.grow(1.0)
	for node in app.hud.find_children("*","Control",true,false):
		if is_instance_valid(app.overlay) and not app.overlay.is_ancestor_of(node):continue
		if not node.is_visible_in_tree() or node.is_in_group("deployment_cell"):continue
		var scrolling=false
		var ancestor=node.get_parent()
		while ancestor!=app.hud:
			if ancestor is ScrollContainer or ancestor.has_method("magnify"):
				scrolling=true
				break
			ancestor=ancestor.get_parent()
		if scrolling:continue
		if node is Button or node is LineEdit or node is HSlider:
			var rect=node.get_global_rect()
			verify(bounds.encloses(rect),[tag,node.name,rect,bounds])
			for other in controls:
				var intersection=rect.intersection(other.get_global_rect())
				verify(intersection.size.x<1 or intersection.size.y<1,[tag,node.name,other.name,rect,other.get_global_rect()])
			controls.append(node)
	if app.page=="setup" and not is_instance_valid(app.overlay):
		for b in app.cell_buttons:
			var rect=b.get_global_rect()
			verify(bounds.encloses(rect) and not app.hud_blocks_camera(rect.get_center(),app.hud),[tag,b.name,rect])
	if not capture.is_empty() and DisplayServer.get_name()!="headless":
		await create_timer(0.23).timeout
		await RenderingServer.frame_post_draw
		var file=capture.path_join("%dx%d-%s.png" % [root.size.x,root.size.y,tag])
		verify(root.get_texture().get_image().save_png(file)==OK,file)

func run():
	app=load("res://Main.tscn").instantiate()
	app.save_path="user://test-layout.cfg"
	root.add_child(app)
	app.set_process(false)
	for dimensions in SIZES:
		root.size=dimensions
		await process_frame
		app.layout()
		if dimensions==Vector2i(1792,828):
			var view=root.get_visible_rect()
			app.set_safe_rect(view,Rect2(65,0,view.size.x-130,view.size.y-24))
		app.menu()
		await check_screen("home")
		app.play_modes()
		await check_screen("modes")
		app.choose(Game.MODE_DUEL)
		await check_screen("factions")
		app.roster(0)
		var map=app.hud.get_node("TreeMap")
		map.magnify(1.25)
		verify(map.zoom>1.0,"tree zoom")
		map.home()
		verify(is_equal_approx(map.zoom,1.0),"tree reset")
		await check_screen("tree")
		app.unit_sheet("archmage",0)
		await check_screen("unit")
		app.profile()
		await check_screen("profile")
		for index in 5:
			app.options(index)
			await check_screen("settings%d" % index)
		app.about()
		await check_screen("about")
		app.music_credits()
		await check_screen("music")
		app.roster(Game.FactionRules.CREATURES)
		await check_screen("monsters")
		app.begin(2,Game.MODE_SURVIVAL)
		app.game.buy(3,"bones")
		app.game.buy(12,"zombie")
		app.game.buy(13,"ghost")
		app.setup()
		await check_screen("shop")
		app.cell_clicked(3)
		await check_screen("selected")
		app.unit_info("mage",true)
		await check_screen("upgrade")
		app.close_overlay()
		app.switch_prep(2)
		await check_screen("orders")
		app.switch_prep(3)
		await check_screen("automation")
		app.start_battle()
		app._process(0.2)
		await check_screen("fight")
		app.toggle_pause()
		app.inspect_fighter(app.game.actors[0])
		await check_screen("inspector")
		app.open_game_menu()
		await check_screen("menu")
		app.options(0)
		await check_screen("audio-in-battle")
		app.close_overlay()
		app.close_fight_inspector()
		for a in app.game.actors:
			if a.side==1:
				a.split=true
				app.game.deal_damage(app.game.actors[0],a,500)
		app.game.step()
		app.result()
		await check_screen("survival")
		app.show_comparison()
		await check_screen("comparison")
		app.close_overlay()
		app.show_statistics()
		await check_screen("statistics")
		app.close_overlay()
		app.begin(0,Game.MODE_SURVIVAL)
		app.game.wave=10
		app.game.survival.bonus=true
		app.game.buy(0,"farmer")
		app.start_battle()
		await check_screen("bonus")
		app.game.advance(120)
		verify(app.game.phase==Game.RESULT,"bonus finished")
		app.result()
		await check_screen("card")
		app.open_lab()
		await check_screen("laboratory")
		app.start_lab()
		app.game.advance(160)
		app.lab_result()
		await check_screen("results")
		app.menu()
	print("LAYOUT ",visited," screens, ",checks," checks, ",failures," failures")
	app.queue_free()
	await root.get_node("AudioManager").shutdown()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test-layout.cfg"))
	quit(int(failures>0))
