extends CanvasLayer
## Interface gráfica do computador de gestão ("Megastore OS").
## Responsável apenas por construir e atualizar os controles visuais; a lógica
## de economia, preços, carrinho e mundo permanece em scripts/computador.gd.

signal fechar_solicitado
signal tela_selecionada(indice: int)
signal filtro_selecionado(categoria: String)
signal quantidade_pedido_alterada(nome: String, delta: int)
signal produto_adicionado_ao_carrinho(nome: String)
signal compra_carrinho_solicitada
signal limpeza_carrinho_solicitada
signal compra_prateleira_solicitada
signal compra_geladeira_solicitada
signal contrato_repositor_solicitado
signal contrato_operador_solicitado
signal encerramento_dia_solicitado
signal preco_alterado(nome: String, delta: float)

const TexturasProcedurais = preload("res://materials/texturas_procedurais.gd")
const CatalogoProdutos = preload("res://data/catalogo_produtos.gd")
const GerenciadorAudioScript = preload("res://audio/gerenciador_audio.gd")

const TEXTO_ABA_COMPRAS: String = "🛒 Compras"
const TEXTO_ABA_PRECOS: String = "🏷️ Gestão de Preços"
const TEXTO_ABA_MOVEIS: String = "🏗️ Móveis & Equipe"

# Valores exibidos nos cartões de móveis/equipe (mantidos iguais aos de scripts/computador.gd).
const MAX_PRATELEIRAS: int = 8
const CUSTO_PRATELEIRA: float = 80.0
const MAX_GELADEIRAS: int = 3
const CUSTO_GELADEIRA: float = 150.0
const CUSTO_REPOSITOR: float = 450.0
const CUSTO_FIXO_REPOSITOR: float = 50.0
const DIA_MINIMO_REPOSITOR: int = 2
const CUSTO_OPERADOR: float = 600.0
const CUSTO_FIXO_OPERADOR: float = 60.0
const DIA_MINIMO_OPERADOR: int = 3

# Paleta da interface (sem sombras pesadas, apenas cores chapadas e bordas finas).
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
const COR_LUCRO_POSITIVO: Color = Color(0.42, 0.95, 0.50)
const COR_LUCRO_NEGATIVO: Color = Color(1.0, 0.38, 0.38)
const COR_IMPACTO_POSITIVO: Color = Color(0.42, 0.95, 0.50)
const COR_IMPACTO_NEUTRO: Color = Color(1.0, 1.0, 1.0)
const COR_IMPACTO_NEGATIVO: Color = Color(1.0, 0.82, 0.25)
const COR_IMPACTO_PROIBITIVO: Color = Color(1.0, 0.38, 0.38)

var _construido: bool = false
var _filtro_categoria: String = "todos"
var _tela_atual: int = 0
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


## Constrói toda a árvore de controles. Deve ser chamado uma única vez.
func construir() -> void:
	if _construido:
		return
	_construido = true
	name = "InterfaceComputador"
	layer = 10
	visible = false

	var ui: Control = Control.new()
	ui.name = "Painel"
	ui.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var fundo: ColorRect = ColorRect.new()
	fundo.name = "Fundo"
	fundo.color = COR_FUNDO_DESKTOP
	fundo.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(fundo)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Janela centralizada ocupando ~88% da tela, com moldura escura de monitor.
	var painel: PanelContainer = PanelContainer.new()
	painel.name = "Janela"
	var estilo_janela: StyleBoxFlat = _criar_estilo(COR_JANELA, COR_MOLDURA_MONITOR, 12, 4, 6, 6)
	painel.add_theme_stylebox_override("panel", estilo_janela)
	ui.add_child(painel)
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
	botao_fechar.pressed.connect(_ao_pressionar_fechar)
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
		botao.pressed.connect(_ao_pressionar_aba.bind(i))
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
		botao.pressed.connect(_ao_pressionar_aba.bind(i))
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

	for produto: Dictionary in CatalogoProdutos.CATALOGO:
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
		botao_filtro.pressed.connect(_ao_pressionar_filtro.bind(chave))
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
	_botao_comprar_carrinho.pressed.connect(_ao_pressionar_comprar_carrinho)
	linha.add_child(_botao_comprar_carrinho)

	_botao_limpar_carrinho = Button.new()
	_botao_limpar_carrinho.name = "BotaoLimparCarrinho"
	_botao_limpar_carrinho.text = "LIMPAR"
	_botao_limpar_carrinho.custom_minimum_size = Vector2(90.0, 30.0)
	_estilizar_botao(_botao_limpar_carrinho, COR_LARANJA_BOTAO, Color.WHITE, 13)
	_botao_limpar_carrinho.pressed.connect(_ao_pressionar_limpar_carrinho)
	linha.add_child(_botao_limpar_carrinho)

	return barra


