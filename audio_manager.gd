extends Node
## Only two compressed OGG streams are retained; playlists and bookmarks are metadata.
const FADE_SECONDS=2.5
const DEFAULT_VOLUMES={"master":1.0,"music":0.35,"sfx":1.0}
const BUSES={"master":"Master","music":"Music","sfx":"SFX"}
const ONE_SHOTS=["victory","defeat"]
const Library=preload("res://audio/music/library.gd")
var volumes=DEFAULT_VOLUMES.duplicate()
var settings_path="user://audio.cfg"
var players:Array[AudioStreamPlayer]=[]
var tracks={}
var playlists={}
var bags={}
var bookmarks={}
var last_tracks={}
var history=[]
var slot_stages=["",""]
var slot_tracks=["",""]
var current_stage=""
var requested_stage=""
var pending_stage=""
var shutting_down=false
var active=-1
var transition:Tween
var play_count=0
var rng=RandomNumberGenerator.new()
var last_global_track=""
var transition_starts=[0.0,0.0]

func _ready():
 process_mode=Node.PROCESS_MODE_ALWAYS
 rng.randomize()
 var test_path=OS.get_environment("BS_AUDIO_SETTINGS_PATH")
 if not test_path.is_empty():settings_path=test_path
 for bus in ["Music","SFX"]:
  if AudioServer.get_bus_index(bus)<0:
   AudioServer.add_bus()
   var index=AudioServer.bus_count-1
   AudioServer.set_bus_name(index,bus)
   AudioServer.set_bus_send(index,"Master")
 var music_bus=AudioServer.get_bus_index("Music")
 var has_limiter=false
 for effect_index in AudioServer.get_bus_effect_count(music_bus):
  if AudioServer.get_bus_effect(music_bus,effect_index) is AudioEffectHardLimiter:has_limiter=true
 if not has_limiter:
  var limiter=AudioEffectHardLimiter.new()
  limiter.ceiling_db=-3.5
  limiter.release=0.1
  AudioServer.add_bus_effect(music_bus,limiter)
 load_settings()
 var manifest=Library.DATA
 if manifest is Dictionary:
  for track in manifest.tracks:tracks[track.id]=track
  for stage in manifest.playlists:
   playlists[stage]=manifest.playlists[stage].filter(func(id):return tracks.has(id) and track_available(tracks[id].path))
 else:
  # Keep the existing library playable while importing/downloading an expansion.
  for stage in ["menu","placement","battle"]:
   tracks[stage]={"id":stage,"path":"res://audio/music/"+stage+".ogg","gain_db":0.0}
   playlists[stage]=[stage] if track_available(tracks[stage].path) else []
 for i in 2:
  var player=AudioStreamPlayer.new()
  player.name="Music"+str(i+1)
  player.bus="Music"
  add_child(player)
  players.append(player)
  player.finished.connect(_on_finished.bind(i))

static func track_available(path):
 if not ResourceLoader.exists(path):return false
 # Exported games have remapped streams only. In source checkouts .import can
 # exist even if the original file is a text pointer or the import failed.
 if not OS.has_feature("editor") or not FileAccess.file_exists(path):return true
 var file=FileAccess.open(path,FileAccess.READ)
 return file!=null and file.get_buffer(4).get_string_from_ascii()=="OggS"

func load_settings():
 var config=ConfigFile.new()
 config.load(settings_path)
 for key in DEFAULT_VOLUMES:
  var stored=config.get_value("audio",key,DEFAULT_VOLUMES[key])
  volumes[key]=clampf(float(stored),0,1) if (stored is float or stored is int) and is_finite(stored) else DEFAULT_VOLUMES[key]
  apply_volume(key)

func set_volume(key:String,value:float):
 if not BUSES.has(key):return
 volumes[key]=clampf(value,0,1)
 apply_volume(key)
 var config=ConfigFile.new()
 for setting in volumes:config.set_value("audio",setting,volumes[setting])
 if config.save(settings_path)!=OK:push_warning("Не удалось сохранить громкость")

