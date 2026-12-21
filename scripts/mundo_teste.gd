extends Node3D
## Monta automaticamente uma cena de teste jogável:
## chão, luz sem sombras, jogador, prateleiras, caixas, caixa registradora,
## computador de gestão, clientes, economia e HUD simples.

const PlayerScript = preload("res://scripts/player.gd")
const CaixaScript = preload("res://scripts/caixa_entrega.gd")
const PrateleiraScript = preload("res://scripts/prateleira.gd")
const GameManagerScript = preload("res://scripts/game_manager.gd")
const CaixaRegistradoraScript = preload("res://scripts/caixa_registradora.gd")
const ClienteScript = preload("res://scripts/cliente.gd")
const ComputadorScript = preload("res://scripts/computador.gd")
const CaminhaoScript = preload("res://scripts/caminhao_entrega.gd")
const PortaAutomaticaScript = preload("res://scripts/porta_automatica.gd")
const SuporteCestinhasScript = preload("res://scripts/suporte_cestinhas.gd")
const RepositorScript = preload("res://scripts/repositor.gd")
const GerenciadorAudioScript = preload("res://audio/gerenciador_audio.gd")
const TexturasProcedurais = preload("res://materials/texturas_procedurais.gd")
const CatalogoProdutos = preload("res://data/catalogo_produtos.gd")
const MenuInicialScript = preload("res://ui/menu_inicial_ui.gd")

const POSICAO_JOGADOR_INTERIOR: Vector3 = Vector3(4.6, 0.1, 6.2)
const POSICAO_REPOSITOR: Vector3 = Vector3(1.8, 0.0, 6.8)
# 4 prateleiras em fileira, à esquerda do caixa, para os clientes não cruzarem o balcão.
const POSICOES_PRATELEIRAS = [
	Vector3(-4.0, 0.0, -2.5),
	Vector3(-2.2, 0.0, -2.5),
	Vector3(-0.4, 0.0, -2.5),
	Vector3(1.4, 0.0, -2.5),
]
const POSICAO_CAIXA_REGISTRADORA = Vector3(4.6, 0.0, 3.0)
# Computador no canto frontal esquerdo, sem bloquear o caminho até o corredor de expansão.
const POSICAO_COMPUTADOR = Vector3(-5.2, 0.0, 6.6)
# Suporte de cestinhas encostado à vitrine à direita da porta, voltado para dentro da loja.
const POSICAO_SUPORTE_CESTINHAS = Vector3(8.55, 0.0, 9.55)
# Novo corredor de prateleiras ao longo da parede esquerda (voltadas para o centro da loja).
const POSICOES_EXPANSAO_PRATELEIRAS = [
	Vector3(-8.8, 0.0, 4.4),
	Vector3(-8.8, 0.0, 1.9),
	Vector3(-8.8, 0.0, -0.6),
	Vector3(-8.8, 0.0, -3.1),
]
const ROTACAO_EXPANSAO_GRAUS = 90.0
# Geladeiras de bebidas ao longo da parede do fundo (até 3 na loja).
const POSICOES_GELADEIRAS = [
	Vector3(-1.5, 0.0, -9.3),
	Vector3(0.5, 0.0, -9.3),
	Vector3(2.5, 0.0, -9.3),
]
# Área de entrega externa: calçada, zona de descarga e rua do caminhão.
const PONTO_ENTREGA_CAIXAS = Vector3(8.3, 0.4, 6.0)
## Fardo único do início de jogo: o jogador precisa buscá-lo na Zona de Descarga.
const PRODUTO_FARDO_INICIAL: String = CatalogoProdutos.PRODUTO_FARDO_INICIAL
const UNIDADES_FARDO_INICIAL: int = 10
const ALTURA_FARDO_INICIAL: float = 0.17
## Ritmo de chegada dos clientes por dia: começa calmo e estabiliza a partir do Dia 3.
const INTERVALO_CLIENTE_DIA1: float = 18.0
const INTERVALO_CLIENTE_DIA2: float = 14.0
const INTERVALO_CLIENTE_ESTAVEL: float = 10.0
const MAX_CLIENTES = 6

const CALCADA_COMPRIMENTO: float = 56.0
const CALCADA_Z_INICIO: float = 9.9
const CALCADA_Z_FIM: float = 15.2
const RUA_LARGURA: float = 6.6
## Calçada do outro lado da rua, onde o jogador nasce em um novo jogo.
const CALCADA_OPOSTA_Z_INICIO: float = CALCADA_Z_FIM + RUA_LARGURA
const CALCADA_OPOSTA_Z_FIM: float = CALCADA_OPOSTA_Z_INICIO + (CALCADA_Z_FIM - CALCADA_Z_INICIO)
const CALCADA_OPOSTA_Z_CENTRO: float = (CALCADA_OPOSTA_Z_INICIO + CALCADA_OPOSTA_Z_FIM) * 0.5
const RUA_Z_FAIXA_CAMINHAO: float = 17.15
const ZONA_DESCARGA_CENTRO: Vector3 = Vector3(-2.5, 0.0, 12.7)
const ZONA_DESCARGA_COLUNAS: int = 4
const ZONA_DESCARGA_LINHAS: int = 4
const ZONA_DESCARGA_ESPACO: float = 0.65
const COR_CALCADA_EXTERNA: Color = Color(0.78, 0.79, 0.78)
const COR_ASFALTO: Color = Color(0.14, 0.15, 0.17)
const COR_FAIXA_AMARELA: Color = Color(0.95, 0.78, 0.16)
const COR_PISO_ZONA: Color = Color(0.93, 0.80, 0.24)

# Extremidades da calçada usadas como spawn/saída dos clientes. Ficam no
# centro da calçada, longe da Zona de Descarga.
const CALCADA_Z_CENTRO: float = (CALCADA_Z_INICIO + CALCADA_Z_FIM) * 0.5
const EXTREMIDADE_CALCADA_ESQ: float = -14.0
const EXTREMIDADE_CALCADA_DIR: float = 14.0

# Estrutura física simples da loja (sem sombras dinâmicas).
const ALTURA_PAREDE: float = 4.0
const ESPESSURA_PAREDE: float = 0.4
const X_PORTA_MIN: float = 3.4
const X_PORTA_MAX: float = 7.4
const ALTURA_PORTA: float = 2.8
# Fachada frontal: mureta baixa sob o vidro e verga acima dele.
const X_FACHADA_ESQ: float = -10.2
const X_FACHADA_DIR: float = 10.2
const ALTURA_MURETA: float = 0.8
const ALTURA_VITRINE: float = 2.4
# Cada vão de vitrine é um Vector2(centro_x, largura).
const VAOS_VITRINE = [
	Vector2(-6.2, 4.2),
	Vector2(-0.8, 4.2),
	Vector2(8.8, 1.8),
]
const COR_PAREDE: Color = Color(0.84, 0.82, 0.77)
const COR_FACHADA: Color = Color(0.16, 0.35, 0.55)
const COR_MOLDURA_VITRINE: Color = Color(0.10, 0.24, 0.40)
const COR_PLACA_FUNDO: Color = Color(0.08, 0.17, 0.30)

