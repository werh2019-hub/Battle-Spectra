extends RefCounted
const P=preload("res://ui/skin.gd")
const Segment=preload("res://ui/segmented.gd")
const SECTIONS=["Звук","Графика","Сражение","Интерфейс","Управление"]
const LEVELS=["Низкое","Среднее","Высокое"]

static func apply(u):
	var pref=u.preferences
	u.sensitivity=clampf(pref.sensitivity,0.5,2.0)
	u.get_viewport().msaa_3d=[Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X][pref.graphics]
	u.world.sun.shadow_enabled=pref.shadows
	u.world.quality_fx=pref.effects
	if u.page=="fight" and is_instance_valid(u.bars_button):
		u.bars_button.theme_type_variation="Selected" if pref.health else "Quiet"
		u.draw_fight(false)

static func show(u,section):
	var in_game=u.page in ["setup","fight"]
	if in_game:
		u.close_overlay()
		u.overlay=u.modal("080f1dfb")
		u.sync_playback()
	else:u.reset("options")
	var at=u.hud.get_child_count()
	u.title_bar("Настройки",u.leave_settings)
	for i in SECTIONS.size():
		u.pill(SECTIONS[i],28,128+i*78,286,65,u.options.bind(i),section==i,20)
	u.blocking(340,126,909,489)
	u.caption(SECTIONS[section],374,151,821,56,26,P.LIGHT,0,u.serif)
	match section:
		0:
			for i in 3:
				u.audio_slider(["Общая громкость","Музыка","Звуковые эффекты"][i],["master","music","sfx"][i],223+117*i)
		1:
			options(u,section,"graphics","Сглаживание 3D",LEVELS,222)
			options(u,section,"shadows","Тени",["Выкл.","Вкл."],347)
			options(u,section,"effects","Детализация искр при попадании",LEVELS,466)
		2:
			options(u,section,"speed","Скорость следующих сражений",u.SPEEDS.map(u.speed_name),237)
			u.paragraph("В текущем бою скорость меняется на верхней панели. Музыка, камера и время подготовки от неё не зависят.",377,385,777,115,20)
		3:
			for i in 3:options(u,section,["damage","health","mana"][i],["Числа урона и лечения","Полосы здоровья","Полосы маны"][i],["Выкл.","Вкл."],221+119*i)
		4:
			u.caption("Чувствительность камеры",379,231,584,43,21)
			var indicator=u.caption(str(roundi(u.sensitivity*100))+"%",1027,231,161,43,20,P.ACCENT,2)
			var slider=u.place(HSlider.new(),383,291,804,49)
			slider.min_value=50
			slider.max_value=200
			slider.value=roundi(u.sensitivity*100)
			slider.value_changed.connect(func(value):
				u.preferences.sensitivity=value/100.0
				indicator.text=str(int(value))+"%"
				u.sensitivity=u.preferences.sensitivity
				u.save())
			u.paragraph("На телефоне   ·   Коснись бойца для выбора. Одним пальцем перетаскивай карточку или бойца. Двумя пальцами перемещай и масштабируй поле.",381,349,807,120,18)
			u.paragraph("На компьютере   ·   Левой кнопкой выбирай и перемещай. Правой двигай камеру. Колесом меняй масштаб.",381,472,807,88,18)
	u.flat_button("Сбросить настройки",27,635,289,56,u.ask_restore.bind(section))
	u.caption("Изменения сохраняются автоматически",342,636,907,55,17,P.MUTED,2)
	if in_game:u.attach_since(u.overlay,at)

static func options(u,section,key,title,labels,y):
	u.caption(title,379,y,790,36,19,P.MUTED)
	var group=u.place(Segment.new(),379,y+43,821,56)
	group.name="Setting_"+key
	var value=u.preferences[key]
	group.build(u,labels,int(value),[],18)
	group.item_selected.connect(func(index):
		u.preferences[key]=bool(index) if value is bool else index
		apply(u)
		u.save())
