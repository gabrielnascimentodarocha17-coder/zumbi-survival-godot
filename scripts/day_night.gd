class_name DayNightCycle
extends Node3D

## Ciclo dia/noite (Fase 2, item 3). Uma tabela de keyframes por hora
## do jogo move sol, lua, ceu, luz ambiente e nevoa com interpolacao
## suave — nao ha salto brusco de luz em nenhum momento do ciclo.
##
## DURAÇÃO DO CICLO (registrado): 1 dia de jogo = 360 s reais (6 min).
##   1 hora de jogo = 15 s reais. O jogo comeca as 08:00 do dia 1.
##   Nascer do sol 05:00, por do sol 19:00: dia = 14 h (58% do ciclo),
##   noite = 10 h (42%). A primeira noite cai ~2m45s depois de abrir
##   o jogo — o jogador ve a noite em poucos minutos de partida.
##
## VALORES DE LUZ (registrados; ver a tabela KEYFRAMES abaixo):
##   meio-dia (12:00): sol energia 1,25, cor (1,00 / 0,95 / 0,85),
##       elevacao 65°, ambiente 0,75 (0,90 / 0,82 / 0,70);
##   por do sol (19:00): sol 0,35, cor (1,00 / 0,45 / 0,25), elevacao
##       0° (rasante, laranja), ambiente 0,42;
##   meia-noite (00:00): sol 0; lua 0,45, cor (0,55 / 0,65 / 0,95);
##       ambiente 0,38, cor (0,42 / 0,48 / 0,64) — azulada.
##   A noite e escura mas JOGAVEL: lua + ambiente minimos nunca zeram
##   (ambiente >= 0,38, lua >= 0,35 a noite toda), sem preto total.
##   Primeira calibragem (ambiente 0,30 / lua 0,35) deixou a cena com
##   media 15/255 no Xvfb e o zumbi quase invisivel — clareado ate a
##   media ficar ~22/255, com o mapa, o jogador e o zumbi legiveis.
##
## A lua e criada aqui em codigo (DirectionalLight3D sem sombra); o
## sol e o WorldEnvironment vem da cena (game.tscn). O ambiente do
## MENU nao e tocado — o ciclo so existe no jogo.
##
## Pausa: este no usa o process_mode padrao, entao o _process para
## junto com a arvore quando o jogo pausa. Na tela de morte a arvore
## NAO pausa, por isso main.gd liga `hold = true` quando o jogador
## morre — o relogio tambem congela na morte.

const CYCLE_SECONDS := 360.0 # 1 dia de jogo em segundos reais
const START_HOUR := 8.0 # o jogo comeca de manha (dia 1)
const SUNRISE_HOUR := 5.0
const SUNSET_HOUR := 19.0
## Transicao da agressividade noturna (suave, sem liga/desliga):
## o fator vai 0 -> 1 entre 18:00 e 19:30 e volta 1 -> 0 entre
## 04:30 e 06:00. zombie.gd le night_factor() para interpolar
## velocidade/deteccao/cooldown.
const NIGHT_RAMP_START := 18.0
const NIGHT_RAMP_END := 19.5
const DAWN_RAMP_START := 4.5
const DAWN_RAMP_END := 6.0
## Volume do ambiente noturno (grilos CC0): -80 dB de dia (mudo),
## -12 dB na noite cheia. O player toca em loop desde o _ready.
const NIGHT_VOLUME_DB := -12.0
const DAY_VOLUME_DB := -80.0

