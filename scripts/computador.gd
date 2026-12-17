extends StaticBody3D
## Computador de gestão: mesa com monitor que abre uma interface para
## encomendar caixas de produtos e ajustar os preços de venda.

const CaixaEntregaScript = preload("res://scripts/caixa_entrega.gd")
const PrateleiraScript = preload("res://scripts/prateleira.gd")

const CATALOGO = [
	{"nome": "Arroz 5kg", "custo": 45.0, "preco": 15.0},
	{"nome": "Feijão 1kg", "custo": 24.0, "preco": 8.0},
	{"nome": "Café 500g", "custo": 36.0, "preco": 12.0},
]
const UNIDADES_POR_CAIXA = 6
const PASSO_PRECO = 1.0
const PRECO_MINIMO = 1.0
const PRECO_MAXIMO = 999.0
const PRECO_PADRAO_FALLBACK = 15.0
const SLOTS_ENTREGA = 16
const COLUNAS_ENTREGA = 4
const ESPACO_ENTREGA = 0.55
const QTD_MINIMA_CAIXAS = 1
const QTD_MAXIMA_CAIXAS = 10
const CUSTO_PRATELEIRA = 80.0
const MAX_PRATELEIRAS = 8

const TAMANHO_MESA = Vector3(1.6, 0.8, 0.8)
const ALTURA_MESA = 0.8
const TAMANHO_MONITOR = Vector3(0.7, 0.45, 0.08)
const TAMANHO_TELA = Vector3(0.62, 0.36, 0.02)
const TAMANHO_BASE_MONITOR = Vector3(0.34, 0.04, 0.22)
const TAMANHO_SUPORTE_MONITOR = Vector3(0.08, 0.22, 0.08)
const TAMANHO_TECLADO = Vector3(0.55, 0.04, 0.2)

## Onde as caixas compradas aparecem (definido pelo mundo).
@export var ponto_entrega: Vector3 = Vector3(8.3, 0.4, 6.0)
## Posições dos novos corredores onde as prateleiras compradas são instaladas.
@export var posicoes_expansao: Array = []
## Rotação (em graus no eixo Y) das prateleiras da expansão.
@export var rotacao_expansao_graus: float = 90.0

var _aberto: bool = false
var _jogador = null
var _game_manager = null
var _precos: Dictionary = {}
var _labels_preco: Dictionary = {}
var _quantidades_pedido: Dictionary = {}
var _labels_quantidade: Dictionary = {}
var _labels_total_pedido: Dictionary = {}
var _botoes_menos_qtd: Dictionary = {}
var _botoes_mais_qtd: Dictionary = {}
var _entregas_realizadas: int = 0
var _prateleiras_compradas: int = 0

var _canvas: CanvasLayer
var _ui: Control
var _label_saldo: Label
var _label_status: Label
var _label_moveis: Label
var _botao_prateleira: Button


func _ready() -> void:
	add_to_group("computador")
	for produto in CATALOGO:
		var nome_produto: String = str(produto["nome"])
		_precos[nome_produto] = float(produto["preco"])
		_quantidades_pedido[nome_produto] = QTD_MINIMA_CAIXAS
	_garantir_estrutura()
	_garantir_colisao()
	_montar_interface()
	_atualizar_precos_ui()
	_atualizar_moveis_ui()


func _garantir_estrutura() -> void:
	if get_node_or_null("Mesa") == null:
		_criar_bloco("Mesa", TAMANHO_MESA, Vector3(0.0, ALTURA_MESA * 0.5, 0.0), Color(0.30, 0.33, 0.40))
	if get_node_or_null("BaseMonitor") == null:
		_criar_bloco("BaseMonitor", TAMANHO_BASE_MONITOR, Vector3(0.0, ALTURA_MESA + 0.02, -0.08), Color(0.10, 0.11, 0.13))
	if get_node_or_null("SuporteMonitor") == null:
		_criar_bloco("SuporteMonitor", TAMANHO_SUPORTE_MONITOR, Vector3(0.0, ALTURA_MESA + 0.05 + TAMANHO_SUPORTE_MONITOR.y * 0.5, -0.08), Color(0.10, 0.11, 0.13))
	if get_node_or_null("Monitor") == null:
		_criar_bloco("Monitor", TAMANHO_MONITOR, Vector3(0.0, ALTURA_MESA + 0.22 + TAMANHO_MONITOR.y * 0.5, -0.02), Color(0.07, 0.08, 0.10))
	if get_node_or_null("Tela") == null:
		_criar_bloco("Tela", TAMANHO_TELA, Vector3(0.0, ALTURA_MESA + 0.22 + TAMANHO_MONITOR.y * 0.5, 0.03), Color(0.35, 0.80, 0.95))
	if get_node_or_null("Teclado") == null:
		_criar_bloco("Teclado", TAMANHO_TECLADO, Vector3(0.0, ALTURA_MESA + 0.02, 0.24), Color(0.15, 0.16, 0.19))


