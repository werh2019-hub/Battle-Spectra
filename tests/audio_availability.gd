extends SceneTree
# Also run after importing a checkout that contains only Git LFS pointers.
func _initialize():call_deferred("run")

func run():
	var audio=root.get_node("AudioManager")
	var bad=0
	var count=0
	for stage in audio.Library.DATA.playlists:
		for id in audio.Library.DATA.playlists[stage]:
			var path=audio.tracks[id].path
			var file=FileAccess.open(path,FileAccess.READ)
			var ogg=file!=null and file.get_buffer(4).get_string_from_ascii()=="OggS"
			if ogg:count+=1
			if ogg!=audio.playlists[stage].has(id):
				bad+=1
				printerr("FAIL: playlist ",stage," / ",id)
	for stage in ["menu","placement","battle","boss","final","menu"]:
		audio.play_stage(stage)
		if audio.transition!=null and audio.transition.is_valid():
			audio.transition.custom_step(audio.FADE_SECONDS+0.1)
		var expected=stage
		if stage in ["boss","final"] and audio.playlists[stage].is_empty():expected="battle"
		if not audio.playlists[expected].is_empty() and audio.current_stage!=expected:
			bad+=1
			printerr("FAIL: stage ",stage," expected ",expected," got ",audio.current_stage)
		await process_frame
	if count==0 and audio.active!=-1:bad+=1
	await audio.shutdown()
	print("PLAYLISTS ",count," available tracks, ",bad," failures")
	quit(int(bad>0))