var _label_prompt: Label
var _label_dinheiro: Label
var _label_tempo: Label
var _game_manager = null
var _timer_clientes: Timer
var _jogador = null
var _repositor: Node3D = null
var _gerenciador_audio: GerenciadorAudioScript = null
var _menu_inicial: MenuInicialScript = null


func _ready() -> void:
	_criar_game_manager()
	_criar_gerenciador_audio()
	_criar_ambiente()
	_criar_luz()
	_criar_chao()
	_criar_area_externa()
	_criar_paredes()
	_criar_porta_automatica()
	_criar_teto_e_luminarias()
	_criar_vitrine_fachada()
	_criar_suporte_cestinhas()
	_jogador = _criar_jogador()
	_criar_prateleiras()
	_criar_geladeiras()
	_criar_caixa_registradora()
	var posicoes_zona: Array = _criar_zona_descarga()
	_criar_computador()
	_criar_caminhao_entrega(posicoes_zona)
	_criar_fardo_inicial(posicoes_zona)
	_aplicar_dados_salvos()
	_verificar_repositor_contratado()
	_criar_interface(_jogador)
	_criar_timer_clientes()
	_game_manager.bloqueio_solicitado.connect(_ao_solicitar_bloqueio)
	_game_manager.expediente_finalizado.connect(_ao_encerrar_expediente)
	_game_manager.dia_iniciado.connect(_ao_iniciar_dia)
	if _pode_spawnar_clientes():
		_spawnar_cliente()
	_criar_menu_inicial()


func _process(_delta: float) -> void:
	_verificar_repositor_contratado()


func _criar_ambiente() -> void:
	var ambiente := Environment.new()
	ambiente.background_mode = Environment.BG_COLOR
	ambiente.background_color = Color(0.62, 0.78, 0.92)
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = Color(0.82, 0.86, 0.92)
	ambiente.ambient_light_energy = 0.85

	var mundo := WorldEnvironment.new()
	mundo.name = "Ambiente"
	mundo.environment = ambiente
	add_child(mundo)


func _criar_luz() -> void:
	var luz := DirectionalLight3D.new()
	luz.name = "LuzDirecional"
	luz.shadow_enabled = false
	luz.rotation_degrees = Vector3(-50.0, -35.0, 0.0)
	luz.light_energy = 1.05
	luz.light_color = Color(1.0, 0.97, 0.92)
	add_child(luz)


func _criar_chao() -> void:
	var chao := StaticBody3D.new()
	chao.name = "Chao"
	chao.position = Vector3(0.0, -0.5, 0.0)

	var colisao := CollisionShape3D.new()
	colisao.name = "Colisao"
	var forma := BoxShape3D.new()
	forma.size = Vector3(20.0, 1.0, 20.0)
	colisao.shape = forma
	chao.add_child(colisao)

	var malha := MeshInstance3D.new()
	malha.name = "Malha"
	var box := BoxMesh.new()
	box.size = Vector3(20.0, 1.0, 20.0)
	malha.mesh = box
	malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	malha.material_override = TexturasProcedurais.material_piso_loja()
	chao.add_child(malha)

	add_child(chao)


func _criar_area_externa() -> void:
	var largura_calcada: float = CALCADA_Z_FIM - CALCADA_Z_INICIO
	var centro_z_calcada: float = (CALCADA_Z_INICIO + CALCADA_Z_FIM) * 0.5
	_criar_parede(
		"CalcadaExterna",
		Vector3(CALCADA_COMPRIMENTO, 0.4, largura_calcada),
		Vector3(0.0, -0.2, centro_z_calcada),
		COR_CALCADA_EXTERNA,
		TexturasProcedurais.material_calcada()
	)

	var rua_z_fim: float = CALCADA_Z_FIM + RUA_LARGURA
	var centro_z_rua: float = (CALCADA_Z_FIM + rua_z_fim) * 0.5
	_criar_parede(
		"RuaAsfalto",
		Vector3(CALCADA_COMPRIMENTO, 0.4, RUA_LARGURA),
		Vector3(0.0, -0.25, centro_z_rua),
		COR_ASFALTO,
		TexturasProcedurais.material_asfalto()
	)

	_criar_parede(
		"CalcadaOposta",
		Vector3(CALCADA_COMPRIMENTO, 0.4, largura_calcada),
		Vector3(0.0, -0.2, CALCADA_OPOSTA_Z_CENTRO),
		COR_CALCADA_EXTERNA,
		TexturasProcedurais.material_calcada()
	)

	# Faixa central tracejada amarela da rua.
	var x_faixa: float = -24.0
	var indice_faixa: int = 0
	while x_faixa <= 24.0:
		_criar_decor(
			"FaixaCentral%d" % indice_faixa,
			Vector3(2.6, 0.03, 0.16),
			Vector3(x_faixa, -0.035, centro_z_rua),
			COR_FAIXA_AMARELA
		)
		x_faixa += 4.4
		indice_faixa += 1


