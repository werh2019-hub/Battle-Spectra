extends SceneTree
var app
func _initialize():call_deferred("run")
func wait_frames(count):
	for i in count:await process_frame
	await RenderingServer.frame_post_draw
func portrait(id):
	var viewport=SubViewport.new()
	viewport.size=Vector2i(256,256)
	viewport.transparent_bg=true
	viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var scene=Node3D.new()
	viewport.add_child(scene)
	var model=app.world.figure(id,Vector2.ZERO)
	model.reparent(scene)
	model.rotation.y=-0.25
	var camera=Camera3D.new()
	scene.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=2.4
	camera.position=Vector3(0,1.3,5)
	camera.look_at(Vector3(0,1.05,0))
	var light=DirectionalLight3D.new()
	scene.add_child(light)
	light.rotation_degrees=Vector3(-45,-35,0)
	light.light_energy=1.1
	var environment=Environment.new()
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color=Color("c3c4e7")
	environment.ambient_light_energy=0.5
	camera.environment=environment
	await wait_frames(5)
	var result=viewport.get_texture().get_image().save_png("res://art3d/"+id+".png")
	assert(result==OK)
	viewport.queue_free()
func shot(name):
	if DisplayServer.get_name()=="headless":return
	await wait_frames(5)
	root.get_texture().get_image().save_png("res://.godot/"+name+".png")
func run():
	app=load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	if OS.get_environment("BS_RENDER_CASTER_PORTRAITS")=="1":
		await portrait("necromancer")
		await portrait("lich")
	app.portrait_cache.clear()
	assert(app.portrait("necromancer")!=null and app.portrait("lich")!=null)
	app.roster(2)
	assert(not app.ability_text("necromancer").contains("Мёртвое тело"))
	assert(app.ability_text("necromancer").contains("Дыхание холода"))
	await shot("faction-tree")
	app.begin(2)
	assert(app.buttons.filter(func(b): return b.text.contains("Некромант")).is_empty())
	assert(app.buttons.filter(func(b): return b.text.contains("Вампир")).size()==1)
	await shot("faction-shop")
	app.game.gold=200
	assert(app.game.buy(3,"bones") and app.game.upgrade(3,"mage") and app.game.upgrade(3,"necromancer"))
	app.game.start()
	for a in app.game.actors:
		if a.side==1:a.hp=5000
	app.show_fight()
	for tick in 130:
		app.game.advance(0.05)
		app.draw_fight()
		await process_frame
	assert(app.game.actors.filter(func(a): return a.side==0 and a.d.id=="bones").size()==2)
	assert(app.world.models.size()==app.game.actors.size())
	await shot("faction-summoning")
	app.unit_sheet("lich",2)
	await shot("faction-lich-card")
	app.queue_free()
	for player in root.get_node("AudioManager").get_children():
		if player is AudioStreamPlayer:player.stop()
	await create_timer(0.3).timeout
	print("FACTION SCENE: portraits, shop, tree, lich card, summon models and VFX OK")
	quit()