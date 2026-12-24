extends RefCounted
const Game=preload("res://match.gd")
const MODES={"duel":"Дуэль с ИИ","pve":"PvE","survival":"Выживание","lab":"Проверка"}
const OUTCOMES=["Поражение","Победа","Ничья"]
const RECORDS={"wave":"Пройдено волн","gold":"Золото за натиск","kills":"Убийства в натиске","duration":"Время в натиске"}
const SORT={"damage":"Урон","heal":"Лечение","kills":"Убийства","ability":"Урон умений","casts":"Применения","summons":"Призыв","received":"Получено","spent":"Мана","revives":"Воскрешения"}

static func rows(g):
	var result=[]
	for a in g.actors:
		result.append({"id":a.d.id,"side":a.side,"count":1,"number":a.actor_id+1,"stats":a.combat_stats.duplicate()})
	for old in g.retired_stats.values():result.append(old.duplicate(true))
	return result

static func table(snapshot,grouped,sort_key):
	var data=[]
	var by_type={}
	for row in snapshot.units:
		if not grouped:
			data.append(row.duplicate(true))
			continue
		var key=str(row.side)+row.id
		if not by_type.has(key):
			by_type[key]={"side":row.side,"id":row.id,"stats":{},"count":0}
			data.append(by_type[key])
		var entry=by_type[key]
		entry.count+=row.count
		for kind in row.stats:entry.stats[kind]=entry.stats.get(kind,0)+row.stats[kind]
	for row in data:row.stats.damage=row.stats.attack+row.stats.ability
	data.sort_custom(func(a,b):return a.stats[sort_key]>b.stats[sort_key])
	return data

static func read(cfg,key,default_value):
	var value=cfg.get_value("journal",key,default_value)
	if value is float and not is_finite(value):return default_value
	return value if typeof(value)==typeof(default_value) else default_value

static func record(cfg,key,score):
	if score<=read(cfg,key,0.0):return false
	cfg.set_value("journal",key,float(score))
	return true

# One settlement per completed round. The simulation has already paid all gold.
static func settle(u):
	var g=u.game
	if not g.result_snapshot.is_empty():return g.result_snapshot
	var final=g.final_round()
	var run=g.survival if g.mode==Game.MODE_SURVIVAL else null
	var bonus=run and run.bonus
	var crystals=g.reward if final and not run and g.mode!=Game.MODE_LAB else 0
	var paid=g.reward-crystals
	var base=0
	if not bonus and paid>0:base=int(g.rules.win if g.won else g.rules.loss)
	elif bonus and run.cfg.bonus.lossReward:base=int(g.rules.loss)
	var snap={"units":rows(g),"totals":g.combat_totals.duplicate(true),"seconds":g.elapsed,
		"base":base,"tax":paid-base,"coins":g.kill_gold,"crystals":crystals,"budget":g.gold,
		"wave":g.wave,"round":g.round_no,"outcome":2 if g.drawn else int(g.won),
		"bonus":bonus,"groups":g.cleared_groups,"records":[],"player":u.nickname,"faction":g.faction,
		"kills":run.kills if bonus else g.combat_totals[0].kills}
	if g.phase!=Game.RESULT:return snap
	g.result_snapshot=snap
	if g.mode==Game.MODE_LAB:return snap
	g.match_duration+=g.elapsed
	for key in g.combat_totals[0]:
		g.match_totals[key]=g.match_totals.get(key,0)+g.combat_totals[0][key]
	var cfg=u.settings
	if bonus:
		var scores={"gold":g.kill_gold,"kills":run.kills,"duration":g.elapsed}
		for key in scores:
			if record(cfg,key,scores[key]):snap.records.append(key)
	elif run and g.won:record(cfg,"wave",g.wave)
	if final and not g.match_recorded:
		g.match_recorded=true
		u.crystals+=crystals
		var outcome=int(run.cleared) if run else snap.outcome
		var field=["losses","wins","draws"][outcome]
		for key in ["matches",field,"faction_"+str(g.faction)]:
			cfg.set_value("journal",key,read(cfg,key,0)+1)
		var recent=history(cfg)
		recent.push_front({"date":Time.get_datetime_string_from_system(false,true),"mode":g.mode,"faction":g.faction,
			"result":outcome,"duration":g.match_duration,"wave":g.wave,"round":g.round_no,"stats":g.match_totals.duplicate()})
		cfg.set_value("journal","history",recent.slice(0,20))
	if final or run:u.save()
	return snap

static func valid_stat(value):
	return (value is int or (value is float and is_finite(value))) and value>=0

static func history(cfg):
	var entries=[]
	for row in read(cfg,"history",[]):
		if not row is Dictionary or not row.has_all(["date","mode","faction","duration","wave","round","result","stats"]):continue
		if not row.mode is String or not row.result is int or not row.faction is int:continue
		if not MODES.has(row.mode) or row.result not in [0,1,2] or row.faction not in [0,1,2,3]:continue
		if not row.stats is Dictionary or not row.date is String:continue
		if not valid_stat(row.duration) or not row.wave is int or not row.round is int:continue
		if not row.stats.values().all(valid_stat):continue
		entries.append(row)
		if entries.size()==20:break
	return entries