func apply_volume(key:String):
 var index=AudioServer.get_bus_index(BUSES[key])
 AudioServer.set_bus_volume_db(index,linear_to_db(maxf(volumes[key],0.0001)))
 AudioServer.set_bus_mute(index,volumes[key]<=0)

func set_screen(screen:String,context={}):
 match screen:
  "menu":play_stage("menu")
  "setup","lab_picker":play_stage("placement")
  "fight":play_stage("final" if context.get("final",false) else ("boss" if context.get("boss",false) else "battle"))
  "result":
   if context.get("final",false):play_stage("victory" if context.get("won",false) else "defeat")
  # All ordinary wave results, settings, credits and unit overlays preserve music.
  _:pass

func play_faction(side:int):
 var names=["faction_humans","faction_orcs","faction_undead","faction_elves"]
 if side>=0 and side<names.size():play_stage(names[side])

func credits_text():
 var text="Battle Spectra — 30 музыкальных тем\nKevin MacLeod (incompetech.com)\nCC BY 4.0 — https://creativecommons.org/licenses/by/4.0/\n\n"
 for track in tracks.values():
  text+='"'+track.title+'" Kevin MacLeod (incompetech.com)\nLicensed under Creative Commons: By Attribution 4.0\nhttps://creativecommons.org/licenses/by/4.0/\n'+track.source_url+'\nИзменения: '+track.changes+'\n\n'
 return text

func draw_next(stage:String):
 if not playlists.has(stage) or playlists[stage].is_empty():return ""
 if not bags.has(stage) or bags[stage].is_empty():
  var bag=playlists[stage].duplicate()
  for i in range(bag.size()-1,0,-1):
   var j=rng.randi_range(0,i)
   var temp=bag[i]
   bag[i]=bag[j]
   bag[j]=temp
  bags[stage]=bag
 # Do not repeat across a bag boundary (or when two stages share an asset).
 if bags[stage].size()>1:
  var candidate=bags[stage][-1]
  if candidate==last_tracks.get(stage,"") or candidate==last_global_track:
   var swap=-1
   for i in bags[stage].size()-1:
    if bags[stage][i]!=last_tracks.get(stage,"") and bags[stage][i]!=last_global_track:
     swap=i
     break
   if swap>=0:
    bags[stage][-1]=bags[stage][swap]
    bags[stage][swap]=candidate
 var result=bags[stage].pop_back()
 last_tracks[stage]=result
 last_global_track=result
 return result

func _bookmark_active():
 if active>=0 and players[active].playing and not current_stage in ONE_SHOTS:
  bookmarks[current_stage]={"id":slot_tracks[active],"position":players[active].get_playback_position()}

func play_stage(stage:String):
 if shutting_down:return
 if stage in ["boss","final"] and playlists.get(stage,[]).is_empty():stage="battle"
 if not playlists.has(stage) or playlists[stage].is_empty():return
 requested_stage=stage
 if stage==current_stage:
  pending_stage=""
  if stage in ONE_SHOTS and active>=0 and not players[active].playing:
   _start_track(stage,draw_next(stage))
  return
 var existing=-1
 for i in 2:
  if players[i].playing and slot_stages[i]==stage:existing=i
 # A third theme waits for the current fade; no audible stream is cut mid-waveform.
 if transition!=null and transition.is_valid() and existing<0:
  pending_stage=stage
  return
 _bookmark_active()
 pending_stage=""
 if existing>=0:
  active=existing
  current_stage=stage
  _fade_to_active()
  return
 var record=bookmarks.get(stage,{})
 var id=record.get("id","")
 var position=float(record.get("position",0))
 if id.is_empty() or stage in ONE_SHOTS:
  id=draw_next(stage)
  position=0
 _start_track(stage,id,position)

