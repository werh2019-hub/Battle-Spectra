extends RefCounted
# Elf effects are independent of meshes and work for both teams and all modes.
const BOWS=["elf_scout","elf_archer","elf_hunter","elf_sniper","elf_leader"]
const CASTERS=["elf_druid","high_druid","nature_lord","wind_caster"]
const TEXT={
 "double_arrow":"Быстрая стрельба\nКаждая третья атака выпускает две стрелы. Каждая наносит полный урон.",
 "poison_arrows":"Отравленные стрелы\nПри попадании: 1 урон/с в течение 4 с. Повторное попадание обновляет длительность; яд не складывается.",
 "sniper_shot":"Точный выстрел\nКаждая четвёртая атака наносит двойной урон и игнорирует 50% защиты.",
 "leader_shot":"Точный выстрел\nВыстрел с двойным уроном, полностью игнорирующий защиту.",
 "leader_aura":"Воля предводителя\nСоюзные физические стрелки в радиусе 15 м получают +20% к урону и дальности атаки.",
 "arrow_hail":"Град стрел\nВыпускает до пяти стрел по разным противникам в пределах дальности. Каждая наносит 10 физического урона до защиты.",
 "fast_blades":"Быстрые клинки\nУспешные попадания повышают скорость атаки на 10% на 4 с. До трёх сложений; попадание обновляет длительность.",
 "shadow_step":"Теневой шаг\nСовершает рывок к наземной цели на расстояние до 4 м и наносит удар с +50% физического урона.",
 "shadow_cloak":"Покров теней\nСтановится невидимым на 5 с. Враги не могут выбрать его целью; первая атака снимает невидимость.",
 "death_strike":"Смертельный удар\nАтака из невидимости наносит тройной физический урон.",
 "elf_roots":"Опутывающие корни\nОбездвиживает цель и наносит периодический магический урон.",
 "summon_ent":"Призыв энта\nПризывает энта, который сражается до гибели или конца боя.",
 "forest_heal":"Сила леса\nВосстанавливает 5 HP всем союзникам в радиусе 10 м.",
 "wind_gust":"Порыв ветра\nНаносит цели 5 магического урона и отбрасывает на 3 м.",
 "wind_cover":"Покров ветра\nСоюзники в радиусе 12 м получают +25% скорости передвижения и атаки на 6 с. Повторные эффекты обновляют время."
}
const FIRST_ENT_DELAY := 20.0

static func initialize(a):
 a.elf_cool={"roots":10.0,"ent":FIRST_ENT_DELAY,"heal":15.0,"gust":10.0,"wind":15.0,"precision":10.0,"hail":15.0,"dash":8.0,"cloak":12.0}
 a.attack_count=0
 a.blade_stacks=0
 a.blade_time=0.0
 a.invisible=0.0
 a.wind_time=0.0
 a.dash_target=-1
 a.dash_left=0.0
 a.aura_range=1.0
 a.gust_time=0.0
 a.gust_velocity=Vector2.ZERO

static func tick(a,dt):
 for key in a.elf_cool:a.elf_cool[key]=maxf(0,a.elf_cool[key]-dt)
 for key in ["blade_time","invisible","wind_time"]:a[key]=maxf(0,a[key]-dt)
 if a.blade_time<=0:a.blade_stacks=0

static func refresh_auras(g):
 for a in g.actors:
  a.aura_range=1.0
  if a.wind_time>0:
   a.aura_rate*=1.25
   a.aura_move*=1.25
  a.aura_rate*=1.0+0.1*a.blade_stacks if a.blade_time>0 else 1.0
 for source in g.actors:
  if source.hp<=0 or not "leader_aura" in source.d.skills:continue
  for ally in g.actors:
   if ally.hp<=0 or g.team(ally)!=g.team(source) or ally.pos.distance_to(source.pos)>15 or ally.d.range<=3 or ally.d.get("magic",false):continue
   # Unique leader; do not compound identical auras.
   ally.aura_range=1.2
   ally.aura_damage=maxf(ally.aura_damage,1.2)

static func attack_profile(g,a):
 a.attack_count+=1
 var profile={}
 if g.abilities_ready():
  if "double_arrow" in a.d.skills and a.attack_count%3==0:profile.arrows=2
  if "sniper_shot" in a.d.skills and a.attack_count%4==0:
   profile.multiplier=2.0
   profile.armor_ignore=0.5
   g.mark(a,"Точный выстрел")
  if a.invisible>0 and "death_strike" in a.d.skills:
   profile.multiplier=3.0
   g.mark(a,"Смертельный удар")
 a.invisible=0.0
 return profile

static func on_hit(g,a,b):
 if not g.abilities_ready():return
 if "poison_arrows" in a.d.skills and b.hp>0 and g.apply_debuff(b,"poison",4.0):
  b.poison_dps=1.0
  b.poison_source=a.actor_id
  b.poison_side=g.team(a)
  g.mark(b,"Яд · 4 с")
  g.ability_visual("poison_hit",b)
 if "fast_blades" in a.d.skills:
  a.blade_stacks=mini(3,a.blade_stacks+1)
  a.blade_time=4.0

static func enemies(g,a):
 return g.actors.filter(func(b):return b.hp>0 and b.invisible<=0 and g.team(b)!=g.team(a) and b.pos.distance_to(a.pos)<=a.d.range*a.aura_range)

