extends RefCounted

const P=preload("res://ui/skin.gd")
const Game=preload("res://match.gd")

static func home(u):
	u.world.menu_scene()
	u.bleed(u.gradient(0,0,1280,720,[Color("08111fff"),Color("0b1525f0"),Color("101c312c"),Color("0c162217")]))
	u.bleed(u.gradient(0,0,1280,720,[Color("07132287"),Color("07132200"),Color("08111f00"),Color("08111ff0")],true))
	var avatar=u.flat_button(u.nickname,38,22,300,60,u.profile,20)
	avatar.icon=u.portrait("footman")
	avatar.expand_icon=true
	avatar.add_theme_constant_override("icon_max_width",54)
	u.dock(avatar,-1)
	u.dock(u.picture(P.icon("gem"),947,39,27,27),1).modulate=Color("bba8ff")
	u.dock(u.caption(str(u.crystals),987,27,172,50,22,P.LIGHT),1)
	u.dock(u.glyph(u.flat_button("",1178,24,60,56,u.options),"settings"),1).tooltip_text="Настройки"
	u.picture(P.icon("mark"),60,130,74,74).modulate=Color(P.ACCENT)
	u.caption("BATTLE",153,109,385,65,52,P.LIGHT,0,u.serif)
	u.caption("SPECTRA",151,160,395,70,54,P.ACCENT,0,u.serif)
	var play=u.glyph(u.button("Играть",62,266,420,76,u.play_modes,true,29),"play")
	u.pop_in(play)
	for i in 2:
		var b=u.flat_button(["Древо фракций","Проверка юнитов"][i],62,356+68*i,420,58,[u.roster.bind(0),u.open_lab][i],21)
		u.glyph(b,["tree","lab"][i])
	u.glyph(u.flat_button("Профиль",62,492,204,56,u.profile),"profile")
	u.glyph(u.flat_button("Настройки",276,492,206,56,u.options),"settings")
	u.flat_button("Об игре",62,637,132,50,u.about,17)
	u.flat_button("Discord",204,637,128,50,u.discord,17)
	if not OS.has_feature("mobile") and not OS.has_feature("web"):
		u.flat_button("Выход",342,637,140,50,u.leave,17)
	for i in 3:
		var side=[0,3,2][i]
		var x=580+i*210
		u.emblem(side,x,598,46,52)
		u.flat_button(u.FACTIONS[side],x+48,600,148,50,u.roster.bind(side),18)

static func modes(u):
	u.title_bar("Выбор режима",u.menu)
	var cfg=JSON.parse_string(FileAccess.get_file_as_string("res://Survival.json"))
	var rounds=int(u.game.rules.rounds)+1
	var cards=[
		["Тренировка с ИИ","PvE","farmer","boar","Побеждай существ, усиливай армию и сразись с ботом в финале.","%d раундов  ·  Волны" % rounds,u.choose],
		["Один на один с ботом","Дуэль с ИИ","knight","shadow_blade","Соперник собирает армию каждый раунд. Исход решает последний бой.","%d раундов  ·  4 уровня" % rounds,u.choose.bind(Game.MODE_DUEL)],
		["Выживание","Выживание","lich","dragon","Две локации и бесконечный бонусный натиск. Береги жизни.","%d волн  ·  %d жизней  ·  %d босса" % [cfg.waves.size(),cfg.lives,cfg.bossRewards.size()],u.choose.bind(Game.MODE_SURVIVAL)],
		["Сетевая битва","Сетевая битва","elf_leader","paladin","Матчи против других игроков пока недоступны.","В разработке",Callable()]]
	for i in cards.size():
		var entry=cards[i]
		var x=26+310*i
		var tint=[0,2,3,1][i]
		u.blocking(x,122,296,548)
		u.gradient(x+2,125,292,224,[Color(P.TINTS[tint]),Color(P.PANEL)],true)
		u.panel(x+24,124,70,3,P.SIDES[tint],"",1)
		u.picture(u.portrait(entry[3]),x+104,154,188,188).modulate=Color("a6b7ce")
		u.picture(u.portrait(entry[2]),x+6,152,200,200)
		u.caption(entry[1],x+17,350,264,48,25,P.LIGHT,0,u.serif)
		u.paragraph(entry[4],x+17,399,260,99,18).vertical_alignment=VERTICAL_ALIGNMENT_TOP
		u.caption(entry[5],x+15,518,268,43,16,P.SIDES[tint],1)
		var b=u.button(entry[0],x+14,586,268,62,entry[6] if i<3 else u.menu,i==0,18)
		b.disabled=i==3

static func factions(u,mode):
	u.title_bar("Выбор фракции",u.play_modes)
	u.from_mode=mode
	var duel=mode==Game.MODE_DUEL
	if duel:
		var opponents={-1:"Бот · случайная фракция"}
		for side in Game.FactionRules.playable():opponents[side]="Бот · "+u.FACTIONS[side]
		if not opponents.has(u.bot_selected_side):u.bot_selected_side=-1
		var opponent=u.tactic_options("Opponent",opponents,u.bot_selected_side,848,106,405)
		opponent.item_selected.connect(func(index):u.bot_selected_side=opponents.keys()[index])
		var difficulty=u.tactic_options("BotDifficulty",{"0":"Лёгкий","1":"Средний","2":"Сложный","3":"Эксперт"},str(u.bot_difficulty),593,106,243)
		difficulty.item_selected.connect(func(index):
			u.bot_difficulty=index
			u.save())
		u.caption("Дуэль с ИИ    /    Сложность и соперник",30,106,550,44,20,P.MUTED)
	else:
		u.caption("Выживание    /    Удержи все волны" if mode==Game.MODE_SURVIVAL else "PvE    /    Подготовь армию к финальному бою",30,103,1100,48,20,P.MUTED)
	for i in 4:
		var side=[0,2,3,1][i]
		var allowed=Game.FactionRules.allowed(side)
		var x=26+i*310
		var units=[["footman","paladin"],["orc"],["bones","lich"],["elf_scout","nature_lord"]][side]
		u.blocking(x,166,296,532)
		u.gradient(x+2,169,292,185,[Color(P.TINTS[side]),Color(P.PANEL)],true)
		u.emblem(side,x+16,182,50,57)
		for j in units.size():
			u.picture(u.portrait(units[j]),x+26+85*j,176,180,176).modulate=Color.WHITE if allowed else Color("998786")
		u.caption(u.FACTIONS[side],x+14,354,268,42,26,P.SIDES[side],0,u.serif)
		u.caption(["Строй и исцеление","Ярость в ближнем бою","Призыв и контроль","Стрелки и магия леса"][side],x+14,394,268,32,17)
		u.caption(Game.FactionRules.NAMES[side],x+14,430,268,30,18,["f9c875","d0a280","ccdaef","eacc83"][side])
		var desc=u.scroll_text(Game.FactionRules.DESCRIPTIONS[side],x+14,466,268,91)
		desc.add_theme_font_size_override("normal_font_size",16)
		desc.add_theme_color_override("default_color",Color(P.MUTED))
		u.glyph(u.flat_button("Древо" if allowed else "Древо развития",x+14,570,268,47,u.roster.bind(side),17),"tree")
		var play=u.button(u.FACTIONS[side] if allowed else "В разработке",x+14,627,268,54,u.begin.bind(side,mode),allowed,20)
		play.disabled=not allowed
