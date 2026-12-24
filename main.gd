extends "res://ui/interface.gd"
const Preparation=preload("res://ui/preparation.gd")
var prep_tab=0
var folded=false
var placing=false
var drag={}
var shop_cards=[]
var overlay
var sensitivity=1.0
const Navigation=preload("res://ui/navigation.gd")
var from_mode=""
const Game = preload("res://match.gd")
const Arena = preload("res://arena.gd")
const FactionRules=preload("res://faction_rules.gd")
const Emblem=preload("res://faction_emblem.gd")
const Catalogue=preload("res://ui/catalogue.gd")
const FACTIONS=["Люди","Орки","Нежить","Эльфы"]
const SKILLS = {
	"rage":"Боевая ярость  ·  +1 к урону, −1 HP/с на 3 с",
	"plague":"Чума  ·  0,7 урона/с в радиусе 3 м",
	"spirit":"Бестелесность  ·  уклонение 50%",
	"possess":"Завладение телом  ·  контроль на 3 с",
	"scream":"Крик банши  ·  страх и −50% к защите",
	"curse":"Магия проклятых  ·  −1 к защите на 5 с"
}
var world = Arena.new()
var game = Game.new()
var settings = ConfigFile.new()
var nickname = "Командир"
var crystals = 0
const Results=preload("res://ui/results.gd")
const Journal=preload("res://ui/journal.gd")
var card_image
var export_status
const Combat=preload("res://ui/combat.gd")
const SPEEDS=[0.5,0.75,1.0,2.0]
const DEFAULTS={"health":true,"mana":true,"damage":true,"graphics":1,"effects":1,"shadows":true,"sensitivity":1.0,"speed":1}
var preferences=DEFAULTS.duplicate()
var local_controls=true
var paused=false
var suspended=false
var battle_rate=0.75
var pause_button
var speed_button
var bars_button
var alive_label
var bounty_label
var bonus_label
var summary_panel
var inspect_index=0
var last_log_time=-1.0
var last_event_count=-1
var inspect_tabs=[]
var actor_side
var last_info=-1.0
var pace=1
var wave_bar
var survival_status
var timer_label
var hint
var selected = -1
var item = ""
var hp_bars = []
var inspected_actor
var fight_inspector
var fight_inspector_text
var fight_inspector_description=""
var combat_popups=[]
var combat_summary
var combat_log
var gold_label
var portrait_cache={}
var page = ""
var bot_selected_side=-1
var bot_difficulty=0
var wave_panel
var wave_details=[]
var lab_active=false
var lab_saved_game
var lab_left="bones"
var lab_right="boar"
const Lab=preload("res://ui/laboratory.gd")
var lab_priority=["nearest","nearest"]
var lab_count=[1,1]
var lab_search=["",""]
var lab_roles=[0,0]
var lab_filters=[0,0]
var order_scope="one"
var order_field="targetPriority"
var order_value=""
var lab_movement=["direct","direct"]
var cell_buttons: Array[Button] = []
var projected_camera: Transform3D
var projected_size := 0.0
var sell_overlay: Control
var camera_mouse_drag := false
var field_touches: Dictionary = {}
var gesture_consumed := false
var touch_start: Vector2
var ui_touches: Dictionary = {}


var save_path = "user://profile.cfg"

func profile_integer(key,fallback):
	var value=settings.get_value("profile",key,fallback)
	if value is int:return value
	if value is String and value.is_valid_int():return value.to_int()
	if value is float and is_finite(value):return int(value)
	return fallback

func _ready():
	get_tree().auto_accept_quit=false
	get_window().close_requested.connect(leave)
	add_child(world)
	var layer = CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	init_layout()
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://")) and OS.has_feature("editor"):
		save_path = "res://.local-profile.cfg"
	settings.load(save_path)
	var saved_name=settings.get_value("profile","name",nickname)
	if saved_name is String and not saved_name.strip_edges().is_empty():
		nickname=saved_name.strip_edges().left(18)
	crystals=maxi(0,profile_integer("crystals",0))
	pace=clampi(profile_integer("pace",1),1,2) if profile_integer("pace_revision",0)==3 else 1
	preferences.speed=pace
	for key in DEFAULTS:
		var value=settings.get_value("interface",key,preferences[key])
		if value is float and not is_finite(value):continue
		if typeof(value)==typeof(DEFAULTS[key]):preferences[key]=value
	preferences.speed=clampi(preferences.speed,0,3)
	preferences.graphics=clampi(preferences.graphics,0,2)
	preferences.effects=clampi(preferences.effects,0,2)
	preferences.sensitivity=clampf(preferences.sensitivity,0.5,2.0)
	bot_difficulty=clampi(profile_integer("bot_difficulty",0),0,3)
	Preferences.apply(self)
	menu()

func save():
	for key in DEFAULTS:settings.set_value("interface",key,preferences[key])
	settings.set_value("profile","name",nickname)
	settings.set_value("profile","crystals",crystals)
	settings.set_value("profile","pace",pace)
	settings.set_value("profile","pace_revision",3)
	settings.set_value("profile","bot_difficulty",bot_difficulty)
	if settings.save(save_path) != OK:
		push_warning("Не удалось сохранить профиль")

func reset(screen):
	# Detach cached viewports only after the old screen stops referencing them.
	if portrait_cache.size()>25:
		portrait_cache.clear()
		for child in get_children():
			if child is SubViewport and child.name.begins_with("Portrait_"):child.queue_free()
	var music_context={"final":game.final_round(),"won":game.won,"boss":false}
	if screen=="fight":
		music_context.boss=game.actors.any(func(a):return a.side==1 and a.hp>0 and a.d.get("boss",false))
	get_node("/root/AudioManager").set_screen(screen,music_context)
	if page != screen:
		camera_mouse_drag = false
		gesture_consumed = true
	page = screen
	world.visible=screen in ["menu","setup","fight","lab_picker"]
	world.set_process(world.visible)
	card_image=null
	export_status=null
	if screen in ["result","lab_result"]:
		world.playback_speed=0
		world.ability_fx.speed=0
	elif screen!="fight":
		world.playback_speed=1
	overlay=null
	drag.clear()
	shop_cards.clear()
	cell_buttons.clear()
	sell_overlay = null
	for child in hud.get_children():
		hud.remove_child(child)
		child.queue_free()
	buttons.clear()
	wave_panel=null
	wave_details.clear()
	hp_bars.clear()
	inspected_actor=null
	fight_inspector=null
	fight_inspector_text=null
	combat_popups.clear()
	combat_summary=null
	combat_log=null
	gold_label=null
	hint = null
	timer_label = null

func unit_portrait(id):
	var view=SubViewport.new()
	view.size=Vector2i(224,224)
	view.name="Portrait_"+id
	view.transparent_bg=true
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(view)
	var model=world.unit_figure(game.db[id],Vector2.ZERO)
	model.reparent(view,false)
	model.rotation.y=-0.35
	var bounds=world.figure_bounds(model)
	var center=bounds.get_center()
	var camera=Camera3D.new()
	view.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=maxf(2.55,maxf(bounds.size.x,bounds.size.y)*1.25)
	camera.position=center+Vector3(0,bounds.size.y*0.12,maxf(5,bounds.size.length()))
	camera.look_at(center)
	var light=DirectionalLight3D.new()
	view.add_child(light)
	light.rotation_degrees=Vector3(-42,-32,0)
	var env=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("dfd9f4")
	env.ambient_light_energy=0.6
	camera.environment=env
	return view.get_texture()

func portrait(id):
	if portrait_cache.has(id):
		return portrait_cache[id]
	portrait_cache[id]=unit_portrait(id)
	return portrait_cache[id]

