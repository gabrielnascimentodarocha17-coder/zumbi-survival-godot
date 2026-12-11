extends SceneTree

## Screenshots do dia/noite (Fase 2, item 3) para revisão visual.
## Roda com Xvfb:
##   xvfb-run -a godot --fixed-fps 60 --path . -s tools/shot_dia_noite.gd
## Salva /tmp/shot_noite_<tag>.png e sai.
## - dia: meio-dia (sol 1,25, céu claro, relógio "DIA 1 — 12:00")
## - entardecer: 18:30 (sol baixo e laranja, céu dourado)
## - noite: 23:00 (lua + ambiente mínimos, mapa legível, zumbi perto
##   do jogador para provar que dá para ver o zumbi à noite)
## - amanhecer: 05:45 (primeira luz, céu rosado)
## O relógio do HUD aparece em todas. A velocidade noturna do zumbi
## não cabe numa foto: ela sai impressa no log (valores + distância
## percorrida em 1 s a 3,0 m/s).

var _frames := 0
var _game: Node = null

func _snap(tag: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("/tmp/shot_noite_%s.png" % tag)
	print("SHOT noite %s frame=%d" % [tag, _frames])

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		_game = current_scene
	if _frames == 10:
		_game.day_night.set_time(12.0, 1)
		for z in _game.zombies:
			z.global_position = _game.get_node("Player").global_position + Vector3(25, 0, 0)
			z.velocity = Vector3.ZERO
	if _frames == 30:
		_snap("dia")
	if _frames == 32:
		_game.day_night.set_time(18.5, 1)
	if _frames == 50:
		_snap("entardecer")
	if _frames == 52:
		_game.day_night.set_time(23.0, 1)
		var z = _game.zombies[0]
		z.global_position = _game.get_node("Player").global_position + Vector3(-3, 0, -2)
		z.velocity = Vector3.ZERO
		z.chasing = false
	if _frames == 70:
		_snap("noite")
		var dn = _game.day_night
		var z0 = _game.zombies[0]
		print("NOITE sol=%.2f lua=%.2f ambiente=%.2f relogio='%s' zumbi vel=%.2f m/s det=%.1f m vol=%.1f dB estado=%d" % [
			dn.sun_energy(), dn.moon_energy(), dn.ambient_energy(),
			_game.get_node("HUD").clock_text(), z0.chase_speed(),
			z0.detection_radius(), dn.night_volume_db(), z0.state])
	if _frames == 72:
		for z in _game.zombies:
			z.global_position = _game.get_node("Player").global_position + Vector3(25, 0, 0)
			z.velocity = Vector3.ZERO
		_game.day_night.set_time(5.75, 1)
	if _frames == 90:
		_snap("amanhecer")
		print("SHOT_DONE noite relogio='%s'" % _game.get_node("HUD").clock_text())
		quit(0)
		return true
	return false

func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://scenes/game.tscn")
