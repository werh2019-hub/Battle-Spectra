extends SceneTree
const Journal=preload("res://ui/journal.gd")
const PATH="user://test-profile-recovery.cfg"
var failures=0

func check(ok,label):
	if not ok:
		printerr("FAIL: ",label)
		failures+=1

func _initialize():call_deferred("run")

func run():
	var cfg=ConfigFile.new()
	cfg.set_value("profile","name",[])
	cfg.set_value("profile","crystals","37")
	cfg.set_value("profile","pace_revision",3)
	cfg.set_value("profile","pace",{})
	cfg.set_value("profile","bot_difficulty",[])
	cfg.set_value("interface","sensitivity",NAN)
	var good={"date":"2026-12-20","mode":"pve","faction":0,"duration":2.5,"wave":1,"round":1,"result":1,"stats":{"attack":9}}
	var bad=good.duplicate(true)
	bad.stats.attack="?"
	var wrong=good.duplicate(true)
	wrong.duration=NAN
	cfg.set_value("journal","history",[bad,good,wrong])
	cfg.set_value("journal","matches",11)
	cfg.save(PATH)
	var app=load("res://Main.tscn").instantiate()
	var default_name=app.nickname
	app.save_path=PATH
	root.add_child(app)
	check(app.page=="menu","menu opens even with incompatible saved fields")
	check(app.nickname is String and app.nickname==default_name and app.crystals is int and app.crystals==37,"name repaired and numeric balance kept")
	check(app.bot_difficulty==0 and is_finite(app.sensitivity),"valid settings restored")
	check(Journal.history(app.settings)==[good],"bad entries skipped individually")
	check(Journal.read(app.settings,"matches",0)==11,"match count preserved")
	if app.page=="menu":app.profile(true)
	app.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	await root.get_node("AudioManager").shutdown()
	print("PROFILE RECOVERY failures ",failures)
	quit(int(failures>0))
