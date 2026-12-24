extends RefCounted

const FactionRules=preload("res://faction_rules.gd")
const HumanRules=preload("res://human_rules.gd")
const ElfRules=preload("res://elf_rules.gd")
const FormationRules=preload("res://formation_rules.gd")
const MovementRules=preload("res://movement_rules.gd")
const BotArmy=preload("res://bot_army.gd")
const Survival=preload("res://survival.gd")
const MODE_SURVIVAL="survival"
const MODE_LAB="lab"
var survival
const MODE_PVE="pve"
const MODE_DUEL="duel"
const PREP = 0
const BATTLE = 1
const RESULT = 2
const STEP = 0.05
const HALF_LENGTH = 20
const FIELD_MIN = Vector2(-5,-HALF_LENGTH)
const FIELD_MAX = Vector2(5,HALF_LENGTH)
# Keep rear ranks 4 m inside the boundary. Placement coordinates stay unchanged.
const DEPLOY_OFFSET = Vector2(0, HALF_LENGTH - 4 - 6)
const WAVE_FRONT = HALF_LENGTH - 7
const COLS = [3,4,2,5,1,6,0,7]
var rules = JSON.parse_string(FileAccess.get_file_as_string("res://Balance.json"))
var db = {}
var preparation_undo={}
var movement=MovementRules.new()
var faction: int
var gold: int
var board = []
var phase = PREP
var round_no = 1
var wave = 1
var remaining: float
var actors = []
var elapsed = 0.0
var accumulator = 0.0
var won = false
var reward = 0
var rng = RandomNumberGenerator.new()
var visual_events = []
var visual_sequence = 0
var pending_hits = []
var pending_spells=[]
var incoming_damage = {}
var ability_events=[]
var ability_sequence=0
var last_error=""
var mode=MODE_PVE
var bot=null
var bot_faction=-1
var bot_prepared_round=0
var bot_difficulty=0
var bot_history=[]
var duel_seed=0
var score=[0,0]
var draws=0
var drawn=false
var bot_reward=0
var kill_gold=0
var combat_events=[]
var retired_stats={}
var result_snapshot={}
var match_duration=0.0
var match_totals={}
var match_recorded=false
var bonus_groups={}
var cleared_groups=0
var bonus_sequence=0
const EXTRA_STATS=["kills","casts","spent","summons","revives"]
var combat_totals=[{"attack":0.0,"ability":0.0,"heal":0.0},{"attack":0.0,"ability":0.0,"heal":0.0}]

func _init(side = 2,match_mode=MODE_PVE,opponent_faction=-1,seed_value=0,difficulty=0):
	for t in combat_totals:
		for key in EXTRA_STATS:t[key]=0
	for unit in rules.units:
		db[unit.id] = unit
	var survival_config=Survival.register_monsters(self)
	faction = side if FactionRules.allowed(side) else -1
	gold = int(rules.start)
	remaining = rules.prepare
	board.resize(40)
	mode=match_mode
	bot_difficulty=clampi(difficulty,0,3)
	if mode in [MODE_SURVIVAL,MODE_LAB]:survival=Survival.new(self,survival_config)
	if mode==MODE_DUEL:
		duel_seed=seed_value if seed_value!=0 else randi()
		var faction_rng=RandomNumberGenerator.new()
		faction_rng.seed=duel_seed
		bot_faction=FactionRules.opponent(opponent_faction,faction_rng)
		if bot_faction<0:return
		bot=get_script().new(bot_faction)
		prepare_bot()

func prepare_bot():
	if mode!=MODE_DUEL or bot_prepared_round==round_no:return
	bot.round_no=round_no
	BotArmy.prepare(bot,round_no,duel_seed,bot_difficulty,bot_history)
	bot_prepared_round=round_no

func final_round():
	if survival:return survival.ended()
	return round_no > rules.rounds

func lab_allowed(id):
	var unit=db.get(id)
	return unit!=null and (unit.faction==FactionRules.CREATURES or FactionRules.allowed(int(unit.faction)))

func buy(cell, id):
	if not FactionRules.allowed(faction):return false
	var d = db.get(id)
	if phase != PREP or cell < 0 or cell >= 40 or board[cell] or not d:
		return false
	if not d.shop or d.faction != faction or d.cost > gold:
		return false
	if not army_limit_available(id):return false
	preparation_undo.clear()
	board[cell] = {"id":id, "targetPriority":"nearest", "movementTactic":"direct", "goldInvested":int(d.cost)}
	gold -= int(d.cost)
	return true

func upgrade(cell, id):
	if phase != PREP or cell < 0 or cell >= 40 or not board[cell]:
		return false
	if not db.has(id) or not id in db[board[cell].id].next:
		return false
	if not army_limit_available(id):return false
	if db[id].cost > gold:return false
	preparation_undo.clear()
	var previous=board[cell].get("movementTactic","direct")
	board[cell].goldInvested = invested_gold(board[cell]) + int(db[id].cost)
	board[cell].id = id
	board[cell].movementTactic=get_movement_tactic(board[cell])
	if previous=="kite" and board[cell].movementTactic=="direct":
		last_error="Дистанционный бой недоступен. Назначена прямая атака."
	gold -= int(db[id].cost)
	return true

# Old armies have no ledger. Infer the cost only for a unique purchase path.
func acquisition_costs(id: String, visiting: Array) -> Array:
	if id in visiting or not db.has(id):
		return []
	var unit = db[id]
	var costs = [int(unit.cost)] if unit.shop else []
	for parent in rules.units:
		if parent.faction == unit.faction and id in parent.next:
			for previous in acquisition_costs(parent.id, visiting + [id]):
				costs.append(previous + int(unit.cost))
				if costs.size() > 1:
					return costs
	return costs

func invested_gold(slot: Dictionary) -> int:
	if slot.has("goldInvested"):
		return maxi(0, int(slot.goldInvested))
	var costs = acquisition_costs(slot.id, [])
	return costs[0] if costs.size() == 1 else 0

func sale_quote(cell: int) -> int:
	if phase != PREP or mode == MODE_LAB or not FactionRules.allowed(faction):
		return -1
	if cell < 0 or cell >= board.size() or board[cell] == null:
		return -1
	var slot = board[cell]
	var unit = db.get(slot.id)
	if unit == null or unit.faction != faction or slot.get("summoned", false):
		return -1
	return floori(invested_gold(slot) / 2.0)

