extends StaticBody3D
## Computador de gestão: mesa com monitor que abre uma interface para
## encomendar caixas de produtos e ajustar os preços de venda.

const CaixaEntregaScript = preload("res://scripts/caixa_entrega.gd")
const PrateleiraScript = preload("res://scripts/prateleira.gd")

## Tabela oficial de atacado: custo do fardo, unidades por fardo e preço de
## mercado (referência para o impacto nas vendas).
const CATALOGO: Array[Dictionary] = [
	{
		"nome": "Arroz 1kg",
		"custo": 100.0,
		"preco": 12.0,
		"mercado": 12.0,
		"unidades": 30,
		"categoria": "secos",
	},
	{
		"nome": "Feijão 1kg",
		"custo": 48.0,
		"preco": 16.0,
		"mercado": 16.0,
		"unidades": 10,
		"categoria": "secos",
	},
	{
		"nome": "Café 500g",
		"custo": 520.0,
		"preco": 75.0,
		"mercado": 75.0,
		"unidades": 20,
		"categoria": "secos",
	},
	{
		"nome": "Óleo 900ml",
		"custo": 182.0,
		"preco": 28.0,
		"mercado": 28.0,
		"unidades": 20,
		"categoria": "secos",
	},
	{
		"nome": "Leite 1L",
		"custo": 85.0,
		"preco": 22.0,
		"mercado": 22.0,
		"unidades": 12,
		"categoria": "frios",
	},
	{
		"nome": "Refrigerante 2L",
		"custo": 42.0,
		"preco": 22.0,
		"mercado": 22.0,
		"unidades": 6,
		"categoria": "frios",
	},
]
const UNIDADES_POR_CAIXA: int = 6
const PASSO_PRECO: float = 0.25
const PRECO_MINIMO: float = 1.0
const PRECO_MAXIMO: float = 999.0
const PRECO_PADRAO_FALLBACK: float = 15.0
## Impacto nas vendas: cada 2% de desconto vira +1% (até +50%).
## Acima do mercado: até +15% gera impacto proporcional; acima de +20% zera as vendas.
const IMPACTO_MINIMO: int = -100
const IMPACTO_MAXIMO: int = 50
const LIMITE_EXCESSO_MERCADO: float = 20.0
const FAIXA_EXCESSO_PROPORCIONAL: float = 15.0
const COR_LUCRO_POSITIVO: Color = Color(0.42, 0.95, 0.50)
const COR_LUCRO_NEGATIVO: Color = Color(1.0, 0.38, 0.38)
const COR_IMPACTO_POSITIVO: Color = Color(0.42, 0.95, 0.50)
const COR_IMPACTO_NEUTRO: Color = Color(1.0, 1.0, 1.0)
const COR_IMPACTO_NEGATIVO: Color = Color(1.0, 0.82, 0.25)
const COR_IMPACTO_PROIBITIVO: Color = Color(1.0, 0.38, 0.38)
const PRODUTO_ARROZ_ANTIGO: String = "Arroz 5kg"
const PRODUTO_ARROZ_NOVO: String = "Arroz 1kg"
const SLOTS_ENTREGA = 16
const COLUNAS_ENTREGA = 4
const ESPACO_ENTREGA = 0.55
const QTD_MINIMA_CAIXAS = 1
const QTD_MAXIMA_CAIXAS = 10
const CUSTO_PRATELEIRA = 80.0
const MAX_PRATELEIRAS = 8
const CUSTO_GELADEIRA = 150.0
const MAX_GELADEIRAS = 3
const CUSTO_OPERADOR: float = 600.0
const CUSTO_FIXO_OPERADOR: float = 60.0
const DIA_MINIMO_OPERADOR: int = 3
const CUSTO_REPOSITOR: float = 450.0
const CUSTO_FIXO_REPOSITOR: float = 50.0
const DIA_MINIMO_REPOSITOR: int = 2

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
## Posições onde as geladeiras de bebidas compradas são instaladas.
@export var posicoes_geladeiras: Array = []

