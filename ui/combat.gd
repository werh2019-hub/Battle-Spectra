extends RefCounted
const P=preload("res://ui/skin.gd")
const Game=preload("res://match.gd")
const Prep=preload("res://ui/preparation.gd")
const EFFECTS={"stun":"Оглушение","root":"Обездвиживание","fear":"Страх","invisible":"Невидимость","daze":"Дезориентация","flight":"Полёт","weaken":"Ослабление","wind_time":"Покров ветра","frost":"Лёд","chill":"Холод","control":"Вселение","poison":"Яд","bleed":"Кровотечение","slow_time":"Замедление","curse":"Проклятие","shout":"Вопль","buff":"Усиление","rage":"Ярость","cast_left":"Призыв","blade_time":"Быстрые клинки","gust_time":"Порыв ветра"}

static func clock(seconds):
	return "%02d:%02d" % [int(seconds)/60,int(seconds)%60]

static func draw(u):
	var g=u.game
	var run=g.survival if not u.lab_active else null
	var bonus=run and run.bonus
	var title="Проверка юнитов" if u.lab_active else "Раунд %d / %d" % [g.round_no,g.rules.rounds+1]
	if run:title="Бонус · Натиск" if bonus else "Волна %d / %d" % [g.wave,run.waves.size()]
	u.dock(u.blocking(0,0,1280,78,"231c25f5" if bonus else "0b1522f2","",0),0)
	u.caption(title,22,4,231,36,21,P.COIN if bonus else P.LIGHT)
	u.timer_label=u.caption("",22,39,226,28,18,P.MUTED)
	u.alive_label=u.caption("",253,6,204,60,22,P.LIGHT,1)
	if not u.lab_active:
		u.picture(P.icon("coin"),481,22,30,30).modulate=Color(P.COIN)
		u.gold_label=u.caption("",523,3,216,38,23,P.COIN)
		u.bounty_label=u.caption("",523,39,220,30,17,P.ACCENT)
	else:
		u.button("Выбрать бойцов",475,13,247,51,u.lab_picker,false,17)
	if run:
		if not bonus:
			Prep.progress(u,22,70,193)
			u.bar(753,69,165,4,0,P.ACCENT)
			u.wave_bar=u.panel(753,69,1,4,P.ACCENT,"",2)
		u.survival_status=u.caption("",739,4,192,68,16,P.COIN if bonus else P.LIGHT,1)
		if bonus:
			u.dock(u.blocking(20,92,261,134,"201e2cef","9d7252"),-1)
			u.bonus_label=u.dock(u.caption("",32,101,238,116,20,P.COIN,1),-1)
	u.pause_button=u.glyph(u.button("Пауза",940,12,118,54,u.toggle_pause,false,16),"pause")
	u.speed_button=u.button(u.speed_name(u.battle_rate),1068,12,102,54,u.change_speed,false,18)
	u.pause_button.disabled=not u.local_controls
	u.speed_button.disabled=not u.local_controls
	u.glyph(u.button("",1180,12,75,54,u.open_game_menu),"menu").tooltip_text="Меню"
	u.dock(u.glyph(u.button("",20,649,68,54,u.reset_camera),"camera"),-1).tooltip_text="Сброс камеры"
	u.bars_button=u.dock(u.pill("Здоровье",98,649,144,54,u.toggle_health,u.preferences.health,17),-1)
	u.dock(u.glyph(u.button("Сводка",252,649,145,54,u.toggle_summary,false,17),"stats"),-1)
	if u.lab_active:u.dock(u.button("Повторить",1055,649,201,54,u.start_lab,false,18),1)
	u.summary_panel=u.blocking(20,453,742,181,"0f192aef")
	u.summary_panel.z_index=1
	var index=u.hud.get_child_count()
	u.combat_summary=u.caption("",36,463,708,61,16,P.ACCENT)
	u.combat_log=u.caption("",36,526,708,96,16)
	u.combat_log.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	u.attach_since(u.summary_panel,index)
	u.dock(u.summary_panel,-1).hide()

static func status(u):
	var g=u.game
	var live=[0,0]
	for a in g.actors:
		if a.hp>0:live[g.team(a)]+=1
	u.alive_label.text="Мы  %d   /   %d  Враг" % live
	u.timer_label.text=("Пауза   " if u.paused else "")+clock(g.elapsed)
	if u.lab_active:return
	u.gold_label.text=str(g.gold)
	u.bounty_label.text="+%d за убийства" % g.kill_gold
	if g.survival:
		var run=g.survival
		var kills=g.combat_totals[0].kills
		u.survival_status.text="%s\nЖизни %d  ·  Убито %d" % [run.location(g.wave).name,run.lives,kills]
		if not run.bonus:
			# Include splitting and newly summoned opponents in this wave's remaining force.
			u.wave_bar.size.x=165.0*kills/maxi(1,kills+live[1])
			u.wave_bar.visible=kills>0
		if run.bonus:
			u.bonus_label.text="+%d золота\nТролли  %d\nГруппы  %d" % [g.kill_gold,run.kills,g.cleared_groups]

