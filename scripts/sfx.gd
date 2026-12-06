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

## Guards against the same cue machine-gunning in one frame (an alert that
## oscillates around its threshold would otherwise buzz).
const RETRIGGER_GAP := 0.09

var _players := {}
var _last_played := {}


func play(cue: String, pitch := 1.0, volume_db := -4.0) -> void:
	if not CUES.has(cue):
		return
	var now := Time.get_ticks_msec() / 1000.0
	var last: float = _last_played.get(cue, -1.0)
	if now - last < RETRIGGER_GAP:
		return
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


## Clear the retrigger memory: after a respawn the first cue must be free to play.
func reset() -> void:
	_last_played.clear()


func is_playing(cue: String) -> bool:
	var player: AudioStreamPlayer = _players.get(cue)
	return player != null and player.playing
