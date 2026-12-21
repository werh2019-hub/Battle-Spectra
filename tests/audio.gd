extends SceneTree
var checks=0
var failures=0
var audio
var app
var capture:AudioEffectCapture
var recorded=PackedVector2Array()
var max_playing=0
var max_streams=0
func check(ok,label):
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL AUDIO: ",label)
func _initialize():call_deferred("run")
func pause(seconds):await create_timer(seconds).timeout
func _process(_dt):
 if audio!=null:
  max_playing=maxi(max_playing,audio.players.filter(func(p):return p.playing).size())
  max_streams=maxi(max_streams,audio.players.filter(func(p):return p.stream!=null).size())
 if capture!=null and capture.get_frames_available()>0:
  recorded.append_array(capture.get_buffer(capture.get_frames_available()))
 return false
func settled():await pause(audio.FADE_SECONDS+0.2)
func run():
 audio=root.get_node("AudioManager")
 audio.settings_path="res://.godot/audio-settings-test.cfg"
 var config=ConfigFile.new()
 if OS.get_environment("BS_AUDIO_RELOAD_TEST")=="1":
  audio.load_settings()
  for key in ["master","music","sfx"]:check(is_equal_approx(audio.volumes[key],{"master":0.6,"music":0.27,"sfx":0.42}[key]),"fresh launch restores "+key)
  print("AUDIO RELOAD CHECKS ",checks," failures ",failures)
  quit(int(failures>0))
  return
 check(audio.FADE_SECONDS>=2 and audio.FADE_SECONDS<=3,"fade duration two to three seconds")
 var expected={"menu":4,"placement":6,"battle":6,"boss":3,"final":3,"victory":2,"defeat":2,"faction_humans":1,"faction_orcs":1,"faction_undead":1,"faction_elves":1}
 check(audio.tracks.size()==30,"thirty unique cues")
 for stage in expected:
  check(audio.playlists.get(stage,[]).size()==expected[stage],"playlist count "+stage)
  var last=""
  for cycle in 3:
   var seen=[]
   for i in expected[stage]:
    var id=audio.draw_next(stage)
    check(not id in seen,"no repeats before bag exhausted "+stage)
    if expected[stage]>1:check(id!=last,"no adjacent repeat across bag boundaries "+stage)
    seen.append(id)
    last=id
 for id in audio.tracks:
  var row=audio.tracks[id]
  check(row.license=="CC-BY-4.0" and row.author=="Kevin MacLeod" and row.source_url.begins_with("https://incompetech.com/"),"licensed source "+id)
  var stream=ResourceLoader.load(row.path,"AudioStreamOggVorbis",ResourceLoader.CACHE_MODE_IGNORE)
  check(stream is AudioStreamOggVorbis and stream.get_length()>5,"load local OGG "+id)
  check(not stream.loop,"playlist controls endings "+id)
  if row.role in ["victory","defeat"]:check(stream.get_length()<=15.5,"short result cue "+id)
 audio.bags.clear()
 audio.last_tracks.clear()
 audio.last_global_track=""
 for key in audio.DEFAULT_VOLUMES:audio.set_volume(key,audio.DEFAULT_VOLUMES[key])
 capture=AudioEffectCapture.new()
 capture.buffer_length=2.0
 AudioServer.add_bus_effect(0,capture)
 app=load("res://Main.tscn").instantiate()
 root.add_child(app)
 app.set_process(false)
 await settled()
 check(audio.current_stage=="menu","main menu playlist")
 var count=audio.play_count
 app.options()
 check(audio.play_count==count,"settings do not restart theme")
 app.begin(0)
 await settled()
 check(audio.current_stage=="placement","placement playlist")
 audio.players[audio.active].seek(17)
 await pause(0.25)
 audio.play_stage("battle")
 var placement_pos=audio.bookmarks.placement.position
 await settled()
 audio.players[audio.active].seek(23)
 await pause(0.25)
 audio.play_stage("placement")
 check(absf(audio.players[audio.active].get_playback_position()-placement_pos)<0.3,"placement resumes at saved position")
 var battle_pos=audio.bookmarks.battle.position
 await settled()
 audio.play_stage("battle")
 check(absf(audio.players[audio.active].get_playback_position()-battle_pos)<0.3,"battle resumes at saved position")
 await pause(0.3)
 count=audio.play_count
 audio.play_stage("placement")
 check(audio.play_count==count,"fade reversal reuses stream")
 audio.play_stage("faction_humans")
 audio.play_stage("boss")
 check(audio.pending_stage=="boss","rapid third-stage changes coalesce")
 await pause(audio.FADE_SECONDS*2+0.4)
 check(audio.current_stage=="boss","special theme wins pending transition")
 check(audio.players.filter(func(p):return p.playing).size()==1,"one theme after fade")
 var old_id=audio.slot_tracks[audio.active]
 audio.players[audio.active].seek(audio.players[audio.active].stream.get_length()-audio.FADE_SECONDS-0.1)
 await pause(0.4)
 check(audio.slot_tracks[audio.active]!=old_id,"next track starts before current ends")
 await settled()
 for side in 4:
  audio.play_faction(side)
  await settled()
  check(audio.current_stage==["faction_humans","faction_orcs","faction_undead","faction_elves"][side],"faction theme "+str(side))
 audio.players[audio.active].seek(audio.players[audio.active].stream.get_length()-audio.FADE_SECONDS-0.1)
 await pause(0.4)
 await settled()
 check(audio.current_stage=="menu","single faction theme returns to ambience without repeating")
 audio.play_stage("victory")
 await settled()
 old_id=audio.slot_tracks[audio.active]
 audio.players[audio.active].seek(audio.players[audio.active].stream.get_length()-0.15)
 await pause(0.4)
 check(not audio.players[audio.active].playing,"result cue ends without looping")
 audio.play_stage("victory")
 check(audio.slot_tracks[audio.active]!=old_id,"next match uses other victory cue")
 await settled()
 audio.play_stage("defeat")
 await settled()
 check(audio.current_stage=="defeat","defeat playlist")
 app.game.round_no=1
 count=audio.play_count
 app.result()
 check(audio.play_count==count,"ordinary wave result has no separate sting")
 app.menu()
 await settled()
 app.roster(0)
 await settled()
 check(audio.current_stage=="faction_humans","faction tree integration")
 count=audio.play_count
 app.unit_sheet("footman",0)
 check(audio.play_count==count,"faction card preserves theme")
 app.begin(0)
 await settled()
 app.game.phase=app.Game.BATTLE
 app.game.actors.clear()
 app.game.spawn("farmer",0,Vector2.ZERO)
 app.game.spawn("bear",1,Vector2(0,5))
 app.show_fight()
 await settled()
 check(audio.current_stage=="boss","boss state selects boss music")
 app.game.round_no=app.game.rules.rounds+1
 app.show_fight()
 await settled()
 check(audio.current_stage=="final","final has higher priority than boss")
 app.game.won=false
 app.result()
 await settled()
 check(audio.current_stage=="defeat","final loss triggers ending cue")
 var history=audio.history.size()
 for match_index in 3:
  app.begin(0)
  await settled()
  check(audio.history.size()>history,"session playback survives new match "+str(match_index))
  history=audio.history.size()
  audio.play_stage("battle")
  await settled()
 app.options()
 for key in ["master","music","sfx"]:check(app.hud.find_child("Volume_"+key,true,false) is HSlider,"existing volume slider "+key)
 audio.set_volume("music",0)
 check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")),"mute music")
 audio.set_volume("master",0)
 check(AudioServer.is_bus_mute(0),"mute master")
 audio.set_volume("master",0.6)
 audio.set_volume("music",0.27)
 audio.set_volume("sfx",0.42)
 check(config.load(audio.settings_path)==OK and config.get_value("audio","music")==0.27,"volume persistence isolated from user settings")
 audio.volumes.music=1
 audio.load_settings()
 check(is_equal_approx(audio.volumes.music,0.27),"reload volume")
 check(max_playing<=2 and max_streams<=2,"at most two loaded/playing themes including fades")
 var peak=0.0
 for frame in recorded:peak=maxf(peak,maxf(absf(frame.x),absf(frame.y)))
 check(recorded.size()>44100 and peak>0.0001,"real audio mixer generates PCM")
 check(peak<1.0,"no clipped PCM in transitions")
 var summary={"checks":checks,"failures":failures,"pcm_frames":recorded.size(),"mix_rate":AudioServer.get_mix_rate(),"peak":peak,"max_loaded_streams":max_streams,"max_playing":max_playing,"history":audio.history}
 var output=FileAccess.open("res://.godot/audio-test-results.json",FileAccess.WRITE)
 output.store_string(JSON.stringify(summary,"  "))
 print("AUDIO CHECKS ",checks," failures ",failures," PCM frames ",recorded.size()," peak ",peak," max streams ",max_streams)
 app.queue_free()
 await root.get_node("AudioManager").shutdown()
 quit(int(failures>0))