func _criar_zona_descarga() -> Array:
	var posicoes: Array = []
	var zona: Node3D = Node3D.new()
	zona.name = "ZonaDescarga"
	zona.add_to_group("zona_descarga")
	add_child(zona)

	for linha in range(ZONA_DESCARGA_LINHAS):
		for coluna in range(ZONA_DESCARGA_COLUNAS):
			var x_slot: float = ZONA_DESCARGA_CENTRO.x + (float(coluna) - 1.5) * ZONA_DESCARGA_ESPACO
			var z_slot: float = ZONA_DESCARGA_CENTRO.z + (float(linha) - 1.5) * ZONA_DESCARGA_ESPACO
			var pos_slot: Vector3 = Vector3(x_slot, 0.0, z_slot)
			posicoes.append(pos_slot)
			var marcador: Marker3D = Marker3D.new()
			marcador.name = "Slot%d" % posicoes.size()
			marcador.position = pos_slot
			zona.add_child(marcador)

	# Piso amarelo demarcando a grade 4x4 de descarga (até 16 caixas).
	_criar_decor(
		"PisoZonaDescarga",
		Vector3(2.9, 0.03, 2.9),
		Vector3(ZONA_DESCARGA_CENTRO.x, 0.015, ZONA_DESCARGA_CENTRO.z),
		COR_PISO_ZONA
	)

	# Placa "ZONA DE DESCARGA" na borda de fundo (lado da loja) da marcação
	# amarela, fora do caminho entre a rua e as posições da grade de caixas.
	var z_placa: float = ZONA_DESCARGA_CENTRO.z - 1.75
	_criar_decor("FundoPlacaZona", Vector3(4.2, 0.86, 0.08), Vector3(ZONA_DESCARGA_CENTRO.x, 1.35, z_placa), Color(0.10, 0.15, 0.22))
	_criar_poste_placa_zona("PostePlacaZonaEsq", Vector3(ZONA_DESCARGA_CENTRO.x - 1.7, 0.475, z_placa))
	_criar_poste_placa_zona("PostePlacaZonaDir", Vector3(ZONA_DESCARGA_CENTRO.x + 1.7, 0.475, z_placa))

	var placa: Label3D = Label3D.new()
	placa.name = "PlacaZonaDescarga"
	placa.text = "ZONA DE DESCARGA"
	placa.font_size = 72
	placa.pixel_size = 0.006
	placa.modulate = Color(1.0, 0.86, 0.22)
	placa.outline_size = 10
	placa.outline_modulate = Color(0.02, 0.04, 0.08, 0.95)
	placa.double_sided = true
	placa.position = Vector3(ZONA_DESCARGA_CENTRO.x, 1.35, z_placa + 0.05)
	placa.rotation_degrees = Vector3.ZERO
	add_child(placa)

	return posicoes


func _criar_poste_placa_zona(nome: String, posicao: Vector3) -> void:
	var poste: StaticBody3D = StaticBody3D.new()
	poste.name = nome
	poste.position = posicao

	var colisao: CollisionShape3D = CollisionShape3D.new()
	colisao.name = "ColisaoPoste"
	var forma: BoxShape3D = BoxShape3D.new()
	forma.size = Vector3(0.08, 0.95, 0.08)
	colisao.shape = forma
	poste.add_child(colisao)

	var malha: MeshInstance3D = _criar_malha_box(Vector3(0.10, 0.95, 0.10), Vector3.ZERO, Color(0.30, 0.32, 0.36))
	malha.name = "Malha"
	poste.add_child(malha)

	add_child(poste)


func _criar_paredes() -> void:
	var centro_y: float = ALTURA_PAREDE * 0.5
	var material_parede: StandardMaterial3D = TexturasProcedurais.material_parede_loja()

	# Paredes externas (fundo e laterais). A frente é montada em
	# _criar_fachada_frontal() com vãos reais de vitrine e porta.
	_criar_parede("ParedeFundo", Vector3(20.4, ALTURA_PAREDE, ESPESSURA_PAREDE), Vector3(0.0, centro_y, -10.0), COR_PAREDE, material_parede)
	_criar_parede("ParedeEsquerda", Vector3(ESPESSURA_PAREDE, ALTURA_PAREDE, 20.0), Vector3(-10.0, centro_y, 0.0), COR_PAREDE, material_parede)
	_criar_parede("ParedeDireita", Vector3(ESPESSURA_PAREDE, ALTURA_PAREDE, 20.0), Vector3(10.0, centro_y, 0.0), COR_PAREDE, material_parede)

	_criar_fachada_frontal(material_parede)

	var largura_porta: float = X_PORTA_MAX - X_PORTA_MIN
	var centro_porta: float = (X_PORTA_MIN + X_PORTA_MAX) * 0.5

	# A calçada externa e a rua são criadas em _criar_area_externa().

	# Moldura e faixas da fachada (apenas visuais).
	_criar_decor("MolduraPortaEsquerda", Vector3(0.24, ALTURA_PORTA, ESPESSURA_PAREDE + 0.14), Vector3(X_PORTA_MIN - 0.12, ALTURA_PORTA * 0.5, 10.0), COR_FACHADA)
	_criar_decor("MolduraPortaDireita", Vector3(0.24, ALTURA_PORTA, ESPESSURA_PAREDE + 0.14), Vector3(X_PORTA_MAX + 0.12, ALTURA_PORTA * 0.5, 10.0), COR_FACHADA)
	_criar_decor("MolduraPortaTopo", Vector3(largura_porta + 0.48, 0.22, ESPESSURA_PAREDE + 0.14), Vector3(centro_porta, ALTURA_PORTA + 0.11, 10.0), COR_FACHADA)

	# Placa "MEGASTORE" interna acima da porta (a externa fica na marquise).
	var y_placa: float = 3.48
	_criar_decor("PlacaFundoInterna", Vector3(5.2, 0.9, 0.08), Vector3(centro_porta, y_placa, 9.75), COR_PLACA_FUNDO)
	_criar_label_placa("PlacaMegastoreInterna", Vector3(centro_porta, y_placa, 9.69), 180.0)

	_criar_marquise_fachada(centro_porta)


func _criar_fachada_frontal(material_parede: StandardMaterial3D) -> void:
	# Junta os vãos das vitrines e o vão da porta, ordenados da esquerda para
	# a direita, e preenche com pilares apenas os trechos que sobram.
	var aberturas: Array[Vector2] = []
	for vao in VAOS_VITRINE:
		var dados: Vector2 = vao as Vector2
		aberturas.append(Vector2(dados.x - dados.y * 0.5, dados.x + dados.y * 0.5))
	aberturas.append(Vector2(X_PORTA_MIN, X_PORTA_MAX))
	aberturas.sort_custom(_comparar_aberturas)

	var inicio: float = X_FACHADA_ESQ
	var indice_pilar: int = 0
	for abertura in aberturas:
		if abertura.x - inicio > 0.01:
			indice_pilar += 1
			_criar_pilar_fachada(indice_pilar, inicio, abertura.x, material_parede)
		inicio = abertura.y
	if X_FACHADA_DIR - inicio > 0.01:
		indice_pilar += 1
		_criar_pilar_fachada(indice_pilar, inicio, X_FACHADA_DIR, material_parede)

	# Verga acima da porta, fechando o vão até o teto.
	var centro_porta: float = (X_PORTA_MIN + X_PORTA_MAX) * 0.5
	var altura_verga: float = ALTURA_PAREDE - ALTURA_PORTA
	_criar_parede(
		"VergaPorta",
		Vector3(X_PORTA_MAX - X_PORTA_MIN, altura_verga, ESPESSURA_PAREDE),
		Vector3(centro_porta, ALTURA_PORTA + altura_verga * 0.5, 10.0),
		COR_PAREDE,
		TexturasProcedurais.material_parede_lisa()
	)