var _aberto: bool = false
var _jogador = null
var _game_manager = null
var _precos: Dictionary = {}
var _labels_preco: Dictionary = {}
var _labels_custo_mercado: Dictionary = {}
var _labels_lucro: Dictionary = {}
var _labels_impacto: Dictionary = {}
var _quantidades_pedido: Dictionary = {}
var _labels_quantidade: Dictionary = {}
var _labels_total_pedido: Dictionary = {}
var _botoes_menos_qtd: Dictionary = {}
var _botoes_mais_qtd: Dictionary = {}
var _entregas_realizadas: int = 0
var _prateleiras_compradas: int = 0
var _geladeiras_compradas: int = 0
var _operador_contratado: bool = false
var _repositor_contratado: bool = false
## Gerenciador do caminhão de entregas (definido pelo mundo; fallback por grupo).
var caminhao_entrega: Node = null

var _canvas: CanvasLayer
var _ui: Control
var _label_saldo: Label
var _label_status: Label
var _label_moveis: Label
var _botao_prateleira: Button
var _label_geladeiras: Label
var _botao_geladeira: Button
var _label_operador: Label
var _botao_operador: Button
var _label_repositor: Label
var _botao_repositor: Button
var _botao_encerrar_dia: Button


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
	_atualizar_funcionarios_ui()
	_atualizar_botao_encerrar_dia()


func _process(_delta: float) -> void:
	if not _aberto:
		return
	_atualizar_botao_encerrar_dia()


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
	estilo.set_content_margin_all(16)
	painel.add_theme_stylebox_override("panel", estilo)
	centro.add_child(painel)

	var coluna: VBoxContainer = VBoxContainer.new()
	coluna.name = "Conteudo"
	coluna.custom_minimum_size = Vector2(820.0, 0.0)
	coluna.add_theme_constant_override("separation", 8)
	painel.add_child(coluna)

	var titulo: Label = _criar_rotulo("Sistema Megastore - Atacado & Preços", 28, Color(1.0, 0.88, 0.35))
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(titulo)

	_label_saldo = _criar_rotulo("Saldo: R$ 0.00", 19, Color(0.68, 0.95, 0.70))
	_label_saldo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(_label_saldo)

	coluna.add_child(HSeparator.new())

	# Lista rolável de produtos para caber na tela sem sobrecarregar o layout.
	var rolagem: ScrollContainer = ScrollContainer.new()
	rolagem.name = "ListaProdutos"
	rolagem.custom_minimum_size = Vector2(820.0, 230.0)
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	coluna.add_child(rolagem)

	var lista_produtos: VBoxContainer = VBoxContainer.new()
	lista_produtos.name = "Produtos"
	lista_produtos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista_produtos.add_theme_constant_override("separation", 10)
	rolagem.add_child(lista_produtos)
	for produto in CATALOGO:
		lista_produtos.add_child(_criar_linha_produto(produto))

	coluna.add_child(HSeparator.new())
	coluna.add_child(_criar_secao_expansao())
	coluna.add_child(HSeparator.new())
	coluna.add_child(_criar_secao_funcionarios())
	coluna.add_child(HSeparator.new())

	_label_status = _criar_rotulo("", 16, Color(0.88, 0.92, 1.0))
	_label_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coluna.add_child(_label_status)

	var linha_botoes: HBoxContainer = HBoxContainer.new()
	linha_botoes.name = "LinhaBotoes"
	linha_botoes.alignment = BoxContainer.ALIGNMENT_CENTER
	linha_botoes.add_theme_constant_override("separation", 12)
	coluna.add_child(linha_botoes)

	_botao_encerrar_dia = Button.new()
	_botao_encerrar_dia.name = "BotaoEncerrarDia"
	_botao_encerrar_dia.text = "Encerrar o Dia (Ir para Amanhã)"
	_botao_encerrar_dia.custom_minimum_size = Vector2(340.0, 44.0)
	_botao_encerrar_dia.disabled = true
	_botao_encerrar_dia.pressed.connect(_solicitar_encerramento_dia)
	linha_botoes.add_child(_botao_encerrar_dia)

	var botao_fechar: Button = Button.new()
	botao_fechar.name = "BotaoFechar"
	botao_fechar.text = "Fechar [ESC]"
	botao_fechar.custom_minimum_size = Vector2(200.0, 44.0)
	botao_fechar.pressed.connect(fechar_sistema)
	linha_botoes.add_child(botao_fechar)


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
	var preco_mercado: float = float(produto.get("mercado", preco_sugerido))
	var unidades_embalagem: int = int(produto.get("unidades", UNIDADES_POR_CAIXA))
	var custo_unitario: float = custo / float(maxi(unidades_embalagem, 1))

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

	var categoria: String = str(produto.get("categoria", "secos"))
	var titulo_produto: String = "%s (%d un.) - Fardo: R$ %.2f" % [nome, unidades_embalagem, custo]
	textos.add_child(_criar_rotulo(titulo_produto, 21, Color(1.0, 1.0, 1.0)))

	var label_custo_mercado: Label = _criar_rotulo(
		"Categoria: %s | Custo un.: R$ %.2f | Mercado: R$ %.2f" % [categoria, custo_unitario, preco_mercado],
		14,
		Color(0.75, 0.80, 0.88)
	)
	textos.add_child(label_custo_mercado)
	_labels_custo_mercado[nome] = label_custo_mercado

	var linha_metricas: HBoxContainer = HBoxContainer.new()
	linha_metricas.name = "Metricas_" + nome
	linha_metricas.add_theme_constant_override("separation", 18)
	textos.add_child(linha_metricas)

	var label_lucro: Label = _criar_rotulo("Lucro un.: R$ 0.00", 15, COR_LUCRO_POSITIVO)
	linha_metricas.add_child(label_lucro)
	_labels_lucro[nome] = label_lucro

	var label_impacto: Label = _criar_rotulo("Impacto nas vendas: 0%", 15, COR_IMPACTO_NEUTRO)
	linha_metricas.add_child(label_impacto)
	_labels_impacto[nome] = label_impacto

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

	var rotulo_quantidade: String = "Fardos:"
	linha_pedido.add_child(_criar_rotulo(rotulo_quantidade, 16, Color(0.85, 0.90, 1.0)))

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

	var linha_geladeira: HBoxContainer = HBoxContainer.new()
	linha_geladeira.add_theme_constant_override("separation", 10)
	secao.add_child(linha_geladeira)

	_label_geladeiras = _criar_rotulo("Geladeira de Bebidas — R$ %.2f\nGeladeiras na loja: 0/%d" % [CUSTO_GELADEIRA, MAX_GELADEIRAS], 16, Color(0.88, 0.92, 1.0))
	_label_geladeiras.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label_geladeiras.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha_geladeira.add_child(_label_geladeiras)

	_botao_geladeira = Button.new()
	_botao_geladeira.text = "Comprar Geladeira"
	_botao_geladeira.custom_minimum_size = Vector2(220.0, 42.0)
	_botao_geladeira.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_botao_geladeira.pressed.connect(_comprar_geladeira)
	linha_geladeira.add_child(_botao_geladeira)

	return secao


