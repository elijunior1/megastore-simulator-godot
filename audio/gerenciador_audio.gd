extends Node
## Gerenciador de efeitos sonoros procedurais leves.
## Sintetiza pequenos AudioStreamWAV (16-bit mono, 22050 Hz) em memória, faz
## cache dos streams e toca em um pool de 4 AudioStreamPlayer. F8 muta/desmuta.

const TAXA_AMOSTRAGEM: int = 22050
const QUANTIDADE_PLAYERS: int = 4
const NOME_GRUPO: String = "gerenciador_audio"
const VOLUME_MUDO_DB: float = -80.0
const TAU: float = 6.283185307179586

const CHAVE_BIPE_CAIXA: String = "bipe_caixa"
const CHAVE_DINHEIRO: String = "dinheiro"
const CHAVE_ABASTECER: String = "abastecer"
const CHAVE_PORTA: String = "porta"
const CHAVE_CLIQUE_UI: String = "clique_ui"
const CHAVE_BUZINA_CAMINHAO: String = "buzina_caminhao"

var mutado: bool = false
var _cache: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _indice_player: int = 0
var _inicializado: bool = false


func _ready() -> void:
	add_to_group(NOME_GRUPO)
	_garantir_inicializado()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var tecla_evento: InputEventKey = event as InputEventKey
	if not tecla_evento.pressed or tecla_evento.echo:
		return
	var tecla: int = tecla_evento.keycode
	if tecla == 0:
		tecla = tecla_evento.physical_keycode
	if tecla == KEY_F8:
		alternar_mute()
		if is_inside_tree():
			get_viewport().set_input_as_handled()


func alternar_mute() -> void:
	definir_mutado(not mutado)


func definir_mutado(valor: bool) -> void:
	mutado = valor
	_aplicar_mute()


func esta_mutado() -> bool:
	return mutado


func tocar_bipe_caixa() -> void:
	_tocar(CHAVE_BIPE_CAIXA)


func tocar_dinheiro() -> void:
	_tocar(CHAVE_DINHEIRO)


func tocar_abastecer() -> void:
	_tocar(CHAVE_ABASTECER)


func tocar_porta() -> void:
	_tocar(CHAVE_PORTA)


func tocar_clique_ui() -> void:
	_tocar(CHAVE_CLIQUE_UI)


func tocar_buzina_caminhao() -> void:
	_tocar(CHAVE_BUZINA_CAMINHAO)


func _garantir_inicializado() -> void:
	if _inicializado:
		return
	_inicializado = true
	_criar_pool()
	_gerar_cache()
	_aplicar_mute()


func _criar_pool() -> void:
	_players.clear()
	for i in range(QUANTIDADE_PLAYERS):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "PlayerSom%d" % (i + 1)
		player.bus = "Master"
		player.volume_db = 0.0
		add_child(player)
		_players.append(player)
	_indice_player = 0


func _gerar_cache() -> void:
	_cache.clear()
	_cache[CHAVE_BIPE_CAIXA] = _criar_stream_bipe_caixa()
	_cache[CHAVE_DINHEIRO] = _criar_stream_dinheiro()
	_cache[CHAVE_ABASTECER] = _criar_stream_abastecer()
	_cache[CHAVE_PORTA] = _criar_stream_porta()
	_cache[CHAVE_CLIQUE_UI] = _criar_stream_clique_ui()
	_cache[CHAVE_BUZINA_CAMINHAO] = _criar_stream_buzina_caminhao()


func _tocar(chave: String) -> void:
	if mutado:
		return
	_garantir_inicializado()
	if _players.is_empty():
		return
	var stream: AudioStreamWAV = _cache.get(chave) as AudioStreamWAV
	if stream == null:
		_gerar_cache()
		stream = _cache.get(chave) as AudioStreamWAV
	if stream == null:
		return
	var player: AudioStreamPlayer = _obter_player_livre()
	if player == null:
		return
	player.stream = stream
	player.volume_db = 0.0
	player.pitch_scale = 1.0
	player.play()


