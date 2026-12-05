extends Node
## Level list, progress (stars) and the player's saved circuits.

const SAVE_PATH := "user://progress.cfg"

var levels: Array = [] # Array[LevelData]
var _stars := {} # level index -> best stars
var _boards := {} # level index -> CircuitGraph dictionary
var speed := 1.0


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


func save_board(i: int, g: CircuitGraph) -> void:
	_boards[i] = g.to_dict()
	_save()


func load_board(i: int) -> CircuitGraph:
	if _boards.has(i):
		return CircuitGraph.from_dict(_boards[i])
	return CircuitGraph.new()


func _save() -> void:
	var cfg := ConfigFile.new()
	for i in _stars:
		cfg.set_value("stars", str(i), _stars[i])
	for i in _boards:
		cfg.set_value("boards", str(i), JSON.stringify(_boards[i]))
	cfg.set_value("settings", "sound", Sfx.enabled)
	cfg.set_value("settings", "speed", speed)
	cfg.save(SAVE_PATH)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	if cfg.has_section("stars"):
		for k in cfg.get_section_keys("stars"):
			_stars[int(k)] = int(cfg.get_value("stars", k))
	if cfg.has_section("boards"):
		for k in cfg.get_section_keys("boards"):
			var d = JSON.parse_string(str(cfg.get_value("boards", k)))
			if d is Dictionary:
				_boards[int(k)] = d
	Sfx.enabled = cfg.get_value("settings", "sound", true)
	speed = cfg.get_value("settings", "speed", 1.0)


func save_settings() -> void:
	_save()