func _comparar_aberturas(a: Vector2, b: Vector2) -> bool:
	return a.x < b.x


func _criar_pilar_fachada(indice: int, x_min: float, x_max: float, material_parede: StandardMaterial3D) -> void:
	var largura: float = x_max - x_min
	var centro: float = (x_min + x_max) * 0.5
	_criar_parede(
		"PilarFachada%d" % indice,
		Vector3(largura, ALTURA_PAREDE, ESPESSURA_PAREDE),
		Vector3(centro, ALTURA_PAREDE * 0.5, 10.0),
		COR_PAREDE,
		material_parede
	)


func _criar_marquise_fachada(centro_porta: float) -> void:
	# Toldo listrado inclinado acima da entrada, com o letreiro externo.
	var marquise: Node3D = Node3D.new()
	marquise.name = "MarquiseLoja"
	marquise.position = Vector3(centro_porta, 3.55, 10.80)
	marquise.rotation_degrees = Vector3(12.0, 0.0, 0.0)
	add_child(marquise)

	var largura_total: float = 5.6
	var quantidade_faixas: int = 6
	var largura_faixa: float = largura_total / float(quantidade_faixas)
	var cor_listra_clara: Color = Color(0.93, 0.92, 0.88)
	for i in range(quantidade_faixas):
		var cor_faixa: Color = COR_FACHADA if i % 2 == 0 else cor_listra_clara
		var x_faixa: float = -largura_total * 0.5 + largura_faixa * (float(i) + 0.5)
		var faixa: MeshInstance3D = _criar_malha_box(Vector3(largura_faixa, 0.12, 1.3), Vector3(x_faixa, 0.0, 0.0), cor_faixa)
		faixa.name = "MarquiseFaixa%d" % (i + 1)
		marquise.add_child(faixa)

	# Frente vertical do toldo com o letreiro da loja.
	_criar_decor("MarquiseFrente", Vector3(largura_total, 0.55, 0.09), Vector3(centro_porta, 3.22, 11.42), Color(0.11, 0.26, 0.45))
	_criar_decor("MarquiseFrenteDetalhe", Vector3(largura_total + 0.06, 0.07, 0.11), Vector3(centro_porta, 3.50, 11.42), COR_FACHADA)
	_criar_label_placa("PlacaMegastoreExterna", Vector3(centro_porta, 3.22, 11.475), 0.0, 80, 0.0065)


func _criar_teto_e_luminarias() -> void:
	# Teto leve (visual, sem colisão) e painéis LED com emissão.
	var teto: MeshInstance3D = _criar_malha_box(Vector3(20.4, 0.16, 20.4), Vector3(0.0, ALTURA_PAREDE + 0.08, 0.0), Color(0.88, 0.87, 0.83))
	teto.name = "TetoLoja"
	add_child(teto)

	var luminarias: Node3D = Node3D.new()
	luminarias.name = "LuminariasLED"
	add_child(luminarias)
	var material_led: StandardMaterial3D = TexturasProcedurais.material_luminaria_led()
	var xs: Array[float] = [-5.5, 0.0, 5.5]
	var zs: Array[float] = [-6.0, -1.5, 3.0, 7.5]
	var indice: int = 0
	for z in zs:
		for x in xs:
			indice += 1
			var painel: MeshInstance3D = MeshInstance3D.new()
			painel.name = "PainelLED%d" % indice
			var mesh: BoxMesh = BoxMesh.new()
			mesh.size = Vector3(1.6, 0.06, 0.55)
			painel.mesh = mesh
			painel.position = Vector3(x, ALTURA_PAREDE - 0.03, z)
			painel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			painel.material_override = material_led
			luminarias.add_child(painel)


func _criar_vitrine_fachada() -> void:
	# Cada vão tem mureta embaixo, verga em cima e vidro no plano da fachada,
	# sem parede sólida atrás: o interior e a rua ficam visíveis dos dois lados.
	var material_vidro: StandardMaterial3D = TexturasProcedurais.material_vidro_vitrine()
	var material_mureta: StandardMaterial3D = TexturasProcedurais.material_parede_loja()
	var material_verga: StandardMaterial3D = TexturasProcedurais.material_parede_lisa()
	var indice: int = 0
	for vao in VAOS_VITRINE:
		var dados: Vector2 = vao as Vector2
		indice += 1
		_criar_vao_vitrine(indice, dados.x, dados.y, material_vidro, material_mureta, material_verga)


func _criar_vao_vitrine(indice: int, centro_x: float, largura: float, material_vidro: StandardMaterial3D, material_mureta: StandardMaterial3D, material_verga: StandardMaterial3D) -> void:
	var prefixo: String = "Vitrine%d" % indice
	var altura_verga: float = ALTURA_PAREDE - ALTURA_MURETA - ALTURA_VITRINE
	var y_vidro: float = ALTURA_MURETA + ALTURA_VITRINE * 0.5

	# Mureta inferior (~0,8 m) e verga superior: parede real com colisão.
	_criar_parede(
		prefixo + "Mureta",
		Vector3(largura, ALTURA_MURETA, ESPESSURA_PAREDE),
		Vector3(centro_x, ALTURA_MURETA * 0.5, 10.0),
		COR_PAREDE,
		material_mureta
	)
	_criar_parede(
		prefixo + "Verga",
		Vector3(largura, altura_verga, ESPESSURA_PAREDE),
		Vector3(centro_x, ALTURA_MURETA + ALTURA_VITRINE + altura_verga * 0.5, 10.0),
		COR_PAREDE,
		material_verga
	)

	# Painel de vidro fino semitransparente no vão, com colisão.
	_criar_parede(
		prefixo + "Vidro",
		Vector3(largura, ALTURA_VITRINE, 0.10),
		Vector3(centro_x, y_vidro, 10.0),
		Color.WHITE,
		material_vidro
	)

	# Molduras (apenas visuais) do lado externo do vidro.
	var z_moldura: float = 10.0 + ESPESSURA_PAREDE * 0.5 + 0.05
	_criar_decor(prefixo + "MolduraTopo", Vector3(largura + 0.18, 0.10, 0.10), Vector3(centro_x, ALTURA_MURETA + ALTURA_VITRINE + 0.05, z_moldura), COR_MOLDURA_VITRINE)
	_criar_decor(prefixo + "MolduraBase", Vector3(largura + 0.18, 0.12, 0.14), Vector3(centro_x, ALTURA_MURETA - 0.06, z_moldura), COR_MOLDURA_VITRINE)
	_criar_decor(prefixo + "MolduraEsq", Vector3(0.10, ALTURA_VITRINE, 0.10), Vector3(centro_x - largura * 0.5 - 0.05, y_vidro, z_moldura), COR_MOLDURA_VITRINE)
	_criar_decor(prefixo + "MolduraDir", Vector3(0.10, ALTURA_VITRINE, 0.10), Vector3(centro_x + largura * 0.5 + 0.05, y_vidro, z_moldura), COR_MOLDURA_VITRINE)
	_criar_decor(prefixo + "Montante", Vector3(0.06, ALTURA_VITRINE, 0.08), Vector3(centro_x, y_vidro, z_moldura), COR_MOLDURA_VITRINE)