func menu():
	if lab_active:
		game=lab_saved_game
		lab_active=false
		paused=false
		world.playback_speed=combat_speed()
	reset("menu")
	world.playback_speed=1.0
	from_mode=""
	Navigation.home(self)

func emblem(side,x,y,w,h):
	var mark=Emblem.new()
	mark.faction=side
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return place(mark,x,y,w,h)

const Profile=preload("res://ui/profile.gd")
const Preferences=preload("res://ui/preferences.gd")

func profile(history=false):
	Profile.show(self,history)

func play_modes():
	reset("dialog")
	Navigation.modes(self)

func discord():
	if game.rules.discord.begins_with("https://"):
		OS.shell_open(game.rules.discord)
	else:
		dialog("Discord")
		caption("Ссылка на Discord ещё не добавлена.",270,220,736,100,24,DIM,1)

func leave():
	var audio=get_node("/root/AudioManager")
	if audio.shutting_down:return
	save()
	await audio.shutdown()
	get_tree().quit()

func dialog(title):
	reset("dialog")
	title_bar(title,menu)
	blocking(230,116,820,534)
	if title=="Музыка и лицензии":button("Об игре",266,564,225,58,about)

func choose(match_mode=Game.MODE_PVE):
	reset("dialog")
	Navigation.factions(self,match_mode)

func tree_span(id):
	var children = game.db[id].next
	if children.is_empty():
		return 204.0
	var total = 0.0
	for child in children:
		total += tree_span(child)
	return total

func tree_depth(id):
	var depth = 1
	for child in game.db[id].next:
		depth = maxi(depth,1+tree_depth(child))
	return depth

func tree_arrow(canvas,from,to):
	var middle_y = (from.y+to.y)*0.5
	var line = Line2D.new()
	line.width = 3.0
	line.default_color = Color("6798ae")
	line.points = PackedVector2Array([from,Vector2(from.x,middle_y),Vector2(to.x,middle_y),to])
	line.antialiased = true
	canvas.add_child(line)
	var arrow = Polygon2D.new()
	arrow.polygon = PackedVector2Array([to, to+Vector2(-7,-11),to+Vector2(7,-11)])
	arrow.color = Color("6798ae")
	canvas.add_child(arrow)

func roster(side):
	Catalogue.draw(self,side)

func combat_speed():
	return battle_rate if page=="fight" else SPEEDS[preferences.speed]

func speed_name(value):
	return str(value).trim_suffix(".0").replace(".",",")+"×"

func sync_playback():
	if page!="fight":return
	var stopped=local_controls and (suspended or paused or is_instance_valid(overlay))
	world.playback_speed=0.0 if stopped else battle_rate
	world.ability_fx.speed=world.playback_speed

func toggle_pause():
	if not local_controls or page!="fight" or is_instance_valid(overlay):return
	paused=not paused
	pause_button.text="Далее" if paused else "Пауза"
	glyph(pause_button,"play" if paused else "pause")
	sync_playback()
	Combat.status(self)
	Combat.refresh(self)

func change_speed():
	if not local_controls or page!="fight" or is_instance_valid(overlay):return
	battle_rate=SPEEDS[(SPEEDS.find(battle_rate)+1)%SPEEDS.size()]
	speed_button.text=speed_name(battle_rate)
	sync_playback()

func toggle_health():
	preferences.health=not preferences.health
	bars_button.theme_type_variation="Selected" if preferences.health else "Quiet"
	save()
	draw_fight(false)

func toggle_summary():
	summary_panel.visible=not summary_panel.visible
	if summary_panel.visible:update_combat_display()

func options(section=0):
	Preferences.show(self,section)

func leave_settings():
	if page in ["setup","fight"]:
		close_overlay()
		open_game_menu()
	else:menu()

func ask_restore(section):
	var shade=modal("07111be0",6)
	var at=hud.get_child_count()
	blocking(309,193,662,330)
	caption("Восстановить настройки?",336,224,609,61,30,TEXT,1,serif)
	paragraph("Вернутся стандартные настройки игры и звука. Профиль, кристаллы, история и рекорды сохранятся.",356,295,568,102,19,DIM,1)
	button("Отмена",347,421,276,63,dispose.bind(shade))
	button("Сбросить",655,421,276,63,func():
		dispose(shade)
		restore_defaults()
		options(section)
	,true)
	attach_since(shade,at)

func restore_defaults():
	preferences=DEFAULTS.duplicate()
	var audio=get_node("/root/AudioManager")
	for key in audio.DEFAULT_VOLUMES:audio.set_volume(key,audio.DEFAULT_VOLUMES[key])
	Preferences.apply(self)
	save()

func audio_slider(title, key, y):
	var audio = get_node("/root/AudioManager")
	caption(title,379,y,590,36,20)
	var value_label = caption("%d%%" % roundi(audio.volumes[key]*100),1081,y,103,36,21,MINT,2)
	var slider = HSlider.new()
	slider.name = "Volume_" + key
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.value = roundi(audio.volumes[key]*100)
	slider.value_changed.connect(func(value):
		audio.set_volume(key,value/100.0)
		value_label.text = "%d%%" % roundi(value))
	place(slider,379,y+43,805,52)

func about():
	dialog("Battle Spectra")
	paragraph("Собери армию и назначь приказы перед автобоем.\n\nВ PvE победа открывает новую волну, а после поражения соперник остаётся прежним. После %d раундов тебя ждёт финал против армии ИИ. За победу в финале ты получишь кристаллы.\n\nВ дуэли исход решает финал. В выживании береги жизни и пройди все волны." % game.rules.rounds,267,138,746,264,19,TEXT)
	caption("Тестовая версия     /     Godot Engine",267,416,741,36,18,DIM)
	button("Музыка: авторы и лицензии",267,478,740,48,music_credits,false,20)
	button("Лицензия Godot",535,564,242,58,OS.shell_open.bind("https://godotengine.org/license/"),false,18)
	if game.rules.discord.begins_with("https://"):
		button("Discord",797,564,210,58,OS.shell_open.bind(game.rules.discord))
	else:
		caption("Discord пока закрыт",790,564,230,58,17,DIM,1)

func music_credits():
	dialog("Музыка и лицензии")
	var credits = scroll_text(get_node("/root/AudioManager").credits_text(),267,169,740,350)
	credits.add_theme_font_size_override("normal_font_size",18)



func begin(side,match_mode=Game.MODE_PVE):
	if not FactionRules.allowed(side):return
	game = Game.new(side,match_mode,bot_selected_side,0,bot_difficulty)
	setup()

func show_bot_army():
	if page!="setup" or not game.bot or is_instance_valid(overlay):return
	overlay=modal("080e18b9")
	var at=hud.get_child_count()
	blocking(226,84,828,570)
	caption("Армия бота · "+FACTIONS[game.bot_faction],264,97,750,62,32,TEXT,1,serif)
	caption("Раунд %d / %d   ·   Золото %d" % [game.round_no,game.rules.rounds+1,game.bot.gold],266,158,740,42,21,DIM,1)
	var counts={}
	for slot in game.bot.board:
		if slot!=null:counts[slot.id]=counts.get(slot.id,0)+1
	var lines=PackedStringArray()
	for id in counts:lines.append("%s × %d" % [game.db[id].name,counts[id]])
	scroll_text("\n".join(lines),279,218,718,303)
	button("К расстановке",266,564,740,58,close_overlay,true,22)
	attach_since(overlay,at)

func setup():
	prep_tab=0
	placing=false
	folded=false
	order_scope="one"
	order_value=""
	selected = -1
	item = ""
	draw_board()

