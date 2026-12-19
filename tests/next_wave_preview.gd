extends SceneTree
const Game=preload("res://match.gd")

func _initialize():call_deferred("run")

func run():
	var app=load("res://Main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	app.begin(0,Game.MODE_SURVIVAL)
	var g=app.game
	var run_state=g.survival
	assert(g.wave==1 and run_state.encounter_preview(g).counts.slime==g.opposition().size())
	var prep_time=g.remaining
	app.toggle_wave_preview()
	assert(app.page=="setup" and g.remaining==prep_time)
	app._process(0.5)
	assert(is_equal_approx(g.remaining,prep_time-0.5))
	assert(app.wave_panel.get_node("EnemyStats").text.contains("HP"))
	assert(app.wave_panel.get_node("EnemyAbilities").text.contains("Деление"))
	app.toggle_wave_preview()
	assert(not app.wave_panel.visible)
	for wave in range(1,21):
		g.wave=wave
		var expected={}
		for id in g.opposition():expected[id]=expected.get(id,0)+1
		assert(run_state.encounter_preview(g).counts==expected)
	g.wave=4
	g.phase=Game.RESULT
	g.won=true
	app.survival_result()
	assert(run_state.encounter_preview(g,true).counts.has("cub"))
	assert(app.wave_panel.get_node("WaveEnemy").item_count==2)
	assert(app.wave_panel.get_node("EnemyStats").text.contains("Мана"))
	assert(app.wave_panel.get_node("EnemyAbilities").text.contains("перезарядка"))
	app.wave_panel.get_node("WaveEnemy").item_selected.emit(1)
	assert(not app.wave_panel.get_node("EnemyStats").text.contains("Мана"))
	g.won=false
	assert(run_state.encounter_preview(g,true).wave==4 and run_state.encounter_preview(g,true).repeat)
	g.wave=10
	g.won=true
	var next=run_state.encounter_preview(g,true)
	assert(next.bonus and next.wave==10 and next.counts.troll==-1)
	app.survival_result()
	assert(app.wave_panel.get_node("EnemyAbilities").text.contains("Регенерация"))
	g.next_round()
	assert(run_state.bonus and run_state.encounter_preview(g).counts.troll==-1)
	run_state.bonus_done=true
	g.phase=Game.RESULT
	next=run_state.encounter_preview(g,true)
	assert(next.wave==11 and not next.bonus and next.location==run_state.location(11).name)
	app.survival_result()
	assert(app.wave_panel.get_node("EnemyAbilities").text.contains("Притягивает"))
	g.next_round()
	assert(g.wave==11 and not run_state.bonus)
	g.wave=20
	g.phase=Game.RESULT
	run_state.cleared=true
	app.survival_result()
	assert(app.wave_panel==null and run_state.encounter_preview(g,true).is_empty())
	run_state.cleared=false
	run_state.lives=0
	app.survival_result()
	assert(app.wave_panel==null)
	app.queue_free()
	await root.get_node("AudioManager").shutdown()
	print("PASS wave cards, counts, skills, mana, retry, locations, bonus, endings and live preparation clock")
	quit()