func _criar_porta_automatica() -> void:
	var porta: PortaAutomaticaScript = PortaAutomaticaScript.new()
	porta.name = "PortaAutomatica"
	porta.position = Vector3((X_PORTA_MIN + X_PORTA_MAX) * 0.5, 0.0, 10.0)
	porta.largura_vao = X_PORTA_MAX - X_PORTA_MIN
	porta.altura_vao = ALTURA_PORTA
	add_child(porta)


func _criar_suporte_cestinhas() -> void:
	var suporte: SuporteCestinhasScript = SuporteCestinhasScript.new()
	suporte.name = "SuporteCestinhas"
	suporte.position = POSICAO_SUPORTE_CESTINHAS
	suporte.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	add_child(suporte)


func _criar_parede(nome: String, tamanho: Vector3, posicao: Vector3, cor: Color, material_proprio: StandardMaterial3D = null) -> void:
	var parede: StaticBody3D = StaticBody3D.new()
	parede.name = nome
	parede.position = posicao

	var colisao: CollisionShape3D = CollisionShape3D.new()
	colisao.name = "Colisao"
	var forma: BoxShape3D = BoxShape3D.new()
	forma.size = tamanho
	colisao.shape = forma
	parede.add_child(colisao)

	var malha: MeshInstance3D = _criar_malha_box(tamanho, Vector3.ZERO, cor, material_proprio)
	malha.name = "Malha"
	parede.add_child(malha)

	add_child(parede)


func _criar_decor(nome: String, tamanho: Vector3, posicao: Vector3, cor: Color) -> void:
	var decor: MeshInstance3D = _criar_malha_box(tamanho, posicao, cor)
	decor.name = nome
	add_child(decor)


func _criar_malha_box(tamanho: Vector3, posicao: Vector3, cor: Color, material_proprio: StandardMaterial3D = null) -> MeshInstance3D:
	var malha: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = tamanho
	malha.mesh = box
	malha.position = posicao
	malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if material_proprio != null:
		malha.material_override = material_proprio
	else:
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = cor
		material.roughness = 0.95
		material.metallic = 0.0
		malha.material_override = material
	return malha


func _criar_label_placa(nome: String, posicao: Vector3, rotacao_y_graus: float, tamanho_fonte: int = 96, tamanho_pixel: float = 0.0075) -> void:
	var placa: Label3D = Label3D.new()
	placa.name = nome
	placa.text = "MEGASTORE"
	placa.font_size = tamanho_fonte
	placa.pixel_size = tamanho_pixel
	placa.modulate = Color(1.0, 0.90, 0.45)
	placa.outline_size = 8
	placa.outline_modulate = Color(0.02, 0.05, 0.1, 0.9)
	placa.double_sided = false
	placa.position = posicao
	placa.rotation_degrees = Vector3(0.0, rotacao_y_graus, 0.0)
	add_child(placa)


func _criar_jogador() -> CharacterBody3D:
	var jogador: CharacterBody3D = PlayerScript.new()
	jogador.name = "Jogador"
	var save_carregado: bool = bool(_game_manager.get("save_carregado"))
	var loja_aberta: bool = bool(_game_manager.get("loja_aberta"))
	if save_carregado and loja_aberta:
		# Save em andamento: nasce dentro da loja, perto do caixa.
		jogador.position = POSICAO_JOGADOR_INTERIOR
	else:
		# Novo jogo: nasce na calçada oposta, olhando para a porta e a fachada.
		var x_porta: float = (X_PORTA_MIN + X_PORTA_MAX) * 0.5
		jogador.position = Vector3(x_porta, 0.1, CALCADA_OPOSTA_Z_CENTRO)
	# Câmera padrão olha para -Z, ou seja, da calçada oposta em direção à loja.
	jogador.rotation_degrees = Vector3.ZERO
	add_child(jogador)
	return jogador


func _criar_prateleiras() -> void:
	var tem_save: bool = bool(_game_manager.save_carregado)
	var tem_layout: bool = tem_save and bool(_game_manager.tem_layout_moveis_salvo)
	if tem_layout:
		var layout_salvo: Array = _game_manager.layout_prateleiras_salvo as Array
		var quantidade_salva: int = layout_salvo.size()
		if quantidade_salva <= 0:
			quantidade_salva = 1
		for i in range(quantidade_salva):
			var prateleira_salva: PrateleiraScript = PrateleiraScript.new()
			prateleira_salva.name = "Prateleira%d" % (i + 1)
			if layout_salvo.is_empty():
				prateleira_salva.position = POSICOES_PRATELEIRAS[0]
			add_child(prateleira_salva)
		return

	if not tem_save:
		# Novo jogo: começa com apenas 1 estante para o jogador organizar a loja.
		var prateleira_inicial: PrateleiraScript = PrateleiraScript.new()
		prateleira_inicial.name = "Prateleira1"
		prateleira_inicial.position = POSICOES_PRATELEIRAS[0]
		add_child(prateleira_inicial)
		return

	# Saves antigos sem layout de móveis: mantém as 4 prateleiras + expansão.
	for i in range(POSICOES_PRATELEIRAS.size()):
		var prateleira: PrateleiraScript = PrateleiraScript.new()
		prateleira.name = "Prateleira%d" % (i + 1)
		prateleira.position = POSICOES_PRATELEIRAS[i]
		add_child(prateleira)

	var quantidade_expansao: int = clampi(int(_game_manager.prateleiras_compradas_salvas), 0, POSICOES_EXPANSAO_PRATELEIRAS.size())
	for j in range(quantidade_expansao):
		var prateleira_exp: PrateleiraScript = PrateleiraScript.new()
		prateleira_exp.name = "Prateleira%d" % (POSICOES_PRATELEIRAS.size() + j + 1)
		prateleira_exp.position = POSICOES_EXPANSAO_PRATELEIRAS[j]
		prateleira_exp.rotation_degrees = Vector3(0.0, ROTACAO_EXPANSAO_GRAUS, 0.0)
		add_child(prateleira_exp)