func draw_board(note=""):
	var keep_camera = page=="setup" and world.manual_camera
	reset("setup")
	world.deploy(game,selected,keep_camera)
	for i in game.board.size():
		var b=Button.new()
		b.flat=true
		b.focus_mode=Control.FOCUS_NONE
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		b.add_theme_stylebox_override("hover",style("8ce6db26",MINT,3))
		b.add_theme_stylebox_override("pressed",style("8ce6db55",MINT,3))
		b.pressed.connect(cell_clicked.bind(i))
		b.add_to_group("deployment_cell")
		cell_buttons.append(place(b,0,0,0,0))
	project_cells()
	Preparation.draw(self,note)
	highlight_cells(placing)
	update_clock()

func switch_prep(index):
	item=""
	placing=false
	folded=false
	prep_tab=index
	draw_board()

func fold_prep():
	folded=not folded
	draw_board()

func role(d):
	var r=Game.FormationRules.role(d)
	if d.get("boss",false):return "Босс"
	if r.aura:return "Поддержка"
	if d.has("summonPool") or "summon_ent" in d.skills:return "Призыватель"
	if "blessing" in d.skills or "great_blessing" in d.skills:return "Лекарь"
	if r.flank:return "Фланг"
	if d.get("magic",false):return "Маг"
	return "Стрелок" if d.range>3 else "Ближний бой"

func brief(d):
	var stats="HP %s   Урон %s   Защита %s\n%s атак/с   %s м/с   Дальность %s м" % [
		combat_number(d.hp),combat_number(d.damage),combat_number(d.armor),
		combat_number(d.rate),combat_number(d.speed),combat_number(d.range)]
	if d.has("maxMana"):stats+="\nМана %s    +%s/с" % [combat_number(d.maxMana),combat_number(d.manaRegen)]
	return stats

func unit_info(id,upgrade=false):
	if page!="setup" or selected<0 or game.board[selected]==null or is_instance_valid(overlay):return
	var unit=game.db[id]
	var current=game.db[game.board[selected].id]
	overlay=modal("07101bc6")
	var area=overlay
	var at=hud.get_child_count()
	blocking(188,90,904,540)
	picture(portrait(id),208,134,238,253)
	caption(unit.name,454,112,611,53,28,TEXT,0,serif)
	caption(role(unit),454,165,500,36,19,MINT)
	paragraph(brief(unit),454,207,600,96,19)
	if upgrade:
		caption("Сейчас · "+current.name,225,390,284,38,17,DIM)
		paragraph(brief(current),225,432,310,90,15)
	scroll_text(("После улучшения\n" if upgrade else "")+unit_ability_card(unit),541 if upgrade else 454,314,514 if upgrade else 607,210)
	button("Закрыть",219,550,242,56,close_overlay)
	if upgrade:
		var allowed=game.army_limit_available(id)
		var text="Улучшить · %d зол." % unit.cost if allowed else game.last_error
		var slot=game.board[selected]
		var b=button(text,480,550,576,56,func():
			if page=="setup" and selected>=0 and is_same(game.board[selected],slot):improve(id)
		,true,17)
		b.disabled=not allowed or game.gold<unit.cost
	attach_since(area,at)
	pop_in(area)

func can_buy(id):
	if page!="setup" or game.phase!=Game.PREP or not game.db.has(id):return false
	var d=game.db[id]
	return d.shop and d.faction==game.faction and game.gold>=d.cost and game.board.has(null) and game.army_limit_available(id)

func pick(id):
	if not can_buy(id):return
	item=id
	placing=false
	prep_tab=0
	selected=-1
	draw_board()

func arm_purchase():
	if can_buy(item):
		placing=true
		draw_board("Нажми на свободную клетку")

func cell_at(point):
	for i in cell_buttons.size():
		if cell_buttons[i].get_global_rect().has_point(point):return i
	return -1

func highlight_cells(enabled,swap=false):
	for i in cell_buttons.size():
		var b=cell_buttons[i]
		b.flat=not (enabled and (swap or game.board[i]==null))
		if not b.flat:b.add_theme_stylebox_override("normal",style("64ffdc2b","74f6c8c0",3))

func relocate(origin,destination):
	if page!="setup" or game.phase!=Game.PREP or origin<0 or destination<0 or origin==destination:return
	if maxi(origin,destination)>=game.board.size() or not game.board[origin]:return
	game.preparation_undo.clear()
	var slot=game.board[origin]
	game.board[origin]=game.board[destination]
	game.board[destination]=slot
	select_slot(destination)

func select_slot(i):
	order_scope="one"
	order_value=""
	selected=i
	item=""
	placing=false
	prep_tab=1
	folded=false
	draw_board()

func cell_clicked(i):
	if game.phase!=Game.PREP or page!="setup" or i<0 or i>=game.board.size():return
	if placing:
		if game.buy(i,item):select_slot(i)
		else:hint.text="Нужна свободная клетка"
	elif game.board[i]:select_slot(i)
	elif selected>=0 and prep_tab in [1,2]:relocate(selected,i)

func drag_begin(point,index):
	if page!="setup" or is_instance_valid(sell_overlay) or is_instance_valid(overlay) or drag or camera_mouse_drag:return false
	var id=""
	var cell=-1
	var shop=hud.get_node_or_null("Shop")
	if shop and shop.get_global_rect().has_point(point) and not (is_instance_valid(wave_panel) and wave_panel.visible):
		for b in shop_cards:
			if b.get_global_rect().has_point(point):
				if not b.disabled:id=b.get_meta("shop_id")
				break
	elif not hud_blocks_camera(point,hud):
		cell=cell_at(point)
		if cell<0 or game.board[cell]==null or placing:return false
		id=game.board[cell].id
	else:return false
	drag={"from":cell,"id":id,"index":index,"point":point,"mode":"","scroll":shop.scroll_horizontal if shop else 0}
	return true

func drag_move(point):
	var distance=(point-drag.point)/hud.scale
	# A diagonal swipe may start horizontally before the pointer leaves the shop.
	# Once the portrait is lifted keep it attached until drop or cancellation.
	var lift=drag.from<0 and not drag.id.is_empty() and local_point(point).y<528
	if drag.mode!="move" and (lift or (drag.mode=="" and distance.length()>12)):
		if drag.from<0 and not lift and (absf(distance.x)>absf(distance.y) or drag.id.is_empty()):
			drag.mode="scroll"
		else:
			if drag.mode=="scroll":hud.get_node("Shop").scroll_horizontal=drag.scroll
			drag.mode="move"
			drag.ghost=picture(portrait(drag.id),0,0,89,89)
			drag.ghost.modulate.a=0.85
			drag.ghost.z_index=4
			highlight_cells(true,drag.from>=0)
	if drag.mode=="scroll":hud.get_node("Shop").scroll_horizontal=roundi(drag.scroll-distance.x)
	elif drag.mode=="move":drag.ghost.position=local_point(point)-Vector2(44,80)

func end_drag(point,canceled=false):
	var operation=drag
	drag={}
	if operation.has("ghost"):dispose(operation.ghost)
	highlight_cells(placing)
	if canceled or page!="setup" or game.phase!=Game.PREP or operation.id.is_empty():return
	if operation.mode=="" and (point-operation.point).length()<14:
		if operation.from>=0:cell_clicked(operation.from)
		else:pick(operation.id)
	elif operation.mode=="move" and not hud_blocks_camera(point,hud):
		var to=cell_at(point)
		if to<0:return
		if operation.from>=0:relocate(operation.from,to)
		elif game.buy(to,operation.id):select_slot(to)



func mana_stats(d):
	if not d.has("maxMana"):return ""
	return "Мана: %s · Восстановление: %s/с" % [combat_number(d.maxMana),combat_number(d.manaRegen)]

func ability_annotation(d,skill,description):
	var costs=d.get("manaCosts",{})
	var active=costs.has(skill) or skill in ["boar","rage"]
	var annotation="пассивная"
	if active:
		annotation="активная · %s маны · перезарядка %s с" % [
			combat_number(costs.get(skill,0)),combat_number(game.ability_duration(d,skill))]
	elif skill=="purify":
		annotation="часть Великого благословения"
	var split=description.split("\n",true,1)
	return split[0]+" · "+annotation+("\n"+split[1] if split.size()>1 else "")