func _obter_player_livre() -> AudioStreamPlayer:
	for player in _players:
		if player != null and is_instance_valid(player) and not player.playing:
			return player
	if _players.is_empty():
		return null
	var escolhido: AudioStreamPlayer = _players[_indice_player % _players.size()]
	_indice_player = (_indice_player + 1) % _players.size()
	return escolhido


func _aplicar_mute() -> void:
	var volume: float = VOLUME_MUDO_DB if mutado else 0.0
	for player in _players:
		if player == null or not is_instance_valid(player):
			continue
		player.volume_db = volume
		if mutado and player.playing:
			player.stop()


func _criar_stream_bipe_caixa() -> AudioStreamWAV:
	# Bipe agudo clássico de leitor de código de barras (~1400 Hz, 0.10s).
	var duracao: float = 0.10
	var total: int = int(round(duracao * float(TAXA_AMOSTRAGEM)))
	var amostras: PackedFloat32Array = PackedFloat32Array()
	amostras.resize(total)
	for i in range(total):
		var t: float = float(i) / float(TAXA_AMOSTRAGEM)
		var env: float = _envelope_suave(t, duracao, 0.003, 0.025)
		var sinal: float = sin(TAU * 1400.0 * t) + 0.18 * sin(TAU * 2800.0 * t)
		amostras[i] = clampf(sinal * env * 0.40, -1.0, 1.0)
	return _empacotar_amostras(amostras)


func _criar_stream_dinheiro() -> AudioStreamWAV:
	# Som duplo agudo metálico "ca-ching" (~1100 Hz -> 1650 Hz, 0.22s).
	var duracao: float = 0.22
	var total: int = int(round(duracao * float(TAXA_AMOSTRAGEM)))
	var amostras: PackedFloat32Array = PackedFloat32Array()
	amostras.resize(total)
	for i in range(total):
		var t: float = float(i) / float(TAXA_AMOSTRAGEM)
		var valor: float = 0.0
		if t < 0.095:
			var env1: float = _envelope_suave(t, 0.095, 0.002, 0.03) * exp(-t * 16.0)
			var s1: float = (
				sin(TAU * 1100.0 * t)
				+ 0.28 * sin(TAU * 2200.0 * t)
				+ 0.12 * sin(TAU * 3036.0 * t)
			)
			valor += s1 * env1 * 0.26
		else:
			var tl: float = t - 0.095
			var env2: float = _envelope_suave(tl, 0.125, 0.003, 0.045) * exp(-tl * 11.0)
			var s2: float = (
				sin(TAU * 1650.0 * tl)
				+ 0.30 * sin(TAU * 3300.0 * tl)
				+ 0.10 * sin(TAU * 4554.0 * tl)
			)
			valor += s2 * env2 * 0.24
		amostras[i] = clampf(valor, -1.0, 1.0)
	return _empacotar_amostras(amostras)


func _criar_stream_abastecer() -> AudioStreamWAV:
	# Som seco e suave "pop/thud" grave (~180 Hz com queda de tom, 0.08s).
	var duracao: float = 0.08
	var total: int = int(round(duracao * float(TAXA_AMOSTRAGEM)))
	var amostras: PackedFloat32Array = PackedFloat32Array()
	amostras.resize(total)
	var fase: float = 0.0
	for i in range(total):
		var t: float = float(i) / float(TAXA_AMOSTRAGEM)
		var progresso: float = t / duracao
		var frequencia: float = lerpf(210.0, 105.0, progresso)
		fase += TAU * frequencia / float(TAXA_AMOSTRAGEM)
		var env: float = _envelope_suave(t, duracao, 0.002, 0.02) * exp(-t * 24.0)
		var sinal: float = sin(fase) + 0.22 * sin(fase * 2.0)
		amostras[i] = clampf(sinal * env * 0.58, -1.0, 1.0)
	return _empacotar_amostras(amostras)


