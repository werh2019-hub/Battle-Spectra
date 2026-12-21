extends RefCounted
const Game=preload("res://match.gd")
const P=preload("res://ui/skin.gd")
const Segment=preload("res://ui/segmented.gd")

static func header(u):
	var g=u.game
	var run=g.survival
	u.dock(u.blocking(0,0,1280,78,"0c1726f7","",0),0)
	u.emblem(g.faction,24,12,48,54)
	var title="Раунд %d / %d" % [g.round_no,g.rules.rounds+1]
	var info="Финал" if g.final_round() else "Волна %d" % g.wave
	if run:
		title="Волна %d / %d" % [g.wave,run.waves.size()]
		info=run.location(g.wave).name+"   ·   Жизни %d" % run.lives
		progress(u,84,71,286)
	elif g.mode==Game.MODE_DUEL:
		info="%s   ·   Счёт %d : %d" % [u.FACTIONS[g.bot_faction],g.score[0],g.score[1]]
	elif not g.final_round():info+="   ·   "+g.db[g.opposition()[0]].name
	u.caption(title,86,5,322,35,23,P.LIGHT)
	u.caption(info,86,38,338,29,16,P.MUTED)
	u.picture(P.icon("tree"),439,25,26,26).modulate=Color(P.MUTED)
	u.caption("%d / %d" % [g.board.size()-g.board.count(null),g.board.size()],478,9,120,58,22)
	u.picture(P.icon("coin"),619,24,29,29).modulate=Color(P.COIN)
	u.gold_label=u.caption(str(g.gold),661,9,196,58,26,P.COIN)
	u.timer_label=u.caption("",865,9,156,58,28,P.ACCENT,1)
	u.glyph(u.flat_button("",1084,12,68,54,u.reset_camera),"camera").tooltip_text="Сброс камеры"
	u.glyph(u.flat_button("",1164,12,86,54,u.open_game_menu),"menu").tooltip_text="Меню"
	if run:
		u.dock(u.button("Следующий противник",1016,92,242,50,u.toggle_wave_preview,false,16),1)
	elif g.mode==Game.MODE_DUEL:
		u.dock(u.button("Армия бота",1070,92,188,50,u.show_bot_army),1)

static func progress(u,x,y,width):
	var run=u.game.survival
	var n=run.waves.size()
	u.bar(x,y,width,4,float(u.game.wave)/n,P.ACCENT)
	for i in n:
		if run.cfg.bossRewards.has(run.waves[i].id):
			u.panel(x+width*(i+1)/n-4,y-3,9,10,P.COIN,"",3)

static func draw(u,note):
	header(u)
	var g=u.game
	var has=u.selected>=0 and g.board[u.selected]!=null
	if u.prep_tab in [1,2] and not has:u.prep_tab=0
	var y=646 if u.folded else 444
	u.dock(u.blocking(0,y,1280,720-y,"0b1422fa","",0),0)
	u.panel(24,y,1232,1,P.LINE,"",0)
	var names=["Магазин","Юнит","Приказы","Автоматизация"]
	var icons=["shop","profile","nearest","auto"]
	for i in 4:
		var b=u.pill(names[i],20+i*203,y+10,194,52,u.switch_prep.bind(i),i==u.prep_tab and not u.folded,17)
		u.glyph(b,icons[i])
		b.disabled=i in [1,2] and not has
	u.flat_button("Развернуть" if u.folded else "Свернуть",836,y+10,150,52,u.fold_prep,17)
	u.glyph(u.button("Начать бой",1004,y+8,256,56,u.start_battle,true,21),"play")
	u.hint=u.paragraph(note,18,103,186,124,16,P.LIGHT,1)
	u.hint.add_theme_color_override("font_outline_color",Color(P.INK))
	u.hint.add_theme_constant_override("outline_size",7)
	if u.folded:return
	match u.prep_tab:
		0:
			if not u.item.is_empty():purchase(u)
			else:shop(u)
		1:unit(u)
		2:orders(u)
		3:automation(u)

static func shop(u):
	var g=u.game
	var full=not g.board.has(null)
	u.caption("Все клетки заняты" if full else "Выбери бойца или перетащи карточку вверх на свободную клетку",24,508,1220,35,17,P.MUTED)
	var scroll=u.place(ScrollContainer.new(),20,548,1240,164)
	scroll.name="Shop"
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	scroll.add_child(row)
	for d in g.rules.units:
		if not d.shop or d.faction!=g.faction:continue
		var b=u.button(d.name,0,0,325,142,u.pick.bind(d.id),false,19)
		b.custom_minimum_size=Vector2(325,142)
		b.reparent(row,false)
		b.set_meta("shop_id",d.id)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.icon=u.portrait(d.id)
		b.expand_icon=true
		b.add_theme_constant_override("icon_max_width",93)
		b.disabled=full or g.gold<d.cost or not g.army_limit_available(d.id)
		b.modulate=Color("abb3c1") if b.disabled else Color.WHITE
		var at=u.hud.get_child_count()
		u.caption(u.role(d),111,14,204,28,16,P.MUTED)
		u.picture(P.icon("coin"),111,102,22,22).modulate=Color(P.COIN)
		u.caption(str(int(d.cost)),142,96,170,34,20,P.COIN if not b.disabled else P.FOE)
		for child in u.hud.get_children().slice(at):child.reparent(b,false)
		u.shop_cards.append(b)