func unit_ability_card(d):
	var stats=mana_stats(d)
	return (stats+"\n\n" if not stats.is_empty() else "")+ability_text(d.id)

func ability_text(id):
	if game.db[id].has("model"):
		return Game.Survival.Monsters.description(game.db[id])
	if game.db[id].has("lifesteal"):
		var unit=game.db[id]
		var name_text="Высший вампиризм" if unit.has("mistDuration") else "Вампиризм"
		var details="%s · пассивная\nЛечит на %d%% фактического урона обычных атак по врагам." % [name_text,roundi(unit.lifesteal*100)]
		if unit.has("mistDuration"):
			details+="\n\nКровавая жажда · пассивная\nПри HP ниже %d%% скорость атаки возрастает на %d%%." % [roundi(unit.thirstThreshold*100),roundi(unit.thirstBonus*100)]
			details+="\n\n"+ability_annotation(unit,"mist","Обращение в туман\nПри HP ниже %d%% и цели в пределах %s м становится неуязвимым на %s с. В тумане не атакует и не применяет способности." % [roundi(unit.mistThreshold*100),unit.mistRange,unit.mistDuration])
		return details+"\n\nМёртвое тело · пассивная\n"+FactionRules.DESCRIPTIONS[2]
	if int(game.db[id].faction)==3:
		var d=game.db[id]
		var descriptions=PackedStringArray()
		for skill in d.skills:
			var description=Game.ElfRules.TEXT.get(skill,SKILLS.get(skill,skill))
			match skill:
				"long_spear":description="Пробивной удар\nДвойной урон кавалерии, крупным существам и боссам."
				"shield":description="Щит\nСнижает физический урон дальнобойных атак на 50%."
				"elf_roots":
					var mass=id=="nature_lord"
					description="%s\nОбездвиживает %s на %s с, нанося %s урон/с." % ["Массовые корни" if mass else "Опутывающие корни","до трёх противников" if mass else "противника",3 if id=="elf_druid" else 5,2 if mass else 1]
				"summon_ent":
					var ancient=id=="nature_lord"
					var ent=game.db["ancient_ent" if ancient else "small_ent"]
					var first=game.rules.initialAbilityDelay
					description="Призыв %s\nПервый призыв через %s с, если противник в радиусе атаки. %s HP, урон %s, защита %s. Сражается до гибели или конца боя." % ["древнего энта" if ancient else "малого энта",combat_number(first),ent.hp,ent.damage,ent.armor]
			descriptions.append(ability_annotation(d,skill,description))
		return "\n\n".join(descriptions) if descriptions.size() else "Способностей нет."
	var full = {
		"slime":"Деление\nПри гибели распадается на двух маленьких слизней.",
		"wolf":"Вой стаи\nУскоряется вдвое на 4 с. Один раз за бой призывает трёх волчат. Дальность 8 м, перезарядка 14 с.",
		"spider":"Паук\nПаутина удерживает цель 3 с. Укусы отравляют: 0,5 урона/с в течение 5 с. Паутина не действует на нежить и духов. Дальность 6 м, перезарядка 9 с.",
		"bear":"Рёв вожака\nНаносит урон и полностью оглушает врагов рядом на 1,5 с; усиливает союзников. Сопровождается медвежатами в обычной волне.",
		"wood":"Корни и исцеление\nКорни удерживают живую цель и наносят периодический урон. Лечит союзников рядом. Корни не действуют на нежить и духов.",
		"undead":"Проклятие и воскрешение\nОслабляет живого противника. Поднимает одного павшего союзника; каждого можно воскресить один раз. Боссы не воскрешаются.",
		"ogre":"Боевая ярость\nВременно повышает урон и устойчивость. Наносит усиленный удар и отбрасывает цель.",
		"harpy":"Пикирование\nНаземные бойцы ближнего боя не могут достать гарпию в воздухе. Она пикирует на дальние ряды и наносит дополнительный урон.",
		"dragon":"Огненное дыхание\nНаносит урон в конусе перед собой и взлетает на 5 с. В воздухе его достают стрелки, маги и летающие бойцы.",

		"boar":"Таран\nПодготовка 0,3 с, затем разбег 8 м/с и удар при контакте. Оглушение на 1 с: цель не двигается и атакует втрое медленнее.",
		"rage":"Боевая ярость\nПовышает урон на 1. Теряет 1 HP каждую секунду в течение 3 с. Перезарядка после окончания 10 с.",
		"shield":"Щит\nСнижает урон обычных дальних атак на 50%. Магические атаки и способности действуют полностью.",
		"shield_ranged":"Щит\nСнижает получаемый урон от дальнобойных атак на 50%, включая обычные атаки магов. Урон способностей не снижается.",
		"armor_piercing":"Арбалетный болт\nПолностью игнорирует защиту цели.",
		"long_spear":"Длинное копьё\nДвойной урон крупным целям: кавалерии, боссам и крупным монстрам.",
		"battle_banner":"Боевое знамя\nУрон и скорость атаки союзников в радиусе 5 м повышены на 20%. Один знаменосец на армию.",
		"battle_order":"Боевой приказ\nСоюзники в радиусе 5 м получают +2 к защите и +20% к скорости передвижения. Один командир на армию.",
		"cleave":"Размашистый удар\nНаносит 50% основного урона остальным противникам в радиусе 1,5 м от атакуемой цели.",
		"heavy_armor":"Тяжёлые доспехи\nСнижает физический урон обычных атак ближнего боя на 25%.",
		"battle_hammer":"Боевой молот\nПри попадании с вероятностью 20% оглушает цель на 1 с.",
		"divine_revive":"Божественное воскрешение\nВоскрешает случайного павшего союзника с 50% здоровья. Один паладин на армию.",
		"pavise":"Щит-павеза\nСнижает урон от дальнобойных атак на 70%.",
		"blessing":"Благословение\nВосстанавливает 3 HP случайному раненому союзнику в радиусе 15 м.",
		"great_blessing":"Великое благословение\nВосстанавливает 8 HP наиболее раненому союзнику в радиусе 15 м.",
		"purify":"Очищение\nСнимает все негативные эффекты с исцеляемого союзника. Если раненых нет, очищает поражённого эффектами союзника в радиусе 15 м.",
		"lightning":"Разряд молнии\nПоражает случайного противника в пределах дальности атаки, нанося 8 магического урона.",
		"chain_lightning":"Цепная молния\nПоражает до трёх разных случайных противников в пределах дальности атаки, нанося каждому 8 магического урона.",
		"water_ball":"Водный шар\nНаносит цели 12 магического урона и по 4 остальным противникам в радиусе 2 м от неё.",
		"plague":"Чума\nНаносит 0,7 урона каждую секунду противникам в радиусе 3 м.",
		"spirit":"Бестелесность\nШанс промаха обычных атак ближнего и дальнего боя 50%. Магические атаки и способности действуют полностью. Невосприимчив к обездвиживанию и замедлению.",
		"possess":"Завладение телом\nБерёт врага под контроль на 3 с. Не действует на боссов. Дальность вселения 10 м. Нежить и боссы невосприимчивы.",
		"scream":"Крик банши\nРадиус 10 м. Снижает защиту на 50% на 10 с. Базовые враги бегут в противоположную сторону 3 с.",
		"summon_undead":"Призыв нежити\nПризывает двух обычных скелетов. Подготовка: 2 с.",
		"cold_breath":"Дыхание холода\nКаждая атака наносит магический урон льдом и снижает скорость атаки цели на 30% на 5 с. Повторные попадания обновляют длительность; эффект не складывается.",
		"lord_of_dead":"Владыка мёртвых\nПризывает двух случайных скелетов: воина, мага или лучника. Каждый выбирается независимо. Подготовка: 2 с.",
		"icy_dread":"Ледяная дрожь\nКаждая атака наносит магический урон льдом и снижает скорость атаки цели на 50% на 5 с. Слабое и сильное замедления не складываются — действует сильнейшее.",
		"curse":"Магия проклятых\nПри нанесении урона снижает защиту на 1 на 5 с."
	}
	var text = PackedStringArray()
	if id=="lich":text.append("Уникальный юнит — максимум %d на армию" % game.db[id].armyLimit)
	for skill in game.db[id].skills:
		text.append(ability_annotation(game.db[id],skill,full.get(skill,skill)))
	if game.rules.enemyAbilities.has(id) and not id in game.db[id].skills:
		text.append(ability_annotation(game.db[id],id,full.get(id,id)))
	if id=="spider":text.append("Ядовитый укус · пассивная\nУкусы отравляют: 0,5 урона/с в течение 5 с.")
	return "\n\n".join(text) if text.size() else "Способностей нет."



