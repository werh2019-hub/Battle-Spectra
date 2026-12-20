extends Node

const Game = preload("res://match.gd")
const Arena = preload("res://arena.gd")
const FactionRules=preload("res://faction_rules.gd")
const Emblem=preload("res://faction_emblem.gd")
const CARD_THEMES=[
	{"base":"101d30","panel":"172b45","edge":"c6a367","title":"ЛЮДИ · КОРОЛЕВСТВО"},
	{"base":"231719","panel":"352125","edge":"b58e66","title":"ОРДА · ЖАЖДА БИТВЫ"},
	{"base":"130e20","panel":"23162d","edge":"c59a50","title":"НЕЖИТЬ · МЁРТВОЕ ТЕЛО"},
	{"base":"0d2217","panel":"193a24","edge":"c6ad58","title":"ЭЛЬФЫ · ЛЕСНАЯ ГРАЦИЯ"}
]
const FACTIONS = ["Люди","Орки","Нежить","Эльфы"]
const CREATURE_THEME={"base":"10252a","panel":"19383c","edge":"8eb6a2","title":"СУЩЕСТВА И БОССЫ"}
const INK = "101d2a"
const GOLD = "f1c573"
const TEXT = "f2f2e7"
const DIM = "a7c3c4"
const SKILLS = {
	"rage":"Боевая ярость  ·  +1 к урону, −1 HP/с на 3 с",
	"plague":"Чума  ·  0,7 урона/с в радиусе 3 м",
	"spirit":"Бестелесность  ·  уклонение 50%",
	"possess":"Завладение телом  ·  контроль на 3 с",
	"scream":"Крик банши  ·  страх и −50% к защите",
	"curse":"Магия проклятых  ·  −1 к защите на 5 с"
}
var world = Arena.new()
var hud = Control.new()
var game = Game.new()
var settings = ConfigFile.new()
var nickname = "Командир"
var crystals = 0
var pace = 1
var survival_status
var timer_label
var hint
var selected = -1
var item = ""
var buttons = []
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
var lab_filters=[0,0]
var order_scope="one"
var order_field="targetPriority"
var order_value=""
var lab_movement=["direct","direct"]
var lab_paused=false
var cell_buttons: Array[Button] = []
var projected_camera: Transform3D
var projected_size := 0.0
var sell_overlay: Control
var camera_mouse_drag := false
var field_touches: Dictionary = {}
var gesture_consumed := false
var touch_start: Vector2
var ui_touches: Dictionary = {}
var lab_speed=0.75
var lab_pause_button
var lab_speed_button
var serif = preload("res://fonts/DejaVuSerif-Bold.ttf")
var bold = preload("res://fonts/DejaVuSans.ttf")
var save_path = "user://profile.cfg"

func _ready():
	get_tree().auto_accept_quit=false
	get_window().close_requested.connect(leave)
	add_child(world)
	var layer = CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.size = Vector2(1280,720)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://")) and OS.has_feature("editor"):
		save_path = "res://.local-profile.cfg"
	settings.load(save_path)
	nickname = settings.get_value("profile","name",nickname)
	crystals = settings.get_value("profile","crystals",0)
	pace = clampi(int(settings.get_value("profile","pace",1)),1,2) if settings.get_value("profile","pace_revision",0)==3 else 1
	bot_difficulty=clampi(int(settings.get_value("profile","bot_difficulty",0)),0,3)
	menu()

func save():
	settings.set_value("profile","name",nickname)
	settings.set_value("profile","crystals",crystals)
	settings.set_value("profile","pace",pace)
	settings.set_value("profile","pace_revision",3)
	settings.set_value("profile","bot_difficulty",bot_difficulty)
	if settings.save(save_path) != OK:
		push_warning("Не удалось сохранить профиль")

func reset(screen):
	var music_context={"final":game.final_round(),"won":game.won,"boss":false}
	if screen=="fight":
		music_context.boss=game.actors.any(func(a):return a.side==1 and a.hp>0 and a.d.get("boss",false))
	get_node("/root/AudioManager").set_screen(screen,music_context)
	if page != screen:
		camera_mouse_drag = false
		gesture_consumed = true
	page = screen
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

func place(widget,x,y,w,h):
	hud.add_child(widget)
	widget.position = Vector2(x,y)
	widget.size = Vector2(w,h)
	return widget

func style(fill,edge,radius=8):
	var s = StyleBoxFlat.new()
	s.bg_color = Color(fill)
	s.border_color = Color(edge)
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	return s

func panel(x,y,w,h,fill=INK,edge="3a575b",r=9):
	var p = Panel.new()
	p.add_theme_stylebox_override("panel",style(fill,edge,r))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return place(p,x,y,w,h)