func _criar_geladeiras() -> void:
	if not bool(_game_manager.save_carregado):
		return
	var tem_layout: bool = bool(_game_manager.tem_layout_moveis_salvo)
	if tem_layout:
		var layout_geladeiras: Array = _game_manager.layout_geladeiras_salvo as Array
		for i in range(layout_geladeiras.size()):
			var geladeira_salva: PrateleiraScript = PrateleiraScript.new()
			geladeira_salva.tipo_movel = "geladeira"
			geladeira_salva.name = "Geladeira%d" % (i + 1)
			add_child(geladeira_salva)
		return
	var quantidade: int = clampi(int(_game_manager.geladeiras_compradas_salvas), 0, POSICOES_GELADEIRAS.size())
	for i in range(quantidade):
		var geladeira: PrateleiraScript = PrateleiraScript.new()
		geladeira.tipo_movel = "geladeira"
		geladeira.name = "Geladeira%d" % (i + 1)
		geladeira.position = POSICOES_GELADEIRAS[i]
		add_child(geladeira)


func _criar_fardo_inicial(posicoes_zona: Array) -> void:
	if bool(_game_manager.save_carregado):
		return
	if posicoes_zona.is_empty():
		return

	var caixa: CaixaScript = CaixaScript.new()
	caixa.name = "FardoInicial"
	caixa.produto_nome = PRODUTO_FARDO_INICIAL
	caixa.categoria = CatalogoProdutos.obter_categoria(PRODUTO_FARDO_INICIAL)
	caixa.quantidade = UNIDADES_FARDO_INICIAL
	add_child(caixa)
	var posicao_slot: Vector3 = posicoes_zona[0] as Vector3
	caixa.global_position = posicao_slot + Vector3(0.0, ALTURA_FARDO_INICIAL, 0.0)


func _criar_game_manager() -> void:
	_game_manager = GameManagerScript.new()
	_game_manager.name = "GameManager"
	add_child(_game_manager)


## Instancia o Menu Inicial sobre o cenário 3D. Enquanto ele estiver aberto,
## o jogador fica bloqueado e a árvore pausada (relógio e clientes parados).
## Depois de "Novo Jogo", a cena recarrega com um metadado no root para que o
## menu já nasça fechado e o jogador comece direto no estado inicial padrão.
func _criar_menu_inicial() -> void:
	var pular_menu: bool = false
	if get_tree().root.has_meta(MenuInicialScript.META_PULAR_MENU):
		pular_menu = bool(get_tree().root.get_meta(MenuInicialScript.META_PULAR_MENU))
		get_tree().root.remove_meta(MenuInicialScript.META_PULAR_MENU)

	_menu_inicial = MenuInicialScript.new()
	_menu_inicial.name = "MenuInicialUI"
	_menu_inicial.jogador = _jogador
	_menu_inicial.game_manager = _game_manager
	_menu_inicial.abrir_ao_iniciar = not pular_menu
	add_child(_menu_inicial)

	if _jogador != null and is_instance_valid(_jogador):
		_jogador.connect("pausa_solicitada", _menu_inicial.abrir_menu_pausa)

	if not pular_menu:
		if _jogador != null and is_instance_valid(_jogador) and _jogador.has_method("definir_bloqueado"):
			_jogador.call("definir_bloqueado", true)
		get_tree().paused = true


func _criar_gerenciador_audio() -> void:
	_gerenciador_audio = GerenciadorAudioScript.new()
	_gerenciador_audio.name = "GerenciadorAudio"
	add_child(_gerenciador_audio)


func _criar_caixa_registradora() -> void:
	var caixa_registradora = CaixaRegistradoraScript.new()
	caixa_registradora.name = "CaixaRegistradora"
	caixa_registradora.position = POSICAO_CAIXA_REGISTRADORA
	add_child(caixa_registradora)


func _criar_computador() -> void:
	var computador = ComputadorScript.new()
	computador.name = "Computador"
	computador.position = POSICAO_COMPUTADOR
	computador.ponto_entrega = PONTO_ENTREGA_CAIXAS
	computador.posicoes_expansao = POSICOES_EXPANSAO_PRATELEIRAS
	computador.rotacao_expansao_graus = ROTACAO_EXPANSAO_GRAUS
	computador.posicoes_geladeiras = POSICOES_GELADEIRAS
	add_child(computador)


func _criar_caminhao_entrega(posicoes_zona: Array) -> void:
	var computador: Node = get_tree().get_first_node_in_group("computador")
	var caminhao = CaminhaoScript.new()
	caminhao.name = "CaminhaoEntrega"
	caminhao.posicoes_descarga = posicoes_zona
	caminhao.zona_descarga = get_node_or_null("ZonaDescarga") as Node3D
	caminhao.ponto_parada = Vector3(ZONA_DESCARGA_CENTRO.x + 1.9, 0.0, RUA_Z_FAIXA_CAMINHAO)
	caminhao.computador = computador
	add_child(caminhao)
	if computador != null:
		computador.caminhao_entrega = caminhao


func _aplicar_dados_salvos() -> void:
	if not bool(_game_manager.save_carregado):
		return

	var computador = get_tree().get_first_node_in_group("computador")
	if computador != null and computador.has_method("aplicar_dados_salvamento"):
		computador.aplicar_dados_salvamento(
			_game_manager.precos_salvos,
			int(_game_manager.prateleiras_compradas_salvas),
			int(_game_manager.geladeiras_compradas_salvas),
			bool(_game_manager.operador_contratado),
			bool(_game_manager.repositor_contratado)
		)

	_restaurar_layout_grupo("prateleira", _game_manager.layout_prateleiras_salvo as Array)
	_restaurar_layout_grupo("geladeira", _game_manager.layout_geladeiras_salvo as Array)
	var caixa_registradora: Node3D = get_node_or_null("CaixaRegistradora") as Node3D
	if caixa_registradora != null and bool(_game_manager.tem_layout_moveis_salvo):
		var layout_caixa: Dictionary = _game_manager.caixa_registradora_salvo as Dictionary
		if not layout_caixa.is_empty():
			_aplicar_layout_movel(caixa_registradora, layout_caixa)
			if caixa_registradora.has_method("atualizar_pontos_atendimento"):
				caixa_registradora.call("atualizar_pontos_atendimento")

	_restaurar_estoque_grupo("prateleira", _game_manager.estoques_salvos as Array)
	_restaurar_estoque_grupo("geladeira", _game_manager.estoques_geladeiras_salvos as Array)

	var caminhao: Node = get_tree().get_first_node_in_group("caminhao_entrega")
	if caminhao != null and caminhao.has_method("restaurar_fila_proximo_dia"):
		var fila_salva: Array = _game_manager.fila_proximo_dia_salva as Array
		caminhao.restaurar_fila_proximo_dia(fila_salva)