func improve(id):
	game.last_error=""
	if game.upgrade(selected,id):
		draw_board(game.last_error if not game.last_error.is_empty() else "Улучшение получено")
	else:
		hint.text = game.last_error if not game.last_error.is_empty() else "Недостаточно золота"

func movement_options(d,value,x,y,width):
	var tactics=Game.MovementRules.TACTICS
	var option=tactic_options("MovementTactic",tactics,value,x,y,width)
	option.set_item_disabled(tactics.keys().find("kite"),d.range<=3)
	return option

func change_order_scope(index,scopes):
	order_scope=scopes[index]
	order_field="targetPriority"
	order_value=""
	draw_board()

func set_selected_movement(index,cell,slot,description):
	if page!="setup" or selected!=cell or not is_same(game.board[cell],slot):return
	var tactic=Game.MovementRules.TACTICS.keys()[index]
	if order_scope!="one":
		order_field="movementTactic"
		order_value=tactic
		draw_board()
	elif game.set_movement_tactic(cell,tactic):
		game.preparation_undo.clear()
		draw_board(Game.MovementRules.DESCRIPTIONS[tactic])

func set_selected_priority(index,cell,slot,priorities):
	if page!="setup" or selected!=cell or not is_same(game.board[cell],slot):return
	if order_scope!="one":
		order_field="targetPriority"
		order_value=priorities[index]
		draw_board()
	elif game.set_target_priority(cell,priorities[index]):
		game.preparation_undo.clear()
		draw_board()

func apply_bulk_order():
	if selected<0 or order_scope=="one":return
	var value=order_value
	if value.is_empty():value=game.get_target_priority(game.board[selected])
	var counts=game.apply_order(selected,order_scope,order_field,value)
	draw_board("Получили приказ: %d · Исключено: %d" % [counts.x,counts.y])

func auto_place():
	if game.arrange(true):
		selected=-1
		item=""
		draw_board("Армия расставлена. Можно отменить.")

func auto_orders():
	if game.auto_orders():
		order_value=""
		draw_board("Приказы назначены. Можно отменить.")

func undo_orders():
	if game.undo_preparation():
		selected=-1
		item=""
		draw_board("Последнее действие отменено.")

func start_battle():
	if game.board.count(null) == 40:
		hint.text = "Сначала поставь хотя бы одного воина"
		return
	game.start()
	show_fight()

func open_game_menu():
	if is_instance_valid(overlay) or page not in ["setup","fight"]:return
	overlay=modal("080e18b9")
	var at=hud.get_child_count()
	blocking(390,168,500,381)
	caption("Меню",420,192,440,58,32,TEXT,1,serif)
	button("Продолжить",420,269,440,61,close_overlay,true)
	button("Настройки",420,341,440,61,options)
	button("Покинуть сражение",420,413,440,61,confirm_exit)
	attach_since(overlay,at)
	sync_playback()

func close_overlay():
	dispose(overlay)
	overlay=null
	sync_playback()

func confirm_exit():
	close_overlay()
	overlay=modal("080e18b9")
	var at=hud.get_child_count()
	blocking(312,226,656,262)
	caption("Покинуть сражение?",338,257,604,62,32,TEXT,1,serif)
	caption("Текущий матч завершится без сохранения армии.",338,324,604,41,18,DIM,1)
	button("Отмена",339,393,282,60,close_overlay,true)
	button("Покинуть",637,393,285,60,menu)
	attach_since(overlay,at)
	sync_playback()

func show_fight():
	reset("fight")
	paused=false
	battle_rate=SPEEDS[preferences.speed]
	last_info=-1.0
	last_log_time=-1.0
	last_event_count=-1
	sync_playback()
	world.battle_view()
	world.set_location(game)
	Combat.draw(self)
	draw_fight()

func combat_number(value):
	return str(snappedf(value,0.1)).trim_suffix(".0").replace(".",",")

func combat_side_total(side):
	var t=game.combat_totals[side]
	return "Атаки %s · Способности %s · Лечение %s" % [combat_number(t.attack),combat_number(t.ability),combat_number(t.heal)]

func update_combat_display(force=true):
	# Keep projection smooth, but avoid rebuilding the event log every render frame.
	if not force and game.elapsed-last_log_time<0.0999 and game.combat_events.size()==last_event_count and not summary_panel.visible:
		for i in combat_popups.size():
			if combat_popups[i].visible:project_popup(i)
		return
	last_log_time=game.elapsed
	last_event_count=game.combat_events.size()
	Combat.status(self)
	if combat_summary==null:return
	combat_summary.text="Наши: "+combat_side_total(0)+" · Золото: +"+str(game.kill_gold)+"\nВраг: "+combat_side_total(1)
	var lines=[]
	var amounts={}
	for i in range(game.combat_events.size()-1,-1,-1):
		var e=game.combat_events[i]
		var source=game.actors[e.source]
		var victim=game.actors[e.target]
		var color_name="Лечение" if e.kind=="heal" else ("Умение" if e.kind=="ability" else "Атака")
		if lines.size()<3:
			lines.append("%s #%d → %s #%d: %s %s" % [source.d.name,e.source+1,victim.d.name,e.target+1,color_name,combat_number(e.amount)])
		if game.elapsed-e.time>0.85:
			if lines.size()>=3:break
			continue
		if not amounts.has(e.target):amounts[e.target]={"attack":0.0,"ability":0.0,"heal":0.0}
		amounts[e.target][e.kind]+=e.amount
	combat_log.text="\n".join(lines)
	for i in combat_popups.size():
		var popup=combat_popups[i]
		popup.visible=preferences.damage and amounts.has(i)
		if not popup.visible:continue
		var t=amounts[i]
		var parts=[]
		if t.attack>0:parts.append("−"+combat_number(t.attack))
		if t.ability>0:parts.append("✦−"+combat_number(t.ability))
		if t.heal>0:parts.append("+"+combat_number(t.heal))
		popup.text=" ".join(parts)
		popup.add_theme_color_override("font_color",Color("8cf0a7" if t.heal>0 and t.attack+t.ability<=0 else ("f6ce7a" if t.ability>0 else "ff8b82")))
		project_popup(i)

func project_popup(i):
	var a=game.actors[i]
	var height=world.models[i].get_meta("health_height",2.0)+0.65
	combat_popups[i].position=local_point(world.camera.unproject_position(Vector3(a.pos.x,height,a.pos.y)))-Vector2(95,0)