func caption(s,x,y,w,h,px=21,c=TEXT,align=0,font=null):
	var l = Label.new()
	l.text = str(s)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",Color(c))
	if font:
		l.add_theme_font_override("font",font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = true
	return place(l,x,y,w,h)

func button(s,x,y,w,h,action,active=false,px=21):
	var b = Button.new()
	b.text = s
	b.add_theme_font_override("font",bold)
	b.add_theme_font_size_override("font_size",px)
	b.add_theme_stylebox_override("normal",style("efbe66" if active else "1c3442", "ffe3a3" if active else "41616b"))
	b.add_theme_stylebox_override("hover",style("ffdc91" if active else "2c5059",GOLD))
	b.add_theme_stylebox_override("pressed",style("d8a355" if active else "172d36",GOLD))
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	for state in ["font_color","font_hover_color","font_pressed_color"]:
		b.add_theme_color_override(state, Color(INK if active else TEXT))
	b.pressed.connect(action)
	b.focus_mode = Control.FOCUS_NONE
	buttons.append(b)
	return place(b,x,y,w,h)

# Render each procedural portrait once, independently of the battle camera.
func unit_portrait(id):
	var view=SubViewport.new()
	view.size=Vector2i(320,320)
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
	if Arena.Humans.KITS.has(id) or id in ["bones","elf_scout"] or id in Arena.SkeletonKit.UNITS or Arena.FactionMotion.supports(id) or int(game.db[id].faction)==FactionRules.CREATURES:
		portrait_cache[id]=unit_portrait(id)
		return portrait_cache[id]
	var path="res://art3d/"+id+".png"
	if ResourceLoader.exists(path):
		portrait_cache[id]=load(path)
		return portrait_cache[id]
	return null

func menu():
	if lab_active:
		game=lab_saved_game
		lab_active=false
		lab_paused=false
		world.playback_speed=combat_speed()
	reset("menu")
	world.playback_speed=1.0
	world.menu_scene()
	panel(0,0,1280,720,"0b132249","0b1322",0)
	panel(22,22,1236,66,"101827f5","70634c",2)
	emblem(0,38,31,42,46)
	caption("BATTLE SPECTRA",96,29,610,48,29,GOLD,0,serif)
	button(nickname+"   ·   Профиль",930,35,310,40,profile,false,18)
	panel(22,106,447,535,"101827f5","8c7854",2)
	caption("BATTLE",53,120,380,64,52,TEXT,1,serif)
	caption("SPECTRA",53,177,380,64,52,GOLD,1,serif)
	panel(73,253,343,2,"b79862","b79862",0)
	caption("Четыре фракции. Твоя стратегия.",48,267,394,35,19,DIM,1)
	button("Играть",51,323,388,61,play_modes,true,27)
	button("Древо фракций",51,398,388,49,roster.bind(0),false,21)
	button("Настройки",51,459,388,49,options,false,21)
	button("Профиль",51,520,187,49,profile,false,20)
	button("Выход",252,520,187,49,leave,false,20)
	caption("Собери армию и веди её к победе",47,590,395,31,17,DIM,1)
	caption("ВЫБЕРИ СВОЮ СТОРОНУ",509,111,717,39,23,GOLD,1,serif)
	for i in FACTIONS.size():
		var x=512+i*182
		panel(x,163,171,160,"101827ed",CARD_THEMES[i].edge,3)
		emblem(i,x+50,173,70,78)
		caption(FACTIONS[i],x+5,251,161,35,23,TEXT,1,serif)
		button("Древо →",x+15,287,141,27,roster.bind(i),false,16)
	panel(22,658,1236,42,"101827f5","514e49",2)
	button("Об игре",38,665,173,28,about,false,16)
	button("Discord",226,665,152,28,discord,false,16)
	button("Проверка юнитов",1011,665,229,28,open_lab,false,16)
	caption("ПОДГОТОВЬ АРМИЮ   ·   УЛУЧШАЙ ВОИНОВ   ·   ПОБЕЖДАЙ",493,594,755,38,17,TEXT,1)

func emblem(side,x,y,w,h):
	var mark=Emblem.new()
	mark.faction=side
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return place(mark,x,y,w,h)

func profile():
	dialog("Профиль")
	emblem(0,555,173,160,176)
	caption(nickname,270,367,736,56,34,TEXT,1,serif)
	caption("Кристаллы: %d" % crystals,270,430,736,45,24,GOLD,1)
	button("Изменить имя",689,564,319,58,options,false,21)

func play_modes():
	dialog("Играть")
	button("Тренировка с ИИ",315,220,650,72,choose,true,25)
	button("Один на один с ботом",315,310,650,72,choose.bind(Game.MODE_DUEL),false,25)
	button("Выживание",315,400,650,72,choose.bind(Game.MODE_SURVIVAL),false,25)
	var online=button("Сетевая битва · в разработке",315,488,650,58,func():pass,false,22)
	online.disabled=true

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
	panel(0,0,1280,720,"091723aa","091723",0)
	panel(226,66,828,588,"101d2afa","b59155",14)
	caption(title,264,95,750,62,38,GOLD,1,serif)
	button("Назад",266,564,195,58,menu)

func choose(match_mode=Game.MODE_PVE):
	var duel=match_mode==Game.MODE_DUEL
	dialog("Выживание" if match_mode==Game.MODE_SURVIVAL else ("Один на один с ботом" if duel else "Тренировка с ИИ"))
	caption("Выбери фракцию",269,169,210 if duel else 743,48,23,DIM,1)
	if duel:
		var opponent=OptionButton.new()
		var sides=[-1]
		opponent.add_item("Бот: случайная фракция")
		for side in FactionRules.playable():
			sides.append(side)
			opponent.add_item("Бот: "+FACTIONS[side])
		if not sides.has(bot_selected_side):bot_selected_side=-1
		opponent.selected=sides.find(bot_selected_side)
		opponent.add_theme_font_size_override("font_size",17)
		opponent.item_selected.connect(func(index):bot_selected_side=sides[index])
		place(opponent,733,174,278,42)
		var difficulty=tactic_options("BotDifficulty",{"0":"Лёгкий","1":"Средний","2":"Сложный","3":"Эксперт"},str(bot_difficulty),489,174,229)
		difficulty.tooltip_text="Сложность ИИ"
		difficulty.item_selected.connect(func(index):
			bot_difficulty=index
			save())
	var desc = ["Налогообложение\n+10 золота за раунд\nПобеда: 40\nПоражение: 30","Жажда битвы\nHP ниже 50%:\n+25% к скорости\nатаки","Мёртвое тело\nИммунитет\nк негативным\nэффектам","Лесная грация\nУклонение 15%\nот обычных\nфизических атак"]
	for i in FACTIONS.size():
		var x = 263+192*i
		if not FactionRules.allowed(i):
			panel(x,248,181,218,"0b1420","344351")
			caption(FACTIONS[i],x,262,181,38,23,DIM,1,serif)
			var lock=Control.new()
			lock.mouse_filter=Control.MOUSE_FILTER_IGNORE
			lock.draw.connect(draw_lock.bind(lock))
			place(lock,x+70,307,40,44)
			caption("В разработке",x,353,181,36,19,GOLD,1,bold)
			button("Древо развития",x+9,397,163,50,roster.bind(i),false,16)
			continue
		panel(x,248,181,218,"192c39","43626a")
		caption(desc[i],x+6,267,169,100,16,TEXT,1)
		button(FACTIONS[i],x+9,379,163,65,begin.bind(i,match_mode),true,24)
	if duel:
		caption("11 раундов · игрок и бот начинают с 60 золота.\nПобеда +30 · поражение +20 · людям ещё +10.\nАрмии сохраняются. 11-й бой решает исход матча.",269,473,743,78,17,DIM,1)
	elif match_mode==Game.MODE_SURVIVAL:
		caption("После поражения теряется жизнь. Волна повторяется.\nПобеди последнего босса, пока остались жизни.",269,474,743,74,18,DIM,1)
	else:caption("Сетевая битва в разработке",475,565,532,54,20,DIM,2)

func tree_span(id):
	var children = game.db[id].next
	if children.is_empty():
		return 160.0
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
	line.default_color = Color(GOLD)
	line.points = PackedVector2Array([from,Vector2(from.x,middle_y),Vector2(to.x,middle_y),to])
	line.antialiased = true
	canvas.add_child(line)
	var arrow = Polygon2D.new()
	arrow.polygon = PackedVector2Array([to, to+Vector2(-7,-11),to+Vector2(7,-11)])
	arrow.color = Color(GOLD)
	canvas.add_child(arrow)

func tree_branch(canvas,id,left,depth,side):
	var span = tree_span(id)
	var center = left+span*0.5
	var top = 14.0+depth*224
	var child_left = left
	for child in game.db[id].next:
		var child_center = child_left+tree_span(child)*0.5
		tree_arrow(canvas,Vector2(center,top+168),Vector2(child_center,top+224-4))
		tree_branch(canvas,child,child_left,depth+1,side)
		child_left += tree_span(child)
	var d = game.db[id]
	var short_name={"high_vampire":"Высший\nвампир","shield_spearman":"Копейщик\nсо щитом","heavy_crossbowman":"Тяжёлый\nарбалетчик","standard_bearer":"Знаменосец","commander":"Командир\nпехоты","battle_mage":"Боевой маг","cleric":"Священно-\nслужитель"}.get(id,d.name)
	var b = button(short_name+"\n"+("Покупка · " if d.shop else "Улучшение · +")+str(int(d.cost)),0,0,148,168,unit_sheet.bind(id,side),false,15)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width",86)
	b.icon=portrait(id)
	b.reparent(canvas)
	b.set_meta("unit_id",id)
	var neutral_style = style("1c3442","41616b")
	for state in ["normal","hover","pressed","focus"]:
		b.add_theme_stylebox_override(state,neutral_style)
	for state in ["font_color","font_hover_color","font_pressed_color"]:
		b.add_theme_color_override(state,Color(TEXT))
	b.position = Vector2(center-74,top)
	b.size = Vector2(148,168)

func roster(side):
	reset("roster")
	get_node("/root/AudioManager").play_faction(side)
	panel(0,0,1280,720,INK,"b59155",0)
	caption("Фракции · Древо улучшений",30,14,1000,70,37,GOLD,0,serif)
	button("Главное меню",1030,24,222,50,menu,false,18)
	var categories=FACTIONS+["Существа и боссы"]
	for i in categories.size():
		button(categories[i],30+i*246,105,236,58,roster.bind(i),side==i,18)
	panel(30,174,1220,78,"211d32","806e51")
	if side==FactionRules.CREATURES:
		creature_roster()
		return
	var faction_label=caption(FactionRules.trait_text(side),46,181,1188,64,18,GOLD)
	faction_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var roots = []
	var total_width = 0.0
	var max_depth = 1
	for d in game.rules.units:
		if d.faction == side and d.shop:
			roots.append(d.id)
			total_width += tree_span(d.id)+28
			max_depth = maxi(max_depth,tree_depth(d.id))
	total_width = maxf(0,total_width-28)
	var scroll = ScrollContainer.new()
	place(scroll,30,264,1220,393)
	var canvas = Control.new()
	canvas.custom_minimum_size = Vector2(maxf(1220,total_width),max_depth*224-20)
	scroll.add_child(canvas)
	var left = maxf(0,(1220-total_width)*0.5)
	for id in roots:
		tree_branch(canvas,id,left,0,side)
		left += tree_span(id)+28
	caption("Сверху — базовые бойцы. Стрелки ведут к улучшениям. Нажми карточку для подробностей.",30,666,1220,36,18,DIM,1)

func creature_roster():
	caption("Существа волн и выживания · Нажми карточку, чтобы узнать способности или начать проверку.",46,181,1188,64,18,GOLD)
	var scroll=ScrollContainer.new()
	place(scroll,30,264,1220,393)
	var grid=GridContainer.new()
	grid.columns=6
	grid.add_theme_constant_override("h_separation",14)
	grid.add_theme_constant_override("v_separation",14)
	scroll.add_child(grid)
	for d in game.db.values():
		if int(d.faction)!=FactionRules.CREATURES:continue
		var label=d.name.replace(" ","\n")+"\n"+("БОСС" if d.get("boss",false) else "Существо")
		var entry=button(label,0,0,188,180,unit_sheet.bind(d.id,FactionRules.CREATURES),false,16)
		entry.custom_minimum_size=Vector2(188,180)
		entry.icon=portrait(d.id)
		entry.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		entry.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
		entry.expand_icon=true
		entry.add_theme_constant_override("icon_max_width",76)
		entry.set_meta("unit_id",d.id)
		entry.reparent(grid)
	caption("Боссы отмечены отдельно. В карточках — текущие характеристики и способности из игры.",30,666,1220,36,18,DIM,1)

func combat_speed():
	if lab_active:
		return lab_speed
	return game.rules.battleSpeed if pace==1 else 1.0

func options():
	dialog("Настройки")
	caption("Имя игрока",268,164,215,34)
	var input = LineEdit.new()
	input.text = nickname
	input.max_length = 18
	input.add_theme_font_size_override("font_size",22)
	place(input,490,163,518,43)
	caption("Скорость автоматического боя",268,217,490,43)
	var speed_button = button("×" + str(combat_speed()).replace(".",","),806,217,202,43,func(): pass)
	speed_button.pressed.connect(func():
		pace = 3-pace
		speed_button.text = "×" + str(combat_speed()).replace(".",",")
		save())
	audio_slider("Общая громкость", "master", 287)
	audio_slider("Музыка", "music", 366)
	audio_slider("Звуковые эффекты", "sfx", 445)
	button("Сохранить имя",689,564,319,58,func():
		nickname = input.text.strip_edges()
		if nickname.is_empty():
			nickname = "Командир"
		save()
		menu(),true)

func audio_slider(title, key, y):
	var audio = get_node("/root/AudioManager")
	caption(title,268,y,590,32,21)
	var value_label = caption("%d%%" % roundi(audio.volumes[key]*100),905,y,103,32,21,GOLD,2)
	var slider = HSlider.new()
	slider.name = "Volume_" + key
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.value = roundi(audio.volumes[key]*100)
	slider.value_changed.connect(func(value):
		audio.set_volume(key,value/100.0)
		value_label.text = "%d%%" % roundi(value))
	place(slider,268,y+38,740,28)

func about():
	dialog("Battle Spectra")
	caption("Собери армию, расставь воинов и улучши их перед боем.\nПобеда открывает новую волну. При поражении в следующем\nраунде предстоит повторить ту же волну.\n\nПосле 10 раундов тебя ждёт финал против армии ИИ.\nЗа победу в финале начисляются кристаллы.",267,176,759,244,20)
	caption("Временные модели и баланс противников   /   Godot Engine",267,425,752,36,18,DIM)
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

func draw_lock(icon):
	icon.draw_arc(Vector2(20,18),10,PI,TAU,24,Color(GOLD),4,true)
	for x in [8,28]:icon.draw_rect(Rect2(x,18,4,5),Color(GOLD))
	icon.draw_rect(Rect2(4,22,32,21),Color(GOLD))
	icon.draw_circle(Vector2(20,30),3,Color(INK))
	icon.draw_rect(Rect2(18,30,4,8),Color(INK))

func begin(side,match_mode=Game.MODE_PVE):
	if not FactionRules.allowed(side):return
	game = Game.new(side,match_mode,bot_selected_side,0,bot_difficulty)
	setup()

func show_bot_army():
	reset("bot_army")
	panel(226,66,828,588,"101d2afa","b59155",14)
	caption("Армия бота · "+FACTIONS[game.bot_faction],264,90,750,62,32,GOLD,1,serif)
	caption("Раунд %d / 11 · Осталось золота: %d" % [game.round_no,game.bot.gold],266,158,740,42,21,DIM,1)
	var counts={}
	for slot in game.bot.board:
		if slot!=null:counts[slot.id]=counts.get(slot.id,0)+1
	var lines=PackedStringArray()
	for id in counts:lines.append("%s × %d" % [game.db[id].name,counts[id]])
	scroll_text("\n".join(lines),279,218,718,303)
	button("К расстановке",266,564,740,58,setup,true,22)

func setup():
	order_scope="one"
	order_value=""
	selected = -1
	item = ""
	draw_board()

func top():
	panel(0,0,1280,84,INK,"567175",0).mouse_filter=Control.MOUSE_FILTER_STOP
	if game.survival:
		var run=game.survival
		var place_name=run.location(game.wave).name
		var title="Бесконечный натиск" if run.bonus else "Волна %d / %d" % [game.wave,run.waves.size()]
		caption(title,18,3,325,41,23,GOLD,0,bold)
		caption(place_name,18,41,325,33,19,DIM)
		var enemy=game.db[run.cfg.bonus.id if run.bonus else run.waves[game.wave-1].id]
		survival_status=caption(("БОСС · " if enemy.boss else "")+enemy.name,342,4,348,39,19,GOLD if enemy.boss else TEXT,1,bold)
		caption("Жизни: %d / %d" % [run.lives,run.cfg.lives],342,42,348,32,19,TEXT,1)
	else:
		caption("Раунд  %d / %d" % [game.round_no,game.rules.rounds+1],26,13,244,54,25,TEXT,0,bold)
		var wave_text = "Финал против ИИ" if game.final_round() else "Волна %d   ·   %s" % [game.wave,game.db[game.opposition()[0]].name]
		if game.mode==Game.MODE_DUEL:wave_text=("Финал 1×1" if game.final_round() else "Бот: "+FACTIONS[game.bot_faction])+"   ·   Счёт %d:%d" % [game.score[0],game.score[1]]
		caption(wave_text,266,16,430,48,22,DIM,1)
	timer_label = caption("",695,9,142,62,27,GOLD,1,bold)
	gold_label=caption("%d золота" % game.gold,842,12,241,56,24,GOLD,1,bold)
	button("В меню",1101,15,155,53,menu,false,19)

func draw_board(note=""):
	var keep_camera = page == "setup" and world.manual_camera
	reset("setup")
	world.deploy(game,selected,keep_camera)
	top()
	for i in 40:
		var b = Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_stylebox_override("hover",style("ffd97b24","ffdc94",3))
		b.add_theme_stylebox_override("pressed",style("ffd97b55","ffdc94",3))
		b.pressed.connect(cell_clicked.bind(i))
		b.add_to_group("deployment_cell")
		cell_buttons.append(place(b,0,0,0,0))
	project_cells()
	button("Сброс камеры",18,92,155,40,reset_camera,false,16)
	panel(902,101,356,478,"142433f9","b4915a").mouse_filter=Control.MOUSE_FILTER_STOP
	if (selected >= 0 and game.board[selected]) or not item.is_empty():
		card()
	else:
		caption(FACTIONS[game.faction],923,121,315,60,31,GOLD,1,serif)
		caption("Расстановка",928,202,300,42,24,TEXT,0,bold)
		caption("Выбери воина в магазине,\nзатем нажми на клетку.\n\nНажми на бойца, чтобы\nулучшить или переместить его.",928,248,317,195,19,DIM)
		caption("%d / 40   на поле" % (40-game.board.count(null)),928,510 if game.mode==Game.MODE_DUEL else 476,300,45,22,GOLD,0,bold)
		if game.mode==Game.MODE_DUEL:button("Армия бота · %d бойцов" % (40-game.bot.board.count(null)),920,458,320,43,show_bot_army,false,17)
	panel(0,584,1280,136,INK,"49616b",0).mouse_filter=Control.MOUSE_FILTER_STOP
	hint = caption(note if note else ("Выбери свободную клетку" if item else "Магазин   /   " + FACTIONS[game.faction]),25,589,1230,42,20,DIM)
	var x = 22.0
	var shop_units=game.rules.units.filter(func(d): return d.shop and d.faction==game.faction)
	var button_width=minf(229,(760.0-maxi(0,shop_units.size()-1)*8)/maxi(1,shop_units.size()))
	for d in shop_units:
		var label=("%s\n%d зол." if shop_units.size()>3 else "%s   %d") % [d.name,d.cost]
		if d.id=="cleric":label="Священно-\nслужитель · %d" % d.cost
		var shop_button=button(label,x,638,button_width,64,pick.bind(d.id),item==d.id,15 if shop_units.size()>3 else 18)
		if portrait(d.id)!=null:
			shop_button.icon=portrait(d.id)
			shop_button.expand_icon=true
			shop_button.add_theme_constant_override("icon_max_width",38 if shop_units.size()>3 else 48)
		x+=button_width+8
	button("Авторасстановка",778,638,140,64,auto_place,false,14)
	button("Автоприказы",924,638,108,64,auto_orders,false,14)
	var undo=button("Отмена",1038,638,78,64,undo_orders,false,14)
	undo.disabled=game.preparation_undo.is_empty()
	undo.tooltip_text="Отмена доступна до ручного изменения армии или начала боя."
	button("Начать бой",1122,638,134,64,start_battle,true,17)
	if game.mode==Game.MODE_SURVIVAL:
		button("Следующий противник",924,589,332,42,toggle_wave_preview,false,16)
		hint.size.x=880
	update_clock()

func scroll_text(text,x,y,w,h):
	var r = RichTextLabel.new()
	r.bbcode_enabled = true
	r.text = text
	r.scroll_active = true
	r.add_theme_font_size_override("normal_font_size",18)
	r.add_theme_color_override("default_color",Color(TEXT))
	return place(r,x,y,w,h)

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
		"harpy":"Пикирование\nЛетает: бойцы ближнего боя не могут достать её. Пикирует на дальние ряды и наносит дополнительный урон.",
		"dragon":"Огненное дыхание\nНаносит урон в конусе перед собой и взлетает на 5 с. В воздухе доступен только для дальних атак.",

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

func card():
	var slot = game.board[selected] if selected >= 0 else {"id":item}
	var d = game.db[slot.id]
	if game.faction == 2:
		panel(902,101,356,468,"271e36","d4ad63")
	caption(d.name,915,110,330,48,25,GOLD,1,serif)
	button("Карточка воина",920,160,320,34,unit_sheet.bind(d.id),false,17)
	var info = "HP: %s   Защита: %s\nУрон: %s (%s)\nАтак/с: %s\nСкорость: %s м/с; дальность: %s м\n\n%s" % [d.hp,d.armor,d.damage,"магический" if d.get("magic",false) else "физический",d.rate,d.speed,d.range,unit_ability_card(d)]
	var body_height = 138 if selected>=0 and d.next.is_empty() else (69 if selected>=0 else 146)
	scroll_text(info,920,204,320,body_height)
	caption("Характеристики и способности ↕",920,204+body_height,320,17,13,DIM)
	if selected >= 0:
		var y=362 if d.next.is_empty() else 286
		caption("Тактика",920,y,320,18,16,GOLD)
		caption("Цель",920,y+21,103,44,16,TEXT)
		caption("Передвижение",920,y+67,115,44,14,TEXT)
		var priorities=Game.TARGET_PRIORITIES.keys()
		var priority_menu=tactic_options("TargetPriority",Game.TARGET_PRIORITIES,game.get_target_priority(slot),1035,y+21,205)
		priority_menu.item_selected.connect(set_selected_priority.bind(selected,slot,priorities))
		var movement=game.get_movement_tactic(slot)
		var movement_menu=movement_options(d,movement,1035,y+67,205)
		var description=caption(Game.MovementRules.DESCRIPTIONS[movement],920,y+156,320,19,13,DIM)
		movement_menu.item_selected.connect(set_selected_movement.bind(selected,slot,description))
		var scopes={"one":"Одному","type":"Типу","all":"Всем"}
		var scope_menu=tactic_options("OrderScope",scopes,order_scope,920,y+112,98)
		scope_menu.item_selected.connect(change_order_scope.bind(scopes.keys()))
		var count=game.order_cells(selected,order_scope).size()
		var apply=button("Применить %s · %d" % ["цель" if order_field=="targetPriority" else "ход",count],1023,y+112,217,44,apply_bulk_order,false,15)
		apply.name="ApplyOrders"
		apply.disabled=order_scope=="one"
		if order_scope!="one":
			movement_menu.set_item_disabled(4,false)
			movement_menu.allow_reselect=true
			priority_menu.allow_reselect=true
			if not order_value.is_empty():
				if order_field=="targetPriority":priority_menu.select(priorities.find(order_value))
				else:movement_menu.select(Game.MovementRules.TACTICS.keys().find(order_value))
			description.text="Выберите цель или передвижение для группы."

		var refund=game.sale_quote(selected)
		if refund>=0:
			button("Продать — %d золота" % refund,920,539,320,38,confirm_sale.bind(selected),false,17)
		for i in d.next.size():
			var u=game.db[d.next[i]]
			var spacing = 23 if d.next.size()>2 else 35
			button("%s    %d" % [u.name,u.cost],920,465+i*spacing,320,spacing-1,improve.bind(u.id),true,16)
	else:
		caption("Выбери свободную клетку",920,377,320,60,19,GOLD,1)

func pick(id):
	if game.gold < game.db[id].cost:
		hint.text = "Недостаточно золота"
		return
	item = "" if item == id else id
	selected = -1
	draw_board()

func cell_clicked(i):
	if game.phase != Game.PREP:
		return
	if game.board[i]:
		order_scope="one"
		order_value=""
		selected = i
		item = ""
		draw_board("Для перемещения нажми на свободную клетку")
	elif item:
		if game.buy(i,item):
			selected = i
			item = ""
			draw_board()
	elif selected >= 0:
		game.preparation_undo.clear()
		game.board[i] = game.board[selected]
		game.board[selected] = null
		selected = i
		draw_board()

func improve(id):
	game.last_error=""
	if game.upgrade(selected,id):
		draw_board(game.last_error if not game.last_error.is_empty() else "Улучшение получено")
	else:
		hint.text = game.last_error if not game.last_error.is_empty() else "Недостаточно золота"

func tactic_options(node_name,options,value,x,y,width):
	var menu_option=OptionButton.new()
	menu_option.name=node_name
	menu_option.mouse_filter=Control.MOUSE_FILTER_STOP
	menu_option.add_theme_font_size_override("font_size",17)
	var popup=menu_option.get_popup()
	popup.add_theme_font_size_override("font_size",21)
	popup.add_theme_constant_override("v_separation",15)
	for key in options:menu_option.add_item(options[key])
	menu_option.selected=options.keys().find(value)
	return place(menu_option,x,y,width,44)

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

func show_fight():
	reset("fight")
	world.playback_speed = combat_speed()
	world.battle_view()
	world.set_location(game)
	if lab_active:
		lab_battle_controls()
	else:
		top()
	if not lab_active:
		caption("Бой ×" + str(combat_speed()).replace(".",","),1070,670,185,34,18,GOLD,2)
	button("Сброс камеры",18,92,155,40,reset_camera,false,16)
	var log_y=510 if lab_active else 590
	var log_x=650 if lab_active else 18
	var log_w=610 if lab_active else 1035
	panel(log_x,log_y,log_w,122,"101d2ae6","567175").mouse_filter=Control.MOUSE_FILTER_STOP
	combat_summary=caption("",log_x+10,log_y+4,log_w-20,42,14,GOLD)
	combat_log=caption("",log_x+10,log_y+46,log_w-20,72,15,TEXT)
	combat_log.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	draw_fight()

func combat_number(value):
	return str(snappedf(value,0.1)).trim_suffix(".0").replace(".",",")

func combat_side_total(side):
	var t=game.combat_totals[side]
	return "Атаки %s · Способности %s · Лечение %s" % [combat_number(t.attack),combat_number(t.ability),combat_number(t.heal)]

func update_combat_display():
	if gold_label!=null:gold_label.text="%d золота" % game.gold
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
		popup.visible=amounts.has(i)
		if not popup.visible:continue
		var t=amounts[i]
		var parts=[]
		if t.attack>0:parts.append("−"+combat_number(t.attack))
		if t.ability>0:parts.append("✦−"+combat_number(t.ability))
		if t.heal>0:parts.append("+"+combat_number(t.heal))
		popup.text=" ".join(parts)
		popup.add_theme_color_override("font_color",Color("8cf0a7" if t.heal>0 and t.attack+t.ability<=0 else ("f6ce7a" if t.ability>0 else "ff8b82")))
		var a=game.actors[i]
		var model=world.models[i]
		# Use combat coordinates even for a defeated model.
		popup.position=world.camera.unproject_position(Vector3(a.pos.x,model.get_meta("health_height",2.0)+0.65,a.pos.y))-Vector2(95,0)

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
	inspected_actor=a
	var d=a.d
	fight_inspector_description="Урон: %s · Защита: %s · Атак/с: %s\nСкорость: %s м/с · Дальность: %s м\n\n%s" % [
		combat_number(d.damage),combat_number(d.armor),combat_number(d.rate),
		combat_number(d.speed),combat_number(d.range),ability_text(d.id)]
	if fight_inspector==null:
		fight_inspector=panel(18,96,370,310,"101d2af4","567175")
		fight_inspector.mouse_filter=Control.MOUSE_FILTER_STOP
		fight_inspector.z_index=1
		fight_inspector_text=scroll_text("",30,136,343,258)
		fight_inspector_text.reparent(fight_inspector,false)
		fight_inspector_text.position=Vector2(12,40)
		fight_inspector_text.add_theme_font_size_override("normal_font_size",16)
		var close=button("Закрыть",0,0,110,30,close_fight_inspector,false,15)
		close.reparent(fight_inspector,false)
		close.position=Vector2(248,6)
	fight_inspector.show()
	update_fight_inspector()

func close_fight_inspector():
	inspected_actor=null
	fight_inspector.hide()

func update_fight_inspector():
	if inspected_actor==null:return
	var a=inspected_actor
	if not is_same(a,game.actors[a.actor_id]):
		close_fight_inspector()
		return
	var d=a.d
	var lines=PackedStringArray(["[b]%s[/b]" % d.name,"Здоровье: %s / %s" % [combat_number(maxf(0,a.hp)),combat_number(d.hp)]])
	if a.has("mana"):
		lines.append("Мана: %s / %s · +%s/с" % [combat_number(a.mana),combat_number(d.maxMana),combat_number(d.manaRegen)])
	lines.append("Цель · "+Game.TARGET_PRIORITIES[game.get_target_priority(a)])
	lines.append("Передвижение · "+Game.MovementRules.TACTICS[a.movementTactic])
	if a.hp>0 and Game.MovementRules.STATES.has(a.move_state):
		lines.append(Game.MovementRules.STATES[a.move_state])
	var active=d.get("manaCosts",{}).keys()
	if d.id=="boar":active.append("boar")
	for id in active:
		var wait=game.ability_cooldown(a,id)
		if not game.abilities_ready():wait=maxf(wait,game.rules.initialAbilityDelay-game.elapsed)
		var remaining="%s с" % combat_number(ceilf(wait*10.0-0.00001)/10.0) if wait>0.00001 else "готово"
		lines.append("%s · %s" % [ACTIVE_NAMES.get(id,id),remaining])
	var current="\n".join(lines)+"\n\n"+fight_inspector_description
	if fight_inspector_text.text!=current:
		# Keep the scroll position while the timers tick.
		var scroll=fight_inspector_text.get_v_scroll_bar()
		var offset=scroll.value
		fight_inspector_text.text=current
		scroll.value=offset

func draw_fight():
	world.update_fight(game)
	for i in game.actors.size():
		var a = game.actors[i]
		var model = world.models[i]
		if i >= hp_bars.size():
			var bg = panel(0,0,45,8,"0d1d25","0d1d25",2)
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
			combat_popups.append(popup)
		var bar = hp_bars[i]
		bar.visible = a.hp > 0
		if bar.visible:
			var p = world.camera.unproject_position(model.position + Vector3.UP*model.get_meta("health_height",2.0))
			bar.position = p - Vector2(22,4)
			var fill = bar.get_child(0)
			fill.color = Color("f07462" if game.team(a) else "78e0bc")
			fill.size = Vector2(43*clampf(a.hp/a.d.hp,0,1),6)
			bar.get_child(1).text = a.fx if a.fx_time > 0 else ""
			if a.has("mana"):
				bar.get_meta("mana_fill").size=Vector2(43*a.mana/a.d.maxMana,3)
	update_fight_inspector()
	update_combat_display()
	update_clock()

func update_clock():
	if lab_active or timer_label==null:
		return
	if game.phase == Game.PREP:
		var t = ceili(game.remaining)
		timer_label.text = "%02d:%02d" % [t/60,t%60]
	else:
		var seconds=int(game.elapsed)
		timer_label.text = "%02d:%02d" % [seconds/60,seconds%60] if game.survival else ""
		if game.survival and game.survival.bonus:
			survival_status.text="Троллей убито: %d · +%d зол." % [game.survival.kills,game.kill_gold]

func toggle_wave_preview():
	if page!="setup" or game.mode!=Game.MODE_SURVIVAL:return
	if is_instance_valid(wave_panel):
		wave_panel.visible=not wave_panel.visible
	else:
		show_wave_preview(game.survival.encounter_preview(game),Rect2(18,96,855,478),true)

func show_wave_preview(encounter,box,can_close=false):
	wave_panel=panel(box.position.x,box.position.y,box.size.x,box.size.y,"132532","a78753")
	wave_panel.name="WavePreview"
	wave_panel.mouse_filter=Control.MOUSE_FILTER_STOP
	wave_panel.z_index=1
	var title="Повтор волны" if encounter.repeat else "Следующая волна"
	var details="Волна %d / %d · %s" % [encounter.wave,game.survival.waves.size(),encounter.location]
	if encounter.bonus:
		title="Бонус · Бесконечный натиск"
		details="%s · Тролли идут группами, жизни не тратятся." % encounter.location
	var x=box.position.x
	var y=box.position.y
	var w=box.size.x
	preview_child(caption(title,x+18,y+12,w-142,34,25,GOLD,0,serif))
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
	wave_details.append(preview_child(place(picture,x+20,y+146,147,153)))
	var damage_type="Магическая" if d.get("magic",false) else "Физическая"
	var attack_range="дальний бой" if d.range>3 else "ближний бой"
	var stats="%s атака · %s\nHP %s   ·   Урон %s   ·   Защита %s\n%s атак/с   ·   %s м/с   ·   Дальность %s м" % [
		damage_type,attack_range,combat_number(d.hp),combat_number(d.damage),combat_number(d.armor),
		combat_number(d.rate),combat_number(d.speed),combat_number(d.range)]
	if d.has("maxMana"):stats+="\n"+mana_stats(d)
	if d.has("regen"):stats+="\nРегенерация здоровья: %s HP/с" % combat_number(d.regen)
	var summary=caption(stats,x+178,y+139,w-196,122,18,TEXT)
	summary.name="EnemyStats"
	wave_details.append(preview_child(summary))
	var details=scroll_text(wave_enemy_abilities(d),x+178,y+269,w-196,box.size.y-282)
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
			detail="Пикирование\nЛетает и недоступна ближнему бою. Пикирует на дальние ряды и наносит %s урона." % cfg.damage
		"dragon":
			detail="Огненное дыхание\nНаносит %s урона в конусе дальностью %s м и взлетает на %s с. В воздухе доступен дальним атакам." % [cfg.damage,cfg.range,cfg.duration]
	if detail.is_empty():return ability_text(d.id)
	var description=ability_annotation(d,d.id,detail)
	if d.id=="spider":
		description+="\n\nЯдовитый укус · пассивная\n%s урона/с в течение %s с." % [combat_number(cfg.poisonDps),cfg.poisonDuration]
	return description

func survival_result():
	reset("result")
	var run=game.survival
	var title="Волна %d / %d · %s" % [game.wave,run.waves.size(),run.location(game.wave).name]
	var headline="Победа" if game.won else "Поражение"
	var action="Следующая волна" if game.won else "Повторить волну"
	var detail="Жизни: %d / %d" % [run.lives,run.cfg.lives]
	var encounter=run.encounter_preview(game,true)
	if encounter.is_empty():
		headline="Выживание пройдено" if run.cleared else "Жизни закончились"
		action="В главное меню"
	elif run.bonus:
		title="Бесконечный натиск"
		headline="Натиск завершён"
		detail="Троллей убито: %d · Жизни: %d / %d" % [run.kills,run.lives,run.cfg.lives]
		action="К волне %d" % encounter.wave
	elif encounter.bonus:
		action="Начать бонусный натиск"
	panel(0,0,1280,720,"0a172674","0a172674",0)
	var x=310 if encounter.is_empty() else 22
	var w=660 if encounter.is_empty() else 430
	panel(x,145,w,430,INK,"d2b178",14)
	caption(title,x+10,176,w-20,44,19,DIM,1)
	caption(headline,x+10,223,w-20,72,32,GOLD,1,serif)
	caption(detail,x+10,305,w-20,42,19,TEXT,1)
	caption("За бой: +%d · За убийства: +%d" % [game.reward,game.kill_gold],x+10,355,w-20,38,19,TEXT,1)
	caption("Всего золота: %d" % game.gold,x+10,395,w-20,38,20,GOLD,1,bold)
	button(action,x+18,483,w-36,61,proceed,true,20)
	if not encounter.is_empty():show_wave_preview(encounter,Rect2(466,75,792,562))


func result():
	if game.survival:
		survival_result()
		return
	if game.final_round() and game.won:
		crystals += game.reward
		save()
	reset("result")
	panel(0,0,1280,720,"0a172674","0a172674",0)
	panel(334,165,612,390,INK,"d2b178",14)
	var result_title="Финал против ИИ" if game.final_round() else "Раунд %d   /   Волна %d"%[game.round_no,game.wave]
	if game.mode==Game.MODE_DUEL:result_title=("Финал 1×1" if game.final_round() else "Дуэль · Раунд %d / 11" % game.round_no)+"   ·   %d:%d" % [game.score[0],game.score[1]]
	caption(result_title,354,190,572,48,21,DIM,1)
	caption("Ничья" if game.mode==Game.MODE_DUEL and game.drawn else ("Победа" if game.won else "Поражение"),354,237,572,92,52,GOLD,1,serif)
	caption("+ %d %s" % [game.reward,"кристаллов" if game.final_round() else "золота"],354,331,572,43,28,TEXT,1,bold)
	var info = "Следующая волна" if game.won else "Повтор волны"
	if game.mode==Game.MODE_DUEL:info="Следующий раунд · обе армии пополняются"
	if game.round_no == game.rules.rounds:
		info = "Дальше финальный бой 1×1" if game.mode==Game.MODE_DUEL else "Дальше финал против ИИ"
	caption("Матч завершён" if game.final_round() else info,354,381,572,32,20,DIM,1)
	caption("За убийства: +%d золота · %s" % [game.kill_gold,combat_side_total(0)],349,415,582,27,15,GOLD,1)
	button("В главное меню" if game.final_round() else "Следующий раунд",433,451,414,67,proceed,true,23)

func proceed():
	if game.final_round():
		menu()
	else:
		game.next_round()
		if game.survival and game.survival.bonus:
			start_battle()
		else:setup()

func _process(dt):
	if page in ["setup","fight"]:
		world.smooth_camera(dt,page=="fight")
		if page=="setup" and (projected_camera!=world.camera.transform or projected_size!=world.camera.size):
			project_cells()
	world.playback_speed = 0.0 if lab_active and (lab_paused or page=="lab_result") else combat_speed()
	if page == "setup":
		game.advance(dt)
		if game.phase == Game.BATTLE:
			show_fight()
		else:
			update_clock()
	elif page == "fight":
		if lab_active and lab_paused:
			draw_fight()
			return
		# Avoid a long catch-up loop on mobile after resuming an endless fight.
		var frame_time=minf(dt,0.5) if game.survival and game.survival.bonus else dt
		game.advance(frame_time * combat_speed())
		draw_fight()
		if game.phase == Game.RESULT:
			if lab_active:
				# Let the final collapse play on the test field before the blocking dialog.
				if world.collapse_in_progress():
					return
				lab_result()
			else:
				result()



func unit_sheet(id,from_faction=-1):
	reset("unit_sheet")
	var d = game.db[id]
	var creature=int(d.faction)==FactionRules.CREATURES
	if from_faction>=0 and not creature:get_node("/root/AudioManager").play_faction(int(d.faction))
	if int(d.faction) in [0,3]:
		human_sheet(d,from_faction)
		return
	var theme=CREATURE_THEME if creature else CARD_THEMES[clampi(int(d.faction),0,2)]
	panel(0,0,1280,720,theme.base,theme.edge,0)
	panel(24,22,1232,82,theme.panel,theme.edge,2)
	if creature:
		caption("БОСС" if d.get("boss",false) else "МОБ",32,30,90,61,18,GOLD,1,bold)
	else:emblem(clampi(int(d.faction),0,2),42,30,55,61)
	caption(d.name,110,26,1040,72,43,GOLD,1,serif)
	caption(theme.title,52,174,420,32,17,GOLD,1,serif)
	var preview=TextureRect.new()
	preview.texture=portrait(id)
	preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	panel(51,214,427,392,theme.panel,theme.edge,2)
	place(preview,55,216,419,388)
	panel(520,120,733,290,theme.base,theme.edge)
	var labels = ["Здоровье","Урон" + (" (магический)" if d.get("magic",false) else ""),"Защита","Скорость атаки","Скорость передвижения","Дальность атаки"]
	var values = [d.hp,d.damage,d.armor,d.rate,d.speed,d.range]
	for i in 6:
		caption(labels[i],548,126+i*45,510,43,23,TEXT)
		var unit = ["","",""," уд/с"," м/с"," м"][i]
		caption(str(values[i]).trim_suffix(".0").replace(".",",")+unit,1070,126+i*45,155,43,25,GOLD,2,bold)
	panel(520,423,733,190,theme.panel,theme.edge)
	var ability_panel = scroll_text(unit_ability_card(d),538,435,694,164)
	ability_panel.add_theme_font_size_override("normal_font_size",17)
	panel(28,625,763,70,theme.panel,theme.edge)
	var desc = caption(d.description,45,629,729,61,20,TEXT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption(("Босс" if d.get("boss",false) else "Существо волн") if creature else ("Стоимость покупки" if d.shop else "Стоимость улучшения")+"   "+str(int(d.cost)),805,625,449,70,25,GOLD,1,bold)
	if from_faction >= 0:
		button("← К существам" if creature else "← К фракции",29,120,224,45,roster.bind(from_faction),false,18)
	else:
		button("← К расстановке",29,120,224,45,draw_board,false,18)
	if creature:button("Проверить в бою",268,120,210,45,check_creature.bind(id),false,18)

func human_sheet(d,from_faction):
	var theme=CARD_THEMES[int(d.faction)]
	panel(0,0,1280,720,"090f1a","090f1a",0)
	# Shared human card: 3:2, six stats right, ability left and price right below.
	panel(100,8,1080,704,theme.base,theme.edge,2)
	panel(255,24,900,77,theme.panel,theme.edge,2)
	emblem(int(d.faction),122,23,113,124)
	caption(d.name,270,24,865,77,43,GOLD,1,serif)
	var parents=game.rules.units.filter(func(candidate):return d.id in candidate.next)
	var origin="Улучшение: "+parents[0].name if not parents.is_empty() else FACTIONS[int(d.faction)]+" · Базовый воин"
	caption(origin,315,105,785,40,23,GOLD,1,serif)
	panel(650,157,505,353,"10271b" if int(d.faction)==3 else "0d1728",theme.edge,2)
	var labels=["Здоровье","Урон (магический)" if d.get("magic",false) else "Урон","Защита","Скорость атаки","Скорость передвижения","Дальность атаки"]
	var values=[d.hp,d.damage,d.armor,d.rate,d.speed,d.range]
	for i in 6:
		if i>0:panel(671,164+i*56,463,1,"77623e","77623e",0)
		caption(labels[i],675,165+i*56,368,51,21,TEXT,0,serif)
		caption(str(values[i]).trim_suffix(".0").replace(".",",")+(" м" if i==5 else ""),1040,165+i*56,92,51,28,GOLD,2,bold)
	var preview=TextureRect.new()
	preview.texture=portrait(d.id)
	preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	place(preview,134,144,495,278)
	panel(122,435,507,226,theme.panel,theme.edge,2)
	caption("Способности ↕",141,442,468,35,25,GOLD,0,serif)
	var ability=scroll_text(unit_ability_card(d),141,484,468,164)
	ability.add_theme_font_size_override("normal_font_size",18)
	panel(701,544,454,117,theme.panel,theme.edge,2)
	caption("Стоимость\n"+("покупки:" if d.shop else "улучшения:"),721,553,288,94,25,GOLD,0,serif)
	caption(str(int(d.cost)),1002,553,126,94,48,TEXT,1,serif)
	if d.get("armyLimit",0)>0:caption("Лимит: %d на армию" % d.armyLimit,706,511,446,30,18,GOLD,1)
	button("← К фракции" if from_faction>=0 else "← К расстановке",123,674,218,28,roster.bind(from_faction) if from_faction>=0 else draw_board,false,16)
	caption(theme.title,704,673,450,28,16,GOLD,2,serif)



func open_lab():
	if not lab_active:
		lab_saved_game=game
		game=Game.new(2,Game.MODE_LAB)
		lab_active=true
	lab_picker()

func check_creature(id):
	open_lab()
	lab_select(id,1)

func lab_select(id,side):
	if not game.lab_allowed(id):return
	if side==0:
		lab_left=id
	else:
		lab_right=id
	lab_movement[side]=Game.MovementRules.normalize(lab_movement[side],game.db[id])
	lab_picker()

func lab_filter(value,side):
	lab_filters[side]=value
	lab_picker()

func lab_selector(side):
	var x=20 if side==0 else 970
	var id=lab_left if side==0 else lab_right
	panel(x,104,290,506,"132635ee","42616b")
	caption("Ваш боец" if side==0 else "Противник",x+16,116,258,42,25,GOLD,1,bold)
	var filter=OptionButton.new()
	for text in ["Все юниты","Люди","Орки","Нежить","Эльфы","Существа и боссы"]:
		filter.add_item(text)
	for i in FACTIONS.size():filter.set_item_disabled(i+1,not FactionRules.allowed(i))
	filter.selected=lab_filters[side]
	filter.add_theme_font_size_override("font_size",19)
	place(filter,x+14,168,262,42)
	filter.item_selected.connect(lab_filter.bind(side))
	var scroll=ScrollContainer.new()
	place(scroll,x+14,222,262,370)
	var list=VBoxContainer.new()
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for d in game.db.values():
		if not game.lab_allowed(d.id):continue
		if lab_filters[side]>0 and d.faction!=lab_filters[side]-1:
			continue
		var entry=Button.new()
		entry.text=("БОСС · " if d.get("boss",false) else "")+d.name
		entry.set_meta("unit_id",d.id)
		entry.custom_minimum_size=Vector2(244,48)
		entry.add_theme_font_size_override("font_size",18)
		entry.add_theme_stylebox_override("normal",style("325361" if d.id==id else "1b303e","e5bb6e" if d.id==id else "354d5c"))
		entry.pressed.connect(lab_select.bind(d.id,side))
		list.add_child(entry)

func lab_details(id,x):
	var d=game.db[id]
	var values=[d.hp,d.armor,d.damage,d.rate,d.speed,d.range].map(func(value): return str(value).trim_suffix(".0").replace(".",","))
	var stats="[b]%s[/b]\nЗдоровье: %s  ·  Броня: %s\nУрон: %s%s  ·  Атак/с: %s\nСкорость: %s м/с\nДальность: %s м\nСтоимость: %s" % [d.name,values[0],values[1],values[2]," (маг.)" if d.get("magic",false) else "",values[3],values[4],values[5],str(d.get("cost",0)).trim_suffix(".0") if d.faction<FactionRules.PLAYABLE_COUNT else "—"]
	if d.has("maxMana"):stats+="\n"+mana_stats(d)
	var tabs=TabContainer.new()
	place(tabs,x,414,294,190)
	tabs.add_theme_stylebox_override("panel",style("111e2af5","405b65"))
	var bar=tabs.get_tab_bar()
	bar.add_theme_font_size_override("font_size",15)
	bar.add_theme_stylebox_override("tab_selected",style("2c4858","8eaeae",4))
	bar.add_theme_stylebox_override("tab_unselected",style("172936","405b65",4))
	for pair in [["Характеристики",stats],["Способности",ability_text(id)],["Фракция",FactionRules.trait_text(int(d.faction)) if d.faction<FactionRules.PLAYABLE_COUNT else "Противник волн"]]:
		var content=RichTextLabel.new()
		content.name=pair[0]
		content.bbcode_enabled=true
		content.text=pair[1]
		content.scroll_active=true
		content.add_theme_font_size_override("normal_font_size",17)
		content.add_theme_color_override("default_color",Color(TEXT))
		tabs.add_child(content)

func lab_picker():
	lab_paused=false
	reset("lab_picker")
	world.duel_preview(lab_left,lab_right,game.db)
	panel(0,0,1280,88,INK,"354e5c",0)
	button("В меню",20,18,190,52,menu,false,21)
	caption("Проверка юнитов",226,10,828,65,38,GOLD,1,serif)
	caption("Выберите бойцов и сравните их в бою один на один",324,94,632,40,18,TEXT,1)
	lab_selector(0)
	lab_selector(1)
	caption(game.db[lab_left].name,330,146,295,44,23,TEXT,1,bold)
	caption(game.db[lab_right].name,655,146,295,44,23,TEXT,1,bold)
	caption("VS",602,262,76,50,27,GOLD,1,bold)
	for side in 2:
		var d=game.db[lab_left if side==0 else lab_right]
		var manual=side==0 and int(d.faction)!=FactionRules.CREATURES
		var tactic=Game.MovementRules.normalize(lab_movement[side],d,manual)
		var option=movement_options(d,tactic,330+side*326,370,294)
		option.name="LabMovement%d" % side
		option.set_item_disabled(3,not manual)
		option.item_selected.connect(set_lab_movement.bind(side))
	lab_details(lab_left,330)
	lab_details(lab_right,656)
	button("Начать проверку",407,626,466,62,start_lab,true,25)
	caption("Способности, призывы и улучшенные юниты доступны. Наград за проверку нет.",320,694,640,22,14,DIM,1)

func set_lab_movement(index,side):
	if page!="lab_picker":return
	var id=lab_left if side==0 else lab_right
	lab_movement[side]=Game.MovementRules.normalize(Game.MovementRules.TACTICS.keys()[index],game.db[id],side==0 and int(game.db[id].faction)!=FactionRules.CREATURES)

func start_lab():
	if not game.lab_allowed(lab_left) or not game.lab_allowed(lab_right):return
	lab_paused=false
	game=Game.new(2,Game.MODE_LAB)
	game.phase=Game.BATTLE
	game.rng.seed=1
	game.spawn(lab_left,0,Vector2(0,4),"nearest",true,lab_movement[0])
	game.spawn(lab_right,1,Vector2(0,-4),"nearest",true,lab_movement[1])
	show_fight()

func lab_battle_controls():
	panel(0,0,1280,84,INK,"354e5c",0).mouse_filter=Control.MOUSE_FILTER_STOP
	caption("Проверка юнитов",18,16,270,50,22,GOLD,0,bold)
	caption(game.db[lab_left].name+"  /  "+game.db[lab_right].name,290,16,668,50,22,TEXT,1)
	button("Выбрать бойцов",1000,16,258,52,lab_picker,false,20)
	lab_pause_button=button("Пауза",20,642,174,54,lab_toggle_pause)
	button("Повторить",208,642,184,54,start_lab)
	lab_speed_button=button("Скорость ×"+str(lab_speed).replace(".",","),407,642,228,54,lab_change_speed)

func lab_toggle_pause():
	lab_paused=not lab_paused
	lab_pause_button.text="Продолжить" if lab_paused else "Пауза"
	world.playback_speed=0.0 if lab_paused else lab_speed
	world.ability_fx.speed=world.playback_speed

func lab_change_speed():
	var speeds=[0.5,0.75,1.0,1.5]
	lab_speed=speeds[(speeds.find(lab_speed)+1)%speeds.size()]
	lab_speed_button.text="Скорость ×"+str(lab_speed).replace(".",",")

func lab_result():
	reset("lab_result")
	world.playback_speed=0
	world.ability_fx.speed=0
	var health=[0.0,0.0]
	var living=[0,0]
	for a in game.actors:
		health[a.side]+=maxf(a.hp,0)
		if a.hp>0:
			living[a.side]+=1
	var winner="Ничья" if health[0]<=0 and health[1]<=0 else "Победитель: "+game.db[lab_left if game.won else lab_right].name
	panel(238,164,804,397,"101d2af7","c7a263",14)
	caption("Результат проверки",260,182,760,50,26,DIM,1)
	caption(winner,260,235,760,70,31,GOLD,1,serif)
	caption("Время боя: %s с" % str(snappedf(game.elapsed,0.1)).trim_suffix(".0").replace(".",","),260,316,760,38,21,TEXT,1)
	caption("Выживших: %d / %d  ·  Осталось здоровья: %s / %s" % [living[0],living[1],str(snappedf(health[0],0.1)).trim_suffix(".0").replace(".",","),str(snappedf(health[1],0.1)).trim_suffix(".0").replace(".",",")],260,360,760,40,19,DIM,1)
	caption("Ваши: "+combat_side_total(0),260,402,760,24,16,GOLD,1)
	caption("Враг: "+combat_side_total(1),260,427,760,24,16,DIM,1)
	button("Повторить",264,457,226,62,start_lab,true,22)
	button("Другие бойцы",510,457,250,62,lab_picker,false,22)
	button("В меню",780,457,236,62,menu,false,22)

func confirm_sale(cell: int):
	var refund = game.sale_quote(cell)
	if refund < 0 or is_instance_valid(sell_overlay):
		return
	var match_at_quote = game
	var slot = game.board[cell]
	var id: String = slot.id
	# Cover the entire HUD so confirmation also captures taps outside the dialog.
	sell_overlay = panel(0,0,1280,720,"091723aa","091723",0)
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
		var point = world.camera.unproject_position(origin)
		var width = absf(world.camera.unproject_position(origin + Vector3.RIGHT * 0.59).x - point.x)
		var height = absf(world.camera.unproject_position(origin + Vector3.BACK * 0.59).y - point.y)
		cell_buttons[i].position = point - Vector2(width,height)
		cell_buttons[i].size = Vector2(width,height) * 2

func hud_blocks_camera(position: Vector2, parent: Node) -> bool:
	for child in parent.get_children():
		if child is Control and child.is_visible_in_tree():
			if child is OptionButton and child.get_popup().visible:
				return true
			if child.mouse_filter != Control.MOUSE_FILTER_IGNORE and not child.is_in_group("deployment_cell"):
				if child.get_global_rect().has_point(position):
					return true
			if hud_blocks_camera(position,child):
				return true
	return false

func _input(event):
	var camera_page = page in ["setup","fight"]
	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			camera_mouse_drag = event.pressed and camera_page and not hud_blocks_camera(event.position,hud)
			if camera_mouse_drag:
				get_viewport().set_input_as_handled()
		elif camera_page and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if not hud_blocks_camera(event.position,hud):
				world.zoom_camera(0.87 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/0.87,page=="fight")
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and camera_mouse_drag:
		if not (event.button_mask & MOUSE_BUTTON_MASK_RIGHT):
			camera_mouse_drag = false
		elif camera_page and not hud_blocks_camera(event.position,hud):
			world.pan_camera(event.relative,page=="fight")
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
			gesture_consumed = true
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
			world.zoom_camera(old.distance_to(other)/span,page=="fight")
		world.pan_camera((event.position-old)*0.5,page=="fight")
