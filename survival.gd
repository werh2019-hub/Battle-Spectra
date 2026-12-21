extends RefCounted

const Monsters=preload("res://survival_skills.gd")
var cfg:Dictionary
var lives:int
var bonus=false
var bonus_done=false
var cleared=false
var paid={}
var kills=0
var next_group=0.0
var group_index=0
var zones=[]
var waves=[]

func _init(g,config):
	cfg=config
	lives=int(cfg.lives)
	for entry in cfg.waves:
		waves.append(g.rules.waves[int(entry.pve)-1] if entry.has("pve") else entry)

# The catalogue is available before entering a survival run.
static func register_monsters(g):
	var config=JSON.parse_string(FileAccess.get_file_as_string("res://Survival.json"))
	for id in config.monsters:
		var data=config.monsters[id].duplicate(true)
		data.merge({"id":id,"faction":g.FactionRules.CREATURES,"shop":false,
			"boss":config.bossRewards.has(id),"skills":[],"next":[],"cost":0,
			"description":"Противник режима выживания."})
		g.db[id]=data
	return config

func location(wave):
	var result=cfg.locations[0]
	for entry in cfg.locations:
		if wave>=entry.start:result=entry
	return result

func ended():
	return lives<=0 or cleared

func start(g):
	zones.clear()
	kills=0
	group_index=0
	next_group=0.0
	if bonus:reinforce(g)

func bounty(g,id):
	if bonus:
		if id!=cfg.bonus.id:return 0
		kills+=1
	if cfg.bossRewards.has(id):
		if paid.has(id):return 0
		paid[id]=true
		return int(cfg.bossRewards[id])
	return int(cfg.killRewards.get(id,g.rules.killRewards.get(id,0)))

func finish(g):
	var tax=10 if g.faction==0 else 0
	if bonus:
		g.reward=(int(g.rules.loss) if cfg.bonus.lossReward else 0)+(tax if cfg.bonus.tax else 0)
		bonus_done=true
	else:
		g.reward=int(g.rules.win if g.won else g.rules.loss)+tax
		if not g.won:lives-=1
		cleared=g.won and g.wave==waves.size()
	g.gold+=g.reward

# One transition for both the results preview and actual progression.
func next_encounter(g):
	if ended():return {}
	if bonus:return {"wave":g.wave+1,"bonus":false,"repeat":false}
	if not g.won:return {"wave":g.wave,"bonus":false,"repeat":true}
	if g.wave==cfg.bonus.after and not bonus_done:
		return {"wave":g.wave,"bonus":true,"repeat":false}
	return {"wave":g.wave+1,"bonus":false,"repeat":false}

func encounter_preview(g,after_result=false):
	var encounter=next_encounter(g) if after_result else {"wave":g.wave,"bonus":bonus,"repeat":false}
	if encounter.is_empty():return encounter
	var counts={}
	if encounter.bonus:
		counts[cfg.bonus.id]=-1
	else:
		for id in g.wave_roster(waves[encounter.wave-1]):
			counts[id]=counts.get(id,0)+1
	encounter.counts=counts
	encounter.location=location(encounter.wave).name
	return encounter

func advance(g):
	var next=next_encounter(g)
	if next.is_empty():return
	g.wave=next.wave
	bonus=next.bonus

# Reuse indices and the matching visual nodes. Never redirect a projectile in flight.
func reusable(g,id,side):
	for a in g.actors:
		if a.hp>0 or a.side!=side or a.d.id!=id or a.get("board_unit",false):continue
		if g.pending_hits.any(func(hit):return hit.a.actor_id==a.actor_id or hit.b.actor_id==a.actor_id):continue
		return a.actor_id
	return -1

func reinforce(g):
	var settings=cfg.bonus
	var groups=settings.groups
	var now=g.elapsed+0.00001
	if group_index+1<groups.size() and now>=groups[group_index+1].start:
		group_index+=1
		next_group=groups[group_index].start
	if now<next_group:return
	var group=groups[group_index]
	next_group+=group.interval
	var occupied=0
	for a in g.actors:
		if a.d.id==settings.id and a.hp>0:occupied+=1
	var count=mini(int(group.count),int(settings.limit)-occupied)
	g.bonus_sequence+=1
	var deployed=0
	for i in count:
		var row=i/8
		var columns=mini(8,count-row*8)
		var pos=Vector2((i%8-(columns-1)*0.5)*1.2,-g.WAVE_FRONT-row*1.3)
		var troll=g.spawn(settings.id,1,pos)
		if troll!=null:
			troll.bonus_group=g.bonus_sequence
			deployed+=1
	if deployed>0:g.bonus_groups[g.bonus_sequence]=deployed

func tick(g):
	if bonus:reinforce(g)
	Monsters.tick_zones(g,zones)