static func purchase(u):
	var d=u.game.db[u.item]
	u.picture(u.portrait(d.id),22,520,156,166)
	u.caption(d.name,192,523,371,39,22)
	u.caption(u.role(d),192,563,352,32,17,P.ACCENT)
	u.paragraph(u.brief(d),192,600,365,90,16)
	var next=d.next.map(func(id):return u.game.db[id].name+" · "+str(int(u.game.db[id].cost)))
	u.scroll_text(u.unit_ability_card(d)+("\n\nУлучшения\n"+"   /   ".join(next) if next else ""),568,528,392,158)
	u.button("Выбери клетку" if u.placing else "Купить · %d" % d.cost,982,537,272,68,u.arm_purchase,true,20).disabled=u.placing
	u.flat_button("Отмена",982,618,272,58,u.switch_prep.bind(0))

static func unit(u):
	var slot=u.game.board[u.selected]
	var d=u.game.db[slot.id]
	u.picture(u.portrait(d.id),18,525,114,110)
	u.caption(d.name,142,514,367,39,21)
	u.caption(u.role(d),142,553,350,30,16,P.ACCENT)
	u.paragraph(u.brief(d),142,580,370,75,16)
	u.button("Продать · %d" % u.game.sale_quote(u.selected),20,656,193,50,u.confirm_sale.bind(u.selected),false,17).disabled=u.game.sale_quote(u.selected)<0
	u.flat_button("Способности",223,656,170,50,u.unit_info.bind(d.id),17)
	u.caption("Цель · "+Game.TARGET_PRIORITIES[Game.get_target_priority(slot)],522,514,354,32,16,P.MUTED)
	u.caption(Game.MovementRules.TACTICS[u.game.get_movement_tactic(slot)],874,514,353,32,16,P.ACCENT,2)
	if d.next.is_empty():
		u.scroll_text(u.unit_ability_card(d),522,555,725,141)
		return
	var w=730.0/d.next.size()
	for i in d.next.size():
		var new_unit=u.game.db[d.next[i]]
		var b=u.button(new_unit.name+"\n"+u.role(new_unit)+"\n+ "+str(int(new_unit.cost))+" зол.",516+i*w,557,w-10,140,u.unit_info.bind(new_unit.id,true),false,16)
		b.icon=u.portrait(new_unit.id)
		b.expand_icon=true
		b.add_theme_constant_override("icon_max_width",clampf(w-210,34,96))
		if new_unit.cost>u.game.gold or not u.game.army_limit_available(new_unit.id):b.modulate=Color("b5bace")

static func orders(u):
	var cell=u.selected
	var slot=u.game.board[cell]
	var cells=u.game.order_cells(cell,u.order_scope)
	var scopes=["one","type","all"]
	var scope=u.place(Segment.new(),22,519,490,44)
	scope.name="OrderScope"
	scope.build(u,["Одному","Типу","Всей армии"],scopes.find(u.order_scope))
	scope.item_selected.connect(u.change_order_scope.bind(scopes))
	var multi=u.order_scope!="one"
	var excluded=0
	if u.order_field=="movementTactic" and u.order_value=="kite":
		for index in cells:
			if u.game.db[u.game.board[index].id].range<=3:excluded+=1
	var label=u.game.db[slot.id].name if not multi else "Получат · %d    Пропуск · %d" % [cells.size()-excluded,excluded]
	u.caption(label,535,519,463,44,18,P.MUTED)
	if multi:
		var apply=u.button("Применить",1010,515,244,52,u.apply_bulk_order,true)
		apply.name="ApplyOrders"
		apply.disabled=u.order_value.is_empty() or excluded==cells.size()
	else:u.caption("1 боец   ·   Сразу",1000,519,234,44,17,P.ACCENT,2)
	for i in 2:
		var field=["targetPriority","movementTactic"][i]
		var ids=(Game.TARGET_PRIORITIES if i==0 else Game.MovementRules.TACTICS).keys()
		var labels=Game.TARGET_PRIORITIES.values() if i==0 else ["Прямо","Левый фланг","Правый фланг","Удержание","Отход и огонь"]
		var value=Game.get_target_priority(slot) if i==0 else u.game.get_movement_tactic(slot)
		if multi:value=u.order_value if u.order_field==field else ""
		var y=576+i*65
		u.caption(["Цель","Движение"][i],24,y,140,56,18,P.MUTED)
		var choice=u.place(Segment.new(),166,y,1088,56)
		choice.name=["TargetPriority","MovementTactic"][i]
		choice.build(u,labels,ids.find(value),ids,16)
		if i==0:choice.item_selected.connect(u.set_selected_priority.bind(cell,slot,ids))
		else:
			choice.set_item_disabled(4,not cells.any(func(n):return u.game.db[u.game.board[n].id].range>3))
			choice.entries[4].tooltip_text=Game.MovementRules.DESCRIPTIONS.kite
			choice.item_selected.connect(u.set_selected_movement.bind(cell,slot,null))

static func automation(u):
	var titles=["Авторасстановка","Автоприказы","Отменить действие"]
	var tips=["Переместить бойцов с учётом их ролей. Приказы останутся прежними.","Подобрать цель и движение для каждого бойца без перестановки.","Доступно до ручных изменений состава, приказов или позиций."]
	for i in 3:
		var x=24+i*416
		var b=u.button(titles[i],x,537,395,66,[u.auto_place,u.auto_orders,u.undo_orders][i])
		b.disabled=u.game.preparation_undo.is_empty() if i==2 else not u.game.board.any(func(s):return s!=null)
		u.paragraph(tips[i],x+10,612,375,77,17,P.MUTED,1)
