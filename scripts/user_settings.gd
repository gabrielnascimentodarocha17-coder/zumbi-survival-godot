class_name UserSettings
extends RefCounted

## Configurações do jogador (volume e vibração), persistidas em
## user://settings.cfg e aplicadas de verdade nos buses de áudio.

const PATH := "user://settings.cfg"
const SECTION := "settings"

const DEFAULT_MUSIC := 0.7
const DEFAULT_SFX := 0.8
const DEFAULT_VIBRATION := true

var music_volume := DEFAULT_MUSIC
var sfx_volume := DEFAULT_SFX
var vibration := DEFAULT_VIBRATION

static var _cached: UserSettings = null

static func current() -> UserSettings:
	if _cached == null:
		_cached = load_settings()
	return _cached

static func load_settings() -> UserSettings:
	var s := UserSettings.new()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		s.music_volume = clampf(float(cfg.get_value(SECTION, "music_volume", DEFAULT_MUSIC)), 0.0, 1.0)
		s.sfx_volume = clampf(float(cfg.get_value(SECTION, "sfx_volume", DEFAULT_SFX)), 0.0, 1.0)
		s.vibration = bool(cfg.get_value(SECTION, "vibration", DEFAULT_VIBRATION))
	return s

func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "music_volume", music_volume)
	cfg.set_value(SECTION, "sfx_volume", sfx_volume)
	cfg.set_value(SECTION, "vibration", vibration)
	cfg.save(PATH)
	_cached = self

func reset_defaults() -> void:
	music_volume = DEFAULT_MUSIC
	sfx_volume = DEFAULT_SFX
	vibration = DEFAULT_VIBRATION
	save()

## Aplica os volumes nos buses "Music" e "SFX" (criados se não existirem).
func apply() -> void:
	_ensure_bus("Music")
	_ensure_bus("SFX")
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), _vol_to_db(music_volume))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), _vol_to_db(sfx_volume))

static func vibrate(duration_ms: int = 20) -> void:
	if current().vibration:
		Input.vibrate_handheld(duration_ms)

static func _vol_to_db(v: float) -> float:
	if v <= 0.001:
		return -80.0
	return linear_to_db(v)

static func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) == -1:
		AudioServer.add_bus(AudioServer.get_bus_count())
		AudioServer.set_bus_name(AudioServer.get_bus_count() - 1, bus_name)