func _criar_bloco(nome: String, tamanho: Vector3, posicao: Vector3, cor: Color) -> void:
	var bloco: MeshInstance3D = MeshInstance3D.new()
	bloco.name = nome
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = tamanho
	bloco.mesh = mesh
	bloco.position = posicao
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = cor
	material.roughness = 0.85
	bloco.material_override = material
	add_child(bloco)


func _garantir_colisao() -> void:
	if get_node_or_null("ColisaoMesa") == null:
		var colisao_mesa: CollisionShape3D = CollisionShape3D.new()
		colisao_mesa.name = "ColisaoMesa"
		var forma_mesa: BoxShape3D = BoxShape3D.new()
		forma_mesa.size = TAMANHO_MESA
		colisao_mesa.shape = forma_mesa
		colisao_mesa.position = Vector3(0.0, ALTURA_MESA * 0.5, 0.0)
		add_child(colisao_mesa)

	if get_node_or_null("ColisaoMonitor") == null:
		var colisao_monitor: CollisionShape3D = CollisionShape3D.new()
		colisao_monitor.name = "ColisaoMonitor"
		var forma_monitor: BoxShape3D = BoxShape3D.new()
		forma_monitor.size = Vector3(0.8, 0.6, 0.3)
		colisao_monitor.shape = forma_monitor
		colisao_monitor.position = Vector3(0.0, ALTURA_MESA + 0.42, 0.0)
		add_child(colisao_monitor)


func _montar_interface() -> void:
	_canvas = CanvasLayer.new()
	_canvas.name = "InterfaceComputador"
	_canvas.layer = 10
	_canvas.visible = false
	add_child(_canvas)

	_ui = Control.new()
	_ui.name = "Painel"
	_ui.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.add_child(_ui)
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var fundo: ColorRect = ColorRect.new()
	fundo.name = "Fundo"
	fundo.color = Color(0.0, 0.0, 0.0, 0.55)
	fundo.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui.add_child(fundo)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centro: CenterContainer = CenterContainer.new()
	centro.name = "Centro"
	_ui.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var painel: PanelContainer = PanelContainer.new()
	painel.name = "Janela"
	var estilo: StyleBoxFlat = StyleBoxFlat.new()
	estilo.bg_color = Color(0.11, 0.13, 0.17, 0.97)
	estilo.border_color = Color(0.35, 0.55, 0.75)
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(10)
	estilo.set_content_margin_all(24)
	painel.add_theme_stylebox_override("panel", estilo)
	centro.add_child(painel)

	var coluna: VBoxContainer = VBoxContainer.new()
	coluna.name = "Conteudo"
	coluna.custom_minimum_size = Vector2(820.0, 0.0)
	coluna.add_theme_constant_override("separation", 12)
	painel.add_child(coluna)

	var titulo: Label = _criar_rotulo("Sistema Megastore - Atacado & Preços", 28, Color(1.0, 0.88, 0.35))
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(titulo)

	_label_saldo = _criar_rotulo("Saldo: R$ 0.00", 19, Color(0.68, 0.95, 0.70))
	_label_saldo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(_label_saldo)

	coluna.add_child(HSeparator.new())

	for produto in CATALOGO:
		coluna.add_child(_criar_linha_produto(produto))

	coluna.add_child(HSeparator.new())
	coluna.add_child(_criar_secao_expansao())
	coluna.add_child(HSeparator.new())

	_label_status = _criar_rotulo("", 16, Color(0.88, 0.92, 1.0))
	_label_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coluna.add_child(_label_status)

	var botao_fechar: Button = Button.new()
	botao_fechar.name = "BotaoFechar"
	botao_fechar.text = "Fechar [ESC]"
	botao_fechar.custom_minimum_size = Vector2(200.0, 44.0)
	botao_fechar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	botao_fechar.pressed.connect(fechar_sistema)
	coluna.add_child(botao_fechar)


