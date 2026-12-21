extends RefCounted
const P=preload("res://ui/skin.gd")
const Journal=preload("res://ui/journal.gd")
const Card=preload("res://ui/bonus_card.gd")
const Combat=preload("res://ui/combat.gd")

static func show(u):
	var g=u.game
	var lab=g.mode==g.MODE_LAB
	var run=g.survival if g.mode==g.MODE_SURVIVAL else null
	var s=Journal.settle(u)
	u.reset("lab_result" if lab else "result")
	u.backdrop()
	var heading=Journal.OUTCOMES[s.outcome]
	var subtitle="Раунд %d / %d" % [g.round_no,g.rules.rounds+1]
	var action="Следующий раунд"
	var encounter={}
	if lab:
		var living=[0,0]
		var hp=[0.0,0.0]
		for a in g.actors:
			if a.hp>0:
				living[a.side]+=1
				hp[a.side]+=a.hp
		heading="Ничья" if not living[0] and not living[1] else ("Победа слева" if g.won else "Победа справа")+" · "+g.db[u.lab_left if g.won else u.lab_right].name
		subtitle="Выжило %d : %d   ·   HP %s : %s" % [living[0],living[1],u.combat_number(hp[0]),u.combat_number(hp[1])]
	elif run:
		encounter=run.encounter_preview(g,true)
		subtitle="Волна %d / %d   ·   %s" % [g.wave,run.waves.size(),run.location(g.wave).name]
		if run.cleared:heading="Выживание пройдено"
		elif run.lives<=0:heading="Жизни закончились"
		elif s.bonus:heading="Натиск завершён"
		if encounter:
			if encounter.bonus:action="Начать бонусный натиск"
			elif encounter.repeat:action="Повторить волну"
			else:action="К волне %d" % encounter.wave
	elif g.mode==g.MODE_DUEL:subtitle+="   ·   Дуэль %d : %d" % [g.score[0],g.score[1]]
	elif not g.final_round():subtitle+="   ·   "+("Впереди финал" if g.round_no==g.rules.rounds else ("Следующая волна" if g.won else "Повтор волны"))
	if g.final_round():action="В главное меню"
	u.picture(P.icon("mark"),35,32,57,57).modulate=Color(P.ACCENT)
	u.caption(heading,115,16,905,62,28 if heading.length()>34 else 34,P.FOE if s.outcome==0 and not s.bonus else P.LIGHT,0,u.serif)
	u.caption(subtitle,116,75,888,34,18,P.MUTED)
	u.caption(Combat.clock(s.seconds),1010,24,228,64,36,P.ACCENT,2)
	if s.bonus:
		bonus(u,s,encounter)
		return
	u.blocking(26,128,446,469)
	if lab:u.picture(u.portrait(u.lab_left),38,135,95,113)
	else:u.emblem(g.faction,50,156,68,76)
	u.caption("Ваша сторона" if lab else u.FACTIONS[g.faction],138,151,314,50,24,P.LIGHT,0,u.serif)
	u.caption("Без наград" if lab else Journal.MODES[g.mode],138,199,304,35,18,P.MUTED)
	var lines=[]
	if lab:
		var team=s.totals[0]
		lines=[["Урон от атак",u.combat_number(team.attack)],["Урон от способностей",u.combat_number(team.ability)],["Лечение",u.combat_number(team.heal)],["Призвано",team.summons],["Воскрешено",team.revives]]
	else:
		lines=[["За убийства","+%d" % s.coins]]
		if run or not g.final_round():
			lines.append(["За раунд","+%d" % s.base])
			if s.tax>0:lines.append(["Налогообложение","+%d" % s.tax])
		else:lines.append(["Кристаллы","+%d" % s.crystals])
		if run:lines.append(["Жизни"+("  (−1)" if not g.won else ""),"%d / %d" % [run.lives,run.cfg.lives]])
		lines.append(["Бюджет",s.budget])
	for i in lines.size():
		var y=260+i*61
		u.panel(50,y,394,1,P.LINE,"",0)
		u.caption(lines[i][0],52,y+4,253,53,18,P.MUTED)
		u.caption(str(lines[i][1]),306,y+4,137,53,22,P.COIN if not lab else P.LIGHT,2)
	if encounter:u.show_wave_preview(encounter,Rect2(493,128,760,469))
	else:compare(u,s,493,128)
	u.glyph(u.button("Статистика",26,626,290,66,u.show_statistics),"stats")
	if lab:
		u.button("В меню",335,626,234,66,u.menu)
		u.button("Другие бойцы",591,626,319,66,u.lab_picker)
		u.button("Повторить",928,626,326,66,u.start_lab,true,21)
	else:
		if encounter:u.button("Сравнение армий",338,626,309,66,u.show_comparison)
		u.button(action,737,626,517,66,u.proceed,true,22)

