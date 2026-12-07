extends RefCounted
## Loaded by path (preload) rather than class_name: the headless test runner does
## not rebuild the global class cache, so a class_name would only resolve after
## an editor pass.
## Versioned, crash-safe profile store.
##
## Every durable system (tokens, journal, badges, unlocks, best time) reads and
## writes through here, so a crash mid-write can never leave a half-written
## profile: we write a temp file, move the current profile aside as `.old`, then
## move the temp into place. If the second move fails the old file is restored;
## if the process dies in between, `.old` is a recoverable previous save.
##
## The store is deliberately paranoid about input, because the file is plain
## JSON on a user's device and anything may have edited it: a corrupt file is
## quarantined rather than deleted, a file from a newer build is left untouched,
## and every field is coerced to its expected type before it reaches gameplay.

const VERSION := 2
const DEFAULT_PATH := "user://profile.json"


static func blank() -> Dictionary:
	return {
		"version": VERSION,
		"best_time": 0.0,
		"runs": 0,
		"wins": 0,
		"tokens": 0,
		"flags": {},
		"journal": [],
		"counters": {},
		"badges": [],
	}


static func load_profile(path: String = DEFAULT_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return blank()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return blank()
	var text := f.get_as_text()
	f.close()
	# JSON.new().parse() fails silently; parse_string() prints an engine ERROR,
	# which would make an expected corrupt-file test look like a crash.
	var json := JSON.new()
	if json.parse(text) != OK:
		_quarantine(path)
		return blank()
	var parsed: Variant = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		_quarantine(path)
		return blank()
	var profile: Dictionary = parsed
	var version := int(profile.get("version", 0))
	if version > VERSION:
		# Written by a newer build. Leave it alone and start this session on a
		# blank profile: a downgrade must never destroy a save it cannot read.
		return blank()
	if version < VERSION:
		profile = _migrate(profile, version)
	return _normalise(profile)


static func save_profile(profile: Dictionary, path: String = DEFAULT_PATH) -> bool:
	# R0-B2 future-version guard: a profile written by a newer build must
	# survive this build's saves. Refuse before touching any byte - not the
	# file, not .tmp, not .old - warn, and report failure. Corrupt or absent
	# files are not future files: they read as -1 and save normally.
	var stored := _stored_version(path)
	if stored > VERSION:
		push_warning("SaveStore: refusing to overwrite %s (stored version %d > schema %d)" % [path, stored, VERSION])
		return false
	var data := _normalise(profile)
	data["version"] = VERSION
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("SaveStore: cannot open %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.flush()
	f.close()
	return _replace(tmp, path)


## Read only the stored `version` of an existing profile file. Returns -1
## when the file is absent, unreadable, corrupt or not a dictionary - none
## of those is a newer-build save, so the guard leaves them to the normal
## save path (a corrupt file gets overwritten, exactly as before).
static func _stored_version(path: String) -> int:
	if not FileAccess.file_exists(path):
		return -1
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return -1
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		return -1
	var parsed: Variant = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return -1
	return int((parsed as Dictionary).get("version", 0))


## Coerce every field to its expected type. A profile that has been hand-edited
## must cost the player a bad stat, never a crash on the title screen.
static func _normalise(profile: Dictionary) -> Dictionary:
	var out := blank()
	out["best_time"] = maxf(0.0, float(profile.get("best_time", 0.0)))
	out["runs"] = maxi(0, int(profile.get("runs", 0)))
	out["wins"] = maxi(0, int(profile.get("wins", 0)))
	out["tokens"] = maxi(0, int(profile.get("tokens", 0)))
	var counters: Variant = profile.get("counters", {})
	if typeof(counters) == TYPE_DICTIONARY:
		for key in (counters as Dictionary):
			var n: Variant = counters[key]
			if typeof(n) == TYPE_INT or typeof(n) == TYPE_FLOAT:
				out["counters"][str(key)] = maxi(0, int(n))
	var badges: Variant = profile.get("badges", [])
	if typeof(badges) == TYPE_ARRAY:
		for entry in (badges as Array):
			if typeof(entry) == TYPE_STRING and str(entry) != "" and not out["badges"].has(str(entry)):
				out["badges"].append(str(entry))
	var flags: Variant = profile.get("flags", {})
	if typeof(flags) == TYPE_DICTIONARY:
		for key in (flags as Dictionary):
			if typeof(flags[key]) == TYPE_BOOL:
				out["flags"][str(key)] = flags[key]
	var journal: Variant = profile.get("journal", [])
	if typeof(journal) == TYPE_ARRAY:
		for entry in (journal as Array):
			if typeof(entry) == TYPE_STRING:
				var id := str(entry)
				if id != "" and not out["journal"].has(id):
					out["journal"].append(id)
	return out


static func _migrate(profile: Dictionary, from_version: int) -> Dictionary:
	# v0 (unversioned) is the shape written before this store existed; its keys
	# are already the v1 names, so normalisation is the whole migration. v1 -> 2
	# adds counters and badges; blank() supplies them, so missing keys heal.
	var out := profile.duplicate(true)
	if from_version < 2:
		out["version"] = 2
	return out


static func _replace(tmp: String, path: String) -> bool:
	var dir := DirAccess.open(path.get_base_dir())
	if dir == null:
		push_warning("SaveStore: cannot open save dir %s" % path.get_base_dir())
		return false
	var leaf := path.get_file()
	var old := leaf + ".old"
	if dir.file_exists(old):
		var err_old := dir.remove(old)
		if err_old != OK:
			push_warning("SaveStore: cannot clear %s (%s)" % [old, error_string(err_old)])
			return false
	if dir.file_exists(leaf):
		var err_shift := dir.rename(leaf, old)
		if err_shift != OK:
			push_warning("SaveStore: cannot rotate %s (%s)" % [leaf, error_string(err_shift)])
			return false
	var err := dir.rename(tmp.get_file(), leaf)
	if err != OK:
		# A freshly materialised user:// can transiently refuse the final
		# rename; observed once in a cold headless run, then gone. One short
		# retry costs nothing, while a refused save costs the player the run.
		OS.delay_msec(10)
		err = dir.rename(tmp.get_file(), leaf)
	if err != OK:
		var abs_from := ProjectSettings.globalize_path(tmp)
		var abs_to := ProjectSettings.globalize_path(path)
		err = DirAccess.rename_absolute(abs_from, abs_to)
	if err != OK:
		push_warning("SaveStore: cannot commit %s (%s)" % [path, error_string(err)])
		# Put the previous save back rather than leaving the player with nothing.
		if dir.file_exists(old):
			dir.rename(old, leaf)
		return false
	return true


## Keep a corrupt profile for diagnosis instead of silently deleting evidence.
static func _quarantine(path: String) -> void:
	var dir := DirAccess.open(path.get_base_dir())
	if dir == null:
		return
	var bad := path.get_file() + ".corrupt"
	if dir.file_exists(bad):
		dir.remove(bad)
	dir.rename(path.get_file(), bad)