func _criar_stream_porta() -> AudioStreamWAV:
	# Deslizamento suave: ruído filtrado por passa-baixas (0.25s).
	var duracao: float = 0.25
	var total: int = int(round(duracao * float(TAXA_AMOSTRAGEM)))
	var amostras: PackedFloat32Array = PackedFloat32Array()
	amostras.resize(total)
	var estado_lcg: int = 97531
	var filtro1: float = 0.0
	var filtro2: float = 0.0
	var alpha: float = 0.12
	for i in range(total):
		var t: float = float(i) / float(TAXA_AMOSTRAGEM)
		estado_lcg = (estado_lcg * 1103515245 + 12345) & 0x7FFFFFFF
		var ruido: float = (float(estado_lcg) / float(0x3FFFFFFF)) - 1.0
		filtro1 += (ruido - filtro1) * alpha
		filtro2 += (filtro1 - filtro2) * alpha
		var janela: float = sin(PI * clampf(t / duracao, 0.0, 1.0))
		var env: float = janela * janela
		amostras[i] = clampf(filtro2 * env * 2.8, -1.0, 1.0)
	return _empacotar_amostras(amostras)


func _criar_stream_clique_ui() -> AudioStreamWAV:
	# Clique curto e limpo (~800 Hz, 0.04s).
	var duracao: float = 0.04
	var total: int = int(round(duracao * float(TAXA_AMOSTRAGEM)))
	var amostras: PackedFloat32Array = PackedFloat32Array()
	amostras.resize(total)
	for i in range(total):
		var t: float = float(i) / float(TAXA_AMOSTRAGEM)
		var env: float = _envelope_suave(t, duracao, 0.0008, 0.016) * exp(-t * 25.0)
		var sinal: float = sin(TAU * 800.0 * t) + 0.25 * sin(TAU * 1600.0 * t)
		amostras[i] = clampf(sinal * env * 0.38, -1.0, 1.0)
	return _empacotar_amostras(amostras)


func _criar_stream_buzina_caminhao() -> AudioStreamWAV:
	# Buzina dupla grave de caminhão (~220 Hz + 275 Hz, 0.35s).
	var duracao: float = 0.35
	var total: int = int(round(duracao * float(TAXA_AMOSTRAGEM)))
	var amostras: PackedFloat32Array = PackedFloat32Array()
	amostras.resize(total)
	for i in range(total):
		var t: float = float(i) / float(TAXA_AMOSTRAGEM)
		var env: float = _envelope_suave(t, duracao, 0.02, 0.07)
		var sinal: float = (
			sin(TAU * 220.0 * t)
			+ 0.65 * sin(TAU * 275.0 * t)
			+ 0.25 * sin(TAU * 440.0 * t)
			+ 0.15 * sin(TAU * 550.0 * t)
		)
		sinal = sinal / 2.05
		sinal = sinal / (1.0 + absf(sinal) * 0.5)
		amostras[i] = clampf(sinal * env * 0.60, -1.0, 1.0)
	return _empacotar_amostras(amostras)


func _envelope_suave(t: float, duracao: float, ataque: float, fade: float) -> float:
	var env: float = 1.0
	if ataque > 0.0 and t < ataque:
		env = t / ataque
	var tempo_restante: float = duracao - t
	if fade > 0.0 and tempo_restante < fade:
		env *= clampf(tempo_restante / fade, 0.0, 1.0)
	return env


func _empacotar_amostras(amostras: PackedFloat32Array) -> AudioStreamWAV:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(amostras.size() * 2)
	for i in range(amostras.size()):
		var valor: float = clampf(amostras[i], -1.0, 1.0)
		bytes.encode_s16(i * 2, int(round(valor * 32767.0)))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = TAXA_AMOSTRAGEM
	stream.stereo = false
	stream.data = bytes
	return stream