static func compare(u,s,x,y):
	u.blocking(x,y,760,469)
	u.caption("Сравнение армий",x+29,y+18,703,54,25,P.LIGHT,0,u.serif)
	u.caption("Наши",x+30,y+77,300,33,18,P.ACCENT)
	u.caption("Противник",x+456,y+77,271,33,18,P.FOE,2)
	var metrics=["damage","heal","kills","casts","summons","revives"]
	for i in metrics.size():
		var key=metrics[i]
		var data=s.totals.map(func(t):return t.attack+t.ability if key=="damage" else t[key])
		var row=y+119+i*56
		u.caption(u.combat_number(data[0]),x+30,row,190,34,18)
		u.caption(Journal.SORT[key],x+220,row,320,34,17,P.MUTED,1)
		u.caption(u.combat_number(data[1]),x+540,row,186,34,18,P.LIGHT,2)
		var sum=data[0]+data[1]
		u.bar(x+30,row+37,696,6,0,P.ACCENT)
		if sum>0:
			var length=696.0*data[0]/sum
			if data[0]>0:u.panel(x+30,row+37,length,6,P.ACCENT,"",3)
			if data[1]>0:u.panel(x+30+length,row+37,696-length,6,P.FOE,"",3)

static func statistics(u,grouped,sort_key):
	u.close_overlay()
	u.overlay=u.modal("0a1220")
	var at=u.hud.get_child_count()
	u.caption("Эффективность",36,23,342,60,28,P.LIGHT,0,u.serif)
	u.pill("Бойцы",388,28,152,50,u.show_statistics.bind(false,sort_key),not grouped)
	u.pill("По типу",550,28,149,50,u.show_statistics.bind(true,sort_key),grouped)
	var sorter=u.tactic_options("Sort",Journal.SORT,sort_key,722,31,304)
	sorter.item_selected.connect(func(i):u.show_statistics(grouped,Journal.SORT.keys()[i]))
	u.button("Закрыть",1053,26,188,54,u.close_overlay)
	var keys=["damage","heal","kills","ability","casts","summons","revives","received","spent"]
	var labels=["Урон","Лечение","Убито","От умен.","Умений","Призыв","Воскр.","Получ.","Мана"]
	for i in keys.size():
		u.caption(labels[i],339+99*i,99,97,37,16,P.ACCENT if sort_key==keys[i] else P.MUTED,1)
	var scroll=u.place(ScrollContainer.new(),29,149,1225,536)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var canvas=Control.new()
	scroll.add_child(canvas)
	var rows=Journal.table(u.game.result_snapshot,grouped,sort_key)
	canvas.custom_minimum_size=Vector2(1198,rows.size()*55)
	var index=u.hud.get_child_count()
	for i in rows.size():
		var row=rows[i]
		var y=i*55
		u.panel(0,y,1198,52,P.PANEL if i%2==0 else "19283b","",5)
		var suffix=" × %d" % row.count if grouped or not row.has("number") else " #%d" % row.number
		u.caption(u.game.db[row.id].name+suffix,12,y,298,52,16,P.ACCENT if row.side==0 else P.FOE)
		for k in keys.size():u.caption(u.combat_number(row.stats[keys[k]]),310+99*k,y,97,52,16,P.LIGHT,1)
	for c in u.hud.get_children().slice(index):c.reparent(canvas,false)
	u.attach_since(u.overlay,at)

static func bonus(u,s,encounter):
	u.card_image=Card.new().generate(s,u.FACTIONS[s.faction])
	u.picture(ImageTexture.create_from_image(u.card_image),24,115,829,435)
	u.caption("Жизни сохранены   ·   %d / %d" % [u.game.survival.lives,u.game.survival.cfg.lives],30,555,750,39,18,P.MUTED)
	u.show_wave_preview(encounter,Rect2(871,115,385,477))
	u.export_status=u.paragraph("",28,587,1200,42,15,P.MUTED)
	u.button("Статистика",25,638,247,60,u.show_statistics)
	u.button("Поделиться результатом",286,638,402,60,u.export_card)
	u.button("К волне %d" % encounter.wave,846,638,410,60,u.proceed,true,21)