func _criar_secao_funcionarios() -> VBoxContainer:
	var secao: VBoxContainer = VBoxContainer.new()
	secao.name = "SecaoFuncionarios"
	secao.add_theme_constant_override("separation", 6)

	secao.add_child(_criar_rotulo("Funcionários", 22, Color(1.0, 0.88, 0.35)))

	var linha_repositor: HBoxContainer = HBoxContainer.new()
	linha_repositor.name = "LinhaRepositor"
	linha_repositor.add_theme_constant_override("separation", 10)
	secao.add_child(linha_repositor)

	_label_repositor = _criar_rotulo("", 16, Color(0.88, 0.92, 1.0))
	_label_repositor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label_repositor.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha_repositor.add_child(_label_repositor)

	_botao_repositor = Button.new()
	_botao_repositor.name = "BotaoContratarRepositor"
	_botao_repositor.text = "Contratar Repositor (R$ %.2f | Salário: R$ %.0f/dia)" % [CUSTO_REPOSITOR, CUSTO_FIXO_REPOSITOR]
	_botao_repositor.custom_minimum_size = Vector2(300.0, 42.0)
	_botao_repositor.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_botao_repositor.pressed.connect(_comprar_repositor)
	linha_repositor.add_child(_botao_repositor)

	var linha: HBoxContainer = HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	secao.add_child(linha)

	_label_operador = _criar_rotulo("", 16, Color(0.88, 0.92, 1.0))
	_label_operador.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label_operador.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(_label_operador)

	_botao_operador = Button.new()
	_botao_operador.name = "BotaoContratarOperador"
	_botao_operador.text = "Contratar Operador de Caixa (R$ %.2f | Salário: R$ %.0f/dia)" % [CUSTO_OPERADOR, CUSTO_FIXO_OPERADOR]
	_botao_operador.custom_minimum_size = Vector2(300.0, 42.0)
	_botao_operador.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_botao_operador.pressed.connect(_comprar_operador)
	linha.add_child(_botao_operador)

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
	_atualizar_funcionarios_ui()
	_atualizar_botao_encerrar_dia()
	_definir_status("Encomende caixas, ajuste preços, compre móveis ou contrate um operador de caixa.")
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


