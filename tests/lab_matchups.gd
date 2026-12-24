extends SceneTree
# Exhaustive 1v1 sweep, including mirrored sides. The timeout applies only to this test.
const Game=preload("res://match.gd")
const Lab=preload("res://ui/laboratory.gd")
const TIME_LIMIT=240.0

func _initialize():
	var catalog=Game.new(2,Game.MODE_LAB)
	var ids=catalog.db.keys().filter(catalog.lab_allowed)
	var errors=0
	var battles=0
	var longest=0.0
	for left in ids:
		for right in ids:
			var g=Game.new(2,Game.MODE_LAB)
			g.phase=Game.BATTLE
			g.rng.seed=1
			var lab={"game":g,"lab_count":[1,1],"lab_priority":["nearest","nearest"],"lab_movement":["direct","direct"]}
			Lab.spawn_team(lab,0,left)
			Lab.spawn_team(lab,1,right)
			g.advance(TIME_LIMIT)
			battles+=1
			longest=maxf(longest,g.elapsed)
			if g.phase!=Game.RESULT or g.reward!=0 or g.kill_gold!=0 or g.gold!=g.rules.start:
				errors+=1
				printerr("FAIL lab: ",left," vs ",right," at ",g.elapsed)
			for unit in g.actors:
				if not is_finite(unit.hp) or not unit.pos.is_finite() or unit.pos!=unit.pos.clamp(Game.FIELD_MIN,Game.FIELD_MAX):
					errors+=1
					printerr("FAIL actor: ",unit.d.id," in ",left," vs ",right)
		if battles%(ids.size()*10)==0:print("Lab battles: ",battles)
	if ids.is_empty():errors+=1
	print("LAB ",ids.size()," units, ",battles," matchups, max ",snappedf(longest,0.01)," s, ",errors," failures")
	quit(int(errors>0))