func _criar_rotulo(texto: String, tamanho_fonte: int, cor: Color) -> Label:
	var label: Label = Label.new()
	label.text = texto
	label.add_theme_font_size_override("font_size", tamanho_fonte)
	label.add_theme_color_override("font_color", cor)
	return label


func _criar_linha_produto(produto: Dictionary) -> VBoxContainer:
	var nome: String = str(produto["nome"])
	var custo: float = float(produto["custo"])
	var preco_sugerido: float = float(produto["preco"])

	var bloco: VBoxContainer = VBoxContainer.new()
	bloco.name = "Linha_" + nome
	bloco.add_theme_constant_override("separation", 6)

	# Linha superior: nome/preço da caixa e ajuste do preço de venda.
	var linha_topo: HBoxContainer = HBoxContainer.new()
	linha_topo.name = "Produto_" + nome
	linha_topo.add_theme_constant_override("separation", 10)
	bloco.add_child(linha_topo)

	var textos: VBoxContainer = VBoxContainer.new()
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha_topo.add_child(textos)

	var titulo_produto: String = "%s (%d un.) - Caixa: R$ %.2f" % [nome, UNIDADES_POR_CAIXA, custo]
	textos.add_child(_criar_rotulo(titulo_produto, 21, Color(1.0, 1.0, 1.0)))
	var detalhes: String = "Preço de venda sugerido: R$ %.2f" % preco_sugerido
	textos.add_child(_criar_rotulo(detalhes, 14, Color(0.75, 0.80, 0.88)))

	var botao_menos: Button = Button.new()
	botao_menos.text = "-"
	botao_menos.custom_minimum_size = Vector2(42.0, 42.0)
	botao_menos.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	botao_menos.pressed.connect(_alterar_preco.bind(nome, -PASSO_PRECO))
	linha_topo.add_child(botao_menos)

	var label_preco: Label = _criar_rotulo("R$ 0.00", 18, Color(1.0, 0.88, 0.35))
	label_preco.custom_minimum_size = Vector2(96.0, 0.0)
	label_preco.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_preco.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	linha_topo.add_child(label_preco)
	_labels_preco[nome] = label_preco

	var botao_mais: Button = Button.new()
	botao_mais.text = "+"
	botao_mais.custom_minimum_size = Vector2(42.0, 42.0)
	botao_mais.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	botao_mais.pressed.connect(_alterar_preco.bind(nome, PASSO_PRECO))
	linha_topo.add_child(botao_mais)

	# Linha inferior: seletor de quantidade de caixas e total do pedido.
	var linha_pedido: HBoxContainer = HBoxContainer.new()
	linha_pedido.name = "Pedido_" + nome
	linha_pedido.add_theme_constant_override("separation", 8)
	bloco.add_child(linha_pedido)

	linha_pedido.add_child(_criar_rotulo("Caixas:", 16, Color(0.85, 0.90, 1.0)))

	var botao_qtd_menos: Button = Button.new()
	botao_qtd_menos.name = "BotaoMenosQtd_" + nome
	botao_qtd_menos.text = "-"
	botao_qtd_menos.custom_minimum_size = Vector2(38.0, 38.0)
	botao_qtd_menos.pressed.connect(_alterar_quantidade_pedido.bind(nome, -1))
	linha_pedido.add_child(botao_qtd_menos)
	_botoes_menos_qtd[nome] = botao_qtd_menos

	var label_qtd: Label = _criar_rotulo("1", 19, Color(1.0, 0.88, 0.35))
	label_qtd.name = "LabelQtd_" + nome
	label_qtd.custom_minimum_size = Vector2(34.0, 0.0)
	label_qtd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_qtd.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	linha_pedido.add_child(label_qtd)
	_labels_quantidade[nome] = label_qtd

	var botao_qtd_mais: Button = Button.new()
	botao_qtd_mais.name = "BotaoMaisQtd_" + nome
	botao_qtd_mais.text = "+"
	botao_qtd_mais.custom_minimum_size = Vector2(38.0, 38.0)
	botao_qtd_mais.pressed.connect(_alterar_quantidade_pedido.bind(nome, 1))
	linha_pedido.add_child(botao_qtd_mais)
	_botoes_mais_qtd[nome] = botao_qtd_mais

	var label_total_pedido: Label = _criar_rotulo("", 17, Color(0.68, 0.95, 0.70))
	label_total_pedido.name = "LabelTotal_" + nome
	label_total_pedido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_total_pedido.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_total_pedido.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	linha_pedido.add_child(label_total_pedido)
	_labels_total_pedido[nome] = label_total_pedido

	var botao_comprar: Button = Button.new()
	botao_comprar.name = "BotaoComprar_" + nome
	botao_comprar.text = "Comprar Pedido"
	botao_comprar.custom_minimum_size = Vector2(180.0, 40.0)
	botao_comprar.pressed.connect(_comprar_pedido.bind(nome, custo))
	linha_pedido.add_child(botao_comprar)

	_atualizar_linha_pedido(nome)
	return bloco


