extends RefCounted
## Badges and the collection journal — pure rules over the profile dictionary so
## they can be tested without a park running, and so every future zone shares
## one ledger instead of inventing its own reward fields.
##
## Rationale: the reference game's progression is a collection loop. Ours has to
## record what was picked up and where, award once and never twice, and survive
## a reload. Everything here is idempotent.

const REEDBED_RUNNER := "reedbed_runner"
const REEDBED_RUNNER_NAME := "Reedbed Runner"
const STONE_STEP := "tape:stone-step"
const REED_WHISTLE := "tape:reed-whistle"
const PICNIC_FREQUENCY := "tape:picnic-frequency"
# The saved completion is also the only Lake Road entitlement.
const LANTERN_CHECK_DONE := "campground_lantern_check_done"
const TAPE_NAMES := {
	STONE_STEP: "Stone Step",
	REED_WHISTLE: "Reed Whistle",
	PICNIC_FREQUENCY: "Picnic Frequency",
}
const BADGE_NAMES := {
	"first_pickup": "First acorn",
	"full_basket": "All six in one run",
	"escape_artist": "Escaped the park",
	"swift_escape": "Escaped under a minute",
	"five_escapes": "Five escapes",
	REEDBED_RUNNER: REEDBED_RUNNER_NAME,
}

## The park spawns exactly this many acorn slots (0 .. COUNT-1). Progress owns
## the count: Game's ACORN_TOTAL and the Globals default alias it, so there is
## one number for the whole collection instead of literals that can drift.
const PARK_ACORN_SLOT_COUNT := 6


## The journal id record_pickup writes for a slot, and the only format the read
## side recognises: one helper owns both sides so writer and projection cannot
## drift apart.
static func journal_id(slot: int) -> String:
	return "acorn:%d" % slot


## The canonical slot ids the park spawns, in numerical order - the journal's
## row set, straight from the named count.
static func park_slot_ids() -> Array:
	var slots: Array = []
	for slot in PARK_ACORN_SLOT_COUNT:
		slots.append(slot)
	return slots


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


## The caller commits this award together with the delivery milestone.
static func record_snack_delivery(profile: Dictionary) -> void:
	_award(profile, REEDBED_RUNNER, [])


static func _journal_entries(profile: Dictionary) -> Array:
	var owned: Variant = profile.get("journal", [])
	return owned if owned is Array else []


static func has_tape(profile: Dictionary, id: String) -> bool:
	return TAPE_NAMES.has(id) and _journal_entries(profile).has(id)


static func lake_road_open(profile: Dictionary) -> bool:
	return profile.get("flags", {}).get(LANTERN_CHECK_DONE, false) == true


## Mutate only the pending profile; the caller must save before revealing it.
static func record_tape(profile: Dictionary, id: String) -> bool:
	var entries := _journal_entries(profile)
	if not TAPE_NAMES.has(id) or entries.has(id):
		return false
	entries.append(id)
	profile["journal"] = entries
	return true


static func tape_view(profile: Dictionary) -> Dictionary:
	var rows: Array = []
	var completed := 0
	for id in TAPE_NAMES:
		var found := has_tape(profile, id)
		if found:
			completed += 1
		rows.append({"label": TAPE_NAMES[id] if found else "Undiscovered tape", "completed": found})
	return {"completed": completed, "total": TAPE_NAMES.size(), "rows": rows}


static func badge_ids(profile: Dictionary) -> Array:
	var owned: Variant = profile.get("badges", [])
	return owned if owned is Array else []


static func lifetime_acorns(profile: Dictionary) -> int:
	var counters: Variant = profile.get("counters", {})
	if counters is Dictionary:
		return int((counters as Dictionary).get("acorns", 0))
	return 0


## The journal projection: one row per known slot in numerical order. A row is
## discovered when the profile's journal holds its canonical id; the label is
## 1-based for discovered slots and generic otherwise. The read side filters
## everything that is not a canonical id (unknown, out of range, wrong type),
## counts duplicates once, and never mutates the profile. Pure, fresh per call:
## the hub screens read this, never the raw save.
static func journal_view(profile: Dictionary) -> Dictionary:
	var entries := _journal_entries(profile)
	var rows: Array = []
	var completed := 0
	for slot in park_slot_ids():
		var found: bool = entries.has(journal_id(slot))
		if found:
			completed += 1
		var label := "Undiscovered acorn"
		if found:
			label = "Acorn %d" % (slot + 1)
		rows.append({"label": label, "completed": found})
	return {"completed": completed, "total": PARK_ACORN_SLOT_COUNT, "rows": rows}


## The badge projection: one row per declared badge in BADGE_NAMES order. An
## earned row carries its name from the constant; a locked row carries only the
## generic label - no real name and no id ever reaches the view. Unknown ids add
## no row and no count, duplicates count once, and wrong-type or missing lists
## degrade to an all-locked shelf. Pure, fresh per call.
static func badge_view(profile: Dictionary) -> Dictionary:
	var owned: Variant = profile.get("badges", [])
	var entries: Array = owned if owned is Array else []
	var rows: Array = []
	var completed := 0
	for badge_id in BADGE_NAMES:
		var found: bool = entries.has(badge_id)
		if found:
			completed += 1
		var label := "Locked badge"
		if found:
			label = str(BADGE_NAMES[badge_id])
		rows.append({"label": label, "completed": found})
	return {"completed": completed, "total": BADGE_NAMES.size(), "rows": rows}


static func _award(profile: Dictionary, id: String, fresh: Array) -> void:
	if not profile.has("badges") or not profile["badges"] is Array:
		profile["badges"] = []
	var owned: Array = profile["badges"]
	if owned.has(id):
		return
	owned.append(id)
	fresh.append(id)