func sell(cell: int, expected_slot: Dictionary, expected_id: String, expected_quote: int) -> bool:
	var refund = sale_quote(cell)
	if refund < 0 or refund != expected_quote or not is_same(board[cell], expected_slot):
		return false
	if board[cell].id != expected_id:
		return false
	board[cell] = null
	preparation_undo.clear()
	gold += refund
	return true

func army_limit_available(id):
	last_error=""
	var limit=int(db[id].get("armyLimit",0))
	if limit>0 and board.filter(func(slot):return slot!=null and slot.id==id).size()>=limit:
		last_error="%s: не больше %d на армию" % [db[id].name,limit]
		if id=="lich":last_error="Лич — уникальный юнит. Максимум 1 на армию"
		return false
	return true

func remember_preparation(relocates):
	var orders=[]
	for slot in board:
		if slot!=null:
			orders.append([slot,slot.get("targetPriority"),slot.get("movementTactic"),slot.get("weakest")])
	preparation_undo={"cells":board.duplicate(),"orders":orders,"relocates":relocates}

func undo_preparation():
	if phase!=PREP or preparation_undo.is_empty():return false
	if preparation_undo.relocates:board=preparation_undo.cells
	for entry in preparation_undo.orders:
		var slot=entry[0]
		for i in range(1,4):
			var key=["targetPriority","movementTactic","weakest"][i-1]
			if entry[i]==null:slot.erase(key)
			else:slot[key]=entry[i]
	preparation_undo={}
	return true

func arrange(undoable=false):
	if phase!=PREP or board.count(null)==board.size():return false
	if undoable:remember_preparation(true)
	FormationRules.arrange(self)
	return true

func auto_orders():
	if phase!=PREP or board.count(null)==board.size():return false
	remember_preparation(false)
	FormationRules.orders(self)
	return true

func order_cells(cell,scope):
	var cells=[]
	if phase!=PREP or cell<0 or cell>=board.size() or board[cell]==null:return cells
	for i in board.size():
		if board[i]==null:continue
		if i==cell or scope=="all" or (scope=="type" and board[i].id==board[cell].id):
			cells.append(i)
	return cells

func apply_order(cell,scope,field,value):
	var cells=order_cells(cell,scope)
	var counts=Vector2i.ZERO
	var compatible=[]
	for i in cells:
		var valid=(field=="targetPriority" and TARGET_PRIORITIES.has(value)) or (
			field=="movementTactic" and MovementRules.normalize(value,db[board[i].id])==value)
		if valid:compatible.append(i)
		else:counts.y+=1
	if compatible.is_empty():return counts
	remember_preparation(false)
	for i in compatible:
		if field=="targetPriority":set_target_priority(i,value)
		else:set_movement_tactic(i,value)
		counts.x+=1
	return counts

static func cell_pos(i: int):
	return Vector2((i%8 - 3.5)*1.25, 1 + (i/8)*1.25)

func opposition():
	if survival and survival.bonus:return []
	if mode==MODE_DUEL:
		return bot.board.filter(func(slot):return slot!=null).map(func(slot):return slot.id)
	if final_round():
		return rules.finalArmy.duplicate()
	var entry = survival.waves[wave-1] if survival else rules.waves[mini(wave, rules.waves.size()) - 1]
	return wave_roster(entry)

func wave_roster(entry):
	var army = []
	for n in int(entry.count):
		army.append(entry.id)
	if entry.id == "bear":
		army.append_array(["cub","cub","cub","cub"])
	return army

# Retain the existing bonus-wave pool and its summon limits.
func spawn_slot(id,side,bounty_eligible):
	if survival and (survival.bonus or id=="wood") and (not bounty_eligible or id==survival.cfg.bonus.id):
		var slot=survival.reusable(self,id,side)
		if slot>=0:return slot
		if survival.bonus:
			var limit=survival.cfg.bonus.limit if side==1 else survival.cfg.bonus.summonLimit
			if actors.filter(func(v):return v.side==side and not v.get("board_unit",false)).size()>=limit:
				return -2
	return -1

func spawn(id, side, pos, priority = "nearest",bounty_eligible=true,movement_tactic="direct",manual_control=null):
	var slot=spawn_slot(id,side,bounty_eligible)
	if slot==-2:return null
	var a = {"actor_id":actors.size(), "d":db[id], "side":side, "pos":pos, "previous_pos":pos, "hp":db[id].hp, "targetPriority":normalize_target_priority(priority),
		"chill":0.0, "frost":0.0, "cast_left":0.0, "summon_cool":0.0, "daze":0.0, "charging":0, "charge_left":0.0, "charge_speed":0.0, "charge_target":-1, "charge_direction":Vector2.ZERO, "push_velocity":Vector2.ZERO, "cool":0.0, "hit":0.0, "split":false, "rage":0.0, "ability":0.0, "pulse":1.0,
		"curse":0.0, "stacks":0, "fear":0.0, "shout":0.0, "control":0.0, "aim":null, "fx":"", "fx_time":0.0, "root":0.0, "stun":0.0, "poison":0.0, "poison_dps":0.0, "roots":0.0, "root_dps":0.0, "weaken":0.0, "buff":0.0, "bonus":0.0, "flight":0.0, "summoned":false, "revived":false}
	a.ai_controlled=not (side==0 if manual_control==null else manual_control) or int(a.d.faction)==FactionRules.CREATURES
	a.movementTactic=MovementRules.normalize(movement_tactic,a.d,not a.ai_controlled)
	a.move_state=""
	if a.movementTactic!="direct":a.maneuver={}
	if a.d.has("maxMana"):a.mana=float(a.d.maxMana)
	if id == "harpy":
		a.flight = 99999.0
	a.human_cool={"heal":0.0,"lightning":0.0,"water":0.0,"revive":0.0}
	a.aura_damage=1.0
	a.aura_rate=1.0
	a.aura_armor=0.0
	a.aura_move=1.0
	a.bounty_eligible=bounty_eligible
	a.bounty_paid=false
	a.poison_source=-1
	a.poison_side=-1
	a.root_source=-1
	a.root_side=-1
	a.combat_stats={"attack":0.0,"ability":0.0,"heal":0.0,"received":0.0}
	for key in EXTRA_STATS:a.combat_stats[key]=0
	ElfRules.initialize(a)
	if id=="griffin":a.flight=99999.0
	if slot>=0:
		a.actor_id=slot
		# The endless wave reuses dead actors. Keep one aggregate per side and kind.
		var old=actors[slot]
		var key=str(old.side)+":"+old.d.id
		if not retired_stats.has(key):
			retired_stats[key]={"id":old.d.id,"side":old.side,"count":0,"stats":{}}
		var history=retired_stats[key]
		history.count+=1
		for field in old.combat_stats:
			history.stats[field]=history.stats.get(field,0)+old.combat_stats[field]
		actors[slot]=a
		incoming_damage.erase(slot)
	else:
		actors.append(a)
	return a