func _criar_cartao_produto(produto: Dictionary) -> PanelContainer:
	var nome: String = str(produto["nome"])
	var marca: String = str(produto.get("marca", nome))
	var custo_caixa: float = float(produto["custo"])
	var unidades: int = int(produto.get("unidades", CatalogoProdutos.UNIDADES_POR_CAIXA))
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

	var label_movel: Label = _criar_rotulo("Móvel: %s" % CatalogoProdutos.obter_movel(nome), 12, COR_TEXTO_SUAVE)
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
	botao_menos.pressed.connect(_ao_pressionar_quantidade.bind(nome, -1))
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
	botao_mais.pressed.connect(_ao_pressionar_quantidade.bind(nome, 1))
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
	botao_adicionar.pressed.connect(_ao_pressionar_adicionar.bind(nome))
	coluna.add_child(botao_adicionar)

	return cartao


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
	for produto: Dictionary in CatalogoProdutos.CATALOGO:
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
	botao_menos.pressed.connect(_ao_pressionar_preco.bind(nome, -CatalogoProdutos.PASSO_PRECO))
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
	botao_mais.pressed.connect(_ao_pressionar_preco.bind(nome, CatalogoProdutos.PASSO_PRECO))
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
		"R$ %.2f" % CUSTO_PRATELEIRA,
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
	_botao_prateleira.pressed.connect(_ao_pressionar_comprar_prateleira)
	coluna_estante.add_child(_botao_prateleira)
	linha_moveis.add_child(painel_estante)

	# Cartão: Geladeira de Bebidas.
	var base_geladeira: Dictionary = _criar_cartao_aquisicao(
		"Geladeira de Bebidas",
		"R$ %.2f" % CUSTO_GELADEIRA,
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
	_botao_geladeira.pressed.connect(_ao_pressionar_comprar_geladeira)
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
	_botao_repositor.pressed.connect(_ao_pressionar_contratar_repositor)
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
	_botao_operador.pressed.connect(_ao_pressionar_contratar_operador)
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
	_botao_encerrar_dia.pressed.connect(_ao_pressionar_encerrar_dia)
	linha.add_child(_botao_encerrar_dia)
	return rodape


# ---------------------------------------------------------------------------
# Handlers internos dos controles (apenas emitem os sinais para o controlador)
# ---------------------------------------------------------------------------

func _obter_gerenciador_audio() -> GerenciadorAudioScript:
	if not is_inside_tree():
		return null
	var no: Node = get_tree().get_first_node_in_group("gerenciador_audio")
	if no == null:
		return null
	return no as GerenciadorAudioScript


func _tocar_clique_ui() -> void:
	var audio: GerenciadorAudioScript = _obter_gerenciador_audio()
	if audio != null:
		audio.tocar_clique_ui()


func _ao_pressionar_fechar() -> void:
	_tocar_clique_ui()
	fechar_solicitado.emit()


func _ao_pressionar_aba(indice: int) -> void:
	_tocar_clique_ui()
	tela_selecionada.emit(indice)


func _ao_pressionar_filtro(categoria: String) -> void:
	_tocar_clique_ui()
	filtro_selecionado.emit(categoria)


func _ao_pressionar_quantidade(nome: String, delta: int) -> void:
	_tocar_clique_ui()
	quantidade_pedido_alterada.emit(nome, delta)


func _ao_pressionar_adicionar(nome: String) -> void:
	_tocar_clique_ui()
	produto_adicionado_ao_carrinho.emit(nome)


func _ao_pressionar_comprar_carrinho() -> void:
	_tocar_clique_ui()
	compra_carrinho_solicitada.emit()


func _ao_pressionar_limpar_carrinho() -> void:
	_tocar_clique_ui()
	limpeza_carrinho_solicitada.emit()


func _ao_pressionar_comprar_prateleira() -> void:
	_tocar_clique_ui()
	compra_prateleira_solicitada.emit()


func _ao_pressionar_comprar_geladeira() -> void:
	_tocar_clique_ui()
	compra_geladeira_solicitada.emit()


func _ao_pressionar_contratar_repositor() -> void:
	_tocar_clique_ui()
	contrato_repositor_solicitado.emit()


func _ao_pressionar_contratar_operador() -> void:
	_tocar_clique_ui()
	contrato_operador_solicitado.emit()


func _ao_pressionar_encerrar_dia() -> void:
	_tocar_clique_ui()
	encerramento_dia_solicitado.emit()


func _ao_pressionar_preco(nome: String, delta: float) -> void:
	_tocar_clique_ui()
	preco_alterado.emit(nome, delta)


# ---------------------------------------------------------------------------
# Atualização de estado da interface
# ---------------------------------------------------------------------------

## Exibe uma das três telas (0 = Compras, 1 = Preços, 2 = Móveis & Equipe).
func mostrar_tela(indice: int) -> void:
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


func aplicar_filtro(categoria: String) -> void:
	_filtro_categoria = categoria
	for produto: Dictionary in CatalogoProdutos.CATALOGO:
		var nome: String = str(produto["nome"])
		var categoria_produto: String = CatalogoProdutos.obter_categoria(nome)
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


func atualizar_relogio(texto: String) -> void:
	if _label_relogio == null:
		return
	if _label_relogio.text != texto:
		_label_relogio.text = texto


func atualizar_saldo(saldo: float) -> void:
	if _label_saldo == null:
		return
	var texto: String = "R$ %.2f" % saldo
	if _label_saldo.text != texto:
		_label_saldo.text = texto
	if saldo < -0.004:
		_label_saldo.add_theme_color_override("font_color", COR_LUCRO_NEGATIVO)
	else:
		_label_saldo.add_theme_color_override("font_color", COR_VERDE_TEXTO)


func definir_status(texto: String) -> void:
	if _label_status != null:
		_label_status.text = texto
		_label_status.tooltip_text = texto


func atualizar_carrinho(total: float, caixas: int) -> void:
	if _label_resumo_carrinho != null:
		var sufixo: String = "caixa" if caixas == 1 else "caixas"
		_label_resumo_carrinho.text = "Total: R$ %.2f | %d %s" % [total, caixas, sufixo]
	var vazio: bool = caixas <= 0
	if _botao_comprar_carrinho != null:
		_botao_comprar_carrinho.disabled = vazio
	if _botao_limpar_carrinho != null:
		_botao_limpar_carrinho.disabled = vazio


func atualizar_linha_pedido(nome: String, quantidade: int, total: float, quantidade_minima: int, quantidade_maxima: int) -> void:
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
			botao_menos.disabled = quantidade <= quantidade_minima
	if _botoes_mais_qtd.has(nome):
		var botao_mais: Button = _botoes_mais_qtd[nome] as Button
		if botao_mais != null:
			botao_mais.disabled = quantidade >= quantidade_maxima


## Recebe um dicionário nome -> {preco, custo_unitario, mercado, lucro, impacto}.
func atualizar_precos(estado_por_produto: Dictionary) -> void:
	for produto: Dictionary in CatalogoProdutos.CATALOGO:
		var nome: String = str(produto["nome"])
		if not estado_por_produto.has(nome):
			continue
		var dados_variant: Variant = estado_por_produto[nome]
		if typeof(dados_variant) != TYPE_DICTIONARY:
			continue
		var dados: Dictionary = dados_variant as Dictionary
		var preco_atual: float = float(dados.get("preco", 0.0))
		var custo_unitario: float = float(dados.get("custo_unitario", 0.0))
		var preco_mercado: float = float(dados.get("mercado", 0.0))
		var lucro_unitario: float = float(dados.get("lucro", 0.0))
		var impacto: int = int(dados.get("impacto", 0))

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

		if _labels_impacto.has(nome):
			var label_impacto: Label = _labels_impacto[nome] as Label
			if label_impacto != null:
				var sinal: String = "+" if impacto > 0 else ""
				label_impacto.text = "%s%d%%" % [sinal, impacto]
				label_impacto.add_theme_color_override("font_color", _cor_impacto(impacto))


func _cor_impacto(impacto: int) -> Color:
	if impacto > 0:
		return COR_IMPACTO_POSITIVO
	if impacto == 0:
		return COR_IMPACTO_NEUTRO
	if impacto <= CatalogoProdutos.IMPACTO_MINIMO:
		return COR_IMPACTO_PROIBITIVO
	return COR_IMPACTO_NEGATIVO


func atualizar_moveis(total_prateleiras: int, max_prateleiras: int, total_geladeiras: int, max_geladeiras: int) -> void:
	if _label_moveis != null:
		_label_moveis.text = "Prateleiras na loja: %d/%d" % [total_prateleiras, max_prateleiras]
	if _botao_prateleira != null:
		var limite_prateleiras: bool = total_prateleiras >= max_prateleiras
		_botao_prateleira.disabled = limite_prateleiras
		_botao_prateleira.text = "Limite de Estantes Atingido" if limite_prateleiras else "Comprar Nova Estante"
	if _label_geladeiras != null:
		_label_geladeiras.text = "Geladeiras na loja: %d/%d" % [total_geladeiras, max_geladeiras]
	if _botao_geladeira != null:
		var limite_geladeiras: bool = total_geladeiras >= max_geladeiras
		_botao_geladeira.disabled = limite_geladeiras
		_botao_geladeira.text = "Limite de Geladeiras Atingido" if limite_geladeiras else "Comprar Geladeira"


func atualizar_repositor(dia_atual: int, contratado: bool, custo: float, custo_fixo: float, dia_minimo: int) -> void:
	if _label_repositor != null:
		if contratado:
			_label_repositor.text = "Contratado | Abastece a loja automaticamente (+R$ %.2f/dia)" % custo_fixo
		elif dia_atual < dia_minimo:
			_label_repositor.text = "Bloqueado | Disponível a partir do Dia %d" % dia_minimo
		else:
			_label_repositor.text = "Não contratado | Custo fixo: R$ %.2f/dia" % custo_fixo
	if _botao_repositor != null:
		if contratado:
			_botao_repositor.disabled = true
			_botao_repositor.text = "Repositor Contratado"
		elif dia_atual < dia_minimo:
			_botao_repositor.disabled = true
			_botao_repositor.text = "Disponível a partir do Dia %d (R$ %.2f)" % [dia_minimo, custo]
		else:
			_botao_repositor.disabled = false
			_botao_repositor.text = "Contratar Repositor (R$ %.2f)" % custo


func atualizar_operador(dia_atual: int, contratado: bool, custo: float, custo_fixo: float, dia_minimo: int) -> void:
	if _label_operador != null:
		if contratado:
			_label_operador.text = "Contratado | Atende a fila em 3s (+R$ %.2f/dia)" % custo_fixo
		elif dia_atual < dia_minimo:
			_label_operador.text = "Bloqueado | Disponível a partir do Dia %d" % dia_minimo
		else:
			_label_operador.text = "Não contratado | Custo fixo: R$ %.2f/dia" % custo_fixo
	if _botao_operador != null:
		if contratado:
			_botao_operador.disabled = true
			_botao_operador.text = "Operador de Caixa Contratado"
		elif dia_atual < dia_minimo:
			_botao_operador.disabled = true
			_botao_operador.text = "Disponível a partir do Dia %d (R$ %.2f)" % [dia_minimo, custo]
		else:
			_botao_operador.disabled = false
			_botao_operador.text = "Contratar Operador de Caixa (R$ %.2f)" % custo


func atualizar_botao_encerrar_dia(encerrado: bool) -> void:
	if _botao_encerrar_dia == null:
		return
	var deve_ficar_desabilitado: bool = not encerrado
	if _botao_encerrar_dia.disabled != deve_ficar_desabilitado:
		_botao_encerrar_dia.disabled = deve_ficar_desabilitado