func _normalizar_nome_produto(nome: String) -> String:
	if nome == PRODUTO_ARROZ_ANTIGO:
		return PRODUTO_ARROZ_NOVO
	return nome


func _obter_unidades_produto(nome: String) -> int:
	var nome_normalizado: String = _normalizar_nome_produto(nome)
	for produto in CATALOGO:
		if str(produto["nome"]) == nome_normalizado:
			return int(produto.get("unidades", UNIDADES_POR_CAIXA))
	return UNIDADES_POR_CAIXA


## Preço de venda atual do produto (usado pelas prateleiras ao receber estoque).
func obter_preco(nome: String) -> float:
	var nome_normalizado: String = _normalizar_nome_produto(nome)
	if _precos.has(nome_normalizado):
		return float(_precos[nome_normalizado])
	for produto in CATALOGO:
		if str(produto["nome"]) == nome_normalizado:
			return float(produto["preco"])
	return PRECO_PADRAO_FALLBACK


func _obter_produto_catalogo(nome: String) -> Dictionary:
	var nome_normalizado: String = _normalizar_nome_produto(nome)
	for produto in CATALOGO:
		if str(produto["nome"]) == nome_normalizado:
			return produto
	return {}


func _custo_unitario_produto(nome: String) -> float:
	var produto: Dictionary = _obter_produto_catalogo(nome)
	if produto.is_empty():
		return 0.0
	var unidades: float = float(int(produto.get("unidades", UNIDADES_POR_CAIXA)))
	if unidades <= 0.0:
		return 0.0
	return float(produto.get("custo", 0.0)) / unidades


func _preco_mercado_produto(nome: String) -> float:
	var produto: Dictionary = _obter_produto_catalogo(nome)
	if produto.is_empty():
		return PRECO_PADRAO_FALLBACK
	var preco_sugerido: float = float(produto.get("preco", PRECO_PADRAO_FALLBACK))
	return float(produto.get("mercado", preco_sugerido))


## Impacto percentual nas vendas comparado ao preço de mercado:
## desconto de ~2% = +1% (até +50%); acima do mercado o impacto é negativo
## e zera (-100%) quando o preço passa de +20% do valor de mercado.
func calcular_impacto_vendas(preco_atual: float, preco_mercado: float) -> int:
	if preco_mercado <= 0.0:
		return 0
	if is_equal_approx(preco_atual, preco_mercado):
		return 0
	if preco_atual < preco_mercado:
		var desconto_pct: float = ((preco_mercado - preco_atual) / preco_mercado) * 100.0
		var impacto_positivo: int = int(round(desconto_pct / 2.0))
		return clampi(maxi(impacto_positivo, 1), 1, IMPACTO_MAXIMO)
	var excesso_pct: float = ((preco_atual - preco_mercado) / preco_mercado) * 100.0
	if excesso_pct > LIMITE_EXCESSO_MERCADO:
		return IMPACTO_MINIMO
	var impacto_negativo: int = 0
	if excesso_pct <= FAIXA_EXCESSO_PROPORCIONAL:
		impacto_negativo = int(round(excesso_pct * 2.0))
	else:
		var fator: float = (excesso_pct - FAIXA_EXCESSO_PROPORCIONAL) / (LIMITE_EXCESSO_MERCADO - FAIXA_EXCESSO_PROPORCIONAL)
		impacto_negativo = int(round(lerpf(30.0, 100.0, clampf(fator, 0.0, 1.0))))
	impacto_negativo = maxi(impacto_negativo, 1)
	return -clampi(impacto_negativo, 1, 100)


func _cor_impacto(impacto: int) -> Color:
	if impacto > 0:
		return COR_IMPACTO_POSITIVO
	if impacto == 0:
		return COR_IMPACTO_NEUTRO
	if impacto <= IMPACTO_MINIMO:
		return COR_IMPACTO_PROIBITIVO
	return COR_IMPACTO_NEGATIVO