func start():
	if phase != PREP or not FactionRules.allowed(faction):
		return
	rng.seed = round_no * 713 + wave
	phase = BATTLE
	preparation_undo.clear()
	actors.clear()
	movement=MovementRules.new()
	kill_gold=0
	result_snapshot={}
	retired_stats.clear()
	bonus_groups.clear()
	bonus_sequence=0
	cleared_groups=0
	combat_events.clear()
	for totals in combat_totals:
		for key in totals:totals[key]=0.0
	pending_hits.clear()
	pending_spells.clear()
	incoming_damage.clear()
	ability_events.clear()
	ability_sequence=0
	visual_events.clear()
	visual_sequence = 0
	elapsed = 0.0
	accumulator = 0.0
	drawn=false
	for i in 40:
		if board[i]:
			spawn(board[i].id,0,cell_pos(i)+DEPLOY_OFFSET,get_target_priority(board[i]),true,get_movement_tactic(board[i])).board_unit=true
	if survival:survival.start(self)
	if mode==MODE_DUEL:
		for i in 40:
			if bot.board[i]:
				var p=cell_pos(i)+DEPLOY_OFFSET
				var slot=bot.board[i]
				slot.movementTactic=MovementRules.normalize(slot.get("movementTactic","direct"),bot.db[slot.id],false)
				spawn(slot.id,1,Vector2(p.x,-p.y),get_target_priority(slot),true,slot.movementTactic).board_unit=true
	else:
		var army = opposition()
		for i in army.size():
			var count = mini(8, army.size() - (i/8)*8)
			spawn(army[i],1,Vector2((i%8 - (count-1)*0.5)*1.2,-WAVE_FRONT - (i/8)*1.3))

func advance(dt):
	if phase == PREP:
		remaining -= dt
		if remaining <= 0:
			start()
	elif phase == BATTLE:
		accumulator += dt
		while accumulator >= STEP and phase == BATTLE:
			accumulator -= STEP
			step()

func next_round():
	if phase != RESULT or final_round():
		return
	if survival:
		survival.advance(self)
	elif won or mode==MODE_DUEL:
		wave += 1
	round_no += 1
	remaining = rules.prepare
	phase = PREP
	actors.clear()
	prepare_bot()

static func team(a):
	return 1-a.side if a.control > 0 else a.side

const TARGET_PRIORITIES={
	"nearest":"Ближайшая",
	"weakest":"Слабейшая",
	"strongest":"Сильнейшая",
	"melee":"Ближний бой",
	"ranged":"Дальний бой",
}

static func normalize_target_priority(priority):
	if priority is bool:return "weakest" if priority else "nearest"
	return priority if TARGET_PRIORITIES.has(priority) else "nearest"

static func get_target_priority(unit):
	return normalize_target_priority(unit.get("targetPriority",unit.get("weakest",false)))

func set_target_priority(cell,priority):
	if phase!=PREP or cell<0 or cell>=board.size() or board[cell]==null:return false
	if not TARGET_PRIORITIES.has(priority):return false
	board[cell].targetPriority=priority
	board[cell].erase("weakest")
	return true

func get_movement_tactic(slot):
	return MovementRules.normalize(slot.get("movementTactic","direct"),db[slot.id])

func set_movement_tactic(cell,tactic,manual=true):
	if phase!=PREP or cell<0 or cell>=board.size() or board[cell]==null:return false
	var slot=board[cell]
	if not MovementRules.TACTICS.has(tactic) or MovementRules.normalize(tactic,db[slot.id],manual)!=tactic:return false
	slot.movementTactic=tactic
	return true

static func can_reach_height(a,b):
	return b.flight<=0 or a.flight>0 or a.d.range>3

func target(a,for_ability=false,max_range=INF):
	var max_distance=max_range*max_range
	var priority="nearest" if for_ability else get_target_priority(a)
	var best=null
	var best_score=INF
	var best_distance=INF
	var best_committed=true
	for b in actors:
		if b.hp<=0 or b.get("invisible",0)>0 or team(b)==team(a) or not can_reach_height(a,b):
			continue
		var distance=a.pos.distance_squared_to(b.pos)
		if distance>max_distance:continue
		var committed=incoming_damage.get(b.actor_id,0.0)>=b.hp
		var score=distance
		match priority:
			"weakest":score=b.hp
			"strongest":score=-b.d.hp
			"melee":score=0 if b.d.range<=3 else 1
			"ranged":score=0 if b.d.range>3 else 1
		if priority=="nearest":
			# Preserve the original soft penalty for the default and ability targeting.
			if committed:score+=10000.0
		elif best!=null and committed!=best_committed:
			# Prefer targets that are not already covered by lethal incoming damage.
			if committed:continue
			best_score=INF
		if score<best_score or (score==best_score and distance<best_distance):
			best=b
			best_score=score
			best_distance=distance
			best_committed=committed
	return best

func visual_attack(a,b,kind):
	visual_sequence += 1
	visual_events.append({"seq":visual_sequence,"actor":a.actor_id,"from":Vector3(a.pos.x,(1.55 if kind=="magic" else 1.0)+(1.7 if a.flight>0 else 0.0),a.pos.y),"to":Vector3(b.pos.x,0.8+(1.7 if b.flight>0 else 0.0),b.pos.y),"kind":kind,"element":"ice" if a.d.has("coldSlow") else ("nature" if int(a.d.faction)==3 and a.d.get("magic",false) else ""),"source":a,"target":b})
	if visual_events.size()>1024:
		visual_events.pop_front()

func apply_debuff(a,key,duration):
	if FactionRules.immune_to_debuffs(a):
		return false
	a[key]=maxf(a.get(key,0.0),duration)
	return true

func attack_speed_factor(a):
	return FactionRules.attack_speed_factor(a)

# Active abilities keep their original timer slots and starting delays.
const HUMAN_TIMERS={
	"blessing":"heal","great_blessing":"heal","divine_revive":"revive",
	"lightning":"lightning","chain_lightning":"lightning","water_ball":"water"}
