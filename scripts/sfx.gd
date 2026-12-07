class_name Sfx
extends Node

## The game's sound cues. Every file under assets/audio is synthesised from
## scratch by tools/make_audio.py (sine partials and shaped noise), so nothing
## here is sampled from another game.
##
## One player per cue: a cue that retriggers quickly (two acorns in a row) must
## restart cleanly rather than queue behind the previous hit.

const CUES := {
	"pickup": "res://assets/audio/pickup.wav",
	"alert": "res://assets/audio/alert.wav",
	"caught": "res://assets/audio/caught.wav",
	"escape": "res://assets/audio/escape.wav",
}

## Per-cue suppression window, in seconds. Only cues that can oscillate around
## a threshold need one: an alert hovering at 0.45 would otherwise buzz. A
## pickup is a one-shot bell and must restart immediately instead of being
## dropped, so it has no window at all.
const RETRIGGER_GAP := {
	"alert": 0.09,
}

var _players := {}
var _last_played := {}


func _ready() -> void:
	# Test lifecycle: when the owning scene leaves the tree (scene swap,
	# reload), stop every live cue before the players are freed. A playback
	# freed mid-play leaks an AudioStreamPlaybackWAV - and the stream resource
	# it references - which the engine reports at exit. This also covers cues
	# that fire in the frames between a swap request and the actual free, a
	# window no explicit stop from the test can reach.
	tree_exiting.connect(stop_all)


## Returns true when the cue actually started, false when it was suppressed or
## unknown. Callers may ignore it; tests use it to prove the difference.
func play(cue: String, pitch := 1.0, volume_db := -4.0) -> bool:
	if not CUES.has(cue):
		return false
	var now := Time.get_ticks_msec() / 1000.0
	var gap: float = RETRIGGER_GAP.get(cue, 0.0)
	var last: float = _last_played.get(cue, -1.0)
	if now - last < gap:
		return false
	_last_played[cue] = now
	var player: AudioStreamPlayer = _players.get(cue)
	if player == null:
		player = AudioStreamPlayer.new()
		player.stream = load(CUES[cue])
		player.volume_db = volume_db
		add_child(player)
		_players[cue] = player
	player.pitch_scale = clampf(pitch, 0.5, 2.0)
	player.play()
	return true


## Clear the retrigger memory: after a respawn the first cue must be free to play.
func reset() -> void:
	_last_played.clear()


func is_playing(cue: String) -> bool:
	var player: AudioStreamPlayer = _players.get(cue)
	return player != null and player.playing


## Test lifecycle support: stop every live cue at once. Called by the headless
## suite before a scene swap destroys the owner, and by the tree_exiting hook
## when the owning scene leaves the tree for any reason. A playback is never
## freed underneath the audio server while still playing - that race leaked an
## AudioStreamPlaybackWAV (and its alert.wav resource) at exit. Gameplay
## semantics are untouched: play, reset and is_playing behave exactly as before.
func stop_all() -> void:
	for cue in _players:
		var player: AudioStreamPlayer = _players.get(cue)
		if player != null and player.playing:
			player.stop()