func _criar_secao_expansao() -> VBoxContainer:
	var secao: VBoxContainer = VBoxContainer.new()
	secao.name = "SecaoMoveis"
	secao.add_theme_constant_override("separation", 6)

	secao.add_child(_criar_rotulo("Móveis / Expansão", 22, Color(1.0, 0.88, 0.35)))

	var linha: HBoxContainer = HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	secao.add_child(linha)

	_label_moveis = _criar_rotulo("Nova Prateleira — R$ %.2f\nPrateleiras na loja: 0/%d" % [CUSTO_PRATELEIRA, MAX_PRATELEIRAS], 16, Color(0.88, 0.92, 1.0))
	_label_moveis.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label_moveis.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(_label_moveis)

	_botao_prateleira = Button.new()
	_botao_prateleira.text = "Comprar Nova Prateleira"
	_botao_prateleira.custom_minimum_size = Vector2(220.0, 42.0)
	_botao_prateleira.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_botao_prateleira.pressed.connect(_comprar_prateleira)
	linha.add_child(_botao_prateleira)

	return secao


func _unhandled_input(event: InputEvent) -> void:
	if not _aberto:
		return
	if not (event is InputEventKey):
		return
	var tecla_evento: InputEventKey = event as InputEventKey
	if not tecla_evento.pressed or tecla_evento.echo:
		return
	var tecla: int = tecla_evento.keycode
	if tecla == 0:
		tecla = tecla_evento.physical_keycode
	if tecla == KEY_ESCAPE or event.is_action_pressed("ui_cancel"):
		fechar_sistema()
		get_viewport().set_input_as_handled()


