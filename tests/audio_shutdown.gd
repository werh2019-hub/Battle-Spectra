extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var audio=root.get_node("AudioManager")
	audio.play_stage("menu")
	assert(audio.active>=0)
	# Complete the initial fade, then quit midway through the next crossfade.
	audio.transition.custom_step(audio.FADE_SECONDS+0.1)
	audio.play_stage("placement")
	audio.play_stage("battle")
	assert(audio.pending_stage=="battle")
	audio.play_sfx(audio.players[audio.active].stream)
	await process_frame
	var refs=[]
	for player in audio.get_children():
		if player is AudioStreamPlayer and player.has_stream_playback():
			refs.append(weakref(player.get_stream_playback()))
	assert(refs.size()==3)
	var count=audio.play_count
	await audio.shutdown()
	audio.play_stage("menu")
	assert(audio.play_count==count and audio.active==-1)
	assert(audio.transition==null and audio.pending_stage.is_empty())
	assert(audio.players.all(func(p):return not p.playing and p.stream==null))
	assert(refs.all(func(ref):return ref.get_ref()==null))
	print("PASS audio shutdown during crossfade with queued music and SFX")
	quit()
