extends RefCounted

const TACTICS={
	"direct":"Прямая атака",
	"flank_left":"Обход слева",
	"flank_right":"Обход справа",
	"hold":"Удержание позиции",
	"kite":"Дистанционный бой",
}
const DESCRIPTIONS={
	"direct":"Идёт к цели и атакует.",
	"flank_left":"Заходит за линию врага слева.",
	"flank_right":"Заходит за линию врага справа.",
	"hold":"Атакует в радиусе, не преследует.",
	"kite":"Атакует и отходит от близких угроз.",
}
const STATES={
	"approach":"Движение к цели","flanking":"Обход фланга","holding":"Удержание позиции",
	"retreat":"Отступление","attack":"Атака","fallback":"Обход невозможен — прямая атака",
}

var next_formation_check=0.0
var formations=[Rect2(),Rect2()]

static func normalize(value,unit,manual=true):
	if value=="hold" and not manual:return "direct"
	if TACTICS.has(value) and (value!="kite" or unit.range>3):return value
	return "direct"

static func flank_sign(side,tactic):
	var left=-1.0 if side==0 else 1.0
	return left if tactic=="flank_left" else -left

func refresh_formations(game):
	if game.elapsed+0.00001<next_formation_check:return
	next_formation_check=game.elapsed+game.rules.movementTactics.formationInterval
	var seen=[false,false]
	for unit in game.actors:
		if unit.hp<=0 or unit.flight>0 or unit.invisible>0:continue
		var side=game.team(unit)
		formations[side]=formations[side].expand(unit.pos) if seen[side] else Rect2(unit.pos,Vector2.ZERO)
		seen[side]=true
	for side in 2:
		if not seen[side]:formations[side]=Rect2()

static func unobstructed(game,actor,point):
	var radius=float(game.rules.movementTactics.unitClearance)
	var radius_sq=radius*radius
	for unit in game.actors:
		if unit.hp<=0 or unit.actor_id==actor.actor_id or (unit.flight>0)!=(actor.flight>0):continue
		var offset=unit.pos-actor.pos
		if absf(offset.x)>radius+absf(point.x-actor.pos.x) or absf(offset.y)>radius+absf(point.y-actor.pos.y):continue
		var start_sq=offset.length_squared()
		# Units can be displaced into one another. Only permit steps that separate them.
		if start_sq<radius_sq:
			if offset.dot(point-actor.pos)>0 or point.distance_squared_to(unit.pos)<=start_sq:return false
		elif Geometry2D.get_closest_point_to_segment(unit.pos,actor.pos,point).distance_squared_to(unit.pos)<radius_sq:
			return false
	return true

static func try_move(game,actor,destination,distance,detour=true):
	var offset=destination-actor.pos
	if offset.length_squared()<0.000001 or distance<=0:return false
	var step=offset.limit_length(distance)
	# Try the intended direction first. The two short alternatives only avoid local obstacles.
	var destination_step=(actor.pos+step).clamp(game.FIELD_MIN,game.FIELD_MAX)
	if destination_step.distance_squared_to(actor.pos)>0.000001 and unobstructed(game,actor,destination_step):
		actor.pos=destination_step
		return true
	if detour:
		for angle in [0.65,-0.65]:
			destination_step=(actor.pos+step.rotated(angle)).clamp(game.FIELD_MIN,game.FIELD_MAX)
			if destination_step.distance_squared_to(destination)<actor.pos.distance_squared_to(destination) and destination_step.distance_squared_to(actor.pos)>0.000001 and unobstructed(game,actor,destination_step):
				actor.pos=destination_step
				return true
	return false

static func end_flank(actor,failed):
	actor.maneuver.done=true
	actor.maneuver.failed=failed
	actor.move_state="fallback" if failed else ""

