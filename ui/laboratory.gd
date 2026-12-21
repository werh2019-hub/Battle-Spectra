extends RefCounted
const Game=preload("res://match.gd")
const P=preload("res://ui/skin.gd")

static func cap(u,id):
	var unit=u.game.db[id]
	var limit=int(unit.get("armyLimit",0))
	if unit.get("boss",false):limit=1
	return mini(u.game.board.size(),limit) if limit>0 else u.game.board.size()

static func draw(u):
	u.reset("lab_picker")
	u.world.duel_preview(u.lab_left,u.lab_right,u.game.db)
	u.bleed(u.gradient(0,0,1280,720,[Color("05122444"),Color("08142100"),Color("0714218e")],true))
	u.dock(u.blocking(0,0,1280,82,P.INK,"",0),0)
	u.flat_button("В меню",20,14,166,54,u.menu)
	u.caption("Проверка юнитов",210,6,860,68,31,P.LIGHT,1,u.serif)
	u.caption("Без наград",1050,14,204,52,17,P.MUTED,2)
	for side in 2:
		selector(u,side)
		team(u,side)
	u.dock(u.blocking(0,636,1280,84,"0b1524f5","",0),0)
	u.button("Начать проверку",387,649,506,58,u.start_lab,true,22)
	u.caption("Ваша сторона",27,650,300,56,19,P.ACCENT)
	u.caption("Противник",953,650,300,56,19,P.FOE,2)

static func selector(u,side):
	var x=16 if side==0 else 972
	var current=u.lab_left if side==0 else u.lab_right
	u.blocking(x,96,292,527,"101b2cf7")
	var lookup=u.place(LineEdit.new(),x+12,108,268,50)
	lookup.name="LabSearch%d" % side
	lookup.placeholder_text="Найти бойца"
	lookup.text=u.lab_search[side]
	lookup.clear_button_enabled=true
	lookup.max_length=48
	var factions={0:"Все фракции",1:"Люди",2:"Орки",3:"Нежить",4:"Эльфы",5:"Существа и боссы"}
	var filter=u.tactic_options("LabFaction%d" % side,factions,u.lab_filters[side],x+12,168,268)
	for i in u.FACTIONS.size():filter.set_item_disabled(i+1,not Game.FactionRules.allowed(i))
	filter.item_selected.connect(u.lab_filter.bind(side))
	var roles={0:"Все типы",1:"Ближний бой",2:"Дальний бой",3:"Магия",4:"Боссы",5:"Призыв"}
	var type=u.tactic_options("LabRole%d" % side,roles,u.lab_roles[side],x+12,221,268)
	var scroll=u.place(ScrollContainer.new(),x+12,278,270,329)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.name="LabScroll%d" % side
	var list=VBoxContainer.new()
	list.name="LabUnits%d" % side
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for d in u.game.db.values():
		if not u.game.lab_allowed(d.id):continue
		if u.lab_filters[side]>0 and d.faction!=u.lab_filters[side]-1:continue
		var entry=Button.new()
		entry.text=("Босс · " if d.get("boss",false) else "")+d.name
		entry.clip_text=true
		entry.set_meta("unit_id",d.id)
		entry.custom_minimum_size=Vector2(248,50)
		entry.add_theme_font_size_override("font_size",16)
		entry.theme_type_variation="Selected" if d.id==current else "Quiet"
		entry.pressed.connect(u.lab_select.bind(d.id,side))
		list.add_child(entry)
	list.add_child(Label.new())
	list.get_child(-1).text="Нет совпадений"
	lookup.text_changed.connect(func(value):
		scroll.scroll_vertical=0
		u.lab_search[side]=value
		filter_list(u,list,side))
	type.item_selected.connect(func(index):
		scroll.scroll_vertical=0
		u.lab_roles[side]=index
		filter_list(u,list,side))
	filter_list(u,list,side)

static func filter_list(u,list,side):
	var found=0
	var query=u.lab_search[side].to_lower().strip_edges()
	for entry in list.get_children():
		if not entry is Button:continue
		var d=u.game.db[entry.get_meta("unit_id")]
		var valid=[true,d.range<=3,d.range>3,d.get("magic",false),d.get("boss",false),u.role(d)=="Призыватель"]
		entry.visible=valid[u.lab_roles[side]] and (query.is_empty() or d.name.to_lower().contains(query))
		if entry.visible:found+=1
	list.get_child(-1).visible=found==0

static func team(u,side):
	var id=u.lab_left if side==0 else u.lab_right
	var d=u.game.db[id]
	var x=320+326*side
	u.blocking(x,96,314,105,"111d2df2")
	u.picture(u.portrait(id),x+5,104,79,89)
	u.caption(d.name,x+84,102,224,36,17,P.FOE if side else P.ACCENT)
	var limit=cap(u,id)
	u.lab_count[side]=clampi(u.lab_count[side],1,limit)
	var count=u.caption(str(u.lab_count[side]),x+148,144,69,47,22,P.LIGHT,1)
	for delta in [-1,1]:
		var adjust=u.flat_button("−" if delta<0 else "+",x+(88 if delta<0 else 225),144,59,47,func():
			u.lab_count[side]=clampi(u.lab_count[side]+delta,1,limit)
			count.text=str(u.lab_count[side])
		,24)
		adjust.disabled=limit==1
	u.blocking(x,405,314,218,"101b2cf7")
	var target=u.tactic_options("LabTarget%d" % side,Game.TARGET_PRIORITIES,u.lab_priority[side],x+9,414,296)
	target.item_selected.connect(func(i):u.lab_priority[side]=Game.TARGET_PRIORITIES.keys()[i])
	var manual=side==0 and int(d.faction)!=Game.FactionRules.CREATURES
	u.lab_movement[side]=Game.MovementRules.normalize(u.lab_movement[side],d,manual)
	var move=u.movement_options(d,u.lab_movement[side],x+9,466,296)
	move.name="LabMovement%d" % side
	move.set_item_disabled(3,not manual)
	move.item_selected.connect(u.set_lab_movement.bind(side))
	var role_text=u.role(d)+("   /   Магия" if d.get("magic",false) else "   /   Физический урон")
	var stats=u.scroll_text(role_text+"\n"+u.brief(d)+"\n\n"+u.ability_text(id)+"\n\n"+Game.FactionRules.trait_text(int(d.faction)),x+12,521,289,94)
	stats.add_theme_font_size_override("normal_font_size",15)

static func spawn_team(u,side,id):
	var amount=clampi(u.lab_count[side],1,cap(u,id))
	var width=mini(8,ceili(sqrt(amount*1.6)))
	for i in amount:
		var row=i/width
		var n=mini(width,amount-row*width)
		var point=Vector2((i%width-(n-1)*0.5)*1.25,(4+row*1.25)*(1 if side==0 else -1))
		u.game.spawn(id,side,point,u.lab_priority[side],true,u.lab_movement[side])
