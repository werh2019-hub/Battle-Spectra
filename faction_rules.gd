extends RefCounted
# Stable IDs for people, orcs, undead and elves. Keep locked entries in the tree.
const AVAILABLE=[true,false,true,true]
const PLAYABLE_COUNT=4

static func allowed(side:int)->bool:
	return side>=0 and side<AVAILABLE.size() and AVAILABLE[side]

static func playable()->Array[int]:
	var ids:Array[int]=[]
	for side in AVAILABLE.size():
		if allowed(side):ids.append(side)
	return ids

static func opponent(requested:int,rng:RandomNumberGenerator)->int:
	if allowed(requested):return requested
	var ids=playable()
	return ids[rng.randi_range(0,ids.size()-1)] if not ids.is_empty() else -1

const CREATURES=4
const NAMES=["Налогообложение","Жажда битвы","Мёртвое тело","Лесная грация"]
const DESCRIPTIONS=[
	"В конце каждого основного раунда: +10 золотых независимо от исхода. Победа: 40; поражение: 30.",
	"При здоровье строго ниже 50%: +25% к скорости атаки. Бонус исчезает при восстановлении здоровья до половины.",
	"Все бойцы нежити невосприимчивы к страху, яду, ослаблению, снижению брони, замедлению атак и другим негативным эффектам.",
	"15% шанс уклониться от обычной физической атаки. Магия и активные способности не уклоняются."
]
static func immune_to_debuffs(a):
	return int(a.d.faction)==2
static func thirsty(a):
	return a.d.has("thirstThreshold") and a.hp>0 and a.hp<a.d.hp*a.d.thirstThreshold

static func attack_speed_factor(a):
	var factor=1.25 if int(a.d.faction)==1 and a.hp>0 and a.hp<a.d.hp*0.5 else 1.0
	if thirsty(a):factor*=1.0+a.d.thirstBonus
	factor*=0.5 if a.get("frost",0)>0 else (0.7 if a.get("chill",0)>0 else 1.0)
	factor*=a.get("aura_rate",1.0)
	return factor/(3.0 if a.daze>0 else 1.0)
static func trait_text(faction):
	return NAMES[faction]+" · "+DESCRIPTIONS[faction] if faction>=0 and faction<PLAYABLE_COUNT else ""