func flank(game,actor,target,speed_step):
	var state=actor.maneuver
	if state.get("done",false):return false
	var config=game.rules.movementTactics
	var side=game.team(actor)
	var direction=-1.0 if side==0 else 1.0
	if not state.has("since"):
		state.merge({"since":game.elapsed,"side":side,"stage":0,"stuck":0.0})
	if side!=state.side or game.elapsed-state.since>=config.flankTimeout:
		end_flank(actor,true)
		return false
	refresh_formations(game)
	var bounds=formations[1-side]
	var left=flank_sign(side,actor.movementTactic)<0
	var edge=bounds.position.x if left else bounds.end.x
	var lane=clampf(edge+(-config.flankClearance if left else config.flankClearance),
		game.FIELD_MIN.x+config.edgeMargin,game.FIELD_MAX.x-config.edgeMargin)
	var front=(bounds.end.y if side==0 else bounds.position.y) if bounds!=Rect2() else target.pos.y
	# Cross the enemy's front from the outside lane, then approach from the side.
	var ingress=front-direction*config.flankClearance
	var exit_depth=direction*maxf(direction*target.pos.y,direction*front+config.flankDepth)
	if state.stage==0 and absf(actor.pos.x-lane)<=config.waypointRadius:
		state.stage=1
		state.lane=lane
	if state.stage==1:lane=state.lane
	if state.stage==1 and (exit_depth-actor.pos.y)*direction<=config.waypointRadius:
		end_flank(actor,false)
		return false
	var depth=exit_depth if state.stage==1 else direction*minf(ingress*direction,actor.pos.y*direction)
	var waypoint=Vector2(lane,clampf(depth,game.FIELD_MIN.y,game.FIELD_MAX.y))
	if state.stage==1 and waypoint.distance_to(actor.pos)<=config.waypointRadius:
		end_flank(actor,true)
		return false
	actor.move_state="flanking"
	var before=actor.pos.distance_to(waypoint)
	try_move(game,actor,waypoint,speed_step)
	var progress=before-actor.pos.distance_to(waypoint)
	state.stuck=0.0 if progress>=speed_step*0.25 and progress>0.00001 else state.stuck+game.STEP
	if state.stuck>=config.flankStuckTime:
		end_flank(actor,true)
	return true

static func finish_retreat(game,actor):
	actor.maneuver.erase("retreat_until")
	actor.maneuver.next_retreat=game.elapsed+game.rules.movementTactics.kiteRecovery

static func kite(game,actor,reach,speed_step):
	var config=game.rules.movementTactics
	var state=actor.maneuver
	var budget=state.get("budget",float(config.kiteTotalRetreat))
	if budget<=0 or actor.hit>0 or actor.cool<=0.00001:
		if state.has("retreat_until"):finish_retreat(game,actor)
		return false
	if not state.has("retreat_until") and game.elapsed<state.get("next_retreat",0.0):return false
	var near_distance=minf(reach*config.kiteStartRatio,config.kiteMaxStart)
	var far_distance=minf(reach*config.kiteStopRatio,near_distance+config.kiteMaxGap)
	if game.elapsed>=state.get("next_scan",0.0):
		state.next_scan=game.elapsed+config.kiteScanInterval
		state.threat_id=-1
		var closest=far_distance*far_distance
		for unit in game.actors:
			if unit.hp<=0 or unit.invisible>0 or game.team(unit)==game.team(actor):continue
			var distance=actor.pos.distance_squared_to(unit.pos)
			if distance<closest:
				closest=distance
				state.threat_id=unit.actor_id
	var threat_id=int(state.get("threat_id",-1))
	var threat=game.actors[threat_id] if threat_id>=0 else null
	if threat==null or threat.hp<=0 or threat.invisible>0 or game.team(threat)==game.team(actor):
		if state.has("retreat_until"):finish_retreat(game,actor)
		return false
	var gap=actor.pos.distance_to(threat.pos)
	if not state.has("retreat_until"):
		if gap>=near_distance:return false
		state.retreat_until=game.elapsed+config.kiteRetreatTime
	if gap>=far_distance or game.elapsed>=state.retreat_until:
		finish_retreat(game,actor)
		return false
	var away=threat.pos.direction_to(actor.pos)
	if away==Vector2.ZERO:away=Vector2.DOWN if game.team(actor)==0 else Vector2.UP
	if not try_move(game,actor,actor.pos+away*(far_distance-gap),speed_step,false):
		finish_retreat(game,actor)
		return false
	state.budget=budget-game.STEP
	actor.move_state="retreat"
	return true

# Measure only eligible movement time. An effective firing position is progress.
static func needs_offensive_fallback(game,a,distance,reach):
	var state=a.maneuver
	if state.get("failed",false) or (a.movementTactic=="kite" and state.get("budget",1.0)<=0):return true
	if distance<=reach and not state.has("retreat_until"):
		state.offense_gap=distance
		state.offense_idle=0.0
		return false
	if distance<=state.get("offense_gap",INF)-0.35:
		state.offense_gap=distance
		state.offense_idle=0.0
	state.offense_idle=state.get("offense_idle",0.0)+game.STEP
	return state.offense_idle>=8.0