const ACTIVE_NAMES={
	"divine_revive":"Божественное воскрешение","blessing":"Благословение",
	"great_blessing":"Великое благословение и очищение","lightning":"Молния",
	"chain_lightning":"Цепная молния","water_ball":"Водяной шар",
	"possess":"Вселение","scream":"Вопль банши","summon_undead":"Призыв скелетов",
	"lord_of_dead":"Призыв улучшенных скелетов","mist":"Обращение в туман",
	"leader_shot":"Точный выстрел","arrow_hail":"Град стрел","shadow_step":"Теневой шаг",
	"shadow_cloak":"Покров теней","elf_roots":"Опутывающие корни","summon_ent":"Призыв энта",
	"forest_heal":"Сила леса","wind_gust":"Порыв ветра","wind_cover":"Покров ветра",
	"boar":"Таран","wolf":"Призыв стаи и рывок","spider":"Паутина","bear":"Рёв и оглушение",
	"wood":"Корни и исцеление","undead":"Проклятие и воскрешение","ogre":"Ярость и разрушительный удар",
	"harpy":"Пикирование","dragon":"Огненное дыхание и взлёт","griffin":"Пикирование",
	"elder_tree":"Корни, исцеление и призыв","toad":"Длинный язык","flytrap":"Захват",
	"hydra":"Ядовитый залп","fungus":"Ядовитые споры","basilisk":"Окаменение","leviathan":"Болотный вихрь"
}

func _unhandled_input(event):
	if page!="fight" or not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT or not event.pressed:return
	if hud_blocks_camera(event.position,hud):return
	pick_fighter(event.position)
	get_viewport().set_input_as_handled()

func pick_fighter(position: Vector2):
	var nearest=null
	var distance=clampf(32.0 * world.view_size / world.camera.size,18.0,64.0)
	for i in world.models.size():
		var a=game.actors[i]
		var model=world.models[i]
		if a.hp<=0 or not model.visible:continue
		var feet=world.camera.unproject_position(model.position)
		var head=world.camera.unproject_position(model.position+Vector3.UP*model.get_meta("health_height",2.0))
		var gap=position.distance_to(Geometry2D.get_closest_point_to_segment(position,feet,head))
		if gap<distance:
			distance=gap
			nearest=a
	if nearest!=null:
		inspect_fighter(nearest)

func inspect_fighter(a):
	if page!="fight" or a.hp<=0 or is_instance_valid(overlay):return
	inspect_index=0
	Combat.inspector(self,a)

func close_fight_inspector():
	inspected_actor=null
	if is_instance_valid(fight_inspector):fight_inspector.hide()

func inspect_tab(index):
	inspect_index=index
	for i in inspect_tabs.size():
		inspect_tabs[i].theme_type_variation="Selected" if index==i else "Quiet"
	fight_inspector_text.scroll_to_line(0)
	Combat.refresh(self)

func draw_fight(animate=true):
	if animate:world.update_fight(game)
	for i in game.actors.size():
		var a = game.actors[i]
		var model = world.models[i]
		if i >= hp_bars.size():
			var bg = panel(0,0,45,8,"0d1d25","0d1d25",2)
			bg.z_index=-1
			bg.set_meta("health_style",bg.get_theme_stylebox("panel"))
			var fg = ColorRect.new()
			bg.add_child(fg)
			fg.position = Vector2(1,1)
			fg.mouse_filter=Control.MOUSE_FILTER_IGNORE
			var event_label = Label.new()
			event_label.position = Vector2(-60,-29)
			event_label.size = Vector2(165,25)
			event_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			event_label.add_theme_font_size_override("font_size",15)
			event_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bg.add_child(event_label)
			if a.has("mana"):
				var mana_bg=ColorRect.new()
				mana_bg.color=Color("102140")
				mana_bg.position=Vector2(0,9)
				mana_bg.size=Vector2(45,5)
				mana_bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
				bg.add_child(mana_bg)
				var mana_fill=ColorRect.new()
				mana_fill.color=Color("559eff")
				mana_fill.position=Vector2(1,1)
				mana_fill.mouse_filter=Control.MOUSE_FILTER_IGNORE
				mana_bg.add_child(mana_fill)
				bg.set_meta("mana_fill",mana_fill)
			hp_bars.append(bg)
			var popup=caption("",0,0,190,28,18,TEXT,1,bold)
			popup.add_theme_color_override("font_outline_color",Color("101d2a"))
			popup.add_theme_constant_override("outline_size",6)
			popup.z_index=-1
			combat_popups.append(popup)
		var bar = hp_bars[i]
		bar.visible = a.hp > 0
		if bar.visible:
			var p = world.camera.unproject_position(model.position + Vector3.UP*model.get_meta("health_height",2.0))
			bar.position = local_point(p) - Vector2(22,4)
			var fill = bar.get_child(0)
			fill.visible=preferences.health
			bg_health(bar,preferences.health)
			fill.color = Color("f07462" if game.team(a) else "78e0bc")
			fill.size = Vector2(43*clampf(a.hp/a.d.hp,0,1),6)
			bar.get_child(1).text = a.fx if a.fx_time > 0 else ""
			if a.has("mana"):
				bar.get_meta("mana_fill").get_parent().visible=preferences.mana
				bar.get_meta("mana_fill").size=Vector2(43*a.mana/a.d.maxMana,3)
	if game.elapsed-last_info>=0.0999 or last_info<0 or (inspected_actor!=null and inspected_actor.hp<=0):
		last_info=game.elapsed
		Combat.refresh(self)
	update_combat_display(not animate or game.phase==Game.RESULT)

func bg_health(bar,enabled):
	var stylebox=bar.get_meta("health_style")
	if stylebox.draw_center!=enabled:stylebox.draw_center=enabled
	if stylebox.border_width_left!=(1 if enabled else 0):stylebox.set_border_width_all(1 if enabled else 0)

func update_clock():
	if timer_label!=null and game.phase==Game.PREP:
		timer_label.text=Combat.clock(ceili(game.remaining))

func toggle_wave_preview():
	if page!="setup" or game.mode!=Game.MODE_SURVIVAL:return
	if is_instance_valid(wave_panel):
		wave_panel.visible=not wave_panel.visible
	else:
		show_wave_preview(game.survival.encounter_preview(game),Rect2(209,84,846,516),true)

func show_wave_preview(encounter,box,can_close=false):
	wave_panel=blocking(box.position.x,box.position.y,box.size.x,box.size.y)
	wave_panel.name="WavePreview"
	wave_panel.mouse_filter=Control.MOUSE_FILTER_STOP
	wave_panel.z_index=1
	var title="Повтор волны" if encounter.repeat else "Следующая волна"
	var details="Волна %d / %d · %s" % [encounter.wave,game.survival.waves.size(),encounter.location]
	if encounter.bonus:
		title="Бонус · Бесконечный натиск"
		details=encounter.location+" · Тролли идут группами, жизни не тратятся."
	var x=box.position.x
	var y=box.position.y
	var w=box.size.x
	preview_child(caption(title,x+18,y+12,w-(142 if can_close else 36),34,21 if w<500 else 24,MINT,0,serif))
	preview_child(caption(details,x+18,y+48,w-36,28,16,DIM))
	if can_close:
		preview_child(button("Закрыть",x+w-123,y+12,105,38,toggle_wave_preview,false,15))
	var names={}
	for id in encounter.counts:
		var d=game.db[id]
		var count=encounter.counts[id]
		names[id]=("БОСС · " if d.get("boss",false) else "")+d.name+(" × %d" % count if count>=0 else " · без общего лимита")
	var ids=names.keys()
	var select_enemy=tactic_options("WaveEnemy",names,ids[0],x+18,y+85,w-36)
	preview_child(select_enemy)
	select_enemy.item_selected.connect(func(index):show_wave_enemy(ids[index],box))
	show_wave_enemy(ids[0],box)

func preview_child(control):
	control.reparent(wave_panel)
	return control

