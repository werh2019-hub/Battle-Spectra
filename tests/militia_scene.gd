extends SceneTree

const Game = preload("res://match.gd")
const Humans = preload("res://models/human_units.gd")
const Motion = preload("res://models/militia_motion.gd")
var app

func _initialize():
	call_deferred("run")

func check_motion(id):
	var m = app.world.figure(id, Vector2.ZERO)
	assert(m is Motion and m.soldier == ("shield_ranged" in app.game.db[id].skills))
	assert(m.stance == Humans.KITS[id].stance)
	assert((m.muzzle != null) == (app.game.db[id].range > 3))
	assert(m.has_node("Body/Pavise") == (id == "heavy_crossbowman"))
	for part in m.find_children("*", "MeshInstance3D", true, false):
		assert(part.mesh != null, id + " missing " + str(part.name))
	assert(m.has_node("Body/LeftArm/Hand/Shield") == m.soldier)
	var origin = m.transform
	var shin = m.get_node("LeftLeg/Shin")
	var initial = shin.transform
	for frame in 12:m.animate_motion(0.02, 0.02)
	assert(m.walking > 0.9 and not shin.transform.is_equal_approx(initial))
	assert(m.transform == origin)
	for frame in 18:m.animate_motion(0, 0.025)
	var guard = m.weapon.global_transform
	m.play_attack("arrow" if m.bolt else ("magic" if m.muzzle else "slash"))
	m.windup_rate = 0.5
	m.animate_motion(0, 0.08)
	m.animate_motion(0.1, 0.05, false, true)
	assert(is_equal_approx(m.attack_time, 0.04))
	for frame in 14:m.animate_motion(0, 0.02)
	assert(is_equal_approx(m.attack_time, Motion.CONTACT))
	assert(not guard.is_equal_approx(m.weapon.global_transform))
	if m.bolt:
		assert(not m.bolt.visible and m.muzzle.global_position.z > 0.75)
	else:
		assert(m.weapon.global_basis.y.z > 0.72, id + " weapon not facing opponent")
	if m.stance == "axe" or id == "spearman":
		var second = m.weapon.to_local(m.left.hand.global_position)
		assert(second.distance_to(Vector3(0, -0.36, 0)) < 0.02)
	# The crossbow completes its reload at 0.88 s, after melee recovery.
	for frame in (38 if m.bolt else 30):m.animate_motion(0, 0.02)
	assert(m.transform == origin and m.weapon.global_basis.y.distance_to(guard.basis.y) < 0.06, id + " recovery")
	if m.bolt:assert(m.bolt.visible)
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
	var floor_y = INF
	for v in m.weapon.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		floor_y = minf(floor_y, m.weapon.to_global(v).y)
	assert(floor_y > -0.01 and floor_y < 0.065, id + " weapon did not settle on ground")
	var resting = m.head.global_transform
	arena._process(60)
	app.draw_fight()
	assert(m.visible and m.head.global_transform == resting and not m.marker.visible)
	paladin.human_cool.revive = 0
	Game.HumanRules.cast(g, paladin)
	app.draw_fight()
	assert(unit.revived and unit.hp == unit.d.hp * 0.5)
	assert(arena.models[1].cast_time < 0.2)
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

func check_projectile(id):
	var g = Game.new(0, Game.MODE_LAB)
	g.phase = Game.BATTLE
	var shooter = g.spawn(id, 0, Vector2.ZERO)
	var target = g.spawn("ogre", 1, Vector2(0, -9))
	app.game = g
	app.show_fight()
	var arena = app.world
	var m = arena.models[0]
	g.strike(shooter, target)
	app.draw_fight()
	var shot = arena.effects.back()
	arena.playback_speed = 1.0
	arena._process(0.10)
	assert(not shot.launched)
	m.animate_motion(0, 0.18)
	arena._process(0.09)
	assert(shot.launched and shot.from.is_equal_approx(m.muzzle.global_position))
	if id in ["cleric", "healer"]:
		var patient = g.spawn("footman", 0, Vector2(1, 0))
		patient.hp = 1
		shooter.human_cool.heal = 0
		g.elapsed = 20
		Game.HumanRules.cast(g, shooter)
		app.draw_fight()
		assert(patient.hp > 1 and m.cast_time < 0.2 and arena.models[2].cast_time > 1)
	elif id in ["battle_mage", "archmage"]:
		var origin = m.muzzle.global_position
		var kind = "water_ball" if id == "archmage" else "lightning"
		g.ability_visual(kind, shooter, target)
		app.draw_fight()
		assert(m.cast_time < 0.2)
		var spell = arena.ability_fx.bursts.back()
		if kind == "water_ball":
			assert(spell.node.global_position.is_equal_approx(origin))
		else:
			var segment = spell.node.get_child(0)
			assert(segment.to_global(Vector3.DOWN * segment.mesh.height * 0.5).distance_to(origin) < 0.001)
	arena.clear()
	await process_frame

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
	var humans = app.game.rules.units.filter(func(d):return d.faction == 0)
	assert(humans.size() == 15 and humans.size() == Humans.KITS.size())
	for d in humans:
		var id = d.id
		assert(Humans.KITS.has(id))
		assert(app.portrait(id) is ViewportTexture and app.portrait(id) == app.portrait_cache[id])
		check_motion(id)
		await check_corpse(id)
		if d.range > 3:await check_projectile(id)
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
	print("PASS all 15 humans, projectile origins, casts, ground contact, upgrade, portraits, walking, contact, stun, fall, pause, persistence, paladin, cleanup and lab replay")
	quit()