const ELF_TIMERS={
	"elf_roots":"roots","summon_ent":"ent","forest_heal":"heal",
	"wind_gust":"gust","wind_cover":"wind","leader_shot":"precision",
	"arrow_hail":"hail","shadow_step":"dash","shadow_cloak":"cloak"}

func ability_cooldown(a,id):
	if HUMAN_TIMERS.has(id):return a.human_cool[HUMAN_TIMERS[id]]
	if ELF_TIMERS.has(id):return a.elf_cool[ELF_TIMERS[id]]
	if id in ["summon_undead","lord_of_dead"]:return a.summon_cool
	if id=="mist":return maxf(0,a.get("mist_ready",0.0)-elapsed)
	return a.ability

func ability_duration(d,id):
	if d.get("abilityCooldowns",{}).has(id):return float(d.abilityCooldowns[id])
	match id:
		"summon_undead","lord_of_dead":return float(d.summonCooldown)
		"mist":return float(d.mistCooldown)
		"scream":return float(rules.screamCooldown)
		"rage":return 13.0
	if d.has("cast"):return float(d.cast.cooldown)
	return float(rules.enemyAbilities.get(id,{}).get("cooldown",0))

func can_use_ability(a,id):
	if a.hp<=0 or not abilities_ready() or ability_cooldown(a,id)>0.00001:return false
	return a.get("mana",0.0)+0.00001>=float(a.d.get("manaCosts",{}).get(id,0))

func record_action(a,key,amount=1,side=-1):
	a.combat_stats[key]+=amount
	combat_totals[team(a) if side<0 else side][key]+=amount

# Call only after validating the target and any summon limits.
func activate_ability(a,id):
	if not can_use_ability(a,id):return false
	record_action(a,"casts")
	if a.has("mana"):
		record_action(a,"spent",float(a.d.manaCosts.get(id,0)))
		a.mana=maxf(0,a.mana-float(a.d.manaCosts.get(id,0)))
	var duration=ability_duration(a.d,id)
	if HUMAN_TIMERS.has(id):a.human_cool[HUMAN_TIMERS[id]]=duration
	elif ELF_TIMERS.has(id):a.elf_cool[ELF_TIMERS[id]]=duration
	elif id in ["summon_undead","lord_of_dead"]:a.summon_cool=duration
	elif id=="mist":a.mist_ready=elapsed+duration
	else:a.ability=duration
	return true

func advance_summoning(a):
	if not a.d.has("summonPool"):
		return false
	var skill="lord_of_dead" if "lord_of_dead" in a.d.skills else "summon_undead"
	if a.cast_left>0:
		a.cast_left=maxf(0,a.cast_left-STEP)
		if a.cast_left<=0.00001:
			var enemy=target(a,true)
			var forward=a.pos.direction_to(enemy.pos) if enemy!=null else Vector2(0,-1 if team(a)==0 else 1)
			var lateral=Vector2(-forward.y,forward.x)
			var spawned=0
			for i in int(a.d.summonCount):
				var id=a.d.summonPool[rng.randi_range(0,a.d.summonPool.size()-1)]
				var unit=spawn(id,team(a),(a.pos+forward*0.7+lateral*(i*1.0-0.5)).clamp(FIELD_MIN,FIELD_MAX),false,false)
				if unit!=null:
					spawned+=1
					ability_visual("summon_undead",unit)
			if spawned>0:
				record_action(a,"summons",spawned)
				mark(a,"Призвано: %d" % spawned)
			else:
				# Another summoner can fill the bonus pool during the windup.
				record_action(a,"casts",-1)
				record_action(a,"spent",-a.d.manaCosts[skill])
				a.mana=minf(a.d.maxMana,a.mana+a.d.manaCosts[skill])
				a.summon_cool=0.0
		return true
	if not can_use_ability(a,skill):return false
	var enemy=target(a,true)
	if enemy!=null and a.d.summonPool.any(func(unit_id):return spawn_slot(unit_id,team(a),false)!=-2) and activate_ability(a,skill):
		for pending in pending_hits.duplicate():
			if pending.a.actor_id==a.actor_id and not pending.launched:
				remove_hit(pending)
		a.cast_left=float(a.d.castTime)
		a.aim=enemy.pos
		ability_visual("cast_summon",a,null,0.9)
		mark(a,"Призыв · 2 с")
		return true
	return false

func update_mist(a):
	a.mist=elapsed+0.00001<a.get("mist_until",0.0)
	if a.mist or not can_use_ability(a,"mist"):return
	if a.hp>=a.d.hp*a.d.mistThreshold or a.stun>0 or a.daze>0 or a.fear>0:return
	var enemy=target(a,true)
	if enemy==null or enemy.pos.distance_to(a.pos)>a.d.mistRange or not activate_ability(a,"mist"):return
	a.mist=true
	a.mist_until=elapsed+a.d.mistDuration
	a.hit=0.0
	for hit in pending_hits.duplicate():
		if hit.a.actor_id==a.actor_id and not hit.launched:remove_hit(hit)
	mark(a,"Туман")

func strike(a,b):
	if a.get("mist",false):return
	var profile=ElfRules.attack_profile(self,a)
	a.cool += 1.0 / a.d.rate
	for i in int(profile.get("arrows",1)):
		queue_attack(a,b,profile,float(i)*0.07)

func queue_attack(a,b,profile={},delay=0.0):
	if a.get("mist",false):return
	var kind="magic" if a.d.get("magic",false) else ("arrow" if a.d.range>3 else "slash")
	visual_attack(a,b,kind)
	visual_events[-1].delay=delay
	a.hit = 0.2
	a.aim = b.pos
	var flight=clampf(a.pos.distance_to(b.pos)/13.0,0.16,0.65) if kind!="slash" else 0.0
	var expected=attack_damage(a,b,profile)
	incoming_damage[b.actor_id]=incoming_damage.get(b.actor_id,0.0)+expected
	pending_hits.append({"a":a,"b":b,"profile":profile.duplicate(),"launch":elapsed+0.18+delay,"due":elapsed+0.18+flight+delay,"kind":kind,"launched":false,"expected":expected})

func current_armor(b):
	return maxf(0,b.d.armor+b.get("aura_armor",0.0)-b.stacks-(rules.enemyAbilities.undead.armorReduction if b.weaken>0 else 0))*(0.5 if b.shout>0 else 1.0)