func _restaurar_layout_grupo(grupo: String, layout: Array) -> void:
	if layout.is_empty():
		return
	var moveis: Array = get_tree().get_nodes_in_group(grupo)
	var total: int = mini(moveis.size(), layout.size())
	for i in range(total):
		var movel: Node3D = moveis[i] as Node3D
		var dados_layout: Variant = layout[i]
		if movel != null and typeof(dados_layout) == TYPE_DICTIONARY:
			_aplicar_layout_movel(movel, dados_layout as Dictionary)


func _aplicar_layout_movel(movel: Node3D, dados: Dictionary) -> void:
	if movel == null or dados.is_empty():
		return
	var x: float = float(dados.get("x", movel.position.x))
	var y: float = float(dados.get("y", movel.position.y))
	var z: float = float(dados.get("z", movel.position.z))
	var rot_y: float = float(dados.get("rotation_y", movel.rotation.y))
	movel.position = Vector3(x, y, z)
	movel.rotation = Vector3(0.0, rot_y, 0.0)


## Instancia o Repositor dentro da loja quando ele estiver contratado
## (tanto ao carregar um save quanto logo após a contratação no computador).
func _verificar_repositor_contratado() -> void:
	if _game_manager == null or not is_instance_valid(_game_manager):
		return
	var contratado: bool = false
	var contratado_variant: Variant = _game_manager.get("repositor_contratado")
	if typeof(contratado_variant) == TYPE_BOOL:
		contratado = bool(contratado_variant)
	if contratado and (_repositor == null or not is_instance_valid(_repositor)):
		var repositor: CharacterBody3D = RepositorScript.new()
		repositor.name = "Repositor"
		repositor.position = POSICAO_REPOSITOR
		add_child(repositor)
		_repositor = repositor
	elif not contratado and _repositor != null and is_instance_valid(_repositor):
		_repositor.queue_free()
		_repositor = null


func _restaurar_estoque_grupo(grupo: String, estoques: Array) -> void:
	var moveis: Array = get_tree().get_nodes_in_group(grupo)
	var total_restaurar: int = mini(moveis.size(), estoques.size())
	for i in range(total_restaurar):
		var movel = moveis[i]
		var dados_estoque: Dictionary = estoques[i] as Dictionary
		if movel.has_method("restaurar_estado"):
			movel.restaurar_estado(dados_estoque)


func _criar_timer_clientes() -> void:
	_timer_clientes = Timer.new()
	_timer_clientes.name = "TimerClientes"
	_timer_clientes.wait_time = _obter_intervalo_clientes()
	_timer_clientes.one_shot = false
	_timer_clientes.autostart = false
	add_child(_timer_clientes)
	_timer_clientes.timeout.connect(_spawnar_cliente)
	if bool(_game_manager.expediente_aberto):
		_timer_clientes.start()


## Intervalo entre clientes conforme o dia: 18s no Dia 1, 14s no Dia 2
## e 10s a partir do Dia 3.
func _obter_intervalo_clientes() -> float:
	var dia: int = 1
	if _game_manager != null and is_instance_valid(_game_manager):
		var dia_variant: Variant = _game_manager.get("dia_atual")
		if typeof(dia_variant) == TYPE_INT:
			dia = int(dia_variant)
	if dia <= 1:
		return INTERVALO_CLIENTE_DIA1
	if dia == 2:
		return INTERVALO_CLIENTE_DIA2
	return INTERVALO_CLIENTE_ESTAVEL


func _pode_spawnar_clientes() -> bool:
	if _game_manager == null or not is_instance_valid(_game_manager):
		return false
	var aberta_variant: Variant = _game_manager.get("loja_aberta")
	if typeof(aberta_variant) != TYPE_BOOL or not bool(aberta_variant):
		return false
	var encerrado_variant: Variant = _game_manager.get("expediente_encerrado")
	if typeof(encerrado_variant) == TYPE_BOOL and bool(encerrado_variant):
		return false
	return true


func _spawnar_cliente() -> void:
	if _game_manager == null or not bool(_game_manager.expediente_aberto):
		return
	if not _pode_spawnar_clientes():
		return
	if get_tree().get_nodes_in_group("clientes").size() >= MAX_CLIENTES:
		return

	# Nasce em uma das pontas da calçada e sai pela ponta oposta, como um
	# pedestre que passa pela loja.
	var nasce_esquerda: bool = randf() < 0.5
	var x_entrada: float = EXTREMIDADE_CALCADA_ESQ if nasce_esquerda else EXTREMIDADE_CALCADA_DIR
	var x_saida: float = EXTREMIDADE_CALCADA_DIR if nasce_esquerda else EXTREMIDADE_CALCADA_ESQ
	var cliente: ClienteScript = ClienteScript.new()
	cliente.name = "Cliente"
	cliente.position = Vector3(x_entrada, 0.0, CALCADA_Z_CENTRO)
	cliente.ponto_saida = Vector3(x_saida, 0.0, CALCADA_Z_CENTRO)
	add_child(cliente)


