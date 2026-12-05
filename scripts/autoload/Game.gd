extends Node
## Level list and progress (stars, unlocks, hint counts). Circuits are not
## saved: every puzzle opens on an empty board.

const SAVE_PATH := "user://progress.cfg"
## 3: circuits are no longer saved, and older progress is cleared once.
const SAVE_VERSION := 3

var levels: Array = [] # Array[LevelData]
var _stars := {} # level index -> best stars
var speed := 1.0
var tutorial_done := false
var _fails := {} # level index -> runs that did not solve it
var _briefs := {} # level index -> true once its help card was opened

const HINT_AFTER := 3 ## failed runs before the hint unlocks


func _ready() -> void:
	for p in LevelData.LOGIC_PACK:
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


func is_unlocked(i: int) -> bool:
	return i == 0 or get_stars(i - 1) > 0


func fails(i: int) -> int:
	return _fails.get(i, 0)


func add_fail(i: int) -> void:
	_fails[i] = fails(i) + 1
	_save()


func hint_unlocked(i: int) -> bool:
	return fails(i) >= HINT_AFTER


func brief_seen(i: int) -> bool:
	return _briefs.has(i)


func mark_brief_seen(i: int) -> void:
	_briefs[i] = true
	_save()


func finish_tutorial() -> void:
	tutorial_done = true
	_save()


## Forgets every star, hint count and tutorial flag. Sound stays as it is.
func reset_progress() -> void:
	_stars.clear()
	_fails.clear()
	_briefs.clear()
	tutorial_done = false
	_save()


func _save() -> void:
	var cfg := ConfigFile.new()
	for i in _stars:
		cfg.set_value("stars", str(i), _stars[i])
	cfg.set_value("settings", "sound", Sfx.enabled)
	for i in _fails:
		cfg.set_value("fails", str(i), _fails[i])
	for i in _briefs:
		cfg.set_value("briefs", str(i), true)
	cfg.set_value("settings", "tutorial_done", tutorial_done)
	cfg.set_value("settings", "save_version", SAVE_VERSION)
	cfg.save(SAVE_PATH)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	_migrate(cfg)
	if cfg.has_section("stars"):
		for k in cfg.get_section_keys("stars"):
			_stars[int(k)] = int(cfg.get_value("stars", k))
	Sfx.enabled = cfg.get_value("settings", "sound", true)
	for sec in ["fails", "briefs"]:
		if cfg.has_section(sec):
			for k in cfg.get_section_keys(sec):
				if sec == "fails":
					_fails[int(k)] = int(cfg.get_value(sec, k))
				else:
					_briefs[int(k)] = true
	tutorial_done = cfg.get_value("settings", "tutorial_done", false)


func save_settings() -> void:
	_save()


## Saves from before version 3 held pre-built circuits and progress for an
## older puzzle order, so they are cleared once (the sound setting is kept).
func _migrate(cfg: ConfigFile) -> void:
	if int(cfg.get_value("settings", "save_version", 1)) >= SAVE_VERSION:
		return
	for sec in ["stars", "boards", "fails", "briefs"]:
		if cfg.has_section(sec):
			cfg.erase_section(sec)
	cfg.set_value("settings", "tutorial_done", false)