func attack_damage(a,b,profile={}):
	var multiplier=(rules.enemyAbilities.undead.damageMultiplier if a.weaken>0 else 1.0)*profile.get("multiplier",1.0)
	if a.d.get("magic",false):
		return a.d.damage*multiplier*a.get("aura_damage",1.0)*(HumanRules.shield_factor(b) if ("shield_ranged" in b.d.skills or "pavise" in b.d.skills) and a.d.range>3 else 1.0)
	var armor=current_armor(b)
	armor*=1.0-profile.get("armor_ignore",0.0)
	if "armor_piercing" in a.d.skills:
		armor=0.0
	var damage=(profile.get("base_damage",a.d.damage)+(1 if a.rage>0 else 0)+(a.bonus if a.buff>0 else 0))*multiplier
	damage*=1.0 if profile.get("fixed",false) else a.get("aura_damage",1.0)
	if "long_spear" in a.d.skills and HumanRules.large(b):damage*=2.0
	if "heavy_armor" in b.d.skills and a.d.range<=3:damage*=0.75
	damage*=1-rules.enemyAbilities.ogre.resistance if b.d.id=="ogre" and b.buff>0 else 1.0
	damage*=HumanRules.shield_factor(b) if a.d.range>3 else 1.0
	return damage*(1.0-b.d.get("resist",0.0))/(1+rules.armorFactor*armor)

func resolve_strike(a,b,profile={}):
	if a.get("mist",false) or b.get("mist",false):return
	var hit_landed=true
	if not a.d.get("magic",false) and not profile.get("active",false):
		if "spirit" in b.d.skills:hit_landed=rng.randf()>=0.5
		elif int(b.d.faction)==3:hit_landed=rng.randf()>=0.15
	if not hit_landed:
		mark(b,"Уклонение")
		return
	if hit_landed:
		if a.d.range>3 and HumanRules.shield_factor(b)<1.0:
			mark(b,"Щит −70%" if "pavise" in b.d.skills else "Щит −50%")
		var before=maxf(0,b.hp)
		var skill=profile.get("active",false) or profile.get("multiplier",1.0)>1.0
		deal_damage(a,b,attack_damage(a,b,profile),"ability" if skill else "attack")
		var actual=before-maxf(0,b.hp)
		if a.d.has("lifesteal") and not skill and actual>0 and team(a)!=team(b) and a.hp>0 and a.hp<a.d.hp:
			heal_unit(a,a,actual*a.d.lifesteal)
			ability_visual("lifesteal",a)
		if survival:Survival.Monsters.on_hit(self,a,b,actual)
		ElfRules.on_hit(self,a,b)
		if "battle_hammer" in a.d.skills and abilities_ready() and rng.randf()<0.2:
			apply_debuff(b,"stun",1.0)
			ability_visual("charge_hit",a,b)
		if "cleave" in a.d.skills:
			ability_visual("cleave",a,b,1.5)
			for other in actors:
				if other.actor_id!=b.actor_id and other.hp>0 and other.flight<=0 and team(other)!=team(a) and other.pos.distance_to(b.pos)<=1.5:
					deal_damage(a,other,attack_damage(a,other)*0.5,"ability")
	apply_attack_cold(a,b)
	if "curse" in a.d.skills and not FactionRules.immune_to_debuffs(b):
		apply_debuff(b,"curse",5.0)
		b.stacks = b.stacks + 1 if rules.stackCurse else 1

	if "spider" in a.d.skills and not FactionRules.immune_to_debuffs(b):
		apply_debuff(b,"poison",rules.enemyAbilities.spider.poisonDuration)
		b.poison_dps = rules.enemyAbilities.spider.poisonDps
		b.poison_source=a.actor_id
		b.poison_side=team(a)
		mark(b,"Яд")

func apply_attack_cold(a,b):
	if not a.d.has("coldSlow") or b.hp<=0:
		return
	var status="frost" if a.d.coldSlow>=0.5 else "chill"
	if apply_debuff(b,status,float(a.d.coldDuration)):
		ability_visual("frost_hit",b)
		mark(b,"Скор. атаки −%d%%" % roundi(a.d.coldSlow*100))

func remove_hit(hit):
	incoming_damage[hit.b.actor_id]=maxf(0,incoming_damage.get(hit.b.actor_id,0.0)-hit.expected)
	pending_hits.erase(hit)

func process_hits():
	for hit in pending_hits.duplicate():
		if not hit.launched:
			hit.launch+=STEP*(1.0-attack_speed_factor(hit.a))
			hit.due+=STEP*(1.0-attack_speed_factor(hit.a))
		if not hit.launched:
			if hit.a.hp<=0 or team(hit.a)==team(hit.b) or hit.b.get("invisible",0)>0:
				remove_hit(hit)
				continue
			if elapsed+0.00001>=hit.launch:
				hit.launched=true
	# All windups finishing on this tick release before any impact is resolved.
	for hit in pending_hits.duplicate():
		if elapsed+0.00001>=hit.due:
			if hit.b.hp>0 and team(hit.a)!=team(hit.b) and can_reach_height(hit.a,hit.b):
				resolve_strike(hit.a,hit.b,hit.get("profile",{}))
			remove_hit(hit)

func ability_visual(kind,a,b=null,radius=1.0):
	ability_sequence+=1
	ability_events.append({"seq":ability_sequence,"kind":kind,"actor":a.actor_id,"target":b.actor_id if b!=null else -1,"from":a.pos,"to":b.pos if b!=null else a.pos,"radius":radius})
	if ability_events.size()>512:
		ability_events.pop_front()

func mark(a,text):
	a.fx = text
	a.fx_time = 2.0

func record_combat(a,b,amount,kind,source_side=-1):
	if amount<=0:return
	var side=team(a) if source_side<0 else source_side
	combat_totals[side][kind]+=amount
	a.combat_stats[kind]+=amount
	if kind!="heal":b.combat_stats.received+=amount
	var bucket=int(elapsed*2)
	for i in range(combat_events.size()-1,-1,-1):
		var e=combat_events[i]
		if e.bucket!=bucket:break
		if e.source==a.actor_id and e.target==b.actor_id and e.kind==kind:
			e.amount+=amount
			return
	combat_events.append({"source":a.actor_id,"target":b.actor_id,"kind":kind,"amount":amount,"bucket":bucket,"time":elapsed,"side":side})
	if combat_events.size()>256:combat_events.pop_front()