func show_wave_enemy(id,box):
	for control in wave_details:
		wave_panel.remove_child(control)
		control.queue_free()
	wave_details.clear()
	var d=game.db[id]
	var x=box.position.x
	var y=box.position.y
	var w=box.size.x
	var picture=TextureRect.new()
	picture.name="EnemyPortrait"
	picture.texture=portrait(id)
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var compact=w<500
	wave_details.append(preview_child(place(picture,x+12,y+134,79 if compact else 147,100 if compact else 153)))
	var damage_type="Магическая" if d.get("magic",false) else "Физическая"
	var attack_range="дальний бой" if d.range>3 else "ближний бой"
	var stats="%s атака · %s\nHP %s   ·   Урон %s   ·   Защита %s\n%s атак/с   ·   %s м/с   ·   Дальность %s м" % [
		damage_type,attack_range,combat_number(d.hp),combat_number(d.damage),combat_number(d.armor),
		combat_number(d.rate),combat_number(d.speed),combat_number(d.range)]
	if d.has("maxMana"):stats+="\n"+mana_stats(d)
	if d.has("regen"):stats+="\nРегенерация здоровья: %s HP/с" % combat_number(d.regen)
	var summary=paragraph(stats,x+(94 if compact else 170),y+136,w-(102 if compact else 184),135,14 if compact else 17,TEXT)
	summary.name="EnemyStats"
	wave_details.append(preview_child(summary))
	var details=scroll_text(wave_enemy_abilities(d),x+20,y+277,w-40,box.size.y-292)
	details.name="EnemyAbilities"
	wave_details.append(preview_child(details))

func wave_enemy_abilities(d):
	var cfg=game.rules.enemyAbilities.get(d.id,{})
	var detail=""
	match d.id:
		"boar":
			detail="Таран\nПодготовка %s с, разгон до %s м/с. При столкновении — %s урона и оглушение на %s с, которое замедляет атаки втрое." % [cfg.windup,cfg.speed,cfg.damage,cfg.stun]
		"wolf":
			detail="Вой стаи\nДальность %s м. Удваивает скорость на %s с. Один раз за бой призывает %d волчат." % [cfg.range,cfg.duration,cfg.summons]
		"spider":
			detail="Паутина\nУдерживает цель %s с на расстоянии до %s м. Нежить и духи невосприимчивы." % [cfg.duration,cfg.range]
		"bear":
			detail="Рёв вожака\nВ радиусе %s м наносит %s урона и оглушает на %s с. Союзники рядом получают +%s к урону на %s с." % [cfg.radius,cfg.damage,cfg.stun,cfg.bonusDamage,cfg.buffDuration]
		"wood":
			detail="Корни и исцеление\nУдерживает цель %s с и наносит %s урона/с. Лечит союзников на %s HP в радиусе %s м. Нежить и духи не попадают в корни." % [cfg.duration,cfg.dps,cfg.heal,cfg.radius]
		"undead":
			detail="Проклятие и воскрешение\nНа %s с снижает урон цели на %d%% и защиту на %s. Нежить невосприимчива. Воскрешает союзника с %d%% HP, кроме боссов и уже воскрешённых." % [cfg.duration,roundi((1.0-cfg.damageMultiplier)*100),cfg.armorReduction,roundi(cfg.reviveFraction*100)]
		"ogre":
			detail="Боевая ярость\nУдар на %s урона отбрасывает цель. На %s с даёт +%s урона и снижает входящий физический урон от атак на %d%%." % [cfg.damage,cfg.duration,cfg.bonusDamage,roundi(cfg.resistance*100)]
		"harpy":
			detail="Пикирование\nЛетает и недоступна наземным бойцам ближнего боя. Пикирует на дальние ряды и наносит %s урона." % cfg.damage
		"dragon":
			detail="Огненное дыхание\nНаносит %s урона в конусе дальностью %s м и взлетает на %s с. В воздухе доступен дальним атакам." % [cfg.damage,cfg.range,cfg.duration]
	if detail.is_empty():return ability_text(d.id)
	var description=ability_annotation(d,d.id,detail)
	if d.id=="spider":
		description+="\n\nЯдовитый укус · пассивная\n%s урона/с в течение %s с." % [combat_number(cfg.poisonDps),cfg.poisonDuration]
	return description

func survival_result():
	result()

func result():
	Results.show(self)

func show_statistics(grouped=false,sort_key="damage"):
	Results.statistics(self,grouped,sort_key)

func show_comparison():
	overlay=modal("091321cd")
	var at=hud.get_child_count()
	Results.compare(self,game.result_snapshot,260,84)
	button("Закрыть",457,572,366,59,close_overlay,true)
	attach_since(overlay,at)

func export_card():
	if not card_image:return
	var name_png="Battle-Spectra-%d.png" % int(Time.get_unix_time_from_system())
	var image=card_image
	var status=export_status
	var folder=OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if OS.has_feature("mobile") and DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var callback=func(ok,paths,_index):
			if ok and paths.size()>0:save_card(image,paths[0],name_png,status)
		var error=DisplayServer.file_dialog_show("Сохранить результат",folder,name_png,false,DisplayServer.FILE_DIALOG_MODE_SAVE_FILE,["*.png ; PNG"],callback)
		if error==OK:return
	save_card(image,folder.path_join(name_png) if not folder.is_empty() else "",name_png,status)

func save_card(image,path,filename,status):
	if path.is_empty() or image.save_png(path)!=OK:
		path=ProjectSettings.globalize_path("user://"+filename)
		if image.save_png(path)!=OK:
			if is_instance_valid(status):status.text="Не удалось сохранить PNG. Проверь свободное место."
			return
	if is_instance_valid(status):status.text="PNG сохранён в "+path

func proceed():
	if page!="result" or game.phase!=Game.RESULT:return
	if game.final_round():
		menu()
	else:
		game.next_round()
		if game.survival and game.survival.bonus:
			start_battle()
		else:setup()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_PAUSED or what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		# Release events can be lost when another app takes the touch or mouse.
		if drag:end_drag(Vector2.ZERO,true)
		field_touches.clear()
		ui_touches.clear()
		gesture_consumed=true
		camera_mouse_drag=false
	if what==NOTIFICATION_APPLICATION_PAUSED or what==NOTIFICATION_APPLICATION_RESUMED:
		suspended=what==NOTIFICATION_APPLICATION_PAUSED
		sync_playback()

func _process(dt):
	if suspended and local_controls:return
	if page in ["setup","fight"]:
		world.smooth_camera(dt,page=="fight")
		if page=="setup" and (projected_camera!=world.camera.transform or projected_size!=world.camera.size):
			project_cells()
	if page=="setup":
		game.advance(dt)
		if game.phase==Game.BATTLE:show_fight()
		else:update_clock()
	elif page=="fight":
		sync_playback()
		if world.playback_speed<=0:
			if projected_camera!=world.camera.transform or projected_size!=world.camera.size:
				projected_camera=world.camera.transform
				projected_size=world.camera.size
				draw_fight(false)
			return
		var real_time=minf(dt,0.5) if game.survival and game.survival.bonus else dt
		game.advance(real_time*battle_rate)
		draw_fight()
		if game.phase==Game.RESULT:
			if lab_active:
				if not world.collapse_in_progress():lab_result()
			else:result()

func unit_sheet(id,from_faction=-1):
	Catalogue.sheet(self,id,from_faction if from_faction>=0 else int(game.db[id].faction))

func test_unit(id,creature=false):
	if not game.lab_allowed(id):return
	var side=int(creature)
	lab_search[side]=""
	lab_filters[side]=0
	lab_roles[side]=0
	if creature:lab_right=id
	else:lab_left=id
	open_lab()

func open_lab():
	if not lab_active:
		lab_saved_game=game
		game=Game.new(2,Game.MODE_LAB)
		lab_active=true
	lab_picker()

func check_creature(id):
	test_unit(id,true)

