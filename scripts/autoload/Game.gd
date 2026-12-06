extends Node
## Level list and progress (stars, unlocks, hint counts). Circuits are not
## saved: every puzzle opens on an empty board.

## Where progress is kept. A variable so the tools and tests can point it at a
## file of their own (see use_save_file) and leave the player's save alone.
var save_path := "user://progress.cfg"
## 2: "Secret Message" inserted as puzzle 2. 3: circuits are no longer saved.
## 4: High Score and Add It Up moved up to follow How Many?.
## 5: entries are stored under the puzzle's file name ("power/11_inverter"),
## not its position, so adding puzzles and packs never moves anyone's stars.
const SAVE_VERSION := 6
## Level files renamed in save version 6, when the diode puzzles moved ahead
## of the relay puzzles in Electronics. Old name -> new name.
const RENAMED_V6 := {
	"power/09_inverter": "power/11_inverter",
	"power/10_changeover": "power/12_changeover",
	"power/11_one_way": "power/09_one_way",
	"power/12_either_lamp": "power/10_either_lamp",
}
## Version 4 reorder, old index -> new index (0-based).
const MOVED_V4 := {15: 12, 16: 13, 12: 14, 13: 15, 14: 16}

var levels: Array = [] # Array[LevelData]
var _stars := {} # level index -> best stars
var tutorial_done := false
var tips_seen := {} ## one-off pop-up tips already shown, e.g. "tap_wire"
var _fails := {} # level index -> runs that did not solve it
var _briefs := {} # level index -> true once its help card was opened
var _intros := {} # subject id -> true once its intro card was shown
## Saved entries for puzzles this build does not have, section -> key -> value.
## Written back untouched, so an older build never erases a newer build's stars.
var _unknown := {}
var _sound := true ## the saved sound setting, for when Sfx is not there

const HINT_AFTER := 3 ## failed runs before the hint unlocks


func _ready() -> void:
	for p in LevelData.ALL:
		var l := LevelData.load_file(p)
		if l != null:
			levels.append(l)
	_load()


func level(i: int) -> LevelData:
	return levels[i]


func get_stars(i: int) -> int:
	return _stars.get(i, 0)


func total_stars() -> int:
	var n := 0
	for i in _stars:
		n += _stars[i]
	return n


func set_stars(i: int, s: int) -> void:
	_stars[i] = maxi(get_stars(i), s)
	_save()


## The first puzzle of each pack is open from the start; the rest unlock in order.
## A solved puzzle stays open even if a new puzzle was later added before it.
func is_unlocked(i: int) -> bool:
	return i == pack_start(level(i).pack) or get_stars(i) > 0 or get_stars(i - 1) > 0


## A chip can be used once the puzzle it was built in has been solved.
func chip_unlocked(t: String) -> bool:
	var i := LevelData.ALL.find(BlockDefs.CHIPS.get(t, ""))
	return i < 0 or get_stars(i) > 0


## The puzzle a chip comes from, as "Half Adder (Logic Gates 9)".
func chip_origin(t: String) -> String:
	var i := LevelData.ALL.find(BlockDefs.CHIPS.get(t, ""))
	if i < 0:
		return ""
	var l := level(i)
	return "%s (%s %d)" % [l.title, LevelData.PACK_NAMES[l.pack], l.id]


var current_pack: String = LevelData.PACKS[0] ## the pack the puzzle list shows


## Indexes of a pack's puzzles, in order.
func pack_indexes(pack: String) -> Array:
	var out: Array = []
	for i in levels.size():
		if level(i).pack == pack:
			out.append(i)
	return out


func pack_start(pack: String) -> int:
	var ix := pack_indexes(pack)
	return ix[0] if not ix.is_empty() else 0


## True if puzzle i is the last of its pack (Next goes back to the list).
func is_pack_end(i: int) -> bool:
	return i + 1 >= levels.size() or level(i + 1).pack != level(i).pack


func pack_stars(pack: String) -> int:
	var n := 0
	for i in pack_indexes(pack):
		n += get_stars(i)
	return n


func fails(i: int) -> int:
	return _fails.get(i, 0)


func add_fail(i: int) -> void:
	_fails[i] = fails(i) + 1
	_save()


## Opens the hint at once, as after a shortcut: the player is close.
func unlock_hint(i: int) -> void:
	_fails[i] = maxi(fails(i), HINT_AFTER)
	_save()


func hint_unlocked(i: int) -> bool:
	return fails(i) >= HINT_AFTER


func brief_seen(i: int) -> bool:
	return _briefs.has(i)


func mark_brief_seen(i: int) -> void:
	_briefs[i] = true
	_save()


func intro_seen(id: String) -> bool:
	return _intros.has(id)


## True the first time a one-off tip is asked for, then never again.
func first_time(tip: String) -> bool:
	if tips_seen.has(tip):
		return false
	tips_seen[tip] = true
	_save()
	return true


func mark_intro_seen(id: String) -> void:
	_intros[id] = true
	_save()


func finish_tutorial() -> void:
	tutorial_done = true
	_save()


## Forgets every star, hint count, intro card and tutorial flag. Sound stays as it is.
func reset_progress() -> void:
	_stars.clear()
	_fails.clear()
	_briefs.clear()
	_intros.clear()
	tutorial_done = false
	tips_seen.clear()
	_unknown.clear()
	_save()


