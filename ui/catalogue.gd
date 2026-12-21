extends RefCounted
const TreeMap=preload("res://ui/tree_map.gd")
const P=preload("res://ui/skin.gd")
const Game=preload("res://match.gd")

static func draw(u,side):
	u.reset("roster")
	u.get_node("/root/AudioManager").play_faction(side)
	u.title_bar("Древо фракций",u.menu if u.from_mode.is_empty() else u.choose.bind(u.from_mode))
	var categories=u.FACTIONS+["Существа и боссы"]
	for i in categories.size():
		u.pill(categories[i],26+i*248,102,236,51,u.roster.bind(i),side==i,18)
	if side==Game.FactionRules.CREATURES:
		creatures(u)
		return
	var tint=P.SIDES[side]
	u.emblem(side,33,163,51,55)
	u.paragraph(Game.FactionRules.trait_text(side),95,157,820,75,16,tint)
	var map=u.place(TreeMap.new(),26,239,1228,454)
	map.name="TreeMap"
	u.button("−",944,173,65,51,map.magnify.bind(0.8),false,25)
	u.button("+",1018,173,65,51,map.magnify.bind(1.25),false,25)
	u.button("Сбросить",1093,173,161,51,map.home,false,17)
	var left=0.0
	var depth=1
	for d in u.game.rules.units:
		if d.faction!=side or not d.shop:continue
		branch(u,map.canvas,d.id,left,0,side)
		left+=u.tree_span(d.id)+22
		depth=maxi(depth,u.tree_depth(d.id))
	map.canvas.size=Vector2(left-22,depth*183-26)
	map.home()

static func branch(u,canvas,id,left,depth,side):
	var span=u.tree_span(id)
	var center=left+span*0.5
	var top=6+depth*183
	var child_left=left
	for child in u.game.db[id].next:
		var child_center=child_left+u.tree_span(child)*0.5
		u.tree_arrow(canvas,Vector2(center,top+143),Vector2(child_center,top+178))
		branch(u,canvas,child,child_left,depth+1,side)
		child_left+=u.tree_span(child)
	var d=u.game.db[id]
	var b=u.button("",0,0,190,143,u.unit_sheet.bind(id,side))
	b.reparent(canvas,false)
	b.position=Vector2(center-95,top)
	b.set_meta("unit_id",id)
	b.add_theme_stylebox_override("normal",u.style(P.TINTS[side],P.SIDES[side]))
	var at=u.hud.get_child_count()
	u.picture(u.portrait(id),51,0,88,84)
	u.paragraph(d.name,5,79,180,39,15,P.LIGHT,1)
	u.caption(("Купить · " if d.shop else "+ ")+str(int(d.cost)),3,117,184,23,15,P.COIN,1)
	for c in u.hud.get_children().slice(at):c.reparent(b,false)

static func creatures(u):
	u.caption("Состав волн и боссы   /   Открой карточку для проверки в бою",35,161,1216,53,19,P.MUTED)
	var scroll=u.place(ScrollContainer.new(),28,222,1228,468)
	var grid=GridContainer.new()
	grid.columns=5
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",12)
	scroll.add_child(grid)
	for d in u.game.db.values():
		if int(d.faction)!=Game.FactionRules.CREATURES:continue
		var b=u.button(d.name+"\n"+("Босс" if d.get("boss",false) else "Существо"),0,0,228,174,u.unit_sheet.bind(d.id,4),false,16)
		b.custom_minimum_size=Vector2(228,174)
		b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
		b.icon=u.portrait(d.id)
		b.expand_icon=true
		b.add_theme_constant_override("icon_max_width",101)
		b.set_meta("unit_id",d.id)
		b.reparent(grid,false)

static func sheet(u,id,side):
	u.reset("unit_sheet")
	var d=u.game.db[id]
	var creature=side==Game.FactionRules.CREATURES
	u.backdrop()
	u.button("← К существам" if creature else "← К фракции",27,23,223,56,u.roster.bind(side),false,18)
	u.caption(d.name,285,18,914,65,34,P.LIGHT,0,u.serif)
	u.gradient(28,107,436,500,[Color(P.TINTS[side]),Color(P.INK)],true)
	u.picture(u.portrait(id),47,144,400,386)
	if not creature:u.emblem(side,45,121,58,66)
	u.caption(("Существа" if creature else u.FACTIONS[side])+"    /    "+u.role(d),38,541,414,56,21,P.SIDES[side],1)
	u.blocking(484,107,769,202)
	var labels=["Здоровье","Маг. урон" if d.get("magic",false) else "Урон","Защита","Атак/с","Скорость, м/с","Дальность, м"]
	var values=[d.hp,d.damage,d.armor,d.rate,d.speed,d.range]
	for i in 6:
		var x=508+(i%3)*242
		var y=122+(i/3)*89
		u.caption(labels[i],x,y,220,30,17,P.MUTED)
		u.caption(u.combat_number(values[i]),x,y+31,220,40,25)
	u.blocking(484,325,769,278)
	u.caption("Способности",507,339,716,41,24,P.ACCENT)
	var text=u.unit_ability_card(d)
	if d.get("description","")!="":text+="\n\n"+d.description
	if not creature:
		var parents=u.game.rules.units.filter(func(c):return id in c.next)
		if parents:text+="\n\nПредыдущая ступень · "+", ".join(parents.map(func(c):return c.name))
		if d.next:text+="\nДалее · "+", ".join(d.next.map(func(n):return u.game.db[n].name+" ("+str(int(u.game.db[n].cost))+")"))
		text+="\n\n"+Game.FactionRules.trait_text(side)
	u.scroll_text(text,508,391,720,194)
	if not creature:
		var costs=u.game.acquisition_costs(id,[])
		var info=("Покупка" if d.shop else "Улучшение")+" · %d     /     Весь путь · %s" % [d.cost," – ".join(costs.map(func(c):return str(c)))]
		if d.get("armyLimit",0)>0:info+="     /     Лимит · %d" % d.armyLimit
		u.caption(info,40,624,816,62,19,P.COIN)
	else:u.caption("Босс" if d.get("boss",false) else "Существо волн",40,624,780,62,22,P.COIN)
	var available=u.game.lab_allowed(id)
	var test=u.button("Проверить юнита" if available else "В разработке",877,622,375,64,u.test_unit.bind(id,creature),available,20)
	test.disabled=not available
