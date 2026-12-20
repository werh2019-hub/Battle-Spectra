extends SceneTree

const Game = preload("res://match.gd")
const Scout = preload("res://models/elf_scout.gd")

func _initialize():
	call_deferred("run")

func run():
	var app = load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	var arena = app.world
	arena.set_process(false)
	var game = Game.new(3, Game.MODE_LAB)
	game.phase = Game.BATTLE
	app.game = game
	var actor = game.spawn("elf_scout", 0, Vector2.ZERO)
	var enemy = game.spawn("ogre", 1, Vector2(0, -8))
	var paladin = game.spawn("paladin", 0, Vector2(2, 0))
	app.show_fight()
	var scout = arena.models[0]
	assert(scout is Scout and app.portrait("elf_scout") is ViewportTexture)
	for id in actor.d.next:
		var upgraded = arena.figure(id, Vector2.ZERO)
		assert(upgraded.get_meta("unit_id")==id and upgraded.get_node("Body/Head").mesh!=scout.head.mesh)
		upgraded.queue_free()
	var leg = scout.get_node("LeftLeg")
	var rest = leg.transform
	for frame in 10:scout.animate_motion(0.026, 0.02)
	assert(leg.transform != rest)
	game.strike(actor, enemy)
	app.draw_fight()
	scout.attack_time = 0.0
	scout.animate_motion(0, 0.15)
	assert(scout.arrow.visible and scout.arrow.position.z < -0.55)
	assert(scout.right.hand.global_position.distance_to(scout.arrow.global_position) < 0.02)
	scout.animate_motion(0, 0.1, false, true)
	assert(is_equal_approx(scout.attack_time, 0.15))
	scout.animate_motion(0, 0.031)
	arena.playback_speed = 1.0
	arena._process(0.181)
	assert(not scout.arrow.visible and arena.effects.back().from.is_equal_approx(scout.muzzle.global_position))
	scout.animate_motion(0, 0.6)
	assert(scout.arrow.visible)
	game.deal_damage(enemy, actor, 100)
	app.draw_fight()
	arena._process(1.0)
	assert(scout.visible and scout.fallen and not scout.marker.visible and not scout.arrow.visible)
	var floor_y = INF
	for vertex in scout.weapon.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		floor_y = minf(floor_y, scout.weapon.to_global(vertex).y)
	assert(floor_y >= 0.0 and floor_y < 0.04)
	var fallen_pose = scout.head.global_transform
	arena._process(10)
	assert(scout.head.global_transform == fallen_pose)
	game.revive_unit(paladin, actor, 3)
	app.draw_fight()
	assert(scout.marker.visible and scout.arrow.visible and not scout.fallen)
	assert(scout.weapon.transform.is_equal_approx(Transform3D.IDENTITY))
	app.queue_free()
	await root.get_node("AudioManager").shutdown()
	print("PASS scout only, portrait, stride, bow, projectile, stun, fall and revival")
	quit()
