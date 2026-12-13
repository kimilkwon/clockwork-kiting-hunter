extends SceneTree
## Renders the four stage loops to assets/music/song<i>.wav with the game's own synth.
## Run: godot --headless --path . -s tools/render_music.gd   (then: godot --headless --path . --import)
func _init() -> void:
	var s = load("res://scripts/hunt/sfx.gd").new()
	for i in 4:
		s._render_song(i)
		var w: AudioStreamWAV = s._songs[i]
		w.save_to_wav("res://assets/music/song%d.wav" % i)
		print("song", i, " ", w.data.size() / 2, " samples")
	s.free()
	quit()