## Keyframes: [hora, energia do sol, cor do sol, elevacao do sol (°),
##   energia ambiente, cor ambiente, ceu topo, ceu horizonte,
##   cor da nevoa, energia da lua]
## A nevoa fica em 0,0025 o dia todo (valor da 1.0.1, nao regredir).
const KEYFRAMES := [
	[0.0, 0.0, Color(1, 0.9, 0.78), -20.0, 0.38, Color(0.42, 0.48, 0.64), Color(0.03, 0.04, 0.10), Color(0.12, 0.14, 0.24), Color(0.13, 0.15, 0.22), 0.45],
	[4.0, 0.0, Color(1, 0.9, 0.78), -20.0, 0.38, Color(0.42, 0.48, 0.64), Color(0.03, 0.04, 0.10), Color(0.12, 0.14, 0.24), Color(0.13, 0.15, 0.22), 0.45],
	[5.0, 0.0, Color(1, 0.9, 0.78), -2.0, 0.36, Color(0.44, 0.46, 0.60), Color(0.05, 0.06, 0.13), Color(0.18, 0.13, 0.22), Color(0.14, 0.14, 0.22), 0.35],
	[6.0, 0.55, Color(1, 0.55, 0.30), 4.0, 0.45, Color(0.55, 0.45, 0.40), Color(0.25, 0.25, 0.35), Color(0.95, 0.55, 0.30), Color(0.55, 0.42, 0.32), 0.10],
	[7.0, 0.90, Color(1, 0.75, 0.50), 18.0, 0.60, Color(0.75, 0.65, 0.55), Color(0.35, 0.38, 0.45), Color(0.75, 0.58, 0.42), Color(0.70, 0.62, 0.50), 0.0],
	[9.0, 1.05, Color(1, 0.88, 0.72), 40.0, 0.68, Color(0.85, 0.76, 0.65), Color(0.38, 0.36, 0.34), Color(0.70, 0.52, 0.38), Color(0.76, 0.68, 0.58), 0.0],
	[12.0, 1.25, Color(1, 0.95, 0.85), 65.0, 0.75, Color(0.90, 0.82, 0.70), Color(0.40, 0.38, 0.36), Color(0.70, 0.52, 0.38), Color(0.76, 0.68, 0.58), 0.0],
	[16.0, 1.10, Color(1, 0.88, 0.70), 35.0, 0.70, Color(0.87, 0.78, 0.66), Color(0.38, 0.36, 0.34), Color(0.70, 0.52, 0.38), Color(0.76, 0.68, 0.58), 0.0],
	[18.0, 0.80, Color(1, 0.65, 0.35), 10.0, 0.55, Color(0.80, 0.62, 0.48), Color(0.30, 0.28, 0.35), Color(0.90, 0.50, 0.28), Color(0.70, 0.55, 0.42), 0.0],
	[19.0, 0.35, Color(1, 0.45, 0.25), 0.0, 0.42, Color(0.60, 0.45, 0.40), Color(0.15, 0.14, 0.25), Color(0.75, 0.35, 0.20), Color(0.50, 0.38, 0.30), 0.10],
	[20.0, 0.0, Color(1, 0.9, 0.78), -10.0, 0.38, Color(0.44, 0.48, 0.62), Color(0.05, 0.06, 0.14), Color(0.22, 0.16, 0.28), Color(0.18, 0.18, 0.24), 0.40],
	[22.0, 0.0, Color(1, 0.9, 0.78), -20.0, 0.38, Color(0.42, 0.48, 0.64), Color(0.03, 0.04, 0.10), Color(0.12, 0.14, 0.24), Color(0.13, 0.15, 0.22), 0.45],
	[24.0, 0.0, Color(1, 0.9, 0.78), -20.0, 0.38, Color(0.42, 0.48, 0.64), Color(0.03, 0.04, 0.10), Color(0.12, 0.14, 0.24), Color(0.13, 0.15, 0.22), 0.45],
]

var time_hours := START_HOUR
var day_count := 1
## Congela o relogio (morte): main.gd liga quando o jogador morre.
var hold := false

var _sun: DirectionalLight3D
var _moon: DirectionalLight3D
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _night_player: AudioStreamPlayer

func _ready() -> void:
	_sun = get_parent().get_node("Sun") as DirectionalLight3D
	_env = (get_parent().get_node("WorldEnvironment") as WorldEnvironment).environment
	if _env.sky != null:
		_sky_mat = _env.sky.sky_material as ProceduralSkyMaterial
	_moon = DirectionalLight3D.new()
	_moon.name = "Moon"
	_moon.light_color = Color(0.55, 0.65, 0.95)
	_moon.light_energy = 0.0
	_moon.shadow_enabled = false
	add_child(_moon)
	_night_player = AudioStreamPlayer.new()
	_night_player.name = "NightAmbience"
	_night_player.bus = "SFX"
	var stream := load("res://audio/night_ambience.ogg") as AudioStreamOggVorbis
	if stream != null:
		stream.loop = true
	_night_player.stream = stream
	_night_player.volume_db = DAY_VOLUME_DB
	add_child(_night_player)
	if _night_player.stream != null:
		_night_player.play()
	_apply()

func _process(delta: float) -> void:
	if hold:
		return
	time_hours += delta * 24.0 / CYCLE_SECONDS
	if time_hours >= 24.0:
		time_hours -= 24.0
		day_count += 1
	_apply()

## Noite "de relogio": 19:00 as 05:00. (A agressividade dos zumbis
## usa night_factor(), que e suave — ver abaixo.)
func is_night() -> bool:
	return time_hours >= SUNSET_HOUR or time_hours < SUNRISE_HOUR

## 0,0 de dia, 1,0 de noite, com rampa suave no entardecer e no
## amanhecer (sem liga/desliga brusco no comportamento dos zumbis).
func night_factor() -> float:
	if time_hours >= NIGHT_RAMP_START and time_hours < NIGHT_RAMP_END:
		return smoothstep(0.0, 1.0, (time_hours - NIGHT_RAMP_START) / (NIGHT_RAMP_END - NIGHT_RAMP_START))
	if time_hours >= NIGHT_RAMP_END or time_hours < DAWN_RAMP_START:
		return 1.0
	if time_hours >= DAWN_RAMP_START and time_hours < DAWN_RAMP_END:
		return 1.0 - smoothstep(0.0, 1.0, (time_hours - DAWN_RAMP_START) / (DAWN_RAMP_END - DAWN_RAMP_START))
	return 0.0