## Cópia dos preços atuais para o salvamento local.
func obter_precos_para_save() -> Dictionary:
	return _precos.duplicate(true)


func obter_prateleiras_compradas() -> int:
	return _prateleiras_compradas


func obter_geladeiras_compradas() -> int:
	return _geladeiras_compradas


func obter_operador_contratado() -> bool:
	return _operador_contratado


func obter_repositor_contratado() -> bool:
	return _repositor_contratado


## Restaura preços, móveis comprados e funcionários a partir do save.
func aplicar_dados_salvamento(precos: Dictionary, prateleiras_compradas: int, geladeiras_compradas: int = 0, operador_contratado: bool = false, repositor_contratado: bool = false) -> void:
	for chave in precos.keys():
		var nome_original: String = str(chave)
		# Save antigo com "Arroz 5kg" em outra escala: mantém o preço padrão de mercado.
		if nome_original == PRODUTO_ARROZ_ANTIGO:
			continue
		var nome: String = _normalizar_nome_produto(nome_original)
		if _precos.has(nome):
			_precos[nome] = clampf(float(precos[chave]), PRECO_MINIMO, PRECO_MAXIMO)
	_prateleiras_compradas = clampi(prateleiras_compradas, 0, posicoes_expansao.size())
	_geladeiras_compradas = clampi(geladeiras_compradas, 0, posicoes_geladeiras.size())
	_operador_contratado = operador_contratado
	_repositor_contratado = repositor_contratado
	_atualizar_precos_ui()
	_atualizar_moveis_ui()
	_atualizar_funcionarios_ui()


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
	var nome_normalizado: String = _normalizar_nome_produto(nome)
	for produto in CATALOGO:
		if str(produto["nome"]) == nome_normalizado:
			return float(produto["custo"])
	return 0.0


func _categoria_do_produto(nome: String) -> String:
	var nome_normalizado: String = _normalizar_nome_produto(nome)
	for produto in CATALOGO:
		if str(produto["nome"]) == nome_normalizado:
			return str(produto.get("categoria", "secos"))
	return "secos"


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
			var sufixo: String = "fardos" if quantidade > 1 else "fardo"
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
	var embalagem_pedido: String = "fardo(s)"
	if saldo + 0.001 < total_pedido:
		_definir_status("Saldo insuficiente para comprar %d %s de %s (faltam R$ %.2f)." % [quantidade, embalagem_pedido, nome, total_pedido - saldo])
		return

	var caminhao: Node = _obter_caminhao()
	if caminhao == null or (not caminhao.has_method("adicionar_pedido") and not caminhao.has_method("enfileirar_caixas")):
		_definir_status("Caminhão de entrega indisponível no momento.")
		return

	gm.adicionar_dinheiro(-total_pedido)
	var agendado: bool = false
	if caminhao.has_method("adicionar_pedido"):
		var pedido_agendado: Variant = caminhao.call("adicionar_pedido", nome, _categoria_do_produto(nome), quantidade, _obter_unidades_produto(nome))
		agendado = bool(pedido_agendado)
	else:
		caminhao.enfileirar_caixas(nome, _categoria_do_produto(nome), quantidade, _obter_unidades_produto(nome))
		var encerrado_variant: Variant = gm.get("expediente_encerrado")
		if typeof(encerrado_variant) == TYPE_BOOL:
			agendado = bool(encerrado_variant)
	_definir_quantidade_pedido(nome, 1)
	_atualizar_saldo()
	if agendado:
		_definir_status("Pedido agendado! Será entregue às 08:00 do próximo dia.")
	else:
		_definir_status("Pedido enviado! O caminhão está a caminho. (%d fardo(s) de %s)" % [quantidade, nome])


func _atualizar_botao_encerrar_dia() -> void:
	if _botao_encerrar_dia == null:
		return
	var encerrado: bool = false
	var gm: Node = _obter_game_manager()
	if gm != null:
		var encerrado_variant: Variant = gm.get("expediente_encerrado")
		if typeof(encerrado_variant) == TYPE_BOOL:
			encerrado = bool(encerrado_variant)
	_botao_encerrar_dia.disabled = not encerrado