func _start_track(stage,id,position=0.0):
 if id.is_empty():return
 var next=0 if active!=0 else 1
 _release(next)
 # Godot decodes compressed Vorbis on demand. No preloads/cache of the full library.
 var stream=ResourceLoader.load(tracks[id].path,"AudioStreamOggVorbis",ResourceLoader.CACHE_MODE_IGNORE)
 if stream==null:
  push_error("Не удалось загрузить музыку: "+str(tracks[id].path))
  return
 stream.loop=false
 players[next].stream=stream
 players[next].volume_linear=0
 slot_stages[next]=stage
 slot_tracks[next]=id
 players[next].play(minf(position,maxf(0,stream.get_length()-0.05)))
 active=next
 current_stage=stage
 bookmarks[stage]={"id":id,"position":position}
 play_count+=1
 history.append({"stage":stage,"id":id,"position":position})
 if history.size()>256:history.pop_front()
 _fade_to_active()

func _gain(index):
 return db_to_linear(float(tracks.get(slot_tracks[index],{}).get("gain_db",0.0)))

func _fade_to_active():
 if transition!=null and transition.is_valid():transition.kill()
 for i in 2:transition_starts[i]=players[i].volume_linear
 transition=create_tween()
 transition.tween_method(_fade_progress,0.0,1.0,FADE_SECONDS)
 transition.tween_callback(_finish_transition)

func _fade_progress(amount):
 # A smooth linear crossfade is continuous even when rapidly reversed.
 for i in 2:players[i].volume_linear=lerpf(transition_starts[i],_gain(i) if i==active else 0.0,amount)

func _release(index):
 players[index].stop()
 players[index].stream=null
 slot_tracks[index]=""
 slot_stages[index]=""

func _stop_playback():
 shutting_down=true
 # A queued stage must not start while the audio thread drains the old streams.
 if transition!=null and transition.is_valid():transition.kill()
 transition=null
 active=-1
 pending_stage=""
 requested_stage=""
 current_stage=""
 var playbacks=[]
 for player in get_children():
  if player is AudioStreamPlayer and player.has_stream_playback():
   playbacks.append(weakref(player.get_stream_playback()))
 for i in players.size():_release(i)
 for child in get_children():
  if child is AudioStreamPlayer and not players.has(child):
   child.stop()
   child.stream=null
   if child.is_inside_tree():child.queue_free()
 return playbacks

func shutdown():
 if shutting_down:return
 var playbacks=_stop_playback()
 # stop() is consumed asynchronously by the audio mixer.
 var deadline=Time.get_ticks_msec()+1000
 while playbacks.any(func(ref):return ref.get_ref()!=null) and Time.get_ticks_msec()<deadline:
  await get_tree().process_frame
 await get_tree().process_frame

func _exit_tree():
 if shutting_down:return
 # Direct SceneTree.quit() bypasses the window close handler. There are no
 # more process frames, so allow one mix cycle for the stop requests.
 if _stop_playback().is_empty():return
 var stopped=Time.get_ticks_usec()
 while Time.get_ticks_usec()-stopped<120000:
  if AudioServer.get_time_since_last_mix()*1000000.0<Time.get_ticks_usec()-stopped:break
  OS.delay_msec(1)

func _finish_transition():
 for i in 2:
  if i!=active:_release(i)
 transition=null
 if not pending_stage.is_empty():
  var stage=pending_stage
  pending_stage=""
  play_stage(stage)

func _process(_dt):
 if active<0 or current_stage in ONE_SHOTS or transition!=null:return
 var player=players[active]
 if player.playing and player.stream!=null and player.stream.get_length()-player.get_playback_position()<=FADE_SECONDS:
  _advance_playlist()

func _advance_playlist():
 var stage=current_stage
 if stage.begins_with("faction_") and playlists[stage].size()==1:
  # One full faction theme per visit; return to menu ambience rather than repeat it.
  play_stage("menu")
  bookmarks.erase(stage)
  return
 bookmarks.erase(stage)
 _start_track(stage,draw_next(stage))

func _on_finished(index):
 if index!=active:return
 if current_stage in ONE_SHOTS:
  bookmarks.erase(current_stage)
  _release(index)
 else:
  _advance_playlist()

func play_sfx(stream:AudioStream,gain:float=1.0):
 if shutting_down or stream==null:return
 var player=AudioStreamPlayer.new()
 player.bus="SFX"
 player.stream=stream
 player.volume_linear=clampf(gain,0,1)
 add_child(player)
 player.finished.connect(player.queue_free)
 player.play()
