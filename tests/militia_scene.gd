extends SceneTree

const Game = preload("res://match.gd")
const Motion = preload("res://models/militia_motion.gd")
var app

func _initialize():
	call_deferred("run")

func check_motion(id):
	var m = app.world.figure(id, Vector2.ZERO)
	assert(m is Motion and m.soldier == (id == "footman"))
	assert(m.has_node("Body/LeftArm/Hand/Shield") == m.soldier)
	var origin = m.transform
	var shin = m.get_node("LeftLeg/Shin")
	var initial = shin.transform
	for frame in 12:m.animate_motion(0.02, 0.02)
	assert(m.walking > 0.9 and not shin.transform.is_equal_approx(initial))
	assert(m.transform == origin)
	for frame in 18:m.animate_motion(0, 0.025)
	var guard = m.weapon.global_basis.y
	m.play_attack("slash")
	m.windup_rate = 0.5
	m.animate_motion(0, 0.08)
	m.animate_motion(0.1, 0.05, false, true)
	assert(is_equal_approx(m.attack_time, 0.04))
	for frame in 14:m.animate_motion(0, 0.02)
	assert(is_equal_approx(m.attack_time, Motion.CONTACT))
	assert(guard.y > 0.85 and m.weapon.global_basis.y.z > 0.8)
	for frame in 30:m.animate_motion(0, 0.02)
	assert(m.weapon.global_basis.y.y > 0.85 and m.transform == origin)
	m.queue_free()

func check_corpse(id):
	var g = Game.new(0, Game.MODE_LAB)
	g.phase = Game.BATTLE
	g.elapsed = 20
	var unit = g.spawn(id, 0, Vector2.ZERO)
	var paladin = g.spawn("paladin", 0, Vector2(0, 2))
	var attacker = g.spawn("footman", 1, Vector2(0, -1))
	app.game = g
	app.show_fight()
	var arena = app.world
	var m = arena.models[0]
	g.strike(unit, attacker)
	app.draw_fight()
	m.animate_motion(0, 0.09)
	var pose = m.weapon.global_transform
	g.deal_damage(attacker, unit, 100, "attack")
	app.draw_fight()
	assert(m.visible and m.fallen and m.weapon.global_transform.is_equal_approx(pose))
	assert(not m.marker.visible and not app.hp_bars[0].visible)
	assert(g.target(attacker) == paladin)
	arena.playback_speed = 0
	arena._process(0.5)
	assert(m.death_time == 0)
	arena.playback_speed = 0.75
	arena._process(0.4)
	assert(is_equal_approx(m.death_time, 0.3) and arena.collapse_in_progress())
	for frame in 20:
		arena._process(0.05)
		app.draw_fight()
	assert(not arena.collapse_in_progress() and m.visible and m.head.global_position.y < 0.45)
	var resting = m.head.global_transform
	arena._process(60)
	app.draw_fight()
	assert(m.visible and m.head.global_transform == resting and not m.marker.visible)
	paladin.human_cool.revive = 0
	Game.HumanRules.cast(g, paladin)
	app.draw_fight()
	assert(unit.revived and unit.hp == unit.d.hp * 0.5)
	assert(arena.models.size() == 3 and arena.models[0] == m and not m.fallen)
	assert(app.hp_bars[0].visible and m.marker.visible)
	for frame in 30:m.animate_motion(0, 0.02)
	assert(m.head.global_position.y > 1.4 and m.weapon.position == Vector3.ZERO)
	g.deal_damage(attacker, unit, 100, "attack")
	app.draw_fight()
	arena._process(0.2)
	assert(m.fallen and m.death_time > 0)
	# Resurrection can interrupt the fall, even before the initial pose blend ends.
	g.revive_unit(paladin, unit, 1)
	app.draw_fight()
	assert(not m.fallen and m.death_time == 0 and m.eyes.scale.y == 1)
	g.deal_damage(attacker, unit, 100, "attack")
	app.draw_fight()
	arena.clear()
	await process_frame
	assert(not is_instance_valid(m) and arena.models.is_empty())

func run():
	app = load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	app.world.set_process(false)
	assert(app.world.showcase[0] is Motion and app.world.showcase[0].soldier)
	app.begin(0)
	assert(app.game.buy(3, "farmer"))
	app.draw_board()
	assert(app.game.upgrade(3, "footman"))
	app.draw_board()
	assert(app.world.pieces.get_children().any(func(m):return m is Motion and m.soldier and not m.is_queued_for_deletion()))
	for id in ["farmer", "footman"]:
		assert(app.portrait(id) is ViewportTexture and app.portrait(id) == app.portrait_cache[id])
		check_motion(id)
		await check_corpse(id)
	app.open_lab()
	app.lab_left = "farmer"
	app.lab_right = "footman"
	app.start_lab()
	for tick in 600:
		app._process(0.05)
		app.world._process(0.05)
		if app.page == "lab_result":break
	assert(app.page == "lab_result" and app.world.models[0].fallen)
	assert(app.world.models[0].visible and not app.world.collapse_in_progress())
	app.start_lab()
	assert(app.world.models.size() == 2 and not app.world.models[0].fallen)
	app.queue_free()
	await root.get_node("AudioManager").shutdown()
	print("PASS militia scenes: upgrade, portraits, walking, contact, stun, fall, pause, persistence, paladin, cleanup and lab replay")
	quit()