## Switches to another save file and starts from what it holds. The tools call
## this before they touch progress, so they never write to the player's save.
func use_save_file(path: String) -> void:
	save_path = path
	_stars.clear()
	_fails.clear()
	_briefs.clear()
	_intros.clear()
	tutorial_done = false
	tips_seen.clear()
	_unknown.clear()
	_load()


## A puzzle's name in the save file: its level file, e.g. "power/09_inverter".
static func key_of(path: String) -> String:
	return path.trim_prefix("res://levels/").trim_suffix(".json")


func _key(i: int) -> String:
	return key_of(LevelData.ALL[i]) if i >= 0 and i < LevelData.ALL.size() else ""


func _save() -> void:
	var cfg := ConfigFile.new()
	for i in _stars:
		if _key(i) != "":
			cfg.set_value("stars", _key(i), _stars[i])
	if _sfx() != null:
		_sound = _sfx().enabled
	cfg.set_value("settings", "sound", _sound)
	for i in _fails:
		if _key(i) != "":
			cfg.set_value("fails", _key(i), _fails[i])
	for i in _briefs:
		if _key(i) != "":
			cfg.set_value("briefs", _key(i), true)
	for id in _intros:
		cfg.set_value("intros", id, true)
	cfg.set_value("settings", "tutorial_done", tutorial_done)
	cfg.set_value("settings", "tips_seen", tips_seen.keys())
	cfg.set_value("settings", "save_version", SAVE_VERSION)
	for sec in _unknown:
		for k in _unknown[sec]:
			cfg.set_value(sec, k, _unknown[sec][k])
	cfg.save(save_path)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		# a save that will not load is about to be overwritten: keep a copy
		if FileAccess.file_exists(save_path):
			DirAccess.copy_absolute(save_path, save_path + ".bad")
		return
	_migrate(cfg)
	var index := {}
	for i in LevelData.ALL.size():
		index[_key(i)] = i
	if cfg.has_section("stars"):
		for k in cfg.get_section_keys("stars"):
			if index.has(k):
				_stars[index[k]] = int(cfg.get_value("stars", k))
			else:
				_keep_unknown("stars", k, cfg.get_value("stars", k))
	_sound = cfg.get_value("settings", "sound", true)
	if _sfx() != null:
		_sfx().enabled = _sound
	for sec in ["fails", "briefs"]:
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				if not index.has(k):
					_keep_unknown(sec, k, cfg.get_value(sec, k))
					continue
				if sec == "fails":
					_fails[index[k]] = int(cfg.get_value(sec, k))
				else:
					_briefs[index[k]] = true
	tutorial_done = cfg.get_value("settings", "tutorial_done", false)
	for k in cfg.get_value("settings", "tips_seen", []):
		tips_seen[str(k)] = true
	if cfg.has_section("intros"):
		for k in cfg.get_section_keys("intros"):
			_intros[k] = true


## The sound autoload, looked up by path so this script also loads in the
## headless tests, which run without autoloads.
func _sfx() -> Node:
	return get_node_or_null("/root/Sfx") if is_inside_tree() else null


func _keep_unknown(sec: String, k: String, value: Variant) -> void:
	if not _unknown.has(sec):
		_unknown[sec] = {}
	_unknown[sec][k] = value


func save_settings() -> void:
	_save()


## Brings an older save up to date. Stars, unlocks and hint progress are
## always kept; only the saved circuits go, so every puzzle opens empty.
## Static, like _remap and key_of, so the headless tests can call it.
static func _migrate(cfg: ConfigFile) -> void:
	var v := int(cfg.get_value("settings", "save_version", 1))
	if v < 2:
		# "Secret Message" was inserted as puzzle 2, so older entries move up one
		for sec in ["stars", "fails", "briefs"]:
			if not cfg.has_section(sec):
				continue
			var old := {}
			for k in cfg.get_section_keys(sec):
				old[int(k)] = cfg.get_value(sec, k)
			cfg.erase_section(sec)
			for i in old:
				cfg.set_value(sec, str(i + 1 if i >= 1 else i), old[i])
	if v < 3 and cfg.has_section("boards"):
		cfg.erase_section("boards")
	if v < 4:
		_remap(cfg, MOVED_V4)
	if v < 5:
		# positions become file names, using the puzzle order of version 4
		for sec in ["stars", "fails", "briefs"]:
			if not cfg.has_section(sec):
				continue
			var old := {}
			for k in cfg.get_section_keys(sec):
				old[int(k)] = cfg.get_value(sec, k)
			cfg.erase_section(sec)
			for i in old:
				if i >= 0 and i < LevelData.V4_ORDER.size():
					cfg.set_value(sec, key_of(LevelData.V4_ORDER[i]), old[i])
	if v < 6:
		# some level files were renamed: carry their entries across
		for sec in ["stars", "fails", "briefs"]:
			if not cfg.has_section(sec):
				continue
			var moved := {}
			for k in cfg.get_section_keys(sec):
				if RENAMED_V6.has(k):
					moved[RENAMED_V6[k]] = cfg.get_value(sec, k)
					cfg.erase_section_key(sec, k)
			for k in moved:
				cfg.set_value(sec, k, moved[k])


## Moves saved entries to new puzzle positions so stars stay with their puzzle.
static func _remap(cfg: ConfigFile, moved: Dictionary) -> void:
	for sec in ["stars", "fails", "briefs"]:
		if not cfg.has_section(sec):
			continue
		var old := {}
		for k in cfg.get_section_keys(sec):
			old[int(k)] = cfg.get_value(sec, k)
		cfg.erase_section(sec)
		for i in old:
			cfg.set_value(sec, str(moved.get(i, i)), old[i])