static func inspector(u,a):
	u.inspected_actor=a
	if is_instance_valid(u.fight_inspector):u.dispose(u.fight_inspector)
	u.fight_inspector=u.blocking(773,93,488,537,"101c2cf9")
	u.fight_inspector.z_index=2
	var start=u.hud.get_child_count()
	var d=a.d
	u.picture(u.portrait(d.id),783,101,104,112)
	u.caption(d.name,896,104,291,39,20,P.LIGHT)
	u.actor_side=u.caption("",896,144,346,30,16,P.ACCENT)
	u.caption(u.role(d),896,174,337,31,16,P.MUTED)
	u.flat_button("×",1194,104,53,50,u.close_fight_inspector,27)
	u.inspect_tabs=[]
	var x=786
	for i in 3:
		var w=[170,151,128][i]
		var b=u.pill(["Характеристики","Способности","Статистика"][i],x,221,w,48,u.inspect_tab.bind(i),i==u.inspect_index,16)
		u.inspect_tabs.append(b)
		x+=w+6
	u.fight_inspector_text=u.scroll_text("",792,284,452,327)
	u.fight_inspector_text.add_theme_font_size_override("normal_font_size",17)
	u.attach_since(u.fight_inspector,start)
	u.dock(u.fight_inspector,1)
	u.pop_in(u.fight_inspector)
	u.fight_inspector_description=u.ability_text(d.id)
	refresh(u)

static func refresh(u):
	var a=u.inspected_actor
	if a==null:return
	var g=u.game
	if a.hp<=0 or a.actor_id>=g.actors.size() or not is_same(a,g.actors[a.actor_id]):
		u.close_fight_inspector()
		return
	var d=a.d
	var faction=u.FACTIONS[d.faction] if d.faction<4 else "Существа"
	u.actor_side.text=faction+"   /   "+("Союзник" if g.team(a)==0 else "Противник")
	var lines=PackedStringArray(["[color=#83e6c5]Здоровье   %s / %s[/color]" % [u.combat_number(a.hp),u.combat_number(d.hp)]])
	if a.has("mana"):lines.append("[color=#8dbfff]Мана   %s / %s    +%s/с[/color]" % [u.combat_number(a.mana),u.combat_number(d.maxMana),u.combat_number(d.manaRegen)])
	if u.inspect_index==0:
		var base=d.damage
		if not d.get("magic",false):base+=(1 if a.rage>0 else 0)+(a.bonus if a.buff>0 else 0)
		var damage=base*a.aura_damage*(g.rules.enemyAbilities.undead.damageMultiplier if a.weaken>0 else 1.0)
		lines.append("\nУрон %s    Защита %s    Атак/с %s" % [u.combat_number(damage),u.combat_number(g.current_armor(a)),u.combat_number(d.rate*g.attack_speed_factor(a))])
		lines.append("Скорость %s м/с   Дальность %s м" % [u.combat_number(d.speed*a.aura_move),u.combat_number(d.range*a.get("aura_range",1.0))])
		lines.append("\nЦель · "+Game.TARGET_PRIORITIES[g.get_target_priority(a)])
		lines.append("Движение · "+Game.MovementRules.TACTICS[a.movementTactic])
		if Game.MovementRules.STATES.has(a.move_state):lines.append(Game.MovementRules.STATES[a.move_state])
		for key in EFFECTS:
			var time=a.get(key,0.0)
			if time>0:lines.append(EFFECTS[key]+(" · %s с" % u.combat_number(time) if time<999 else ""))
		if a.get("mist",false):lines.append("Туман")
		for key in ["aura_damage","aura_rate","aura_move","aura_range"]:
			if not is_equal_approx(a.get(key,1.0),1.0):
				lines.append({"aura_damage":"Урон","aura_rate":"Темп атаки","aura_move":"Скорость","aura_range":"Дальность"}[key]+" × "+u.combat_number(a[key]))
		if a.aura_armor>0:lines.append("Защита +"+u.combat_number(a.aura_armor))
	if u.inspect_index!=2:
		var active=d.get("manaCosts",{}).keys()
		if d.id=="boar":active.append("boar")
		if "rage" in d.skills:active.append("rage")
		for id in active:
			var wait=g.ability_cooldown(a,id)
			if not g.abilities_ready():wait=maxf(wait,g.rules.initialAbilityDelay-g.elapsed)
			var state="Готово по таймеру"
			if wait>0.00001:state=u.combat_number(ceilf(wait*10-0.00001)/10)+" с"
			elif not g.can_use_ability(a,id):state="Мало маны"
			elif a.stun>0 or a.get("mist",false) or a.cast_left>0 or a.charging>0:state="Занят"
			lines.append("✦ "+u.ACTIVE_NAMES.get(id,"Ярость")+" · "+state)
		if u.inspect_index==1:
			for ability in u.fight_inspector_description.split("\n\n"):
				var icon="[color=#8dbfff]✦[/color]" if "активная" in ability else "[color=#83e6c5]◇[/color]"
				lines.append("\n"+icon+"  "+ability)
	else:
		var s=a.combat_stats
		lines.append("\nНанесено   %s     Получено   %s" % [u.combat_number(s.attack+s.ability),u.combat_number(s.received)])
		lines.append("Атаки   %s     Способности   %s" % [u.combat_number(s.attack),u.combat_number(s.ability)])
		lines.append("Лечение   %s     Убийства   %d" % [u.combat_number(s.heal),s.kills])
		lines.append("Применений   %d     Затраты маны   %d" % [s.casts,s.spent])
		lines.append("Призвано   %d     Воскрешено   %d" % [s.summons,s.revives])
	var value="\n".join(lines)
	var text=u.fight_inspector_text
	if text.text!=value:
		var scroll=text.get_v_scroll_bar()
		var offset=scroll.value
		text.text=value
		scroll.value=offset