func deal_damage(a,b,damage,kind="attack",source_side=-1):
	if b.get("mist",false):return
	var before=maxf(b.hp,0)
	b.hp-=damage
	var effective=minf(before,maxf(0,damage))
	record_combat(a,b,effective,kind,source_side)
	if before>0 and b.hp<=0:
		b.charging=0
		var killer_side=team(a) if source_side<0 else source_side
		if killer_side!=team(b):record_action(a,"kills",1,killer_side)
		var group=b.get("bonus_group",-1)
		if bonus_groups.has(group):
			bonus_groups[group]-=1
			if bonus_groups[group]==0:
				bonus_groups.erase(group)
				cleared_groups+=1
	if before>0 and b.hp<=0 and not b.bounty_paid:
		b.bounty_paid=true
		b.first_death=elapsed
		var side=team(a) if source_side<0 else source_side
		var credited=side==0 and team(b)!=side
		if survival and survival.bonus and b.d.id==survival.cfg.bonus.id:credited=true
		if b.bounty_eligible and mode in [MODE_PVE,MODE_SURVIVAL] and b.side==1 and credited:
			var amount=survival.bounty(self,b.d.id) if survival else int(rules.killRewards.get(b.d.id,0))
			gold+=amount
			kill_gold+=amount

func heal_unit(a,b,amount):
	var before=b.hp
	b.hp=minf(b.d.hp,b.hp+amount)
	record_combat(a,b,maxf(0,b.hp-before),"heal")

func revive_unit(a,b,health):
	record_action(a,"revives")
	b.hp=health
	record_combat(a,b,health,"heal")

func ability_damage(a,b,damage):
	# Skill damage bypasses ordinary-attack evasion. Enemy spells ignore armor.
	deal_damage(a,b,damage,"ability")
	mark(b,"Способность")

func abilities_ready():
	return elapsed + 0.00001 >= rules.initialAbilityDelay

func enemy_skills(a,b,dist):
	if not abilities_ready():
		return
	if survival and a.d.has("cast"):
		Survival.Monsters.cast(self,a,b,dist)
		return
	var id = a.d.id
	if not rules.enemyAbilities.has(id) or not can_use_ability(a,id):
		return
	var cfg = rules.enemyAbilities[id]
	if dist > cfg.get("range",a.d.range):
		return
	var can_root=not FactionRules.immune_to_debuffs(b) and not "spirit" in b.d.skills
	if id=="spider" and not can_root:return
	if id=="wood" and not can_root and not actors.any(func(v):return v.hp>0 and v.hp<v.d.hp and team(v)==team(a) and v.pos.distance_to(a.pos)<=cfg.radius):return
	var revived=null
	if id=="undead":
		for v in actors:
			if v.side==a.side and v.hp<=0 and not v.revived and not v.d.get("boss",false):
				revived=v
				break
		if revived==null and FactionRules.immune_to_debuffs(b):return
	if not activate_ability(a,id):return
	match id:
		"boar":
			a.charging=1
			a.charge_speed=0.0
			a.charge_left=cfg.windup
			a.charge_target=b.actor_id
			a.charge_direction=a.pos.direction_to(b.pos)
			a.aim=b.pos
			a.hit=cfg.windup
			ability_visual("charge",a,b)
			mark(a,"Разбег")
		"wolf":
			ability_visual("howl",a,null,3.0)
			a.buff = cfg.duration
			if not a.summoned:
				a.summoned = true
				for i in int(cfg.summons):
					var pos=(a.pos+Vector2((i-1)*0.55,-0.5)).clamp(FIELD_MIN,FIELD_MAX)
					var pup=spawn("pup",team(a),pos,false,false)
					if pup!=null:
						record_action(a,"summons")
						ability_visual("summon",pup)
			mark(a,"Рывок и призыв стаи")
		"spider":
			ability_visual("web_shot",a,b)
			if not "spirit" in b.d.skills and not FactionRules.immune_to_debuffs(b):
				apply_debuff(b,"root",cfg.duration)
				mark(b,"Паутина")
			mark(a,"Паутина")
		"bear":
			ability_visual("roar",a,null,cfg.radius)
			for v in actors:
				if v.hp <= 0 or a.pos.distance_to(v.pos) > cfg.radius:
					continue
				if team(v) != team(a):
					ability_damage(a,v,cfg.damage)
					apply_debuff(v,"stun",cfg.stun)
				else:
					v.buff = cfg.buffDuration
					v.bonus = cfg.bonusDamage
			mark(a,"Рёв и удар с оглушением")
		"wood":
			ability_visual("nature",a,b,cfg.radius)
			if not "spirit" in b.d.skills and not FactionRules.immune_to_debuffs(b):
				apply_debuff(b,"root",cfg.duration)
				apply_debuff(b,"roots",cfg.duration)
				b.root_dps = cfg.dps
				b.root_source=a.actor_id
				b.root_side=team(a)
				mark(b,"Корни")
			for v in actors:
				if v.hp > 0 and team(v)==team(a) and a.pos.distance_to(v.pos)<=cfg.radius:
					heal_unit(a,v,cfg.heal)
					ability_visual("heal",v)
			mark(a,"Корни и исцеление")
		"undead":
			ability_visual("curse",a,b)
			if not FactionRules.immune_to_debuffs(b):
				apply_debuff(b,"weaken",cfg.duration)
				mark(b,"Проклятие")
			if revived!=null:
				revive_unit(a,revived,revived.d.hp*cfg.reviveFraction)
				revived.revived=true
				ability_visual("revive",revived)
				mark(revived,"Воскрешение")
			mark(a,"Проклятие и воскрешение")
		"ogre":
			ability_visual("rage",a,b,2.0)
			a.buff = cfg.duration
			a.bonus = cfg.bonusDamage
			ability_damage(a,b,cfg.damage)
			if not "spirit" in b.d.skills and not FactionRules.immune_to_debuffs(b):
				b.pos=(b.pos+a.pos.direction_to(b.pos)*cfg.push).clamp(FIELD_MIN,FIELD_MAX)
			mark(a,"Ярость и разрушительный удар")
		"harpy":
			var back = b
			for v in actors:
				if v.hp>0 and v.get("invisible",0)<=0 and team(v)!=team(a) and v.d.range>3:
					back = v
					break
			ability_visual("dive",a,back)
			a.pos=(back.pos+Vector2(0,-0.75)).clamp(FIELD_MIN,FIELD_MAX)
			ability_damage(a,back,cfg.damage)
			mark(a,"Пикирование")
		"dragon":
			ability_visual("fire",a,b,cfg.range)
			var direction = a.pos.direction_to(b.pos)
			for v in actors:
				var delta = v.pos-a.pos
				if v.hp>0 and team(v)!=team(a) and delta.dot(direction)>=0 and delta.length()<=cfg.range and absf(delta.cross(direction))<=cfg.width:
					ability_damage(a,v,cfg.damage)
			a.flight = cfg.duration
			mark(a,"Огненное дыхание / взлёт")