func lab_select(id,side):
	if not game.lab_allowed(id):return
	if side==0:
		lab_left=id
	else:
		lab_right=id
	lab_movement[side]=Game.MovementRules.normalize(lab_movement[side],game.db[id])
	var offsets=[0,0]
	for i in 2:
		var scroll=hud.get_node_or_null("LabScroll%d" % i)
		if scroll:offsets[i]=scroll.scroll_vertical
	lab_picker()
	for i in 2:
		hud.get_node("LabScroll%d" % i).set_deferred("scroll_vertical",offsets[i])

func lab_filter(value,side):
	lab_filters[side]=value
	lab_picker()

func lab_picker():
	paused=false
	Lab.draw(self)

func set_lab_movement(index,side):
	if page!="lab_picker":return
	var id=lab_left if side==0 else lab_right
	lab_movement[side]=Game.MovementRules.normalize(Game.MovementRules.TACTICS.keys()[index],game.db[id],side==0 and int(game.db[id].faction)!=FactionRules.CREATURES)

func start_lab():
	if not game.lab_allowed(lab_left) or not game.lab_allowed(lab_right):return
	paused=false
	game=Game.new(2,Game.MODE_LAB)
	game.phase=Game.BATTLE
	game.rng.seed=1
	Lab.spawn_team(self,0,lab_left)
	Lab.spawn_team(self,1,lab_right)
	show_fight()



func lab_result():
	Results.show(self)

func confirm_sale(cell: int):
	var refund = game.sale_quote(cell)
	if refund < 0 or is_instance_valid(sell_overlay):
		return
	var match_at_quote = game
	var slot = game.board[cell]
	var id: String = slot.id
	# Cover the entire HUD so confirmation also captures taps outside the dialog.
	sell_overlay = bleed(panel(0,0,1280,720,"091723aa","091723",0))
	sell_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	sell_overlay.z_index = 5
	var box = panel(367,247,546,226,"101d2a","c7a263",14)
	box.reparent(sell_overlay)
	var prompt = caption("Продать %s за %d золота?" % [game.db[id].name,refund],390,271,500,91,23,TEXT,1)
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt.reparent(sell_overlay)
	var accept = button("Продать",396,384,231,58,func():
		if page == "setup" and is_same(game, match_at_quote) and game.sell(cell,slot,id,refund):
			selected = -1
			item = ""
			draw_board()
		else:
			close_sale()
	,true)
	accept.reparent(sell_overlay)
	button("Отмена",651,384,231,58,close_sale).reparent(sell_overlay)

func close_sale():
	if is_instance_valid(sell_overlay):
		hud.remove_child(sell_overlay)
		sell_overlay.queue_free()
	sell_overlay = null

func reset_camera():
	world.reset_camera(page == "fight")
	if page == "setup":
		project_cells()

func project_cells():
	projected_camera = world.camera.transform
	projected_size = world.camera.size
	for i in cell_buttons.size():
		var origin = world.tiles[i].position
		var point = local_point(world.camera.unproject_position(origin))
		var width = absf(local_point(world.camera.unproject_position(origin + Vector3.RIGHT * 0.59)).x - point.x)
		var height = absf(local_point(world.camera.unproject_position(origin + Vector3.BACK * 0.59)).y - point.y)
		cell_buttons[i].position = point - Vector2(width,height)
		cell_buttons[i].size = Vector2(width,height) * 2

func hud_blocks_camera(position: Vector2, parent: Node) -> bool:
	for child in parent.get_children():
		if child is Control and child.is_visible_in_tree():
			if child.clip_contents and not child.get_global_rect().has_point(position):continue
			if child is OptionButton and child.get_popup().visible:
				return true
			if child.mouse_filter != Control.MOUSE_FILTER_IGNORE and not child.is_in_group("deployment_cell"):
				if child.get_global_rect().has_point(position):
					return true
			if hud_blocks_camera(position,child):
				return true
	return false

func _input(event):
	if suspended and local_controls:return
	if page=="setup":
		if event is InputEventMouseButton and event.device!=InputEvent.DEVICE_ID_EMULATION and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed and drag_begin(event.position,-1):
				get_viewport().set_input_as_handled()
				return
			if not event.pressed and drag.get("index",-2)==-1:
				end_drag(event.position,event.canceled)
				get_viewport().set_input_as_handled()
				return
		if event is InputEventMouseMotion and drag.get("index",-2)==-1:
			drag_move(event.position)
			get_viewport().set_input_as_handled()
			return
	var camera_page = page in ["setup","fight"]
	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			camera_mouse_drag = event.pressed and camera_page and not drag and not hud_blocks_camera(event.position,hud)
			if camera_mouse_drag:
				get_viewport().set_input_as_handled()
		elif camera_page and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if not drag and not hud_blocks_camera(event.position,hud):
				world.zoom_camera(pow(0.87 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/0.87,sensitivity),page=="fight")
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and camera_mouse_drag:
		if not (event.button_mask & MOUSE_BUTTON_MASK_RIGHT):
			camera_mouse_drag = false
		elif camera_page and not hud_blocks_camera(event.position,hud):
			world.pan_camera(event.relative*sensitivity,page=="fight")
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		handle_field_touch(event,camera_page)
	elif event is InputEventScreenDrag and field_touches.has(event.index):
		move_field_touch(event,camera_page)
	elif event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		if not field_touches.is_empty() or (camera_page and ui_touches.is_empty() and not hud_blocks_camera(event.position,hud)):
			get_viewport().set_input_as_handled()

func handle_field_touch(event: InputEventScreenTouch, camera_page: bool):
	if event.pressed:
		if not field_touches.is_empty():
			if drag:end_drag(event.position,true)
			if hud_blocks_camera(event.position,hud):
				gesture_consumed=true
				ui_touches[event.index]=true
				get_viewport().set_input_as_handled()
				return
			gesture_consumed = true
		elif camera_page and ui_touches.is_empty() and drag_begin(event.position,event.index):
			touch_start=event.position
			gesture_consumed=false
		elif not camera_page or not ui_touches.is_empty() or hud_blocks_camera(event.position,hud):
			ui_touches[event.index] = true
			return
		else:
			gesture_consumed = false
			touch_start = event.position
		field_touches[event.index] = event.position
	elif ui_touches.erase(event.index):
		return
	elif field_touches.erase(event.index):
		if drag.get("index",-2)==event.index:
			end_drag(event.position,event.canceled)
			get_viewport().set_input_as_handled()
			return
		if field_touches.is_empty() and not gesture_consumed and not event.canceled and camera_page:
			if event.position.distance_to(touch_start)<14 and not hud_blocks_camera(event.position,hud):
				if page == "fight":
					pick_fighter(event.position)
				else:
					for i in cell_buttons.size():
						if cell_buttons[i].get_global_rect().has_point(event.position):
							cell_clicked(i)
							break
	else:
		return
	get_viewport().set_input_as_handled()

func move_field_touch(event: InputEventScreenDrag, camera_page: bool):
	var old = field_touches[event.index]
	field_touches[event.index] = event.position
	get_viewport().set_input_as_handled()
	if drag.get("index",-2)==event.index:
		drag_move(event.position)
		return
	if event.position.distance_to(touch_start)>=14:
		gesture_consumed = true
	if field_touches.size() != 2 or not camera_page:
		return
	for index in field_touches:
		if index == event.index:
			continue
		var other = field_touches[index]
		if hud_blocks_camera(event.position,hud) or hud_blocks_camera(other,hud) or hud_blocks_camera(old,hud):
			return
		var span = event.position.distance_to(other)
		if span > 8:
			world.zoom_camera(pow(old.distance_to(other)/span,sensitivity),page=="fight")
		world.pan_camera((event.position-old)*0.5*sensitivity,page=="fight")