## Abre a interface, libera o mouse e bloqueia movimento/câmera do jogador.
func abrir_sistema(player_ref: Node) -> void:
	if _aberto:
		return
	_jogador = player_ref
	_aberto = true
	if _jogador != null and is_instance_valid(_jogador) and _jogador.has_method("definir_bloqueado"):
		_jogador.definir_bloqueado(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_atualizar_saldo()
	_atualizar_precos_ui()
	_atualizar_moveis_ui()
	_definir_status("Encomende caixas, ajuste preços ou compre uma nova prateleira.")
	if _canvas != null:
		_canvas.visible = true


func fechar_sistema() -> void:
	if not _aberto:
		return
	_aberto = false
	if _canvas != null:
		_canvas.visible = false
	if _jogador != null and is_instance_valid(_jogador) and _jogador.has_method("definir_bloqueado"):
		_jogador.definir_bloqueado(false)
	_jogador = null
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Preço de venda atual do produto (usado pelas prateleiras ao receber estoque).
func obter_preco(nome: String) -> float:
	if _precos.has(nome):
		return float(_precos[nome])
	for produto in CATALOGO:
		if str(produto["nome"]) == nome:
			return float(produto["preco"])
	return PRECO_PADRAO_FALLBACK


## Cópia dos preços atuais para o salvamento local.
func obter_precos_para_save() -> Dictionary:
	return _precos.duplicate(true)


func obter_prateleiras_compradas() -> int:
	return _prateleiras_compradas


## Restaura preços e quantidade de prateleiras compradas a partir do save.
func aplicar_dados_salvamento(precos: Dictionary, prateleiras_compradas: int) -> void:
	for chave in precos.keys():
		var nome: String = str(chave)
		if _precos.has(nome):
			_precos[nome] = clampf(float(precos[chave]), PRECO_MINIMO, PRECO_MAXIMO)
	_prateleiras_compradas = clampi(prateleiras_compradas, 0, posicoes_expansao.size())
	_atualizar_precos_ui()
	_atualizar_moveis_ui()


func _obter_quantidade_pedido(nome: String) -> int:
	if _quantidades_pedido.has(nome):
		return clampi(int(_quantidades_pedido[nome]), QTD_MINIMA_CAIXAS, QTD_MAXIMA_CAIXAS)
	return QTD_MINIMA_CAIXAS


func _definir_quantidade_pedido(nome: String, quantidade: int) -> void:
	_quantidades_pedido[nome] = clampi(quantidade, QTD_MINIMA_CAIXAS, QTD_MAXIMA_CAIXAS)
	_atualizar_linha_pedido(nome)


func _alterar_quantidade_pedido(nome: String, delta: int) -> void:
	_definir_quantidade_pedido(nome, _obter_quantidade_pedido(nome) + delta)


func _custo_caixa_do_produto(nome: String) -> float:
	for produto in CATALOGO:
		if str(produto["nome"]) == nome:
			return float(produto["custo"])
	return 0.0


func _atualizar_linha_pedido(nome: String) -> void:
	var quantidade: int = _obter_quantidade_pedido(nome)
	var total: float = float(quantidade) * _custo_caixa_do_produto(nome)

	if _labels_quantidade.has(nome):
		var label_qtd: Label = _labels_quantidade[nome] as Label
		if label_qtd != null:
			label_qtd.text = str(quantidade)
	if _labels_total_pedido.has(nome):
		var label_total: Label = _labels_total_pedido[nome] as Label
		if label_total != null:
			var sufixo: String = "caixas" if quantidade > 1 else "caixa"
			label_total.text = "%d %s = R$ %.2f" % [quantidade, sufixo, total]
	if _botoes_menos_qtd.has(nome):
		var botao_menos: Button = _botoes_menos_qtd[nome] as Button
		if botao_menos != null:
			botao_menos.disabled = quantidade <= QTD_MINIMA_CAIXAS
	if _botoes_mais_qtd.has(nome):
		var botao_mais: Button = _botoes_mais_qtd[nome] as Button
		if botao_mais != null:
			botao_mais.disabled = quantidade >= QTD_MAXIMA_CAIXAS


func _comprar_pedido(nome: String, custo_caixa: float) -> void:
	var gm = _obter_game_manager()
	if gm == null:
		_definir_status("Sistema de economia indisponível.")
		return

	var quantidade: int = _obter_quantidade_pedido(nome)
	var total_pedido: float = custo_caixa * float(quantidade)
	var saldo: float = float(gm.dinheiro)
	if saldo + 0.001 < total_pedido:
		_definir_status("Saldo insuficiente para comprar %d caixa(s) de %s (faltam R$ %.2f)." % [quantidade, nome, total_pedido - saldo])
		return

	gm.adicionar_dinheiro(-total_pedido)
	for _i in range(quantidade):
		_spawnar_caixa(nome)
	_definir_quantidade_pedido(nome, 1)
	_atualizar_saldo()
	_definir_status("Pedido entregue: %d caixa(s) de %s na área de entrega externa (%d unidades)." % [quantidade, nome, quantidade * UNIDADES_POR_CAIXA])


func _spawnar_caixa(nome: String) -> void:
	var pai: Node = get_parent()
	if pai == null:
		pai = get_tree().current_scene
	if pai == null:
		return

	var caixa = CaixaEntregaScript.new()
	caixa.name = "CaixaComprada"
	caixa.produto_nome = nome
	caixa.quantidade = UNIDADES_POR_CAIXA

	# Grade de 4x4 (até 16 caixas) crescendo para dentro da loja, sem sobrepor.
	var slot: int = _entregas_realizadas % SLOTS_ENTREGA
	_entregas_realizadas += 1
	var coluna_slot: int = slot % COLUNAS_ENTREGA
	var linha_slot: int = int(floor(float(slot) / float(COLUNAS_ENTREGA)))
	var deslocamento: Vector3 = Vector3(
		-ESPACO_ENTREGA * float(coluna_slot),
		0.0,
		ESPACO_ENTREGA * float(linha_slot)
	)
	caixa.position = ponto_entrega + deslocamento
	pai.add_child(caixa)


func _comprar_prateleira() -> void:
	var gm = _obter_game_manager()
	if gm == null:
		_definir_status("Sistema de economia indisponível.")
		return

	var total_prateleiras: int = get_tree().get_nodes_in_group("prateleira").size()
	if total_prateleiras >= MAX_PRATELEIRAS or _prateleiras_compradas >= posicoes_expansao.size():
		_definir_status("Limite de %d prateleiras na loja atingido." % MAX_PRATELEIRAS)
		_atualizar_moveis_ui()
		return

	var pai: Node = get_parent()
	if pai == null:
		pai = get_tree().current_scene
	if pai == null:
		_definir_status("Não foi possível instalar a prateleira agora.")
		return

	var saldo: float = float(gm.dinheiro)
	if saldo + 0.001 < CUSTO_PRATELEIRA:
		_definir_status("Saldo insuficiente para comprar uma Nova Prateleira (faltam R$ %.2f)." % (CUSTO_PRATELEIRA - saldo))
		return

	gm.adicionar_dinheiro(-CUSTO_PRATELEIRA)

	var prateleira = PrateleiraScript.new()
	prateleira.name = "Prateleira%d" % (total_prateleiras + 1)
	var posicao_slot: Vector3 = posicoes_expansao[_prateleiras_compradas]
	prateleira.position = Vector3(posicao_slot.x, posicao_slot.y, posicao_slot.z)
	prateleira.rotation_degrees = Vector3(0.0, rotacao_expansao_graus, 0.0)
	_prateleiras_compradas += 1
	pai.add_child(prateleira)

	_atualizar_saldo()
	_atualizar_moveis_ui()
	_definir_status("Nova prateleira instalada no corredor de expansão (%d/%d na loja)." % [total_prateleiras + 1, MAX_PRATELEIRAS])


func _atualizar_moveis_ui() -> void:
	if _label_moveis == null:
		return
	var total: int = 0
	if is_inside_tree():
		total = get_tree().get_nodes_in_group("prateleira").size()
	_label_moveis.text = "Nova Prateleira — R$ %.2f\nPrateleiras na loja: %d/%d" % [CUSTO_PRATELEIRA, total, MAX_PRATELEIRAS]
	if _botao_prateleira != null:
		_botao_prateleira.disabled = total >= MAX_PRATELEIRAS


func _alterar_preco(nome: String, delta: float) -> void:
	var preco_atual: float = obter_preco(nome)
	var novo_preco: float = clampf(preco_atual + delta, PRECO_MINIMO, PRECO_MAXIMO)
	if is_equal_approx(novo_preco, preco_atual):
		_definir_status("Preço de %s já está no limite (R$ %.2f)." % [nome, novo_preco])
		return

	_precos[nome] = novo_preco
	for prateleira in get_tree().get_nodes_in_group("prateleira"):
		if str(prateleira.produto_aceito) == nome and prateleira.has_method("definir_preco"):
			prateleira.definir_preco(novo_preco)

	_atualizar_precos_ui()
	_definir_status("Preço de %s ajustado para R$ %.2f." % [nome, novo_preco])


func _atualizar_precos_ui() -> void:
	for nome in _labels_preco.keys():
		var label: Label = _labels_preco[nome] as Label
		if label != null:
			label.text = "R$ %.2f" % obter_preco(str(nome))


func _atualizar_saldo() -> void:
	if _label_saldo == null:
		return
	var gm = _obter_game_manager()
	var saldo: float = 0.0
	if gm != null:
		saldo = float(gm.dinheiro)
	_label_saldo.text = "Saldo: R$ %.2f" % saldo


func _definir_status(texto: String) -> void:
	if _label_status != null:
		_label_status.text = texto


func _obter_game_manager():
	if _game_manager != null and is_instance_valid(_game_manager):
		return _game_manager
	_game_manager = get_tree().get_first_node_in_group("game_manager")
	return _game_manager