func skills(a,b,dist):
	if abilities_ready() and "rage" in a.d.skills and a.ability <= 0 and dist <= a.d.range:
		record_action(a,"casts")
		ability_visual("rage",a)
		a.rage = 3.0
		a.ability = 13.0
		a.pulse = 1.0
	if "scream" in a.d.skills and dist<=10 and can_use_ability(a,"scream"):
		var victims=actors.filter(func(v):return team(v)!=team(a) and v.hp>0 and a.pos.distance_to(v.pos)<=10 and not FactionRules.immune_to_debuffs(v))
		if not victims.is_empty() and activate_ability(a,"scream"):
			for v in victims:
				apply_debuff(v,"shout",10.0)
				if v.d.shop or (v.d.faction==FactionRules.CREATURES and not v.d.get("boss",false)):
					apply_debuff(v,"fear",3.0)
			ability_visual("scream",a,null,10.0)
	# Possession spends mana only after finding a valid victim.
	if "possess" in a.d.skills and can_use_ability(a,"possess"):
		var victim=null
		var nearest=rules.possessRange
		for v in actors:
			if v.hp<=0 or v.get("invisible",0)>0 or team(v)==team(a) or v.control>0 or v.d.get("boss",false) or FactionRules.immune_to_debuffs(v):
				continue
			var distance=a.pos.distance_to(v.pos)
			if distance<=nearest:
				nearest=distance
				victim=v
		if victim!=null and activate_ability(a,"possess"):
			ability_visual("possess",a,victim)
			apply_debuff(victim,"control",3.0)
			victim.cool=0.0
			victim.aim=null
			for hit in pending_hits.duplicate():
				if team(hit.a)==team(hit.b):
					remove_hit(hit)
			a.aim=victim.pos
			a.hit=0.9
			a.cool=maxf(a.cool,0.9)
			mark(a,"Вселение")
			mark(victim,"Под контролем · 3 с")
	if a.pulse <= 0.00001:
		a.pulse += 1.0
		if a.rage > 0 or a.ability >= 9.99999 and "rage" in a.d.skills:
			deal_damage(a,a,1.0,"ability")
		if "plague" in a.d.skills:
			var radius=float(a.d.get("auraRadius",3.0))
			var aura_damage=float(a.d.get("auraDamage",0.7))
			ability_visual("plague",a,null,radius)
			for v in actors:
				if team(v) != team(a) and v.hp > 0 and a.pos.distance_to(v.pos) <= radius:
					deal_damage(a,v,aura_damage,"ability")

func advance_charge(a):
	var cfg=rules.enemyAbilities.boar
	if a.stun>0 or a.daze>0 or a.root>0 or a.fear>0:
		a.charging=0
		return
	var b=actors[a.charge_target]
	if b.hp<=0 or team(b)==team(a):
		a.charging=0
		return
	a.charge_left-=STEP
	if a.charging==1:
		if a.charge_left<=0.00001:
			a.charging=2
			a.charge_left=1.5
		return
	var gap=a.pos.distance_to(b.pos)
	var contact=maxf(a.d.range,1.2)
	a.charge_speed=minf(cfg.speed,a.charge_speed+32.0*STEP)
	var travel=minf(maxf(0,gap-contact),a.charge_speed*STEP)
	a.charge_direction=a.pos.direction_to(b.pos)
	a.pos=(a.pos+a.charge_direction*travel).clamp(FIELD_MIN,FIELD_MAX)
	if gap-travel<=contact+0.001:
		ability_damage(a,b,cfg.damage)
		apply_debuff(b,"daze",cfg.stun)
		b.push_velocity=a.charge_direction*(cfg.push/0.18) if not "spirit" in b.d.skills and not FactionRules.immune_to_debuffs(b) else Vector2.ZERO
		ability_visual("charge_hit",a,b)
		mark(a,"Таран")
		mark(b,"Иммунитет" if FactionRules.immune_to_debuffs(b) else "Оглушение · 1 с")
		a.charging=0
		a.cool=maxf(a.cool,0.3)
	elif a.charge_left<=0:
		a.charging=0

