extends SceneTree
const Game=preload("res://match.gd")
var checks=0
var errors=0
func check(ok,label):
 checks+=1
 if not ok:
  errors+=1
  printerr("ELF FAIL: ",label)
func near(a,b):return absf(a-b)<0.0001
func pair(id="elf_archer",victim="ogre"):
 var g=Game.new(3)
 g.phase=Game.BATTLE
 g.elapsed=30.0
 var a=g.spawn(id,0,Vector2.ZERO)
 var b=g.spawn(victim,1,Vector2(0,1))
 b.hp=10000.0
 return [g,a,b]
func _initialize():call_deferred("run")
func run():
 var g=Game.new(3)
 var roster=g.rules.units.filter(func(d):return int(d.faction)==3 and not d.get("summonOnly",false))
 check(roster.size()==13,"13 distinct playable elves")
 check(roster.filter(func(d):return d.shop).size()==3,"three roots, cavalry removed")
 var ids=[]
 for d in g.rules.units:
  check(d.id not in ids,"unique id "+d.id)
  ids.append(d.id)
  for child in d.next:check(g.db[child].faction==d.faction,"same-faction branch "+child)
 check(g.db.blade_dancer.next==["shadow_blade"],"shadow blade from dancer")
 check(g.db.elf_sniper.next==["elf_leader"],"leader follows latest sniper card")
 check(g.db.elf_druid.next==["high_druid","wind_caster"],"corrected druid fork")
 check(g.db.slime.faction==4 and g.db.elf_scout.faction==3,"creature category distinct")
 check(g.buy(0,"elf_scout") and g.upgrade(0,"elf_archer"),"elf shop upgrade")
 for id in ["elf_leader","nature_lord","shadow_blade"]:
  g=Game.new(3)
  g.gold=10000
  var parent="elf_sniper" if id=="elf_leader" else ("high_druid" if id=="nature_lord" else "blade_dancer")
  g.board[0]={"id":id,"weakest":false}
  g.board[1]={"id":parent,"weakest":false}
  check(not g.upgrade(1,id),"unique limit "+id)
 var sample=pair()
 g=sample[0]
 var a=sample[1]
 var b=sample[2]
 for n in 3:g.strike(a,b)
 check(g.pending_hits.size()==4 and a.attack_count==3,"third attack produces two physical projectiles")
 sample=pair("elf_sniper")
 g=sample[0];a=sample[1];b=sample[2]
 var baseline=g.attack_damage(a,b)
 for n in 4:g.strike(a,b)
 var profile=g.pending_hits[-1].profile
 check(profile.multiplier==2 and profile.armor_ignore==0.5,"fourth sniper shot profile")
 check(g.attack_damage(a,b,profile)>2*baseline,"half defense penetration")
 sample=pair("elf_hunter")
 g=sample[0];a=sample[1];b=sample[2]
 g.resolve_strike(a,b)
 check(b.poison==4 and b.poison_dps==1,"poison on hit")
 b.poison=1
 g.resolve_strike(a,b)
 check(b.poison==4 and b.poison_dps==1,"poison refresh no stacking")
 var undead=g.spawn("bones",1,Vector2(1,1))
 g.resolve_strike(a,undead)
 check(undead.poison==0,"preserved undead immunity")
 sample=pair("blade_dancer")
 g=sample[0];a=sample[1];b=sample[2]
 for n in 5:g.resolve_strike(a,b)
 check(a.blade_stacks==3 and a.blade_time==4,"max three attack stacks")
 Game.HumanRules.refresh_auras(g);Game.ElfRules.refresh_auras(g)
 check(near(g.attack_speed_factor(a),1.3),"stack multiplier")
 Game.ElfRules.tick(a,4)
 check(a.blade_stacks==0,"stacks expire")
 b.pos=Vector2(0,5)
 a.elf_cool.dash=0
 var old=a.pos
 check(Game.ElfRules.advance_dash(g,a),"dash starts")
 check(a.pos.distance_to(old)<=0.5001 and a.pos.distance_to(old)>0,"continuous dash, no teleport")
 for i in 12:Game.ElfRules.advance_dash(g,a)
 check(a.pos.distance_to(b.pos)<=1.001 and g.pending_hits.size()==1,"dash hits on contact once")
 check(g.pending_hits[0].profile.multiplier==1.5,"dash damage +50%")
 sample=pair("shadow_blade")
 g=sample[0];a=sample[1];b=sample[2]
 a.elf_cool.cloak=0
 Game.ElfRules.cast(g,a)
 check(a.invisible==5 and a.elf_cool.cloak==12,"cloak duration cooldown")
 check(g.target(b)==null,"cannot target cloaked enemy")
 g.strike(a,b)
 check(a.invisible==0 and g.pending_hits[-1].profile.multiplier==3,"attack breaks cloak and snapshots triple damage")
 sample=pair("elf_druid")
 g=sample[0];a=sample[1];b=sample[2]
 a.elf_cool.roots=0
 Game.ElfRules.cast(g,a)
 check(b.root==3 and b.roots==3 and b.root_dps==1,"base roots 3s 1DPS")
 a.cool=10000;b.cool=10000;b.ability=10000
 var hp=b.hp
 for i in 60:g.step()
 check(near(hp-b.hp,3),"root DOT exact total three")
 sample=pair("nature_lord")
 g=sample[0];a=sample[1];b=sample[2]
 var c=g.spawn("orc",1,Vector2(1,1))
 var d=g.spawn("orc",1,Vector2(-1,1))
 var e=g.spawn("orc",1,Vector2(2,1))
 a.hp=10
 a.elf_cool.roots=0;a.elf_cool.ent=0;a.elf_cool.heal=0
 Game.ElfRules.cast(g,a)
 check(g.actors.filter(func(v):return v.root==5 and v.root_dps==2).size()==3,"lord roots up to three")
 check(g.actors[-1].d.id=="ancient_ent" and g.actors[-1].hp==25 and g.actors[-1].side==0,"ancient ent correct owner stats")
 check(a.hp==15,"forest heal includes caster")
 sample=pair("high_druid")
 g=sample[0];a=sample[1];b=sample[2]
 a.elf_cool.ent=0;a.elf_cool.roots=0
 Game.ElfRules.cast(g,a)
 check(g.actors[-1].d.id=="small_ent" and g.actors[-1].hp==10,"small ent")
 check(b.root==5 and b.root_dps==1,"high druid roots")
 check(g.board.count(null)==40,"summons never enter persistent board")
 sample=pair("wind_caster")
 g=sample[0];a=sample[1];b=sample[2]
 a.elf_cool.gust=0;a.elf_cool.wind=0
 var before=b.hp
 Game.ElfRules.cast(g,a)
 check(near(before-b.hp,5) and b.gust_time==0.3,"gust five damage")
 a.cool=10000;b.cool=10000;b.ability=10000
 old=b.pos
 for i in 6:g.step()
 check(near(b.pos.distance_to(old),3),"gust exact three metre travel")
 Game.HumanRules.refresh_auras(g);Game.ElfRules.refresh_auras(g)
 check(near(a.aura_rate,1.25) and near(a.aura_move,1.25),"wind +25% rate and move")
 sample=pair("elf_leader")
 g=sample[0];a=sample[1];b=sample[2]
 var archer=g.spawn("elf_archer",0,Vector2(1,1))
 var mage=g.spawn("elf_druid",0,Vector2(1,1))
 var foot=g.spawn("elf_warrior",0,Vector2(1,1))
 Game.HumanRules.refresh_auras(g);Game.ElfRules.refresh_auras(g)
 check(archer.aura_range==1.2 and archer.aura_damage==1.2,"leader shooter aura")
 check(mage.aura_range==1 and foot.aura_damage==1,"aura only physical shooters")
 a.elf_cool.precision=0;a.elf_cool.hail=0
 for i in 6:g.spawn("orc",1,Vector2(i*0.1,2))
 Game.ElfRules.cast(g,a)
 check(g.pending_hits.size()==6,"one precision and five hail projectiles")
 var victims=[]
 for hit in g.pending_hits:
  if hit.profile.get("armor_ignore",0)==0:victims.append(hit.b.actor_id)
 var different={}
 for victim in victims:different[victim]=true
 check(different.size()==5,"hail different targets")
 # Probability is deterministic and sampled broadly; active and magic never dodge.
 sample=pair("orc","elf_warrior")
 g=sample[0];a=sample[1];b=sample[2]
 var misses=0
 for i in 4000:
  var hp_before=b.hp
  g.resolve_strike(a,b)
  if near(hp_before,b.hp):misses+=1
 check(misses>480 and misses<720,"15% evasion distribution")
 for i in 100:
  var hp_before=b.hp
  g.resolve_strike(a,b,{"active":true})
  check(b.hp<hp_before,"active physical bypass dodge")
 a.d=g.db.elf_druid
 for i in 100:
  var hp_before=b.hp
  g.resolve_strike(a,b)
  check(b.hp<hp_before,"magic bypass dodge")
 # All 16 faction pairings, actual 11-round series; the same purchasing API.
 for own in Game.FactionRules.playable():
  for enemy in Game.FactionRules.playable():
   g=Game.new(own,Game.MODE_DUEL,enemy,832+own)
   check(g.bot_faction==enemy,"bot supports fourth faction")
   for round_number in range(1,12):
    Game.BotArmy.prepare(g,round_number,1771)
    g.start()
    g.advance(300)
    check(g.phase==Game.RESULT,"full duel terminates %d/%d round%d" % [own,enemy,round_number])
    check(g.gold>=0 and g.bot.gold>=0,"legal economy")
    if g.phase!=Game.RESULT:break
    if round_number<11:g.next_round()
 # Every elf can face each PvE wave, including bosses and the final lineup.
 for unit in roster:
  for wave in range(1,12):
   g=Game.new(3)
   g.board[0]={"id":unit.id,"weakest":false}
   g.round_no=wave;g.wave=wave
   g.start();g.advance(300)
   check(g.phase==Game.RESULT,"PvE elf wave terminates "+unit.id+"/"+str(wave))
 print("ELF CHECKS ",checks," failures ",errors)
 quit(int(errors>0))
