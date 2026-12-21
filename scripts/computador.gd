extends StaticBody3D
## Computador de gestão: mesa com monitor que abre uma interface em estilo de
## sistema operacional ("Megastore OS") com loja de atacado em grade de cartões,
## carrinho unificado, gestão de preços, móveis/equipe e barra de tarefas.

const CaixaEntregaScript = preload("res://scripts/caixa_entrega.gd")
const PrateleiraScript = preload("res://scripts/prateleira.gd")
const TexturasProcedurais = preload("res://scripts/texturas_procedurais.gd")

## Tabela oficial de atacado: custo do fardo, unidades por fardo, marca paródia
## e preço de mercado (referência para o impacto nas vendas).
const CATALOGO: Array[Dictionary] = [
	{
		"nome": "Arroz 1kg",
		"marca": "Arroz Talon",
		"custo": 100.0,
		"preco": 12.0,
		"mercado": 12.0,
		"unidades": 30,
		"categoria": "secos",
	},
	{
		"nome": "Feijão 1kg",
		"marca": "Feijão Kikaldo",
		"custo": 48.0,
		"preco": 16.0,
		"mercado": 16.0,
		"unidades": 10,
		"categoria": "secos",
	},
	{
		"nome": "Café 500g",
		"marca": "Café Pilãozinho",
		"custo": 520.0,
		"preco": 75.0,
		"mercado": 75.0,
		"unidades": 20,
		"categoria": "secos",
	},
	{
		"nome": "Óleo 900ml",
		"marca": "Óleo Soyasol",
		"custo": 182.0,
		"preco": 28.0,
		"mercado": 28.0,
		"unidades": 20,
		"categoria": "secos",
	},
	{
		"nome": "Leite 1L",
		"marca": "Leite Italacão",
		"custo": 85.0,
		"preco": 22.0,
		"mercado": 22.0,
		"unidades": 12,
		"categoria": "frios",
	},
	{
		"nome": "Refrigerante 2L",
		"marca": "Refrigerante Kuatão",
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

# Palette da interface (sem sombras pesadas, apenas cores chapadas e bordas finas).
const COR_FUNDO_DESKTOP: Color = Color(0.02, 0.04, 0.08, 0.84)
const COR_MOLDURA_MONITOR: Color = Color(0.03, 0.04, 0.06, 0.98)
const COR_JANELA: Color = Color(0.08, 0.11, 0.17, 0.99)
const COR_CABECALHO: Color = Color(0.10, 0.36, 0.78)
const COR_CARTAO: Color = Color(0.11, 0.19, 0.33)
const COR_CARTAO_BORDA: Color = Color(0.26, 0.45, 0.74)
const COR_BARRA: Color = Color(0.06, 0.09, 0.15)
const COR_TEXTO: Color = Color(0.93, 0.96, 1.0)
const COR_TEXTO_SUAVE: Color = Color(0.67, 0.76, 0.89)
const COR_DESTAQUE: Color = Color(1.0, 0.86, 0.38)
const COR_VERDE_BOTAO: Color = Color(0.15, 0.62, 0.33)
const COR_VERDE_TEXTO: Color = Color(0.55, 0.95, 0.63)
const COR_LARANJA_BOTAO: Color = Color(0.90, 0.48, 0.08)
const COR_AZUL_BOTAO: Color = Color(0.15, 0.39, 0.74)
const COR_ABA_ATIVA: Color = Color(0.17, 0.29, 0.48)
const COR_CONTROLE: Color = Color(0.16, 0.24, 0.38)
const TEXTO_ABA_COMPRAS: String = "🛒 Compras"
const TEXTO_ABA_PRECOS: String = "🏷️ Gestão de Preços"
const TEXTO_ABA_MOVEIS: String = "🏗️ Móveis & Equipe"

## Onde as caixas compradas aparecem (definido pelo mundo).
@export var ponto_entrega: Vector3 = Vector3(8.3, 0.4, 6.0)
## Posições dos novos corredores onde as prateleiras compradas são instaladas.
@export var posicoes_expansao: Array = []
## Rotação (em graus no eixo Y) das prateleiras da expansão.
@export var rotacao_expansao_graus: float = 90.0
## Posições onde as geladeiras de bebidas compradas são instaladas.
@export var posicoes_geladeiras: Array = []

var _aberto: bool = false
var _jogador: Node = null
var _game_manager: Node = null
var _precos: Dictionary = {}
var _carrinho: Dictionary = {}
var _quantidades_pedido: Dictionary = {}
var _filtro_categoria: String = "todos"
var _tela_atual: int = 0
var _labels_preco: Dictionary = {}
var _labels_custo_unitario: Dictionary = {}
var _labels_mercado: Dictionary = {}
var _labels_lucro: Dictionary = {}
var _labels_impacto: Dictionary = {}
var _labels_quantidade: Dictionary = {}
var _labels_total_pedido: Dictionary = {}
var _botoes_menos_qtd: Dictionary = {}
var _botoes_mais_qtd: Dictionary = {}
var _cartoes_produto: Dictionary = {}
var _botoes_filtro: Dictionary = {}
var _entregas_realizadas: int = 0
var _prateleiras_compradas: int = 0
var _geladeiras_compradas: int = 0
var _operador_contratado: bool = false
var _repositor_contratado: bool = false
## Gerenciador do caminhão de entregas (definido pelo mundo; fallback por grupo).
var caminhao_entrega: Node = null

var _canvas: CanvasLayer = null
var _ui: Control = null
var _area_conteudo: VBoxContainer = null
var _tela_compras: VBoxContainer = null
var _tela_precos: ScrollContainer = null
var _tela_moveis: ScrollContainer = null
var _botoes_aba: Array[Button] = []
var _botoes_tarefa: Array[Button] = []
var _label_saldo: Label = null
var _label_relogio: Label = null
var _label_status: Label = null
var _label_resumo_carrinho: Label = null
var _botao_comprar_carrinho: Button = null
var _botao_limpar_carrinho: Button = null
var _label_moveis: Label = null
var _botao_prateleira: Button = null
var _label_geladeiras: Label = null
var _botao_geladeira: Button = null
var _label_operador: Label = null
var _botao_operador: Button = null
var _label_repositor: Label = null
var _botao_repositor: Button = null
var _botao_encerrar_dia: Button = null


func _ready() -> void:
	add_to_group("computador")
	for produto in CATALOGO:
		var nome_produto: String = str(produto["nome"])
		_precos[nome_produto] = float(produto["preco"])
		_quantidades_pedido[nome_produto] = QTD_MINIMA_CAIXAS
		_carrinho[nome_produto] = 0
	_garantir_estrutura()
	_garantir_colisao()
	_montar_interface()
	_aplicar_filtro()
	_atualizar_precos_ui()
	_atualizar_moveis_ui()
	_atualizar_funcionarios_ui()
	_atualizar_botao_encerrar_dia()
	_atualizar_carrinho_ui()
	_atualizar_saldo()
	_atualizar_relogio()
	_mostrar_tela(0)


func _process(_delta: float) -> void:
	if not _aberto:
		return
	_atualizar_botao_encerrar_dia()
	_atualizar_relogio()
	_atualizar_saldo()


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


# ---------------------------------------------------------------------------
# Construção da interface
# ---------------------------------------------------------------------------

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
	fundo.color = COR_FUNDO_DESKTOP
	fundo.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui.add_child(fundo)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Janela centralizada ocupando ~88% da tela, com moldura escura de monitor.
	var painel: PanelContainer = PanelContainer.new()
	painel.name = "Janela"
	var estilo_janela: StyleBoxFlat = _criar_estilo(COR_JANELA, COR_MOLDURA_MONITOR, 12, 4, 6, 6)
	painel.add_theme_stylebox_override("panel", estilo_janela)
	_ui.add_child(painel)
	_definir_ancoras(painel, 0.06, 0.06, 0.94, 0.94)

	var coluna: VBoxContainer = VBoxContainer.new()
	coluna.name = "Conteudo"
	coluna.add_theme_constant_override("separation", 5)
	painel.add_child(coluna)

	coluna.add_child(_criar_cabecalho())
	coluna.add_child(_criar_abas_principais())

	_area_conteudo = VBoxContainer.new()
	_area_conteudo.name = "AreaConteudo"
	_area_conteudo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_area_conteudo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_area_conteudo.add_theme_constant_override("separation", 0)
	coluna.add_child(_area_conteudo)

	_tela_compras = _criar_tela_compras()
	_area_conteudo.add_child(_tela_compras)
	_tela_precos = _criar_tela_precos()
	_area_conteudo.add_child(_tela_precos)
	_tela_moveis = _criar_tela_moveis()
	_area_conteudo.add_child(_tela_moveis)

	_label_status = _criar_rotulo("", 12, COR_TEXTO_SUAVE)
	_label_status.name = "Status"
	_label_status.custom_minimum_size = Vector2(0.0, 17.0)
	_label_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label_status.clip_text = true
	_label_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	coluna.add_child(_label_status)

	coluna.add_child(_criar_barra_tarefas())


func _definir_ancoras(controle: Control, esquerda: float, topo: float, direita: float, baixo: float) -> void:
	controle.anchor_left = esquerda
	controle.anchor_top = topo
	controle.anchor_right = direita
	controle.anchor_bottom = baixo
	controle.offset_left = 0.0
	controle.offset_top = 0.0
	controle.offset_right = 0.0
	controle.offset_bottom = 0.0


func _criar_estilo(cor_fundo: Color, cor_borda: Color, raio: int, largura_borda: int, margem_h: int, margem_v: int) -> StyleBoxFlat:
	var estilo: StyleBoxFlat = StyleBoxFlat.new()
	estilo.bg_color = cor_fundo
	estilo.border_color = cor_borda
	estilo.set_border_width_all(largura_borda)
	estilo.set_corner_radius_all(raio)
	estilo.content_margin_left = float(margem_h)
	estilo.content_margin_right = float(margem_h)
	estilo.content_margin_top = float(margem_v)
	estilo.content_margin_bottom = float(margem_v)
	estilo.shadow_size = 0
	estilo.anti_aliasing = true
	return estilo


func _estilizar_botao(botao: Button, cor_fundo: Color, cor_texto: Color, tamanho_fonte: int, raio: int = 6) -> void:
	botao.add_theme_font_size_override("font_size", tamanho_fonte)
	botao.add_theme_color_override("font_color", cor_texto)
	botao.add_theme_color_override("font_hover_color", cor_texto)
	botao.add_theme_color_override("font_pressed_color", cor_texto)
	botao.add_theme_color_override("font_focus_color", cor_texto)
	botao.add_theme_color_override("font_disabled_color", Color(0.60, 0.66, 0.75))
	var normal: StyleBoxFlat = _criar_estilo(cor_fundo, cor_fundo.lightened(0.22), raio, 1, 8, 4)
	var hover: StyleBoxFlat = _criar_estilo(cor_fundo.lightened(0.12), cor_fundo.lightened(0.36), raio, 1, 8, 4)
	var pressed: StyleBoxFlat = _criar_estilo(cor_fundo.darkened(0.16), cor_fundo.lightened(0.10), raio, 1, 8, 4)
	var disabled: StyleBoxFlat = _criar_estilo(Color(cor_fundo.r * 0.42, cor_fundo.g * 0.45, cor_fundo.b * 0.50, 0.90), Color(0.24, 0.29, 0.38), raio, 1, 8, 4)
	botao.add_theme_stylebox_override("normal", normal)
	botao.add_theme_stylebox_override("hover", hover)
	botao.add_theme_stylebox_override("pressed", pressed)
	botao.add_theme_stylebox_override("disabled", disabled)
	botao.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _criar_rotulo(texto: String, tamanho_fonte: int, cor: Color) -> Label:
	var label: Label = Label.new()
	label.text = texto
	label.add_theme_font_size_override("font_size", tamanho_fonte)
	label.add_theme_color_override("font_color", cor)
	return label


func _criar_cabecalho() -> PanelContainer:
	var cabecalho: PanelContainer = PanelContainer.new()
	cabecalho.name = "Cabecalho"
	cabecalho.add_theme_stylebox_override("panel", _criar_estilo(COR_CABECALHO, COR_CABECALHO.lightened(0.28), 6, 1, 10, 4))
	var linha: HBoxContainer = HBoxContainer.new()
	linha.add_theme_constant_override("separation", 8)
	cabecalho.add_child(linha)

	var titulo: Label = _criar_rotulo("Megastore Atacado", 18, Color(1.0, 1.0, 1.0))
	titulo.name = "TituloJanela"
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	linha.add_child(titulo)

	var subtitulo: Label = _criar_rotulo("Central de Compras e Gestão", 12, Color(0.82, 0.90, 1.0, 0.9))
	subtitulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	linha.add_child(subtitulo)

	var botao_fechar: Button = Button.new()
	botao_fechar.name = "BotaoFechar"
	botao_fechar.text = "X"
	botao_fechar.tooltip_text = "Fechar [ESC]"
	botao_fechar.custom_minimum_size = Vector2(30.0, 26.0)
	_estilizar_botao(botao_fechar, Color(0.78, 0.18, 0.18), Color.WHITE, 14)
	botao_fechar.pressed.connect(fechar_sistema)
	linha.add_child(botao_fechar)
	return cabecalho


func _criar_abas_principais() -> HBoxContainer:
	var barra: HBoxContainer = HBoxContainer.new()
	barra.name = "AbasPrincipais"
	barra.add_theme_constant_override("separation", 6)
	var textos: Array[String] = [TEXTO_ABA_COMPRAS, TEXTO_ABA_PRECOS, TEXTO_ABA_MOVEIS]
	for i in range(textos.size()):
		var botao: Button = Button.new()
		botao.name = "Aba%d" % i
		botao.text = textos[i]
		botao.custom_minimum_size = Vector2(0.0, 30.0)
		botao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		botao.pressed.connect(_mostrar_tela.bind(i))
		barra.add_child(botao)
		_botoes_aba.append(botao)
	return barra


func _criar_barra_tarefas() -> PanelContainer:
	var barra: PanelContainer = PanelContainer.new()
	barra.name = "BarraTarefas"
	barra.add_theme_stylebox_override("panel", _criar_estilo(COR_BARRA, Color(0.24, 0.37, 0.60), 8, 1, 10, 5))
	var linha: HBoxContainer = HBoxContainer.new()
	linha.add_theme_constant_override("separation", 8)
	barra.add_child(linha)

	var logo: Label = _criar_rotulo("Megastore OS", 14, COR_DESTAQUE)
	logo.name = "LogoMegastoreOS"
	logo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	linha.add_child(logo)

	linha.add_child(VSeparator.new())

	var textos: Array[String] = [TEXTO_ABA_COMPRAS, TEXTO_ABA_PRECOS, TEXTO_ABA_MOVEIS]
	for i in range(textos.size()):
		var botao: Button = Button.new()
		botao.name = "Tarefa%d" % i
		botao.text = textos[i]
		botao.custom_minimum_size = Vector2(0.0, 28.0)
		botao.tooltip_text = "Alternar para " + textos[i]
		botao.pressed.connect(_mostrar_tela.bind(i))
		linha.add_child(botao)
		_botoes_tarefa.append(botao)

	var espacador: Control = Control.new()
	espacador.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(espacador)

	_label_saldo = _criar_rotulo("R$ 0.00", 15, COR_VERDE_TEXTO)
	_label_saldo.name = "LabelSaldo"
	_label_saldo.custom_minimum_size = Vector2(108.0, 0.0)
	_label_saldo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label_saldo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	linha.add_child(_label_saldo)

	linha.add_child(VSeparator.new())

	_label_relogio = _criar_rotulo("Dia 1 | 08:00", 14, COR_TEXTO)
	_label_relogio.name = "LabelRelogio"
	_label_relogio.custom_minimum_size = Vector2(158.0, 0.0)
	_label_relogio.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label_relogio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	linha.add_child(_label_relogio)

	return barra


# ---------------------------------------------------------------------------
# Tela 1 — Compras (atacado em grade de 3 colunas + carrinho)
# ---------------------------------------------------------------------------

func _criar_tela_compras() -> VBoxContainer:
	var tela: VBoxContainer = VBoxContainer.new()
	tela.name = "TelaCompras"
	tela.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tela.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tela.add_theme_constant_override("separation", 6)

	tela.add_child(_criar_barra_atacado())

	var rolagem: ScrollContainer = ScrollContainer.new()
	rolagem.name = "RolagemProdutos"
	rolagem.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tela.add_child(rolagem)

	var grade: GridContainer = GridContainer.new()
	grade.name = "GradeProdutos"
	grade.columns = 3
	grade.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grade.add_theme_constant_override("h_separation", 8)
	grade.add_theme_constant_override("v_separation", 8)
	rolagem.add_child(grade)

	for produto in CATALOGO:
		var nome: String = str(produto["nome"])
		var cartao: PanelContainer = _criar_cartao_produto(produto)
		grade.add_child(cartao)
		_cartoes_produto[nome] = cartao

	return tela


func _criar_barra_atacado() -> PanelContainer:
	var barra: PanelContainer = PanelContainer.new()
	barra.name = "BarraAtacado"
	barra.add_theme_stylebox_override("panel", _criar_estilo(Color(0.10, 0.15, 0.25), COR_CARTAO_BORDA.darkened(0.15), 8, 1, 10, 5))
	var linha: HBoxContainer = HBoxContainer.new()
	linha.add_theme_constant_override("separation", 6)
	barra.add_child(linha)

	var rotulo_categoria: Label = _criar_rotulo("Categoria:", 12, COR_TEXTO_SUAVE)
	rotulo_categoria.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	linha.add_child(rotulo_categoria)

	var filtros: Array = [
		["todos", "Todos"],
		["secos", "Mercearia (Secos)"],
		["frios", "Frios & Bebidas"],
	]
	for filtro in filtros:
		var chave: String = str(filtro[0])
		var botao_filtro: Button = Button.new()
		botao_filtro.name = "Filtro_" + chave
		botao_filtro.text = str(filtro[1])
		botao_filtro.custom_minimum_size = Vector2(0.0, 30.0)
		botao_filtro.pressed.connect(_definir_filtro.bind(chave))
		linha.add_child(botao_filtro)
		_botoes_filtro[chave] = botao_filtro

	var espacador: Control = Control.new()
	espacador.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(espacador)

	_label_resumo_carrinho = _criar_rotulo("Total: R$ 0.00 | 0 caixas", 14, COR_TEXTO)
	_label_resumo_carrinho.name = "ResumoCarrinho"
	_label_resumo_carrinho.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	linha.add_child(_label_resumo_carrinho)

	_botao_comprar_carrinho = Button.new()
	_botao_comprar_carrinho.name = "BotaoComprarCarrinho"
	_botao_comprar_carrinho.text = "COMPRAR"
	_botao_comprar_carrinho.custom_minimum_size = Vector2(104.0, 30.0)
	_estilizar_botao(_botao_comprar_carrinho, COR_VERDE_BOTAO, Color.WHITE, 13)
	_botao_comprar_carrinho.pressed.connect(_comprar_carrinho)
	linha.add_child(_botao_comprar_carrinho)

	_botao_limpar_carrinho = Button.new()
	_botao_limpar_carrinho.name = "BotaoLimparCarrinho"
	_botao_limpar_carrinho.text = "LIMPAR"
	_botao_limpar_carrinho.custom_minimum_size = Vector2(90.0, 30.0)
	_estilizar_botao(_botao_limpar_carrinho, COR_LARANJA_BOTAO, Color.WHITE, 13)
	_botao_limpar_carrinho.pressed.connect(_limpar_carrinho)
	linha.add_child(_botao_limpar_carrinho)

	return barra


func _criar_cartao_produto(produto: Dictionary) -> PanelContainer:
	var nome: String = str(produto["nome"])
	var marca: String = str(produto.get("marca", nome))
	var custo_caixa: float = float(produto["custo"])
	var unidades: int = int(produto.get("unidades", UNIDADES_POR_CAIXA))
	var custo_unitario: float = custo_caixa / float(maxi(unidades, 1))

	var cartao: PanelContainer = PanelContainer.new()
	cartao.name = "Cartao_" + nome
	cartao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cartao.add_theme_stylebox_override("panel", _criar_estilo(COR_CARTAO, COR_CARTAO_BORDA, 10, 1, 10, 8))
	var coluna: VBoxContainer = VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 5)
	cartao.add_child(coluna)

	# Topo do cartão: ícone 48x48 + nome/marca + badge de unidades por fardo.
	var topo: HBoxContainer = HBoxContainer.new()
	topo.add_theme_constant_override("separation", 8)
	coluna.add_child(topo)

	var icone: TextureRect = TextureRect.new()
	icone.name = "Icone_" + nome
	icone.texture = TexturasProcedurais.obter_icone_produto(nome)
	icone.custom_minimum_size = Vector2(48.0, 48.0)
	icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icone.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	topo.add_child(icone)

	var textos: VBoxContainer = VBoxContainer.new()
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textos.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	textos.add_theme_constant_override("separation", 0)
	topo.add_child(textos)

	var label_nome: Label = _criar_rotulo(nome, 16, COR_TEXTO)
	label_nome.clip_text = true
	label_nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	textos.add_child(label_nome)

	var label_marca: Label = _criar_rotulo(marca, 12, COR_DESTAQUE)
	label_marca.clip_text = true
	label_marca.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	textos.add_child(label_marca)

	var badge: PanelContainer = PanelContainer.new()
	badge.name = "BadgeFardo_" + nome
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	badge.add_theme_stylebox_override("panel", _criar_estilo(Color(0.05, 0.10, 0.19), Color(0.32, 0.52, 0.82), 9, 1, 7, 2))
	var label_badge: Label = _criar_rotulo("📦 %d" % unidades, 12, COR_DESTAQUE)
	badge.add_child(label_badge)
	topo.add_child(badge)

	# Informações do produto.
	var info: HBoxContainer = HBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	coluna.add_child(info)

	var label_movel: Label = _criar_rotulo("Móvel: %s" % _movel_do_produto(nome), 12, COR_TEXTO_SUAVE)
	label_movel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(label_movel)

	var label_custo: Label = _criar_rotulo("Custo un.: R$ %.2f" % custo_unitario, 12, COR_TEXTO_SUAVE)
	label_custo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info.add_child(label_custo)

	# Seletor de caixas (1 a 10) + total do item.
	var linha_qtd: HBoxContainer = HBoxContainer.new()
	linha_qtd.add_theme_constant_override("separation", 6)
	coluna.add_child(linha_qtd)

	var rotulo_qtd: Label = _criar_rotulo("Caixas:", 12, COR_TEXTO_SUAVE)
	rotulo_qtd.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	linha_qtd.add_child(rotulo_qtd)

	var botao_menos: Button = Button.new()
	botao_menos.name = "BotaoMenosQtd_" + nome
	botao_menos.text = "-"
	botao_menos.custom_minimum_size = Vector2(28.0, 28.0)
	_estilizar_botao(botao_menos, COR_CONTROLE, COR_TEXTO, 16)
	botao_menos.pressed.connect(_alterar_quantidade_pedido.bind(nome, -1))
	linha_qtd.add_child(botao_menos)
	_botoes_menos_qtd[nome] = botao_menos

	var label_qtd: Label = _criar_rotulo("1", 16, COR_DESTAQUE)
	label_qtd.name = "LabelQtd_" + nome
	label_qtd.custom_minimum_size = Vector2(26.0, 0.0)
	label_qtd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_qtd.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	linha_qtd.add_child(label_qtd)
	_labels_quantidade[nome] = label_qtd

	var botao_mais: Button = Button.new()
	botao_mais.name = "BotaoMaisQtd_" + nome
	botao_mais.text = "+"
	botao_mais.custom_minimum_size = Vector2(28.0, 28.0)
	_estilizar_botao(botao_mais, COR_CONTROLE, COR_TEXTO, 16)
	botao_mais.pressed.connect(_alterar_quantidade_pedido.bind(nome, 1))
	linha_qtd.add_child(botao_mais)
	_botoes_mais_qtd[nome] = botao_mais

	var label_total: Label = _criar_rotulo("Total: R$ 0.00", 14, COR_VERDE_TEXTO)
	label_total.name = "LabelTotal_" + nome
	label_total.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label_total.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	linha_qtd.add_child(label_total)
	_labels_total_pedido[nome] = label_total

	var botao_adicionar: Button = Button.new()
	botao_adicionar.name = "BotaoAdicionar_" + nome
	botao_adicionar.text = "Adicionar ao Carrinho"
	botao_adicionar.custom_minimum_size = Vector2(0.0, 32.0)
	_estilizar_botao(botao_adicionar, COR_VERDE_BOTAO, Color.WHITE, 13)
	botao_adicionar.pressed.connect(_adicionar_ao_carrinho.bind(nome))
	coluna.add_child(botao_adicionar)

	_atualizar_linha_pedido(nome)
	return cartao


func _movel_do_produto(nome: String) -> String:
	if _categoria_do_produto(nome) == "frios":
		return "Geladeira"
	return "Estante"


func _definir_filtro(categoria: String) -> void:
	_filtro_categoria = categoria
	_aplicar_filtro()


func _aplicar_filtro() -> void:
	for produto in CATALOGO:
		var nome: String = str(produto["nome"])
		var categoria_produto: String = str(produto.get("categoria", "secos"))
		var visivel: bool = _filtro_categoria == "todos" or _filtro_categoria == categoria_produto
		if _cartoes_produto.has(nome):
			var cartao: Control = _cartoes_produto[nome] as Control
			if cartao != null:
				cartao.visible = visivel
	for chave in _botoes_filtro.keys():
		var botao: Button = _botoes_filtro[chave] as Button
		if botao == null:
			continue
		if str(chave) == _filtro_categoria:
			_estilizar_botao(botao, COR_AZUL_BOTAO, Color.WHITE, 12)
		else:
			_estilizar_botao(botao, Color(0.14, 0.20, 0.31), COR_TEXTO_SUAVE, 12)


# ---------------------------------------------------------------------------
# Tela 2 — Gestão de preços e impacto nas vendas
# ---------------------------------------------------------------------------

func _criar_tela_precos() -> ScrollContainer:
	var rolagem: ScrollContainer = ScrollContainer.new()
	rolagem.name = "TelaPrecos"
	rolagem.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var coluna: VBoxContainer = VBoxContainer.new()
	coluna.name = "ListaPrecos"
	coluna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coluna.add_theme_constant_override("separation", 5)
	rolagem.add_child(coluna)

	coluna.add_child(_criar_cabecalho_lista_precos())
	for produto in CATALOGO:
		coluna.add_child(_criar_linha_preco(produto))

	var dica: Label = _criar_rotulo(
		"Ajuste o preço de venda em passos de R$ 0.25. Descontos aumentam as vendas; acima do mercado, os clientes compram menos.",
		12,
		COR_TEXTO_SUAVE
	)
	dica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coluna.add_child(dica)

	return rolagem


func _criar_cabecalho_lista_precos() -> PanelContainer:
	var cabecalho: PanelContainer = PanelContainer.new()
	cabecalho.name = "CabecalhoPrecos"
	cabecalho.add_theme_stylebox_override("panel", _criar_estilo(Color(0.10, 0.15, 0.25, 0.75), COR_CARTAO_BORDA.darkened(0.35), 6, 0, 10, 4))
	var linha: HBoxContainer = HBoxContainer.new()
	linha.add_theme_constant_override("separation", 8)
	cabecalho.add_child(linha)

	var espaco_icone: Control = Control.new()
	espaco_icone.custom_minimum_size = Vector2(40.0, 0.0)
	linha.add_child(espaco_icone)

	var col_produto: Label = _criar_rotulo("Produto", 12, COR_TEXTO_SUAVE)
	col_produto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(col_produto)

	linha.add_child(_criar_celula_cabecalho("Custo Unit.", 92.0))
	linha.add_child(_criar_celula_cabecalho("Mercado", 92.0))
	linha.add_child(_criar_celula_cabecalho("Preço de Venda", 156.0))
	linha.add_child(_criar_celula_cabecalho("Lucro Unit.", 112.0))
	linha.add_child(_criar_celula_cabecalho("Impacto nas Vendas", 128.0))
	return cabecalho


func _criar_celula_cabecalho(texto: String, largura: float) -> Label:
	var label: Label = _criar_rotulo(texto, 12, COR_TEXTO_SUAVE)
	label.custom_minimum_size = Vector2(largura, 0.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _criar_linha_preco(produto: Dictionary) -> PanelContainer:
	var nome: String = str(produto["nome"])
	var marca: String = str(produto.get("marca", nome))

	var linha_painel: PanelContainer = PanelContainer.new()
	linha_painel.name = "Preco_" + nome
	linha_painel.add_theme_stylebox_override("panel", _criar_estilo(COR_CARTAO, COR_CARTAO_BORDA.darkened(0.10), 8, 1, 10, 5))
	var linha: HBoxContainer = HBoxContainer.new()
	linha.add_theme_constant_override("separation", 8)
	linha_painel.add_child(linha)

	var icone: TextureRect = TextureRect.new()
	icone.texture = TexturasProcedurais.obter_icone_produto(nome)
	icone.custom_minimum_size = Vector2(40.0, 40.0)
	icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	linha.add_child(icone)

	var textos: VBoxContainer = VBoxContainer.new()
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textos.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	textos.add_theme_constant_override("separation", 0)
	linha.add_child(textos)

	var label_nome: Label = _criar_rotulo(nome, 14, COR_TEXTO)
	label_nome.clip_text = true
	label_nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	textos.add_child(label_nome)

	var label_marca: Label = _criar_rotulo(marca, 11, COR_DESTAQUE)
	textos.add_child(label_marca)

	var label_custo: Label = _criar_rotulo("R$ 0.00", 13, COR_TEXTO)
	label_custo.custom_minimum_size = Vector2(92.0, 0.0)
	label_custo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_custo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	linha.add_child(label_custo)
	_labels_custo_unitario[nome] = label_custo

	var label_mercado: Label = _criar_rotulo("R$ 0.00", 13, COR_TEXTO_SUAVE)
	label_mercado.custom_minimum_size = Vector2(92.0, 0.0)
	label_mercado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_mercado.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	linha.add_child(label_mercado)
	_labels_mercado[nome] = label_mercado

	var controle_preco: HBoxContainer = HBoxContainer.new()
	controle_preco.custom_minimum_size = Vector2(156.0, 0.0)
	controle_preco.alignment = BoxContainer.ALIGNMENT_CENTER
	controle_preco.add_theme_constant_override("separation", 6)
	controle_preco.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(controle_preco)

	var botao_menos: Button = Button.new()
	botao_menos.name = "BotaoMenosPreco_" + nome
	botao_menos.text = "-"
	botao_menos.custom_minimum_size = Vector2(30.0, 30.0)
	_estilizar_botao(botao_menos, COR_CONTROLE, COR_TEXTO, 16)
	botao_menos.pressed.connect(_alterar_preco.bind(nome, -PASSO_PRECO))
	controle_preco.add_child(botao_menos)

	var label_preco: Label = _criar_rotulo("R$ 0.00", 15, COR_DESTAQUE)
	label_preco.name = "LabelPreco_" + nome
	label_preco.custom_minimum_size = Vector2(84.0, 0.0)
	label_preco.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_preco.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	controle_preco.add_child(label_preco)
	_labels_preco[nome] = label_preco

	var botao_mais: Button = Button.new()
	botao_mais.name = "BotaoMaisPreco_" + nome
	botao_mais.text = "+"
	botao_mais.custom_minimum_size = Vector2(30.0, 30.0)
	_estilizar_botao(botao_mais, COR_CONTROLE, COR_TEXTO, 16)
	botao_mais.pressed.connect(_alterar_preco.bind(nome, PASSO_PRECO))
	controle_preco.add_child(botao_mais)

	var label_lucro: Label = _criar_rotulo("R$ 0.00", 13, COR_LUCRO_POSITIVO)
	label_lucro.custom_minimum_size = Vector2(112.0, 0.0)
	label_lucro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_lucro.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	linha.add_child(label_lucro)
	_labels_lucro[nome] = label_lucro

	var label_impacto: Label = _criar_rotulo("0%", 14, COR_IMPACTO_NEUTRO)
	label_impacto.custom_minimum_size = Vector2(128.0, 0.0)
	label_impacto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_impacto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	linha.add_child(label_impacto)
	_labels_impacto[nome] = label_impacto

	return linha_painel


# ---------------------------------------------------------------------------
# Tela 3 — Móveis & Equipe
# ---------------------------------------------------------------------------

func _criar_tela_moveis() -> ScrollContainer:
	var rolagem: ScrollContainer = ScrollContainer.new()
	rolagem.name = "TelaMoveis"
	rolagem.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var coluna: VBoxContainer = VBoxContainer.new()
	coluna.name = "ConteudoMoveis"
	coluna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coluna.add_theme_constant_override("separation", 6)
	rolagem.add_child(coluna)

	coluna.add_child(_criar_rotulo("Móveis & Expansão", 15, COR_DESTAQUE))

	var linha_moveis: HBoxContainer = HBoxContainer.new()
	linha_moveis.name = "LinhaMoveis"
	linha_moveis.add_theme_constant_override("separation", 8)
	linha_moveis.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coluna.add_child(linha_moveis)

	# Cartão: Nova Estante.
	var base_estante: Dictionary = _criar_cartao_aquisicao(
		"Nova Estante",
		"R$ 80.00",
		"Instala uma estante extra no corredor de expansão para expor mais produtos."
	)
	var painel_estante: PanelContainer = base_estante["painel"] as PanelContainer
	var coluna_estante: VBoxContainer = base_estante["coluna"] as VBoxContainer
	_label_moveis = _criar_rotulo("Prateleiras na loja: 0/%d" % MAX_PRATELEIRAS, 12, COR_TEXTO)
	coluna_estante.add_child(_label_moveis)
	_botao_prateleira = Button.new()
	_botao_prateleira.name = "BotaoComprarEstante"
	_botao_prateleira.text = "Comprar Nova Estante"
	_botao_prateleira.custom_minimum_size = Vector2(0.0, 34.0)
	_estilizar_botao(_botao_prateleira, COR_VERDE_BOTAO, Color.WHITE, 13)
	_botao_prateleira.pressed.connect(_comprar_prateleira)
	coluna_estante.add_child(_botao_prateleira)
	linha_moveis.add_child(painel_estante)

	# Cartão: Geladeira de Bebidas.
	var base_geladeira: Dictionary = _criar_cartao_aquisicao(
		"Geladeira de Bebidas",
		"R$ 150.00",
		"Expositor refrigerado para Frios & Bebidas (Leite e Refrigerante)."
	)
	var painel_geladeira: PanelContainer = base_geladeira["painel"] as PanelContainer
	var coluna_geladeira: VBoxContainer = base_geladeira["coluna"] as VBoxContainer
	_label_geladeiras = _criar_rotulo("Geladeiras na loja: 0/%d" % MAX_GELADEIRAS, 12, COR_TEXTO)
	coluna_geladeira.add_child(_label_geladeiras)
	_botao_geladeira = Button.new()
	_botao_geladeira.name = "BotaoComprarGeladeira"
	_botao_geladeira.text = "Comprar Geladeira"
	_botao_geladeira.custom_minimum_size = Vector2(0.0, 34.0)
	_estilizar_botao(_botao_geladeira, COR_VERDE_BOTAO, Color.WHITE, 13)
	_botao_geladeira.pressed.connect(_comprar_geladeira)
	coluna_geladeira.add_child(_botao_geladeira)
	linha_moveis.add_child(painel_geladeira)

	coluna.add_child(_criar_rotulo("Equipe", 15, COR_DESTAQUE))

	var linha_equipe: HBoxContainer = HBoxContainer.new()
	linha_equipe.name = "LinhaEquipe"
	linha_equipe.add_theme_constant_override("separation", 8)
	linha_equipe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coluna.add_child(linha_equipe)

	# Cartão: Repositor.
	var base_repositor: Dictionary = _criar_cartao_aquisicao(
		"Repositor",
		"Dia %d | R$ %.2f" % [DIA_MINIMO_REPOSITOR, CUSTO_REPOSITOR],
		"Abastece prateleiras e geladeiras automaticamente. Custo fixo: R$ %.2f/dia." % CUSTO_FIXO_REPOSITOR
	)
	var painel_repositor: PanelContainer = base_repositor["painel"] as PanelContainer
	var coluna_repositor: VBoxContainer = base_repositor["coluna"] as VBoxContainer
	_label_repositor = _criar_rotulo("", 12, COR_TEXTO_SUAVE)
	coluna_repositor.add_child(_label_repositor)
	_botao_repositor = Button.new()
	_botao_repositor.name = "BotaoContratarRepositor"
	_botao_repositor.custom_minimum_size = Vector2(0.0, 34.0)
	_estilizar_botao(_botao_repositor, COR_AZUL_BOTAO, Color.WHITE, 13)
	_botao_repositor.pressed.connect(_comprar_repositor)
	coluna_repositor.add_child(_botao_repositor)
	linha_equipe.add_child(painel_repositor)

	# Cartão: Operador de Caixa.
	var base_operador: Dictionary = _criar_cartao_aquisicao(
		"Operador de Caixa",
		"Dia %d | R$ %.2f" % [DIA_MINIMO_OPERADOR, CUSTO_OPERADOR],
		"Atende a fila do caixa automaticamente em 3s. Custo fixo: R$ %.2f/dia." % CUSTO_FIXO_OPERADOR
	)
	var painel_operador: PanelContainer = base_operador["painel"] as PanelContainer
	var coluna_operador: VBoxContainer = base_operador["coluna"] as VBoxContainer
	_label_operador = _criar_rotulo("", 12, COR_TEXTO_SUAVE)
	coluna_operador.add_child(_label_operador)
	_botao_operador = Button.new()
	_botao_operador.name = "BotaoContratarOperador"
	_botao_operador.custom_minimum_size = Vector2(0.0, 34.0)
	_estilizar_botao(_botao_operador, COR_AZUL_BOTAO, Color.WHITE, 13)
	_botao_operador.pressed.connect(_comprar_operador)
	coluna_operador.add_child(_botao_operador)
	linha_equipe.add_child(painel_operador)

	coluna.add_child(_criar_rodape_encerrar_dia())
	return rolagem


func _criar_cartao_aquisicao(titulo: String, subtitulo: String, descricao: String) -> Dictionary:
	var cartao: PanelContainer = PanelContainer.new()
	cartao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cartao.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cartao.add_theme_stylebox_override("panel", _criar_estilo(COR_CARTAO, COR_CARTAO_BORDA, 10, 1, 10, 8))
	var coluna: VBoxContainer = VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 4)
	cartao.add_child(coluna)

	var topo: HBoxContainer = HBoxContainer.new()
	topo.add_theme_constant_override("separation", 6)
	coluna.add_child(topo)

	var label_titulo: Label = _criar_rotulo(titulo, 16, COR_DESTAQUE)
	label_titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo.add_child(label_titulo)

	if not subtitulo.is_empty():
		var label_subtitulo: Label = _criar_rotulo(subtitulo, 12, COR_TEXTO)
		label_subtitulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		topo.add_child(label_subtitulo)

	var label_descricao: Label = _criar_rotulo(descricao, 12, COR_TEXTO_SUAVE)
	label_descricao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label_descricao.size_flags_vertical = Control.SIZE_EXPAND_FILL
	coluna.add_child(label_descricao)

	return {
		"painel": cartao,
		"coluna": coluna,
	}


func _criar_rodape_encerrar_dia() -> PanelContainer:
	var rodape: PanelContainer = PanelContainer.new()
	rodape.name = "RodapeEncerrarDia"
	rodape.add_theme_stylebox_override("panel", _criar_estilo(Color(0.12, 0.17, 0.27), COR_DESTAQUE.darkened(0.35), 8, 1, 10, 6))
	var linha: HBoxContainer = HBoxContainer.new()
	linha.add_theme_constant_override("separation", 10)
	rodape.add_child(linha)

	var info: Label = _criar_rotulo(
		"O expediente encerra às 22:00. Depois disso, encerre o dia para ver o resumo e começar o dia seguinte.",
		12,
		COR_TEXTO_SUAVE
	)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	linha.add_child(info)

	_botao_encerrar_dia = Button.new()
	_botao_encerrar_dia.name = "BotaoEncerrarDia"
	_botao_encerrar_dia.text = "Encerrar o Dia (Ir para Amanhã)"
	_botao_encerrar_dia.custom_minimum_size = Vector2(280.0, 36.0)
	_botao_encerrar_dia.disabled = true
	_estilizar_botao(_botao_encerrar_dia, COR_VERDE_BOTAO, Color.WHITE, 13)
	_botao_encerrar_dia.pressed.connect(_solicitar_encerramento_dia)
	linha.add_child(_botao_encerrar_dia)
	return rodape


# ---------------------------------------------------------------------------
# Navegação e atualização da interface
# ---------------------------------------------------------------------------

func _mostrar_tela(indice: int) -> void:
	_tela_atual = clampi(indice, 0, 2)
	if _tela_compras != null:
		_tela_compras.visible = _tela_atual == 0
	if _tela_precos != null:
		_tela_precos.visible = _tela_atual == 1
	if _tela_moveis != null:
		_tela_moveis.visible = _tela_atual == 2

	for i in range(_botoes_aba.size()):
		var botao_aba: Button = _botoes_aba[i]
		if i == _tela_atual:
			_estilizar_botao(botao_aba, COR_ABA_ATIVA, Color.WHITE, 14)
		else:
			_estilizar_botao(botao_aba, Color(0.09, 0.13, 0.21), COR_TEXTO_SUAVE, 14)

	for i in range(_botoes_tarefa.size()):
		var botao_tarefa: Button = _botoes_tarefa[i]
		if i == _tela_atual:
			_estilizar_botao(botao_tarefa, COR_AZUL_BOTAO, Color.WHITE, 12)
		else:
			_estilizar_botao(botao_tarefa, Color(0.12, 0.17, 0.27), COR_TEXTO_SUAVE, 12)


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
		_jogador.call("definir_bloqueado", true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_atualizar_saldo()
	_atualizar_relogio()
	_atualizar_carrinho_ui()
	_atualizar_precos_ui()
	_atualizar_moveis_ui()
	_atualizar_funcionarios_ui()
	_atualizar_botao_encerrar_dia()
	_mostrar_tela(0)
	_definir_status("Encomende caixas, ajuste preços, compre móveis ou contrate um funcionário.")
	if _canvas != null:
		_canvas.visible = true


func fechar_sistema() -> void:
	if not _aberto:
		return
	_aberto = false
	if _canvas != null:
		_canvas.visible = false
	if _jogador != null and is_instance_valid(_jogador) and _jogador.has_method("definir_bloqueado"):
		_jogador.call("definir_bloqueado", false)
	_jogador = null
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _atualizar_relogio() -> void:
	if _label_relogio == null:
		return
	var gm: Node = _obter_game_manager()
	var texto: String = "Dia 1 | 08:00"
	if gm != null:
		var dia: int = _obter_dia_atual()
		var hora: String = "08:00"
		if gm.has_method("obter_hora_formatada"):
			hora = str(gm.call("obter_hora_formatada"))
		texto = "Dia %d | %s" % [dia, hora]
		if _obter_bool_gm(gm, "expediente_encerrado"):
			texto += " (Fechado)"
	if _label_relogio.text != texto:
		_label_relogio.text = texto


func _atualizar_saldo() -> void:
	if _label_saldo == null:
		return
	var gm: Node = _obter_game_manager()
	var saldo: float = 0.0
	if gm != null:
		saldo = _obter_dinheiro_gm(gm)
	var texto: String = "R$ %.2f" % saldo
	if _label_saldo.text != texto:
		_label_saldo.text = texto
	if saldo < -0.004:
		_label_saldo.add_theme_color_override("font_color", COR_LUCRO_NEGATIVO)
	else:
		_label_saldo.add_theme_color_override("font_color", COR_VERDE_TEXTO)


func _definir_status(texto: String) -> void:
	if _label_status != null:
		_label_status.text = texto
		_label_status.tooltip_text = texto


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
			label_total.text = "Total: R$ %.2f" % total
	if _botoes_menos_qtd.has(nome):
		var botao_menos: Button = _botoes_menos_qtd[nome] as Button
		if botao_menos != null:
			botao_menos.disabled = quantidade <= QTD_MINIMA_CAIXAS
	if _botoes_mais_qtd.has(nome):
		var botao_mais: Button = _botoes_mais_qtd[nome] as Button
		if botao_mais != null:
			botao_mais.disabled = quantidade >= QTD_MAXIMA_CAIXAS


# ---------------------------------------------------------------------------
# Carrinho unificado
# ---------------------------------------------------------------------------

func _caixas_carrinho() -> int:
	var total_caixas: int = 0
	for chave in _carrinho.keys():
		total_caixas += maxi(int(_carrinho[chave]), 0)
	return total_caixas


func _total_carrinho() -> float:
	var total: float = 0.0
	for chave in _carrinho.keys():
		var quantidade: int = maxi(int(_carrinho[chave]), 0)
		if quantidade > 0:
			total += float(quantidade) * _custo_caixa_do_produto(str(chave))
	return total


func _atualizar_carrinho_ui() -> void:
	var total: float = _total_carrinho()
	var caixas: int = _caixas_carrinho()
	if _label_resumo_carrinho != null:
		var sufixo: String = "caixa" if caixas == 1 else "caixas"
		_label_resumo_carrinho.text = "Total: R$ %.2f | %d %s" % [total, caixas, sufixo]
	var vazio: bool = caixas <= 0
	if _botao_comprar_carrinho != null:
		_botao_comprar_carrinho.disabled = vazio
	if _botao_limpar_carrinho != null:
		_botao_limpar_carrinho.disabled = vazio


func _adicionar_ao_carrinho(nome: String) -> void:
	var quantidade: int = _obter_quantidade_pedido(nome)
	var atual: int = int(_carrinho.get(nome, 0))
	_carrinho[nome] = atual + quantidade
	_atualizar_carrinho_ui()
	_definir_status("%d caixa(s) de %s adicionada(s) ao carrinho." % [quantidade, nome])


func _limpar_carrinho() -> void:
	for chave in _carrinho.keys():
		_carrinho[chave] = 0
	_atualizar_carrinho_ui()
	_definir_status("Carrinho esvaziado.")


func _comprar_carrinho() -> void:
	var gm: Node = _obter_game_manager()
	if gm == null:
		_definir_status("Sistema de economia indisponível.")
		return

	var caixas: int = _caixas_carrinho()
	if caixas <= 0:
		_definir_status("Seu carrinho está vazio. Adicione caixas antes de comprar.")
		return

	var total_compra: float = _total_carrinho()
	var saldo: float = _obter_dinheiro_gm(gm)
	if saldo + 0.001 < total_compra:
		_definir_status("Saldo insuficiente para finalizar o carrinho (faltam R$ %.2f)." % (total_compra - saldo))
		return

	var caminhao: Node = _obter_caminhao()
	if caminhao == null or (not caminhao.has_method("adicionar_pedido") and not caminhao.has_method("enfileirar_caixas")):
		_definir_status("Caminhão de entrega indisponível no momento.")
		return

	# Instantâneo dos itens na ordem do catálogo para manter a entrega determinística.
	var itens: Array[Dictionary] = []
	for produto in CATALOGO:
		var nome: String = str(produto["nome"])
		var quantidade: int = maxi(int(_carrinho.get(nome, 0)), 0)
		if quantidade > 0:
			itens.append({
				"nome": nome,
				"quantidade": quantidade,
			})
	if itens.is_empty():
		_atualizar_carrinho_ui()
		_definir_status("Seu carrinho está vazio. Adicione caixas antes de comprar.")
		return

	if gm.has_method("adicionar_dinheiro"):
		gm.call("adicionar_dinheiro", -total_compra)

	var agendado: bool = false
	for item in itens:
		var nome_item: String = str(item["nome"])
		var quantidade_item: int = int(item["quantidade"])
		var categoria_item: String = _categoria_do_produto(nome_item)
		var unidades_item: int = _obter_unidades_produto(nome_item)
		if caminhao.has_method("adicionar_pedido"):
			var pedido_agendado: Variant = caminhao.call("adicionar_pedido", nome_item, categoria_item, quantidade_item, unidades_item)
			if bool(pedido_agendado):
				agendado = true
		else:
			caminhao.call("enfileirar_caixas", nome_item, categoria_item, quantidade_item, unidades_item)
			if _obter_bool_gm(gm, "expediente_encerrado"):
				agendado = true
		_carrinho[nome_item] = 0

	_atualizar_carrinho_ui()
	_atualizar_saldo()
	if agendado:
		_definir_status("Compra agendada! %d caixa(s) serão entregues às 08:00 do próximo dia." % caixas)
	else:
		_definir_status("Compra enviada! %d caixa(s) a caminho da loja." % caixas)


# ---------------------------------------------------------------------------
# Móveis, funcionários e ciclo do dia
# ---------------------------------------------------------------------------

func _atualizar_botao_encerrar_dia() -> void:
	if _botao_encerrar_dia == null:
		return
	var encerrado: bool = false
	var gm: Node = _obter_game_manager()
	if gm != null:
		encerrado = _obter_bool_gm(gm, "expediente_encerrado")
	var deve_ficar_desabilitado: bool = not encerrado
	if _botao_encerrar_dia.disabled != deve_ficar_desabilitado:
		_botao_encerrar_dia.disabled = deve_ficar_desabilitado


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
	var gm: Node = _obter_game_manager()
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

	var saldo: float = _obter_dinheiro_gm(gm)
	if saldo + 0.001 < CUSTO_PRATELEIRA:
		_definir_status("Saldo insuficiente para comprar uma Nova Estante (faltam R$ %.2f)." % (CUSTO_PRATELEIRA - saldo))
		return

	if gm.has_method("adicionar_dinheiro"):
		gm.call("adicionar_dinheiro", -CUSTO_PRATELEIRA)

	var prateleira: Variant = PrateleiraScript.new()
	prateleira.name = "Prateleira%d" % (total_prateleiras + 1)
	var posicao_slot: Vector3 = posicoes_expansao[_prateleiras_compradas] as Vector3
	prateleira.position = Vector3(posicao_slot.x, posicao_slot.y, posicao_slot.z)
	prateleira.rotation_degrees = Vector3(0.0, rotacao_expansao_graus, 0.0)
	_prateleiras_compradas += 1
	pai.add_child(prateleira as Node)

	_atualizar_saldo()
	_atualizar_moveis_ui()
	_definir_status("Nova estante instalada no corredor de expansão (%d/%d na loja)." % [total_prateleiras + 1, MAX_PRATELEIRAS])


func _comprar_geladeira() -> void:
	var gm: Node = _obter_game_manager()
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

	var saldo: float = _obter_dinheiro_gm(gm)
	if saldo + 0.001 < CUSTO_GELADEIRA:
		_definir_status("Saldo insuficiente para comprar uma Geladeira de Bebidas (faltam R$ %.2f)." % (CUSTO_GELADEIRA - saldo))
		return

	if gm.has_method("adicionar_dinheiro"):
		gm.call("adicionar_dinheiro", -CUSTO_GELADEIRA)

	var geladeira: Variant = PrateleiraScript.new()
	geladeira.tipo_movel = "geladeira"
	geladeira.name = "Geladeira%d" % (total_geladeiras + 1)
	var posicao_slot: Vector3 = posicoes_geladeiras[_geladeiras_compradas] as Vector3
	geladeira.position = posicao_slot
	_geladeiras_compradas += 1
	pai.add_child(geladeira as Node)

	_atualizar_saldo()
	_atualizar_moveis_ui()
	_definir_status("Geladeira de Bebidas instalada (%d/%d na loja)." % [total_geladeiras + 1, MAX_GELADEIRAS])


func _comprar_repositor() -> void:
	var gm: Node = _obter_game_manager()
	if gm == null:
		_definir_status("Sistema de economia indisponível.")
		return

	if _repositor_contratado or _obter_bool_gm(gm, "repositor_contratado"):
		_definir_status("O Repositor já foi contratado.")
		_atualizar_funcionarios_ui()
		return

	if _obter_dia_atual() < DIA_MINIMO_REPOSITOR:
		_definir_status("O Repositor estará disponível a partir do Dia %d." % DIA_MINIMO_REPOSITOR)
		_atualizar_funcionarios_ui()
		return

	var saldo: float = _obter_dinheiro_gm(gm)
	if saldo + 0.001 < CUSTO_REPOSITOR:
		_definir_status("Saldo insuficiente para contratar o Repositor (faltam R$ %.2f)." % (CUSTO_REPOSITOR - saldo))
		return

	if gm.has_method("adicionar_dinheiro"):
		gm.call("adicionar_dinheiro", -CUSTO_REPOSITOR)
	_repositor_contratado = true
	if gm.has_method("definir_repositor_contratado"):
		gm.call("definir_repositor_contratado", true)
	else:
		gm.set("repositor_contratado", true)

	_atualizar_saldo()
	_atualizar_funcionarios_ui()
	_definir_status("Repositor contratado! Ele abastece prateleiras e geladeiras automaticamente (+R$ %.2f/dia de custo fixo)." % CUSTO_FIXO_REPOSITOR)


func _comprar_operador() -> void:
	var gm: Node = _obter_game_manager()
	if gm == null:
		_definir_status("Sistema de economia indisponível.")
		return

	if _operador_contratado or _obter_bool_gm(gm, "operador_contratado"):
		_definir_status("O Operador de Caixa já foi contratado.")
		_atualizar_funcionarios_ui()
		return

	if _obter_dia_atual() < DIA_MINIMO_OPERADOR:
		_definir_status("O Operador de Caixa estará disponível a partir do Dia %d." % DIA_MINIMO_OPERADOR)
		_atualizar_funcionarios_ui()
		return

	var saldo: float = _obter_dinheiro_gm(gm)
	if saldo + 0.001 < CUSTO_OPERADOR:
		_definir_status("Saldo insuficiente para contratar o Operador de Caixa (faltam R$ %.2f)." % (CUSTO_OPERADOR - saldo))
		return

	if gm.has_method("adicionar_dinheiro"):
		gm.call("adicionar_dinheiro", -CUSTO_OPERADOR)
	_operador_contratado = true
	if gm.has_method("definir_operador_contratado"):
		gm.call("definir_operador_contratado", true)
	else:
		gm.set("operador_contratado", true)

	_atualizar_saldo()
	_atualizar_funcionarios_ui()
	_definir_status("Operador de Caixa contratado! Ele atende a fila automaticamente (+R$ %.2f/dia de custo fixo)." % CUSTO_FIXO_OPERADOR)


func _atualizar_moveis_ui() -> void:
	var total_prateleiras: int = 0
	var total_geladeiras: int = 0
	if is_inside_tree():
		total_prateleiras = get_tree().get_nodes_in_group("prateleira").size()
		total_geladeiras = get_tree().get_nodes_in_group("geladeira").size()
	if _label_moveis != null:
		_label_moveis.text = "Prateleiras na loja: %d/%d" % [total_prateleiras, MAX_PRATELEIRAS]
	if _botao_prateleira != null:
		var limite_prateleiras: bool = total_prateleiras >= MAX_PRATELEIRAS
		_botao_prateleira.disabled = limite_prateleiras
		_botao_prateleira.text = "Limite de Estantes Atingido" if limite_prateleiras else "Comprar Nova Estante"
	if _label_geladeiras != null:
		_label_geladeiras.text = "Geladeiras na loja: %d/%d" % [total_geladeiras, MAX_GELADEIRAS]
	if _botao_geladeira != null:
		var limite_geladeiras: bool = total_geladeiras >= MAX_GELADEIRAS
		_botao_geladeira.disabled = limite_geladeiras
		_botao_geladeira.text = "Limite de Geladeiras Atingido" if limite_geladeiras else "Comprar Geladeira"


func _atualizar_funcionarios_ui() -> void:
	var contratado: bool = _operador_contratado
	var repositor_contratado: bool = _repositor_contratado
	var gm: Node = _obter_game_manager()
	if gm != null and _obter_bool_gm(gm, "operador_contratado"):
		contratado = true
		_operador_contratado = true
	if gm != null and _obter_bool_gm(gm, "repositor_contratado"):
		repositor_contratado = true
		_repositor_contratado = true
	var dia_atual: int = _obter_dia_atual()

	if _label_repositor != null:
		if repositor_contratado:
			_label_repositor.text = "Contratado | Abastece a loja automaticamente (+R$ %.2f/dia)" % CUSTO_FIXO_REPOSITOR
		elif dia_atual < DIA_MINIMO_REPOSITOR:
			_label_repositor.text = "Bloqueado | Disponível a partir do Dia %d" % DIA_MINIMO_REPOSITOR
		else:
			_label_repositor.text = "Não contratado | Custo fixo: R$ %.2f/dia" % CUSTO_FIXO_REPOSITOR
	if _botao_repositor != null:
		if repositor_contratado:
			_botao_repositor.disabled = true
			_botao_repositor.text = "Repositor Contratado"
		elif dia_atual < DIA_MINIMO_REPOSITOR:
			_botao_repositor.disabled = true
			_botao_repositor.text = "Disponível a partir do Dia %d (R$ %.2f)" % [DIA_MINIMO_REPOSITOR, CUSTO_REPOSITOR]
		else:
			_botao_repositor.disabled = false
			_botao_repositor.text = "Contratar Repositor (R$ %.2f)" % CUSTO_REPOSITOR

	if _label_operador != null:
		if contratado:
			_label_operador.text = "Contratado | Atende a fila em 3s (+R$ %.2f/dia)" % CUSTO_FIXO_OPERADOR
		elif dia_atual < DIA_MINIMO_OPERADOR:
			_label_operador.text = "Bloqueado | Disponível a partir do Dia %d" % DIA_MINIMO_OPERADOR
		else:
			_label_operador.text = "Não contratado | Custo fixo: R$ %.2f/dia" % CUSTO_FIXO_OPERADOR
	if _botao_operador != null:
		if contratado:
			_botao_operador.disabled = true
			_botao_operador.text = "Operador de Caixa Contratado"
		elif dia_atual < DIA_MINIMO_OPERADOR:
			_botao_operador.disabled = true
			_botao_operador.text = "Disponível a partir do Dia %d (R$ %.2f)" % [DIA_MINIMO_OPERADOR, CUSTO_OPERADOR]
		else:
			_botao_operador.disabled = false
			_botao_operador.text = "Contratar Operador de Caixa (R$ %.2f)" % CUSTO_OPERADOR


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
				movel.call("definir_preco", novo_preco, nome)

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

		if _labels_custo_unitario.has(nome):
			var label_custo: Label = _labels_custo_unitario[nome] as Label
			if label_custo != null:
				label_custo.text = "R$ %.2f" % custo_unitario

		if _labels_mercado.has(nome):
			var label_mercado: Label = _labels_mercado[nome] as Label
			if label_mercado != null:
				label_mercado.text = "R$ %.2f" % preco_mercado

		var lucro_unitario: float = preco_atual - custo_unitario
		if _labels_lucro.has(nome):
			var label_lucro: Label = _labels_lucro[nome] as Label
			if label_lucro != null:
				if lucro_unitario < -0.004:
					label_lucro.text = "-R$ %.2f" % absf(lucro_unitario)
					label_lucro.add_theme_color_override("font_color", COR_LUCRO_NEGATIVO)
				else:
					label_lucro.text = "R$ %.2f" % lucro_unitario
					var cor_lucro: Color = COR_LUCRO_POSITIVO if lucro_unitario > 0.004 else COR_IMPACTO_NEUTRO
					label_lucro.add_theme_color_override("font_color", cor_lucro)

		var impacto: int = calcular_impacto_vendas(preco_atual, preco_mercado)
		if _labels_impacto.has(nome):
			var label_impacto: Label = _labels_impacto[nome] as Label
			if label_impacto != null:
				var sinal: String = "+" if impacto > 0 else ""
				label_impacto.text = "%s%d%%" % [sinal, impacto]
				label_impacto.add_theme_color_override("font_color", _cor_impacto(impacto))


# ---------------------------------------------------------------------------
# Acesso ao GameManager
# ---------------------------------------------------------------------------

func _obter_bool_gm(gm: Node, propriedade: String) -> bool:
	if gm == null:
		return false
	var valor: Variant = gm.get(propriedade)
	if typeof(valor) == TYPE_BOOL:
		return bool(valor)
	return false


func _obter_dinheiro_gm(gm: Node) -> float:
	if gm == null:
		return 0.0
	var valor: Variant = gm.get("dinheiro")
	if typeof(valor) == TYPE_FLOAT or typeof(valor) == TYPE_INT:
		return float(valor)
	return 0.0


func _obter_dia_atual() -> int:
	var gm: Node = _obter_game_manager()
	if gm == null:
		return 1
	var dia_variant: Variant = gm.get("dia_atual")
	if typeof(dia_variant) == TYPE_INT or typeof(dia_variant) == TYPE_FLOAT:
		return maxi(int(dia_variant), 1)
	return 1


func _obter_game_manager() -> Node:
	if _game_manager != null and is_instance_valid(_game_manager):
		return _game_manager
	if not is_inside_tree():
		return null
	_game_manager = get_tree().get_first_node_in_group("game_manager")
	return _game_manager
