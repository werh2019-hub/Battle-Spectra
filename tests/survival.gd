extends SceneTree
const Game=preload("res://match.gd")
var checks=0
var failures=0

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",label)

func wipe(g,side):
	var source=g.actors[0] if side==1 else g.actors.back()
	for a in g.actors:
		if a.side==side and a.hp>0:g.deal_damage(source,a,100000)
	g.step()

func _initialize():
	test_skills()
	test_retries()
	for f in [0,2,3]:
		var run=Game.new(f,Game.MODE_SURVIVAL)
		check(run.gold==60 and run.survival.lives==5 and run.remaining==90,"initial")
		check(run.buy(3,["farmer","","bones","elf_scout"][f]),"shop")
		var before=run.board.duplicate(true)
		for trial in 5:
			run.start()
			var coins=run.gold
			run.deal_damage(run.actors[0],run.actors[1],100)
			wipe(run,0)
			check(run.gold==coins+21+(10 if f==0 else 0),"loss + kill + tax")
			check(run.survival.lives==4-trial and run.wave==1,"lost one life")
			run.next_round()
			check(run.board==before and run.wave==1,"retry and preserve formation")
		check(run.final_round() and run.phase==Game.RESULT and not run.won,"defeat")
	var locked=Game.new(1,Game.MODE_SURVIVAL)
	locked.start()
	check(locked.phase==Game.PREP and not locked.buy(0,"orc"),"locked faction")
	var g=Game.new(0,Game.MODE_SURVIVAL)
	g.buy(3,"farmer")
	var bosses=0
	for wave in range(1,21):
		check(g.wave==wave and not g.survival.bonus,"wave %d"%wave)
		if wave<=6:
			var pve=Game.new()
			pve.wave=wave
			check(g.opposition()==pve.opposition(),"original army")
		g.start()
		var before=g.gold
		wipe(g,1)
		if wave==1:wipe(g,1)
		check(g.won and g.phase==Game.RESULT and g.survival.lives==5,"main victory")
		check(g.gold==before+40+g.kill_gold,"win and tax")
		if wave%5==0:
			check(g.kill_gold==5+wave,"boss bounty")
			bosses+=g.kill_gold
			check(g.survival.bounty(g,g.actors[1].d.id)==0,"boss paid once")
		g.next_round()
		if wave==10:
			check(g.survival.bonus and g.wave==10,"bonus entered")
			g.start()
			before=g.gold
			check(g.actors.size()==6,"5 trolls")
			wipe(g,1)
			check(g.phase==Game.BATTLE and g.survival.kills==5,"empty interval")
			g.advance(10)
			check(g.actors.size()==6 and g.actors[1].hp>0,"slot reuse")
			wipe(g,0)
			check(g.gold==before+20 and g.survival.lives==5 and g.reward==0,"bonus money")
			g.next_round()
			check(g.wave==11 and g.survival.bonus_done and g.phase==Game.PREP,"exit")
	check(bosses==70 and g.survival.cleared and g.phase==Game.RESULT and g.wave==20,"end")
	var stress=Game.new(0,Game.MODE_SURVIVAL)
	stress.survival.bonus=true
	stress.start()
	for t in [0,10,20,30,38,46,54,60,66,72,78,84,90,94,98,102,106,110,114,118,120,122]:
		stress.elapsed=t
		stress.survival.reinforce(stress)
		var count=stress.actors.filter(func(a):return a.hp>0).size()
		check(count==(5 if t<30 else (6 if t<60 else (8 if t<90 else 10))),"scheduled group %s"%t)
		for a in stress.actors:a.hp=0
	for i in 1000:
		stress.elapsed+=2
		stress.survival.reinforce(stress)
	check(stress.actors.size()==48,"bounded pool")
	print("SURVIVAL ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func test_skills():
	for id in ["mantis","troll","griffin","elder_tree","toad","bloodsucker","flytrap","croc","hydra","fungus","leech","basilisk","mud","leviathan"]:
		var g=Game.new(0,Game.MODE_SURVIVAL)
		g.phase=Game.BATTLE
		g.elapsed=5
		var monster=g.spawn(id,1,Vector2.ZERO)
		monster.hp-=10
		var hp=monster.hp
		var victim=g.spawn("farmer",0,Vector2(0,5))
		victim.hp=100
		for i in 3:
			var extra=g.spawn("farmer",0,Vector2(i*0.25,4))
			extra.hp=100
		g.enemy_skills(monster,victim,5)
		g.resolve_strike(monster,victim)
		Game.Survival.Monsters.tick(g,monster)
		match id:
			"mantis","croc":check(victim.bleed>0,id)
			"troll":check(monster.hp>hp,id)
			"griffin":check(monster.flight==0 and monster.pos.y>0,id)
			"elder_tree":check(victim.root>0 and monster.hp>hp and g.actors.size()==7,id)
			"toad":check(victim.pos.y<5,id)
			"bloodsucker","leech":check(monster.hp>hp,id)
			"flytrap":check(victim.root>0,id)
			"hydra":check(monster.hp>hp and g.actors.filter(func(v):return v.poison>0).size()==3,id)
			"fungus":check(g.actors.filter(func(v):return v.poison>0).size()==4,id)
			"basilisk":check(victim.stun>0,id)
			"mud":
				var reduced=g.attack_damage(victim,monster)
				monster.d.resist=0.0
				check(victim.slow_time>0 and reduced<g.attack_damage(victim,monster),id)
			"leviathan":
				var before=victim.hp
				g.survival.tick(g)
				check(g.survival.zones.size()==1 and victim.hp<before and victim.pos.y<5 and g.actors[2].hp<100,id)

func test_retries():
	var g=Game.new(0,Game.MODE_SURVIVAL)
	g.wave=10
	g.buy(3,"farmer")
	g.start()
	g.spawn("wood",1,Vector2.ZERO,false,false)
	g.deal_damage(g.actors[0],g.actors[1],9999)
	wipe(g,0)
	check(g.kill_gold==15 and g.reward==30 and g.survival.lives==4,"boss falls before defeat")
	g.next_round()
	g.start()
	wipe(g,1)
	check(g.kill_gold==0 and g.won,"no repeat boss gold")
	g.next_round()
	g.start()
	g.actors[0].hp=4
	g.advance(10.1)
	check(g.actors.size()==11 and g.actors[0].hp==4,"overlapping groups, persistent HP")
	wipe(g,0)
	g.next_round()
	g.start()
	wipe(g,0)
	g.next_round()
	check(g.wave==11 and not g.survival.bonus and g.survival.lives==3,"bonus cannot repeat")
	var pve=Game.new(0)
	pve.wave=5
	pve.buy(3,"farmer")
	pve.start()
	wipe(pve,1)
	check(pve.kill_gold==8,"PvE bear unchanged")