func _criar_interface(jogador) -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "HUD"
	add_child(canvas)

	# Mira: ponto branco centralizado com um contorno escuro para contraste.
	var mira_fundo := ColorRect.new()
	mira_fundo.name = "MiraFundo"
	mira_fundo.color = Color(0.0, 0.0, 0.0, 0.55)
	mira_fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_centralizar_controle(mira_fundo, Vector2(8.0, 8.0))
	canvas.add_child(mira_fundo)

	var mira := ColorRect.new()
	mira.name = "Mira"
	mira.color = Color.WHITE
	mira.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_centralizar_controle(mira, Vector2(4.0, 4.0))
	canvas.add_child(mira)

	# Texto de ação exibido quando o jogador olha para um objeto interagível.
	var prompt := Label.new()
	prompt.name = "PromptAcao"
	prompt.text = ""
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.anchor_left = 0.5
	prompt.anchor_right = 0.5
	prompt.anchor_top = 1.0
	prompt.anchor_bottom = 1.0
	prompt.offset_left = -320.0
	prompt.offset_right = 320.0
	prompt.offset_top = -90.0
	prompt.offset_bottom = -45.0
	prompt.add_theme_font_size_override("font_size", 20)
	prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	prompt.add_theme_constant_override("outline_size", 5)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(prompt)
	_label_prompt = prompt

	# Saldo no canto superior esquerdo.
	var dinheiro_label := Label.new()
	dinheiro_label.name = "Dinheiro"
	dinheiro_label.text = _formatar_dinheiro(float(_game_manager.dinheiro))
	dinheiro_label.position = Vector2(16.0, 8.0)
	dinheiro_label.add_theme_font_size_override("font_size", 26)
	dinheiro_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
	dinheiro_label.add_theme_color_override("font_outline_color", Color.BLACK)
	dinheiro_label.add_theme_constant_override("outline_size", 5)
	dinheiro_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(dinheiro_label)
	_label_dinheiro = dinheiro_label

	# Dia e hora do jogo ao lado do saldo.
	var tempo_label := Label.new()
	tempo_label.name = "Tempo"
	tempo_label.position = Vector2(200.0, 11.0)
	tempo_label.add_theme_font_size_override("font_size", 22)
	tempo_label.add_theme_color_override("font_outline_color", Color.BLACK)
	tempo_label.add_theme_constant_override("outline_size", 5)
	tempo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(tempo_label)
	_label_tempo = tempo_label
	_ao_atualizar_tempo(str(_game_manager.obter_texto_tempo()), not bool(_game_manager.expediente_aberto))

	# Legenda de controles logo abaixo do saldo.
	var ajuda := Label.new()
	ajuda.name = "Ajuda"
	ajuda.text = "WASD: mover  |  Shift: correr  |  E: interagir/cobrar/computador  |  G: soltar caixa  |  [C] Limpar etiqueta  |  [M] Mover móvel | [R] Girar | [E/Clique] Confirmar  |  N: encerrar dia (após 22:00)  |  F8: mutar áudio  |  F9: reiniciar save  |  ESC: menu de pausa"
	ajuda.position = Vector2(16.0, 48.0)
	ajuda.add_theme_font_size_override("font_size", 15)
	ajuda.add_theme_color_override("font_outline_color", Color.BLACK)
	ajuda.add_theme_constant_override("outline_size", 4)
	ajuda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(ajuda)

	jogador.connect("prompt_atualizado", _ao_atualizar_prompt)
	_game_manager.connect("dinheiro_alterado", _ao_alterar_dinheiro)
	_game_manager.connect("tempo_atualizado", _ao_atualizar_tempo)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var tecla_evento: InputEventKey = event as InputEventKey
	if not tecla_evento.pressed or tecla_evento.echo:
		return
	var tecla: int = tecla_evento.keycode
	if tecla == 0:
		tecla = tecla_evento.physical_keycode
	if tecla == KEY_F9:
		_reiniciar_save()
		get_viewport().set_input_as_handled()
		return
	if tecla == KEY_N:
		if not _jogador_esta_bloqueado():
			if _game_manager != null and _game_manager.has_method("solicitar_fechamento_dia"):
				_game_manager.solicitar_fechamento_dia()
			get_viewport().set_input_as_handled()


func _jogador_esta_bloqueado() -> bool:
	if _jogador == null or not is_instance_valid(_jogador):
		return false
	var bloqueado_variant: Variant = _jogador.get("bloqueado")
	if typeof(bloqueado_variant) == TYPE_BOOL:
		return bool(bloqueado_variant)
	return false


func _reiniciar_save() -> void:
	if _game_manager != null and _game_manager.has_method("reiniciar_save"):
		_game_manager.reiniciar_save()
	get_tree().reload_current_scene()


func _ao_solicitar_bloqueio(bloqueado: bool) -> void:
	if bloqueado:
		for computador in get_tree().get_nodes_in_group("computador"):
			if computador.has_method("fechar_sistema"):
				computador.fechar_sistema()
		for caixa in get_tree().get_nodes_in_group("caixa"):
			if caixa.has_method("fechar_atendimento"):
				caixa.fechar_atendimento()

	if _jogador != null and is_instance_valid(_jogador) and _jogador.has_method("definir_bloqueado"):
		_jogador.definir_bloqueado(bloqueado)
	if bloqueado:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _ao_encerrar_expediente() -> void:
	if _timer_clientes != null:
		_timer_clientes.stop()


func _ao_iniciar_dia(_dia: int) -> void:
	if _timer_clientes != null:
		_timer_clientes.wait_time = _obter_intervalo_clientes()
		_timer_clientes.start()
	_spawnar_cliente()


func _centralizar_controle(controle: Control, tamanho: Vector2) -> void:
	controle.anchor_left = 0.5
	controle.anchor_right = 0.5
	controle.anchor_top = 0.5
	controle.anchor_bottom = 0.5
	controle.offset_left = -tamanho.x * 0.5
	controle.offset_right = tamanho.x * 0.5
	controle.offset_top = -tamanho.y * 0.5
	controle.offset_bottom = tamanho.y * 0.5


func _ao_atualizar_prompt(texto: String) -> void:
	if _label_prompt != null:
		_label_prompt.text = texto


func _ao_alterar_dinheiro(novo_valor: float) -> void:
	if _label_dinheiro != null:
		_label_dinheiro.text = _formatar_dinheiro(novo_valor)


func _ao_atualizar_tempo(texto: String, fechado: bool) -> void:
	if _label_tempo == null:
		return
	var encerrado: bool = false
	if _game_manager != null and is_instance_valid(_game_manager):
		var encerrado_variant: Variant = _game_manager.get("expediente_encerrado")
		if typeof(encerrado_variant) == TYPE_BOOL:
			encerrado = bool(encerrado_variant)
	if encerrado:
		_label_tempo.text = "22:00 (Fechado) — Pressione [N] ou use o PC para Encerrar o Dia"
		_label_tempo.add_theme_color_override("font_color", Color(1.0, 0.72, 0.25))
		return
	var aberta: bool = true
	if _game_manager != null and is_instance_valid(_game_manager):
		var aberta_variant: Variant = _game_manager.get("loja_aberta")
		if typeof(aberta_variant) == TYPE_BOOL:
			aberta = bool(aberta_variant)
	if not aberta:
		_label_tempo.text = texto
		_label_tempo.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35))
		return
	_label_tempo.text = texto
	if fechado:
		_label_tempo.add_theme_color_override("font_color", Color(1.0, 0.62, 0.35))
	else:
		_label_tempo.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))


func _formatar_dinheiro(valor: float) -> String:
	return "R$ %.2f" % valor
