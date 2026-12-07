extends RefCounted
## Badges and the collection journal — pure rules over the profile dictionary so
## they can be tested without a park running, and so every future zone shares
## one ledger instead of inventing its own reward fields.
##
## Rationale: the reference game's progression is a collection loop. Ours has to
## record what was picked up and where, award once and never twice, and survive
## a reload. Everything here is idempotent.

const BADGE_NAMES := {
	"first_pickup": "First acorn",
	"full_basket": "All six in one run",
	"escape_artist": "Escaped the park",
	"swift_escape": "Escaped under a minute",
	"five_escapes": "Five escapes",
}


## Records one pickup and returns the ids of badges earned by it.
static func record_pickup(profile: Dictionary, slot: int) -> Array:
	if not profile.has("counters") or not profile["counters"] is Dictionary:
		profile["counters"] = {}
	var counters: Dictionary = profile["counters"]
	counters["acorns"] = int(counters.get("acorns", 0)) + 1

	if not profile.has("journal") or not profile["journal"] is Array:
		profile["journal"] = []
	var journal: Array = profile["journal"]
	var entry := "acorn:%d" % slot
	if slot >= 0 and not journal.has(entry):
		journal.append(entry)

	var fresh: Array = []
	if int(counters["acorns"]) >= 1:
		_award(profile, "first_pickup", fresh)
	return fresh


## Records a finished attempt (win or loss) and returns the new badges.
static func finish_run(profile: Dictionary, won: bool, seconds: float, run_acorns: int, total: int) -> Array:
	var fresh: Array = []
	profile["runs"] = int(profile.get("runs", 0)) + 1
	if won:
		profile["wins"] = int(profile.get("wins", 0)) + 1
		_award(profile, "escape_artist", fresh)
		if seconds > 0.0 and seconds <= 60.0:
			_award(profile, "swift_escape", fresh)
		if total > 0 and run_acorns >= total:
			_award(profile, "full_basket", fresh)
	# `runs` counts outings that actually finished; today only a win closes one
	# out, because being caught respawns inside the same outing. The badge is
	# named for what it measures rather than implying losses count.
	if int(profile["runs"]) >= 5:
		_award(profile, "five_escapes", fresh)
	return fresh


static func badge_ids(profile: Dictionary) -> Array:
	var owned: Variant = profile.get("badges", [])
	return owned if owned is Array else []


static func lifetime_acorns(profile: Dictionary) -> int:
	var counters: Variant = profile.get("counters", {})
	if counters is Dictionary:
		return int((counters as Dictionary).get("acorns", 0))
	return 0


static func _award(profile: Dictionary, id: String, fresh: Array) -> void:
	if not profile.has("badges") or not profile["badges"] is Array:
		profile["badges"] = []
	var owned: Array = profile["badges"]
	if owned.has(id):
		return
	owned.append(id)
	fresh.append(id)