func _solicitar_encerramento_dia() -> void:
	var gm: Node = _obter_game_manager()
	if gm == null or not gm.has_method("solicitar_fechamento_dia"):
		_definir_status("Sistema de economia indisponível.")
		return
	gm.call("solicitar_fechamento_dia")
	_atualizar_botao_encerrar_dia()


func _obter_caminhao() -> Node:
	if caminhao_entrega != null and is_instance_valid(caminhao_entrega):
		return caminhao_entrega
	if not is_inside_tree():
		return null
	caminhao_entrega = get_tree().get_first_node_in_group("caminhao_entrega")
	return caminhao_entrega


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


func _comprar_geladeira() -> void:
	var gm = _obter_game_manager()
	if gm == null:
		_definir_status("Sistema de economia indisponível.")
		return

	var total_geladeiras: int = 0
	if is_inside_tree():
		total_geladeiras = get_tree().get_nodes_in_group("geladeira").size()
	if total_geladeiras >= MAX_GELADEIRAS or _geladeiras_compradas >= posicoes_geladeiras.size():
		_definir_status("Limite de %d geladeiras na loja atingido." % MAX_GELADEIRAS)
		_atualizar_moveis_ui()
		return

	var pai: Node = get_parent()
	if pai == null:
		pai = get_tree().current_scene
	if pai == null:
		_definir_status("Não foi possível instalar a geladeira agora.")
		return

	var saldo: float = float(gm.dinheiro)
	if saldo + 0.001 < CUSTO_GELADEIRA:
		_definir_status("Saldo insuficiente para comprar uma Geladeira de Bebidas (faltam R$ %.2f)." % (CUSTO_GELADEIRA - saldo))
		return

	gm.adicionar_dinheiro(-CUSTO_GELADEIRA)

	var geladeira = PrateleiraScript.new()
	geladeira.tipo_movel = "geladeira"
	geladeira.name = "Geladeira%d" % (total_geladeiras + 1)
	var posicao_slot: Vector3 = posicoes_geladeiras[_geladeiras_compradas] as Vector3
	geladeira.position = posicao_slot
	_geladeiras_compradas += 1
	pai.add_child(geladeira)

	_atualizar_saldo()
	_atualizar_moveis_ui()
	_definir_status("Geladeira de Bebidas instalada (%d/%d na loja)." % [total_geladeiras + 1, MAX_GELADEIRAS])


func _comprar_repositor() -> void:
	var gm: Node = _obter_game_manager()
	if gm == null:
		_definir_status("Sistema de economia indisponível.")
		return

	if _repositor_contratado or bool(gm.repositor_contratado):
		_definir_status("O Repositor já foi contratado.")
		_atualizar_funcionarios_ui()
		return

	if _obter_dia_atual() < DIA_MINIMO_REPOSITOR:
		_definir_status("O Repositor estará disponível a partir do Dia %d." % DIA_MINIMO_REPOSITOR)
		_atualizar_funcionarios_ui()
		return

	var saldo: float = float(gm.dinheiro)
	if saldo + 0.001 < CUSTO_REPOSITOR:
		_definir_status("Saldo insuficiente para contratar o Repositor (faltam R$ %.2f)." % (CUSTO_REPOSITOR - saldo))
		return

	gm.adicionar_dinheiro(-CUSTO_REPOSITOR)
	_repositor_contratado = true
	if gm.has_method("definir_repositor_contratado"):
		gm.definir_repositor_contratado(true)
	else:
		gm.repositor_contratado = true

	_atualizar_saldo()
	_atualizar_funcionarios_ui()
	_definir_status("Repositor contratado! Ele abastece prateleiras e geladeiras automaticamente (+R$ %.2f/dia de custo fixo)." % CUSTO_FIXO_REPOSITOR)