func step():
	if phase==RESULT:
		return
	elapsed += STEP
	# Resolve mist before any actor, projectile or periodic damage for this tick.
	for a in actors:
		a.previous_pos = a.pos
		if a.hp<=0:continue
		if a.has("mana"):
			a.mana=clampf(a.mana+a.d.manaRegen*STEP,0.0,a.d.maxMana)
		if a.d.has("mistDuration"):update_mist(a)
	if survival:survival.tick(self)
	HumanRules.refresh_auras(self)
	ElfRules.refresh_auras(self)
	for a in actors.duplicate():
		if a.hp <= 0:
			a.cast_left=0.0
			continue
		for key in ["chill","frost","summon_cool","daze","control","fear","shout","curse","hit","ability","rage","fx_time","root","stun","weaken","buff","flight"]:
			a[key] = maxf(0, a[key] - STEP)
			if a[key] < 0.00001:
				a[key] = 0.0
		if survival:Survival.Monsters.tick(self,a)
		HumanRules.tick(a,STEP)
		ElfRules.tick(a,STEP)
		if a.curse <= 0:
			a.stacks = 0
		a.cool = a.cool - STEP*attack_speed_factor(a) if a.cool > 0 else 0.0
		a.pulse -= STEP
		if a.poison > 0:
			var tick = minf(a.poison,STEP)
			deal_damage(actors[a.poison_source] if a.poison_source>=0 else a,a,a.poison_dps*tick,"ability",a.poison_side)
			a.poison = maxf(0,a.poison-STEP)
		if a.roots > 0:
			var tick = minf(a.roots,STEP)
			deal_damage(actors[a.root_source] if a.root_source>=0 else a,a,a.root_dps*tick,"ability",a.root_side)
			a.roots = maxf(0,a.roots-STEP)
		# A periodic effect can kill the actor between the initial check and movement.
		if a.hp<=0:continue
		a.move_state=""
		var gust_displaced=a.gust_time>0
		var pushed=a.push_velocity.length_squared()>0.0001
		if a.gust_time>0:
			var gust_dt=minf(STEP,a.gust_time)
			a.pos=(a.pos+a.gust_velocity*gust_dt).clamp(FIELD_MIN,FIELD_MAX)
			a.gust_time=maxf(0,a.gust_time-STEP)
		if a.push_velocity.length()>0.01:
			a.pos=(a.pos+a.push_velocity*STEP).clamp(FIELD_MIN,FIELD_MAX)
			a.push_velocity=a.push_velocity.move_toward(Vector2.ZERO,rules.enemyAbilities.boar.push/(0.18*0.18)*STEP)
		if gust_displaced or a.get("mist",false):continue
		if a.charging>0:
			advance_charge(a)
			continue
		if a.stun > 0:
			continue
		HumanRules.cast(self,a)
		ElfRules.cast(self,a)
		if ElfRules.advance_dash(self,a):continue
		if advance_summoning(a):
			continue
		var tactic=a.movementTactic
		if tactic=="hold" and a.ai_controlled:
			a.movementTactic=MovementRules.normalize(tactic,a.d,false)
			tactic=a.movementTactic
		var b = target(a)
		if not b:
			if tactic.begins_with("flank") and not a.maneuver.get("done",false):
				movement.end_flank(a,true)
			if tactic=="hold":a.move_state="holding"
			continue
		var dist = a.pos.distance_to(b.pos)
		if a.fear > 0 and a.daze<=0:
			a.pos = (a.pos + b.pos.direction_to(a.pos)*a.d.speed*a.get("aura_move",1.0)*STEP).clamp(FIELD_MIN,FIELD_MAX)
			continue
		var ability_target=b
		if get_target_priority(a)!="nearest" and ("possess" in a.d.skills or "scream" in a.d.skills or "rage" in a.d.skills or int(a.d.faction)==FactionRules.CREATURES):
			ability_target=target(a,true)
		var ability_distance=a.pos.distance_to(ability_target.pos) if ability_target!=null else INF
		var before_skill=a.pos
		if a.daze<=0 and ability_target!=null:
			enemy_skills(a,ability_target,ability_distance)
		if a.charging>0:
			continue
		if ability_target!=null:skills(a,ability_target,ability_distance)
		if a.hp<=0:continue
		if tactic!="direct" and (pushed or before_skill!=a.pos):continue
		var reach=a.d.range*a.get("aura_range",1.0)
		var move_speed=a.d.speed*a.get("aura_move",1.0)
		var speed_step=move_speed*STEP
		if tactic=="hold":
			a.move_state="holding"
			var in_reach=b
			if b.hp<=0 or team(a)==team(b) or b.invisible>0 or not can_reach_height(a,b) or a.pos.distance_to(b.pos)>reach+0.00001:
				in_reach=target(a,false,reach+0.00001)
			if in_reach!=null:
				a.aim=in_reach.pos
				if a.cool<=0.00001:
					a.move_state="attack"
					strike(a,in_reach)
			elif a.hit<=0:a.aim=null
			continue
		if b.hp<=0 or team(a)==team(b):continue
		dist=a.pos.distance_to(b.pos)
		var can_move=a.root<=0 and a.daze<=0
		if a.ai_controlled and tactic!="direct" and can_move and MovementRules.needs_offensive_fallback(self,a,dist,reach):
			a.movementTactic="direct"
			tactic="direct"
		if tactic.begins_with("flank") and can_move and movement.flank(self,a,b,speed_step):
			continue
		if tactic=="kite":
			if can_move and MovementRules.kite(self,a,reach,speed_step):continue
			if dist>reach+0.00001:
				var available=target(a,false,reach+0.00001)
				if available!=null:
					b=available
					dist=a.pos.distance_to(b.pos)
		var fallback=tactic.begins_with("flank") and a.maneuver.get("failed",false)
		if dist>reach+0.00001:
			if not can_move:continue
			# Start the melee windup on the final approach instead of pausing on arrival.
			if a.d.range<=3 and a.cool<=0.00001 and dist<=a.d.range+move_speed*0.18:
				strike(a,b)
			var travel=minf(dist-reach,speed_step*(2.0 if a.d.id=="wolf" and a.buff>0 else 1.0))
			a.move_state="fallback" if fallback else "approach"
			if tactic=="direct":
				a.pos=a.pos.move_toward(b.pos,travel)
			elif not MovementRules.try_move(self,a,b.pos,travel) and a.cool<=0.00001:
				# A unit blocking a tactical lane can be engaged if already in reach.
				var blocking_target=target(a,false,reach+0.00001)
				if blocking_target!=null:
					a.move_state="fallback" if fallback else "attack"
					strike(a,blocking_target)
		elif a.cool<=0.00001:
			a.move_state="fallback" if fallback else "attack"
			strike(a,b)
		elif fallback:
			a.move_state="fallback"
	process_hits()
	HumanRules.process_spells(self)
	# Resolve deaths before checking victory. Newly split slimes act on the following tick.
	for i in actors.size():
		var a = actors[i]
		if a.hp <= 0 and not a.split and "slime" in a.d.skills:
			a.split = true
			ability_visual("split",a)
			for dx in [-0.3,0.3]:
				var pos=(a.pos+Vector2(dx,0)).clamp(FIELD_MIN,FIELD_MAX)
				var tiny=spawn("tiny",a.side,pos,false,false)
				if tiny!=null:
					record_action(a,"summons")
					ability_visual("summon",tiny)
	var hp = [0.0,0.0]
	for a in actors:
		hp[a.side] += maxf(a.hp,0)
	var endless=survival!=null and survival.bonus
	if (hp[0]<=0 or (hp[1]<=0 and not endless)) and pending_hits.is_empty() and pending_spells.is_empty():
		won = hp[0] > 0 and hp[1] <= 0
		if mode==MODE_DUEL:
			drawn=hp[0]<=0 and hp[1]<=0
			if drawn:draws+=1
			else:score[0 if won else 1]+=1
		if mode==MODE_LAB:
			reward=0
		elif survival:
			survival.finish(self)
		elif final_round():
			reward = int(rules.crystals) if won else 0
		else:
			reward = int(rules.win if won else rules.loss)+(10 if faction==0 else 0)
			gold += reward
		if mode==MODE_DUEL:
			if bot_difficulty>0 and not final_round():
				bot_history.append(BotArmy.observe(self))
				if bot_history.size()>3:bot_history.pop_front()
			bot_reward=(int(rules.crystals) if not won and not drawn else 0) if final_round() else int(rules.win if not won and not drawn else rules.loss)+(10 if bot_faction==0 else 0)
			if not final_round():bot.gold+=bot_reward
		phase = RESULT