## "DIA 1 — 14:30" de dia, "NOITE — 02:15" de noite. Portugues, sem emoji.
func clock_text() -> String:
	var h := int(time_hours)
	var m := int((time_hours - float(h)) * 60.0)
	if is_night():
		return "NOITE — %02d:%02d" % [h, m]
	return "DIA %d — %02d:%02d" % [day_count, h, m]

## Para testes e screenshots: pula para uma hora (e dia) e aplica a
## luz na hora, sem esperar o ciclo andar.
func set_time(hours: float, day: int = -1) -> void:
	time_hours = clampf(hours, 0.0, 23.99)
	if day >= 1:
		day_count = day
	_apply()

## Interpola os keyframes da hora atual e aplica em sol, lua, ceu,
## ambiente e nevoa. Tudo por lerp — a luz nunca salta.
func _apply() -> void:
	var a: Array = KEYFRAMES[0]
	var b: Array = KEYFRAMES[KEYFRAMES.size() - 1]
	for i in range(KEYFRAMES.size() - 1):
		if time_hours >= float(KEYFRAMES[i][0]) and time_hours <= float(KEYFRAMES[i + 1][0]):
			a = KEYFRAMES[i]
			b = KEYFRAMES[i + 1]
			break
	var span: float = float(b[0]) - float(a[0])
	var t := 0.0
	if span > 0.0:
		t = clampf((time_hours - float(a[0])) / span, 0.0, 1.0)
	var sun_energy: float = lerpf(float(a[1]), float(b[1]), t)
	var sun_color: Color = (a[2] as Color).lerp(b[2] as Color, t)
	var sun_elev: float = lerpf(float(a[3]), float(b[3]), t)
	var amb_energy: float = lerpf(float(a[4]), float(b[4]), t)
	var amb_color: Color = (a[5] as Color).lerp(b[5] as Color, t)
	var sky_top: Color = (a[6] as Color).lerp(b[6] as Color, t)
	var sky_horizon: Color = (a[7] as Color).lerp(b[7] as Color, t)
	var fog_color: Color = (a[8] as Color).lerp(b[8] as Color, t)
	var moon_energy: float = lerpf(float(a[9]), float(b[9]), t)
	# Sol: nasce no leste (azimute 90°) e se poe no oeste (270°).
	var sun_azim := 90.0
	if time_hours >= SUNRISE_HOUR and time_hours <= SUNSET_HOUR:
		sun_azim = 90.0 + (time_hours - SUNRISE_HOUR) / (SUNSET_HOUR - SUNRISE_HOUR) * 180.0
	elif time_hours > SUNSET_HOUR:
		sun_azim = 270.0 + (time_hours - SUNSET_HOUR) / (24.0 - SUNSET_HOUR) * 180.0
	else:
		sun_azim = 270.0 + (time_hours + 24.0 - SUNSET_HOUR) / (24.0 - SUNSET_HOUR) * 180.0
	if _sun != null:
		_sun.light_energy = sun_energy
		_sun.light_color = sun_color
		_sun.rotation_degrees = Vector3(-sun_elev, fmod(sun_azim, 360.0), 0.0)
	# Lua: nasce as 19:00, auge a meia-noite, se poe as 05:00.
	var night_p := 0.0
	if time_hours >= SUNSET_HOUR:
		night_p = (time_hours - SUNSET_HOUR) / (24.0 - SUNSET_HOUR)
	elif time_hours < SUNRISE_HOUR:
		night_p = (time_hours + 24.0 - SUNSET_HOUR) / (24.0 - SUNSET_HOUR)
	var moon_elev := sin(night_p * PI) * 45.0
	var moon_azim := 90.0 + night_p * 180.0
	if _moon != null:
		_moon.light_energy = moon_energy
		_moon.rotation_degrees = Vector3(-moon_elev, fmod(moon_azim, 360.0), 0.0)
	if _env != null:
		_env.ambient_light_energy = amb_energy
		_env.ambient_light_color = amb_color
		_env.fog_light_color = fog_color
		_env.fog_density = 0.0025 # valor da 1.0.1, o dia todo
	if _sky_mat != null:
		_sky_mat.sky_top_color = sky_top
		_sky_mat.sky_horizon_color = sky_horizon
		_sky_mat.ground_horizon_color = fog_color
	if _night_player != null:
		_night_player.volume_db = lerpf(DAY_VOLUME_DB, NIGHT_VOLUME_DB, night_factor())

## Para os testes conferirem a luz sem fuçar nos nós da cena.
func sun_energy() -> float:
	return _sun.light_energy if _sun != null else 0.0

func moon_energy() -> float:
	return _moon.light_energy if _moon != null else 0.0

func ambient_energy() -> float:
	return _env.ambient_light_energy if _env != null else 0.0

func sky_top_color() -> Color:
	return _sky_mat.sky_top_color if _sky_mat != null else Color.BLACK

func night_volume_db() -> float:
	return _night_player.volume_db if _night_player != null else DAY_VOLUME_DB