func _comprar_operador() -> void:
	var gm: Node = _obter_game_manager()
	if gm == null:
		_definir_status("Sistema de economia indisponível.")
		return

	if _operador_contratado or bool(gm.operador_contratado):
		_definir_status("O Operador de Caixa já foi contratado.")
		_atualizar_funcionarios_ui()
		return

	if _obter_dia_atual() < DIA_MINIMO_OPERADOR:
		_definir_status("O Operador de Caixa estará disponível a partir do Dia %d." % DIA_MINIMO_OPERADOR)
		_atualizar_funcionarios_ui()
		return

	var saldo: float = float(gm.dinheiro)
	if saldo + 0.001 < CUSTO_OPERADOR:
		_definir_status("Saldo insuficiente para contratar o Operador de Caixa (faltam R$ %.2f)." % (CUSTO_OPERADOR - saldo))
		return

	gm.adicionar_dinheiro(-CUSTO_OPERADOR)
	_operador_contratado = true
	if gm.has_method("definir_operador_contratado"):
		gm.definir_operador_contratado(true)
	else:
		gm.operador_contratado = true

	_atualizar_saldo()
	_atualizar_funcionarios_ui()
	_definir_status("Operador de Caixa contratado! Ele atende a fila automaticamente (+R$ %.2f/dia de custo fixo)." % CUSTO_FIXO_OPERADOR)


func _atualizar_moveis_ui() -> void:
	if _label_moveis == null:
		return
	var total_prateleiras: int = 0
	var total_geladeiras: int = 0
	if is_inside_tree():
		total_prateleiras = get_tree().get_nodes_in_group("prateleira").size()
		total_geladeiras = get_tree().get_nodes_in_group("geladeira").size()
	_label_moveis.text = "Nova Prateleira — R$ %.2f\nPrateleiras na loja: %d/%d" % [CUSTO_PRATELEIRA, total_prateleiras, MAX_PRATELEIRAS]
	if _botao_prateleira != null:
		_botao_prateleira.disabled = total_prateleiras >= MAX_PRATELEIRAS
	if _label_geladeiras != null:
		_label_geladeiras.text = "Geladeira de Bebidas — R$ %.2f\nGeladeiras na loja: %d/%d" % [CUSTO_GELADEIRA, total_geladeiras, MAX_GELADEIRAS]
	if _botao_geladeira != null:
		_botao_geladeira.disabled = total_geladeiras >= MAX_GELADEIRAS


func _atualizar_funcionarios_ui() -> void:
	var contratado: bool = _operador_contratado
	var repositor_contratado: bool = _repositor_contratado
	var gm: Node = _obter_game_manager()
	if gm != null and bool(gm.operador_contratado):
		contratado = true
		_operador_contratado = true
	if gm != null and bool(gm.repositor_contratado):
		repositor_contratado = true
		_repositor_contratado = true
	var dia_atual: int = _obter_dia_atual()
	if _label_repositor != null:
		if repositor_contratado:
			_label_repositor.text = "Repositor: contratado\nAbastece prateleiras e geladeiras | Custo fixo diário: +R$ %.2f" % CUSTO_FIXO_REPOSITOR
		elif dia_atual < DIA_MINIMO_REPOSITOR:
			_label_repositor.text = "Repositor: bloqueado\nDisponível a partir do Dia %d | Salário: R$ %.2f/dia" % [DIA_MINIMO_REPOSITOR, CUSTO_FIXO_REPOSITOR]
		else:
			_label_repositor.text = "Repositor: não contratado\nAbastece a loja automaticamente por R$ %.2f de custo fixo diário" % CUSTO_FIXO_REPOSITOR
	if _botao_repositor != null:
		if repositor_contratado:
			_botao_repositor.disabled = true
			_botao_repositor.text = "Repositor Contratado"
		elif dia_atual < DIA_MINIMO_REPOSITOR:
			_botao_repositor.disabled = true
			_botao_repositor.text = "Disponível a partir do Dia %d (R$ %.2f)" % [DIA_MINIMO_REPOSITOR, CUSTO_REPOSITOR]
		else:
			_botao_repositor.disabled = false
			_botao_repositor.text = "Contratar Repositor (R$ %.2f | Salário: R$ %.0f/dia)" % [CUSTO_REPOSITOR, CUSTO_FIXO_REPOSITOR]
	if _label_operador != null:
		if contratado:
			_label_operador.text = "Operador de Caixa: contratado\nAtende a fila em 3s | Custo fixo diário: +R$ %.2f" % CUSTO_FIXO_OPERADOR
		elif dia_atual < DIA_MINIMO_OPERADOR:
			_label_operador.text = "Operador de Caixa: bloqueado\nDisponível a partir do Dia %d | Salário: R$ %.2f/dia" % [DIA_MINIMO_OPERADOR, CUSTO_FIXO_OPERADOR]
		else:
			_label_operador.text = "Operador de Caixa: não contratado\nAtende a fila automaticamente por R$ %.2f de custo fixo diário" % CUSTO_FIXO_OPERADOR
	if _botao_operador != null:
		if contratado:
			_botao_operador.disabled = true
			_botao_operador.text = "Operador de Caixa Contratado"
		elif dia_atual < DIA_MINIMO_OPERADOR:
			_botao_operador.disabled = true
			_botao_operador.text = "Disponível a partir do Dia %d (R$ %.2f)" % [DIA_MINIMO_OPERADOR, CUSTO_OPERADOR]
		else:
			_botao_operador.disabled = false
			_botao_operador.text = "Contratar Operador de Caixa (R$ %.2f | Salário: R$ %.0f/dia)" % [CUSTO_OPERADOR, CUSTO_FIXO_OPERADOR]


