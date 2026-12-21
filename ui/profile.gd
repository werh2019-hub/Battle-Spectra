extends RefCounted
const P=preload("res://ui/skin.gd")
const Journal=preload("res://ui/journal.gd")
const Combat=preload("res://ui/combat.gd")

static func show(u,history):
	u.reset("profile")
	u.title_bar("Профиль",u.menu)
	var cfg=u.settings
	var count=Journal.read(cfg,"matches",0)
	var wins=Journal.read(cfg,"wins",0)
	var losses=Journal.read(cfg,"losses",0)
	var frequent="—"
	var top=0
	for i in u.FACTIONS.size():
		var matches=Journal.read(cfg,"faction_"+str(i),0)
		if matches>top:
			frequent=u.FACTIONS[i]
			top=matches
	u.blocking(26,115,376,573)
	u.gradient(29,118,370,224,[Color(P.TINTS[0]),Color(P.PANEL)],true)
	u.picture(u.portrait("footman"),85,123,258,237)
	var edit=u.place(LineEdit.new(),50,372,328,56)
	edit.text=u.nickname
	edit.name="Nickname"
	edit.max_length=18
	edit.alignment=HORIZONTAL_ALIGNMENT_CENTER
	u.button("Сохранить имя",50,441,328,52,func():
		var value=edit.text.strip_edges()
		if not value.is_empty():
			u.nickname=value
			u.save()
		edit.text=u.nickname
		edit.release_focus(),true,18)
	u.picture(P.icon("gem"),72,523,31,31).modulate=Color("bba8ff")
	u.caption("Кристаллы     %d" % u.crystals,119,511,260,56,20)
	u.caption("Любимая фракция",54,587,321,36,17,P.MUTED,1)
	u.caption(frequent,54,624,321,38,23,P.ACCENT,1)
	u.pill("Обзор",426,116,398,54,u.profile.bind(false),not history,19)
	u.pill("История матчей",836,116,417,54,u.profile.bind(true),history,19)
	if history:
		recent(u,cfg)
		return
	var values=[str(count),str(wins),str(losses),str(roundi(100.0*wins/count))+"%" if count>0 else "—"]
	for i in values.size():
		var x=426+210*i
		u.blocking(x,191,197,125)
		u.caption(["Матчи","Победы","Поражения","Доля побед"][i],x+8,204,181,38,17,P.MUTED,1)
		u.caption(values[i],x+6,245,185,49,30,[P.LIGHT,P.ACCENT,P.FOE,P.LIGHT][i],1,u.serif)
	u.blocking(426,337,826,352)
	u.caption("Личные рекорды",454,356,763,53,25,P.LIGHT,0,u.serif)
	var i=0
	for key in Journal.RECORDS:
		var value=Journal.read(cfg,key,0.0)
		var text=Combat.clock(value) if key=="duration" else str(int(value))
		if not cfg.has_section_key("journal",key):text="—"
		u.panel(457,423+i*60,756,1,P.LINE,"",0)
		u.caption(Journal.RECORDS[key],459,426+i*60,544,55,18,P.MUTED)
		u.caption(text,1006,426+i*60,203,55,21,P.COIN,2)
		i+=1

static func recent(u,cfg):
	var rows=Journal.history(cfg)
	if rows.is_empty():
		u.paragraph("Здесь появятся последние 20 завершённых матчей. Проверки юнитов не учитываются.",505,324,644,144,21,P.MUTED,1)
		return
	var scroll=u.place(ScrollContainer.new(),425,193,829,499)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var list=Control.new()
	scroll.add_child(list)
	list.custom_minimum_size=Vector2(805,rows.size()*149)
	var at=u.hud.get_child_count()
	for i in rows.size():
		var r=rows[i]
		var y=i*149
		var outcome=Journal.OUTCOMES[r.result]
		var stage=("Волна %d" % r.wave) if r.mode=="survival" else ("Раунд %d" % r.round)
		u.blocking(0,y,800,138)
		u.caption(Journal.MODES[r.mode]+"   /   "+u.FACTIONS[r.faction]+"   /   "+stage,19,y+8,589,40,20)
		u.caption(outcome,610,y+8,167,40,19,[P.FOE,P.ACCENT,P.MUTED][r.result],2)
		u.caption(r.date+"    ·    "+Combat.clock(r.duration),19,y+51,759,32,17,P.MUTED)
		var s=r.stats
		var info="Урон %s    Лечение %s    Убито %d    Умений %d    Призвано %d" % [u.combat_number(s.get("attack",0)+s.get("ability",0)),u.combat_number(s.get("heal",0)),s.get("kills",0),s.get("casts",0),s.get("summons",0)]
		u.caption(info,19,y+88,757,37,16,P.MUTED)
	for c in u.hud.get_children().slice(at):c.reparent(list,false)