static func cast(g,a):
 if int(a.d.faction)!=3 or not a.has("mana") or not g.abilities_ready() or a.stun>0 or a.daze>0 or a.fear>0:return
 var skills=a.d.skills
 if "shadow_cloak" in skills and g.activate_ability(a,"shadow_cloak"):
  a.invisible=5.0
  g.ability_visual("shadow_cloak",a)
  g.mark(a,"Невидимость")
 if "wind_cover" in skills and g.activate_ability(a,"wind_cover"):
  for ally in g.actors:
   if ally.hp>0 and g.team(ally)==g.team(a) and ally.pos.distance_to(a.pos)<=12:ally.wind_time=6.0
  g.ability_visual("wind_cover",a,null,12.0)

 # Summoning takes priority over healing and roots on a shared mana pool.
 var foes=enemies(g,a)
 foes.sort_custom(func(x,y):return x.pos.distance_squared_to(a.pos)<y.pos.distance_squared_to(a.pos))
 var b=foes[0] if not foes.is_empty() else null
 if b!=null and "summon_ent" in skills and g.can_use_ability(a,"summon_ent"):
  var id="ancient_ent" if a.d.id=="nature_lord" else "small_ent"
  var summoned=g.spawn(id,g.team(a),(a.pos+a.pos.direction_to(b.pos)).clamp(g.FIELD_MIN,g.FIELD_MAX),false,false)
  if summoned!=null:
   g.activate_ability(a,"summon_ent")
   summoned.summoned=true
   g.ability_visual("summon",summoned)
 if "forest_heal" in skills and g.can_use_ability(a,"forest_heal"):
  var wounded=g.actors.filter(func(ally):return ally.hp>0 and ally.hp<ally.d.hp and g.team(ally)==g.team(a) and ally.pos.distance_to(a.pos)<=10)
  if not wounded.is_empty() and g.activate_ability(a,"forest_heal"):
   for ally in wounded:
    g.heal_unit(a,ally,5)
    g.ability_visual("heal",ally)
   g.ability_visual("nature",a,null,10.0)
 if b==null:return
 if "elf_roots" in skills and g.can_use_ability(a,"elf_roots"):
  var duration=3.0 if a.d.id=="elf_druid" else 5.0
  var targets=foes.slice(0,3 if a.d.id=="nature_lord" else 1).filter(
   func(v):return v.flight<=0 and not "spirit" in v.d.skills and not g.FactionRules.immune_to_debuffs(v))
  if not targets.is_empty() and g.activate_ability(a,"elf_roots"):
   for victim in targets:
    g.apply_debuff(victim,"root",duration)
    g.apply_debuff(victim,"roots",duration)
    victim.root_dps=2.0 if a.d.id=="nature_lord" else 1.0
    victim.root_source=a.actor_id
    victim.root_side=g.team(a)
    g.ability_visual("elf_roots",a,victim)
 if "wind_gust" in skills and g.activate_ability(a,"wind_gust"):
  g.ability_damage(a,b,5.0)
  if not "spirit" in b.d.skills and not g.FactionRules.immune_to_debuffs(b):
   b.gust_time=0.3
   b.gust_velocity=a.pos.direction_to(b.pos)*10.0
  g.ability_visual("wind_gust",a,b)
 if "arrow_hail" in skills and g.activate_ability(a,"arrow_hail"):
  g.HumanRules.shuffle_with_rng(foes,g.rng)
  for i in mini(5,foes.size()):g.queue_attack(a,foes[i],{"active":true,"base_damage":10.0,"fixed":true},i*0.06)
 if "leader_shot" in skills and g.activate_ability(a,"leader_shot"):
  g.queue_attack(a,b,{"multiplier":2.0,"armor_ignore":1.0,"active":true})
  g.mark(a,"Точный выстрел")

 # Dash searches beyond melee reach, moves continuously and stops at contact.
static func advance_dash(g,a):
 if "shadow_step" not in a.d.skills:return false
 if a.dash_left<=0 and g.can_use_ability(a,"shadow_step") and a.stun<=0 and a.daze<=0 and a.fear<=0 and a.root<=0:
  var b=g.target(a,true)
  if b!=null and b.flight<=0 and a.pos.distance_to(b.pos)<=a.d.range+4.0 and g.activate_ability(a,"shadow_step"):
   a.dash_target=b.actor_id
   a.dash_left=4.0
   g.ability_visual("shadow_step",a,b)
 if a.dash_left<=0:return false
 if a.stun>0 or a.daze>0 or a.root>0 or a.fear>0:
  a.dash_left=0.0
  return false
 var victim=g.actors[a.dash_target]
 if victim.hp<=0 or victim.flight>0 or victim.invisible>0 or g.team(victim)==g.team(a):
  a.dash_left=0.0
  return false
 var distance=a.pos.distance_to(victim.pos)
 var travel=minf(maxf(0,distance-a.d.range),minf(a.dash_left,10.0*g.STEP))
 a.pos=(a.pos.move_toward(victim.pos,travel)).clamp(g.FIELD_MIN,g.FIELD_MAX)
 a.dash_left-=travel
 if distance-travel<=a.d.range+0.001:
  g.queue_attack(a,victim,{"multiplier":1.5,"active":true})
  a.cool=maxf(a.cool,1.0/a.d.rate)
  a.dash_left=0.0
 elif a.dash_left<=0.001:a.dash_left=0.0
 return true