func _alterar_preco(nome: String, delta: float) -> void:
	var preco_atual: float = obter_preco(nome)
	var novo_preco: float = clampf(snappedf(preco_atual + delta, 0.01), PRECO_MINIMO, PRECO_MAXIMO)
	if is_equal_approx(novo_preco, preco_atual):
		_definir_status("Preço de %s já está no limite (R$ %.2f)." % [nome, novo_preco])
		return

	_precos[nome] = novo_preco
	# Percorre estantes e geladeiras e atualiza todos os níveis com esse produto.
	for grupo in ["prateleira", "geladeira"]:
		for movel in get_tree().get_nodes_in_group(str(grupo)):
			if movel.has_method("definir_preco"):
				movel.definir_preco(novo_preco, nome)

	_atualizar_precos_ui()
	_definir_status("Preço de %s ajustado para R$ %.2f." % [nome, novo_preco])


func _atualizar_precos_ui() -> void:
	for produto in CATALOGO:
		var nome: String = str(produto["nome"])
		var preco_atual: float = obter_preco(nome)
		var custo_unitario: float = _custo_unitario_produto(nome)
		var preco_mercado: float = _preco_mercado_produto(nome)

		if _labels_preco.has(nome):
			var label_preco: Label = _labels_preco[nome] as Label
			if label_preco != null:
				label_preco.text = "R$ %.2f" % preco_atual

		if _labels_custo_mercado.has(nome):
			var label_custo_mercado: Label = _labels_custo_mercado[nome] as Label
			if label_custo_mercado != null:
				label_custo_mercado.text = "Categoria: %s | Custo un.: R$ %.2f | Mercado: R$ %.2f" % [
					_categoria_do_produto(nome),
					custo_unitario,
					preco_mercado,
				]

		var lucro_unitario: float = preco_atual - custo_unitario
		if _labels_lucro.has(nome):
			var label_lucro: Label = _labels_lucro[nome] as Label
			if label_lucro != null:
				if lucro_unitario < -0.004:
					label_lucro.text = "Lucro un.: -R$ %.2f" % absf(lucro_unitario)
					label_lucro.add_theme_color_override("font_color", COR_LUCRO_NEGATIVO)
				else:
					label_lucro.text = "Lucro un.: R$ %.2f" % lucro_unitario
					var cor_lucro: Color = COR_LUCRO_POSITIVO if lucro_unitario > 0.004 else COR_IMPACTO_NEUTRO
					label_lucro.add_theme_color_override("font_color", cor_lucro)

		var impacto: int = calcular_impacto_vendas(preco_atual, preco_mercado)
		if _labels_impacto.has(nome):
			var label_impacto: Label = _labels_impacto[nome] as Label
			if label_impacto != null:
				var sinal: String = "+" if impacto > 0 else ""
				label_impacto.text = "Impacto nas vendas: %s%d%%" % [sinal, impacto]
				label_impacto.add_theme_color_override("font_color", _cor_impacto(impacto))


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


func _obter_dia_atual() -> int:
	var gm: Node = _obter_game_manager()
	if gm == null:
		return 1
	var dia_variant: Variant = gm.get("dia_atual")
	if typeof(dia_variant) == TYPE_INT:
		return int(dia_variant)
	return 1


func _obter_game_manager():
	if _game_manager != null and is_instance_valid(_game_manager):
		return _game_manager
	_game_manager = get_tree().get_first_node_in_group("game_manager")
	return _game_manager
