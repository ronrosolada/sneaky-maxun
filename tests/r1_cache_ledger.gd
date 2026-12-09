extends SceneTree

const Progress := preload("res://scripts/progress.gd")
const Store := preload("res://scripts/save_store.gd")
const ROCK := "tape:stone-step"
const REED := "tape:reed-whistle"
const RADIO := "tape:picnic-frequency"
const SAVE := "user://cache_ledger.json"
var checks := 0
var failed := 0

func ck(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
	print("LEDGER ", "PASS" if ok else "FAIL", ": ", message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	# Dynamic dispatch lets the identical probe run on the pinned baseline;
	# absent behavior is an assertion failure rather than a parse failure.
	var ledger := Progress.new()
	if ledger.has_method("record_tape") and ledger.has_method("tape_view"):
		var profile := Store.blank()
		var fresh: Dictionary = ledger.call("tape_view", profile)
		ck(fresh.completed == 0 and fresh.total == 3 and fresh.rows.size() == 3, "legacy empty journal has three locked tape slots")
		ck(fresh.rows.all(func(row): return not row.completed and row.label == "Undiscovered tape"), "locked slots do not reveal names")
		profile.journal = ["acorn:0", 17, "tape:bogus", REED, REED]
		profile.badges = ["reedbed_runner"]
		profile.counters = {"acorns": 8}
		var before := profile.duplicate(true)
		var partial: Dictionary = ledger.call("tape_view", profile)
		ck(partial.completed == 1 and partial.rows[1].label == "Reed Whistle" and not partial.rows[0].completed, "canonical id only; duplicates and junk do not change the count")
		ck(profile == before, "projection does not mutate source")
		ck(not ledger.call("record_tape", profile, REED) and not ledger.call("record_tape", profile, "tape:bogus") and profile == before, "duplicate and unknown award attempts are inert")
		ck(ledger.call("record_tape", profile, RADIO) and ledger.call("record_tape", profile, ROCK), "remaining tapes can be awarded out of order")
		ck(Store.save_profile(profile, SAVE), "commit ledger to isolated save")
		var loaded := Store.load_profile(SAVE)
		ck(loaded.journal.count(ROCK) == 1 and loaded.journal.count(REED) == 1 and loaded.journal.count(RADIO) == 1, "round trip keeps exactly one canonical entry per tape")
		ck(ledger.call("tape_view", loaded).completed == 3, "all three slots complete after readback")
		ck(Progress.journal_view(loaded).completed == 1 and Progress.journal_view(loaded).total == 6 and loaded.counters == before.counters and loaded.badges == before.badges, "tapes do not change acorn journal, counters or badges")
		var malformed := {"journal": 19}
		ck(ledger.call("tape_view", malformed).completed == 0 and ledger.call("record_tape", malformed, ROCK) and malformed.journal == [ROCK], "malformed journal heals on a real award")
	else:
		ck(false, "canonical tape ledger and projection are implemented")
	print("LEDGER: %d/%d passed" % [checks - failed, checks])
	quit(0 if failed == 0 else 1)
