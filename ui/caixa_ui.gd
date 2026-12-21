extends CanvasLayer
## Interface da caixa registradora: lista de itens da compra, teclado numérico
## para pagamento em cartão e gaveta de cédulas/moedas para cálculo de troco.
## Apenas constrói e atualiza os controles visuais; a lógica de fila,
## pagamento e troco fica em scripts/caixa_registradora.gd.

signal fechar_solicitado
signal bipar_solicitado
signal digito_pressionado(digito: String)
signal virgula_pressionada
signal limpar_cartao_solicitado
signal confirmar_cartao_solicitado
signal valor_gaveta_adicionado(valor: float)
signal valor_gaveta_subtraido(valor: float)
signal zerar_troco_solicitado
signal confirmar_dinheiro_solicitado

const ALTURA_MAXIMA_LISTA_ITENS: float = 110.0
const ALTURA_LINHA_ITEM: float = 20.0
const GerenciadorAudioScript = preload("res://audio/gerenciador_audio.gd")
const TexturasProcedurais = preload("res://materials/texturas_procedurais.gd")

# Gaveta de dinheiro: fileira superior de cédulas e fileira inferior de moedas.
const VALORES_CEDULAS: Array[float] = [2.0, 5.0, 10.0, 20.0, 50.0]
const TEXTOS_CEDULAS: Array[String] = ["R$ 2", "R$ 5", "R$ 10", "R$ 20", "R$ 50"]
const CORES_CEDULAS: Array[Color] = [
	Color(0.62, 0.75, 0.88),
	Color(0.76, 0.67, 0.90),
	Color(0.91, 0.58, 0.53),
	Color(0.96, 0.84, 0.44),
	Color(0.87, 0.68, 0.40),
]
const BORDAS_CEDULAS: Array[Color] = [
	Color(0.30, 0.44, 0.60),
	Color(0.44, 0.35, 0.62),
	Color(0.60, 0.26, 0.22),
	Color(0.64, 0.50, 0.14),
	Color(0.53, 0.36, 0.15),
]

const VALORES_MOEDAS: Array[float] = [0.05, 0.10, 0.25, 0.50, 1.0]
const TEXTOS_MOEDAS: Array[String] = ["5¢", "10¢", "25¢", "50¢", "R$ 1"]
const CORES_MOEDAS: Array[Color] = [
	Color(0.82, 0.54, 0.38),
	Color(0.92, 0.78, 0.40),
	Color(0.95, 0.84, 0.48),
	Color(0.84, 0.87, 0.90),
	Color(0.93, 0.84, 0.55),
]
const BORDAS_MOEDAS: Array[Color] = [
	Color(0.54, 0.31, 0.20),
	Color(0.62, 0.47, 0.15),
	Color(0.66, 0.51, 0.17),
	Color(0.54, 0.58, 0.62),
	Color(0.72, 0.76, 0.80),
]

var _construido: bool = false
var _painel: PanelContainer = null
var _painel_leitura: VBoxContainer = null
var _titulo_cesta: Label = null
var _cartao_item: PanelContainer = null
var _icone_proximo_item: TextureRect = null
var _label_nome_item: Label = null
var _label_preco_item: Label = null
var _botao_bipar: Button = null
var _label_aviso_pagamento: Label = null
var _titulo_itens: Label = null
var _rolagem_itens: ScrollContainer = null
var _lista_itens: VBoxContainer = null
var _label_total: Label = null
var _label_forma: Label = null
var _secao_cartao: VBoxContainer = null
var _label_valor_digitado: Label = null
var _secao_dinheiro: VBoxContainer = null
var _label_entregue: Label = null
var _label_troco_necessario: Label = null
var _label_troco_selecionado: Label = null
var _gaveta: PanelContainer = null
var _botao_confirmar_dinheiro: Button = null
var _label_status: Label = null
var _pagamento_liberado: bool = false
var _forma_pagamento_atual: String = "Cartão"


## Constrói toda a árvore de controles. Deve ser chamado uma única vez.
func construir() -> void:
	if _construido:
		return
	_construido = true
	name = "InterfaceCaixa"
	layer = 10
	visible = false

	var ui: Control = Control.new()
	ui.name = "PainelAtendimento"
	ui.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var fundo: ColorRect = ColorRect.new()
	fundo.name = "Fundo"
	fundo.color = Color(0.0, 0.0, 0.0, 0.55)
	fundo.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(fundo)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centro: CenterContainer = CenterContainer.new()
	centro.name = "Centro"
	ui.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var painel: PanelContainer = PanelContainer.new()
	painel.name = "Janela"
	_painel = painel
	painel.custom_minimum_size = Vector2(600.0, 0.0)
	var estilo: StyleBoxFlat = StyleBoxFlat.new()
	estilo.bg_color = Color(0.11, 0.13, 0.17, 0.97)
	estilo.border_color = Color(0.35, 0.75, 0.55)
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(10)
	estilo.set_content_margin_all(14)
	painel.add_theme_stylebox_override("panel", estilo)
	centro.add_child(painel)

	var coluna: VBoxContainer = VBoxContainer.new()
	coluna.name = "Conteudo"
	coluna.custom_minimum_size = Vector2(560.0, 0.0)
	coluna.add_theme_constant_override("separation", 8)
	painel.add_child(coluna)

	var titulo: Label = _criar_rotulo("Caixa Registradora - Atendimento", 22, Color(1.0, 0.88, 0.35))
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(titulo)

	_montar_painel_leitura(coluna)

	_titulo_itens = _criar_rotulo("Cupom Fiscal", 14, Color(0.75, 0.80, 0.88))
	_titulo_itens.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(_titulo_itens)

	# A lista fica dentro de um scroll compacto: nunca cresce além da tela,
	# mesmo quando o cliente leva todos os produtos disponíveis.
	_rolagem_itens = ScrollContainer.new()
	_rolagem_itens.name = "RolagemItens"
	_rolagem_itens.custom_minimum_size = Vector2(0.0, ALTURA_MAXIMA_LISTA_ITENS)
	_rolagem_itens.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rolagem_itens.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rolagem_itens.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	coluna.add_child(_rolagem_itens)

	_lista_itens = VBoxContainer.new()
	_lista_itens.name = "ListaItens"
	_lista_itens.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista_itens.add_theme_constant_override("separation", 0)
	_rolagem_itens.add_child(_lista_itens)

	coluna.add_child(HSeparator.new())

	_label_total = _criar_rotulo("Total a Pagar: R$ 0.00", 20, Color(1.0, 0.88, 0.35))
	_label_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(_label_total)

	_label_forma = _criar_rotulo("Forma de pagamento: Cartão", 16, Color(0.68, 0.95, 0.70))
	_label_forma.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(_label_forma)

	coluna.add_child(HSeparator.new())

	_label_aviso_pagamento = _criar_rotulo("Passe todos os produtos no leitor para cobrar", 16, Color(1.0, 0.82, 0.35))
	_label_aviso_pagamento.name = "AvisoPagamento"
	_label_aviso_pagamento.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_aviso_pagamento.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coluna.add_child(_label_aviso_pagamento)

	_montar_secao_cartao(coluna)
	_montar_secao_dinheiro(coluna)

	coluna.add_child(HSeparator.new())

	_label_status = _criar_rotulo("", 14, Color(0.88, 0.92, 1.0))
	_label_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coluna.add_child(_label_status)

	var botao_sair: Button = _criar_botao("Sair do Caixa [ESC]", Vector2(220.0, 38.0))
	botao_sair.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	botao_sair.pressed.connect(_ao_pressionar_sair)
	coluna.add_child(botao_sair)


func _criar_rotulo(texto: String, tamanho_fonte: int, cor: Color) -> Label:
	var label: Label = Label.new()
	label.text = texto
	label.add_theme_font_size_override("font_size", tamanho_fonte)
	label.add_theme_color_override("font_color", cor)
	return label


func _criar_botao(texto: String, minimo: Vector2) -> Button:
	var botao: Button = Button.new()
	botao.text = texto
	botao.custom_minimum_size = minimo
	return botao


## Painel/esteira de leitura: mostra o próximo item da cesta e o botão de bipar.
func _montar_painel_leitura(coluna: VBoxContainer) -> void:
	_painel_leitura = VBoxContainer.new()
	_painel_leitura.name = "PainelLeitura"
	_painel_leitura.add_theme_constant_override("separation", 6)
	coluna.add_child(_painel_leitura)

	_titulo_cesta = _criar_rotulo("Itens na Cesta (Restantes: 0)", 16, Color(0.75, 0.90, 1.0))
	_titulo_cesta.name = "TituloCesta"
	_titulo_cesta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_painel_leitura.add_child(_titulo_cesta)

	_cartao_item = PanelContainer.new()
	_cartao_item.name = "CartaoProximoItem"
	_cartao_item.mouse_filter = Control.MOUSE_FILTER_STOP
	_cartao_item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_cartao_item.tooltip_text = "Clique para passar o produto no leitor"
	var estilo_cartao: StyleBoxFlat = StyleBoxFlat.new()
	estilo_cartao.bg_color = Color(0.15, 0.20, 0.25)
	estilo_cartao.border_color = Color(0.35, 0.65, 0.85)
	estilo_cartao.set_border_width_all(2)
	estilo_cartao.set_corner_radius_all(8)
	estilo_cartao.set_content_margin_all(10)
	_cartao_item.add_theme_stylebox_override("panel", estilo_cartao)
	_cartao_item.gui_input.connect(_ao_clique_cartao_item)
	_painel_leitura.add_child(_cartao_item)

	var linha: HBoxContainer = HBoxContainer.new()
	linha.name = "ConteudoItem"
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_theme_constant_override("separation", 12)
	_cartao_item.add_child(linha)

	_icone_proximo_item = TextureRect.new()
	_icone_proximo_item.name = "IconeProximoItem"
	_icone_proximo_item.custom_minimum_size = Vector2(56.0, 56.0)
	_icone_proximo_item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icone_proximo_item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icone_proximo_item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	linha.add_child(_icone_proximo_item)

	var textos: VBoxContainer = VBoxContainer.new()
	textos.name = "TextosItem"
	textos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textos.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(textos)

	_label_nome_item = _criar_rotulo("", 18, Color(1.0, 1.0, 1.0))
	_label_nome_item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	textos.add_child(_label_nome_item)

	_label_preco_item = _criar_rotulo("", 15, Color(1.0, 0.88, 0.35))
	_label_preco_item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	textos.add_child(_label_preco_item)

	_botao_bipar = _criar_botao("BIPAR ITEM [ESPAÇO]", Vector2(420.0, 52.0))
	_botao_bipar.name = "BotaoBiparItem"
	_botao_bipar.focus_mode = Control.FOCUS_NONE
	_botao_bipar.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_botao_bipar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_botao_bipar.add_theme_font_size_override("font_size", 20)
	_botao_bipar.add_theme_color_override("font_color", Color(0.05, 0.10, 0.06))
	_botao_bipar.add_theme_color_override("font_hover_color", Color(0.05, 0.10, 0.06))
	_botao_bipar.add_theme_color_override("font_pressed_color", Color(0.05, 0.10, 0.06))
	_botao_bipar.add_theme_color_override("font_focus_color", Color(0.05, 0.10, 0.06))
	var estilo_normal: StyleBoxFlat = _criar_estilo_gaveta(Color(0.45, 0.88, 0.55), Color(0.22, 0.58, 0.30), 8, 2)
	var estilo_hover: StyleBoxFlat = _criar_estilo_gaveta(Color(0.55, 0.95, 0.64), Color(0.26, 0.66, 0.35), 8, 2)
	var estilo_pressed: StyleBoxFlat = _criar_estilo_gaveta(Color(0.36, 0.78, 0.46), Color(0.22, 0.58, 0.30), 8, 2)
	_botao_bipar.add_theme_stylebox_override("normal", estilo_normal)
	_botao_bipar.add_theme_stylebox_override("hover", estilo_hover)
	_botao_bipar.add_theme_stylebox_override("pressed", estilo_pressed)
	_botao_bipar.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_botao_bipar.pressed.connect(_ao_pressionar_bipar)
	_painel_leitura.add_child(_botao_bipar)


func _montar_secao_cartao(coluna: VBoxContainer) -> void:
	_secao_cartao = VBoxContainer.new()
	_secao_cartao.name = "SecaoCartao"
	_secao_cartao.add_theme_constant_override("separation", 8)
	coluna.add_child(_secao_cartao)

	_label_valor_digitado = _criar_rotulo("Valor digitado: R$ 0.00", 19, Color(1.0, 1.0, 1.0))
	_label_valor_digitado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_secao_cartao.add_child(_label_valor_digitado)

	var teclado: GridContainer = GridContainer.new()
	teclado.name = "TecladoNumerico"
	teclado.columns = 3
	teclado.add_theme_constant_override("h_separation", 8)
	teclado.add_theme_constant_override("v_separation", 6)
	teclado.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_secao_cartao.add_child(teclado)

	for numero in range(1, 10):
		var texto_numero: String = str(numero)
		var botao_numero: Button = _criar_botao(texto_numero, Vector2(130.0, 40.0))
		botao_numero.pressed.connect(_ao_pressionar_digito.bind(texto_numero))
		teclado.add_child(botao_numero)

	var botao_virgula: Button = _criar_botao(",", Vector2(130.0, 40.0))
	botao_virgula.name = "BotaoVirgula"
	botao_virgula.pressed.connect(_ao_pressionar_virgula)
	teclado.add_child(botao_virgula)

	var botao_zero: Button = _criar_botao("0", Vector2(130.0, 40.0))
	botao_zero.pressed.connect(_ao_pressionar_digito.bind("0"))
	teclado.add_child(botao_zero)

	var botao_limpar: Button = _criar_botao("Limpar", Vector2(130.0, 40.0))
	botao_limpar.pressed.connect(_ao_pressionar_limpar)
	teclado.add_child(botao_limpar)

	var botao_confirmar: Button = _criar_botao("Confirmar", Vector2(260.0, 42.0))
	botao_confirmar.name = "BotaoConfirmarCartao"
	botao_confirmar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	botao_confirmar.pressed.connect(_ao_pressionar_confirmar_cartao)
	_secao_cartao.add_child(botao_confirmar)


func _criar_estilo_gaveta(cor_fundo: Color, cor_borda: Color, raio: int, largura_borda: int) -> StyleBoxFlat:
	var estilo: StyleBoxFlat = StyleBoxFlat.new()
	estilo.bg_color = cor_fundo
	estilo.border_color = cor_borda
	estilo.set_border_width_all(largura_borda)
	estilo.set_corner_radius_all(raio)
	estilo.content_margin_left = 4.0
	estilo.content_margin_right = 4.0
	estilo.content_margin_top = 2.0
	estilo.content_margin_bottom = 2.0
	return estilo


## Cria um botão de cédula/moeda da gaveta. Clique esquerdo soma o valor e
## clique direito subtrai, o que facilita corrigir uma nota clicada a mais.
func _criar_botao_valor(texto: String, valor: float, cor: Color, cor_borda: Color, raio: int, tamanho_fonte: int, minimo: Vector2) -> Button:
	var botao: Button = Button.new()
	botao.text = texto
	botao.custom_minimum_size = minimo
	botao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	botao.focus_mode = Control.FOCUS_NONE
	botao.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	botao.tooltip_text = "%s\nClique esquerdo: adicionar\nClique direito: subtrair" % texto

	var cor_texto: Color = Color(0.07, 0.08, 0.10)
	if cor.get_luminance() < 0.55:
		cor_texto = Color(1.0, 1.0, 1.0)
	botao.add_theme_font_size_override("font_size", tamanho_fonte)
	botao.add_theme_color_override("font_color", cor_texto)
	botao.add_theme_color_override("font_hover_color", cor_texto)
	botao.add_theme_color_override("font_pressed_color", cor_texto)
	botao.add_theme_color_override("font_focus_color", cor_texto)
	botao.add_theme_stylebox_override("normal", _criar_estilo_gaveta(cor, cor_borda, raio, 2))
	botao.add_theme_stylebox_override("hover", _criar_estilo_gaveta(cor.lightened(0.12), cor_borda.lightened(0.18), raio, 2))
	botao.add_theme_stylebox_override("pressed", _criar_estilo_gaveta(cor.darkened(0.12), cor_borda, raio, 2))
	botao.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	botao.pressed.connect(_ao_pressionar_valor.bind(valor))
	botao.gui_input.connect(_ao_clique_gaveta.bind(valor))
	return botao


func _montar_gaveta_dinheiro(pai: VBoxContainer) -> void:
	_gaveta = PanelContainer.new()
	_gaveta.name = "GavetaDinheiro"
	var estilo: StyleBoxFlat = StyleBoxFlat.new()
	estilo.bg_color = Color(0.16, 0.17, 0.20)
	estilo.border_color = Color(0.30, 0.32, 0.37)
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(8)
	estilo.set_content_margin_all(10)
	_gaveta.add_theme_stylebox_override("panel", estilo)
	pai.add_child(_gaveta)

	var divisorias: VBoxContainer = VBoxContainer.new()
	divisorias.name = "Divisorias"
	divisorias.add_theme_constant_override("separation", 6)
	_gaveta.add_child(divisorias)

	# Fileira superior: cédulas do Real em formato retangular.
	var fileira_cedulas: HBoxContainer = HBoxContainer.new()
	fileira_cedulas.name = "FileiraCedulas"
	fileira_cedulas.add_theme_constant_override("separation", 8)
	divisorias.add_child(fileira_cedulas)

	for i in range(VALORES_CEDULAS.size()):
		var botao_cedula: Button = _criar_botao_valor(
			TEXTOS_CEDULAS[i],
			VALORES_CEDULAS[i],
			CORES_CEDULAS[i],
			BORDAS_CEDULAS[i],
			5,
			20,
			Vector2(0.0, 52.0)
		)
		botao_cedula.name = "Cedula_%d" % i
		fileira_cedulas.add_child(botao_cedula)

	# Fileira inferior: moedas circulares do Real.
	var fileira_moedas: HBoxContainer = HBoxContainer.new()
	fileira_moedas.name = "FileiraMoedas"
	fileira_moedas.add_theme_constant_override("separation", 8)
	divisorias.add_child(fileira_moedas)

	for i in range(VALORES_MOEDAS.size()):
		var celula: CenterContainer = CenterContainer.new()
		celula.name = "CompartimentoMoeda_%d" % i
		celula.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fileira_moedas.add_child(celula)

		var botao_moeda: Button = _criar_botao_valor(
			TEXTOS_MOEDAS[i],
			VALORES_MOEDAS[i],
			CORES_MOEDAS[i],
			BORDAS_MOEDAS[i],
			26,
			15,
			Vector2(52.0, 52.0)
		)
		botao_moeda.name = "Moeda_%d" % i
		botao_moeda.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		celula.add_child(botao_moeda)

	var dica: Label = _criar_rotulo("Clique: somar • Clique direito: subtrair", 12, Color(0.70, 0.74, 0.80))
	dica.name = "DicaGaveta"
	dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	divisorias.add_child(dica)


func _montar_secao_dinheiro(coluna: VBoxContainer) -> void:
	_secao_dinheiro = VBoxContainer.new()
	_secao_dinheiro.name = "SecaoDinheiro"
	_secao_dinheiro.add_theme_constant_override("separation", 6)
	coluna.add_child(_secao_dinheiro)

	_label_entregue = _criar_rotulo("Cliente entregou: R$ 0.00", 16, Color(1.0, 1.0, 1.0))
	_label_entregue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_secao_dinheiro.add_child(_label_entregue)

	_label_troco_necessario = _criar_rotulo("Troco Necessário: R$ 0.00", 17, Color(1.0, 0.88, 0.35))
	_label_troco_necessario.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_secao_dinheiro.add_child(_label_troco_necessario)

	_label_troco_selecionado = _criar_rotulo("Troco Selecionado: R$ 0.00", 17, Color(0.68, 0.95, 0.70))
	_label_troco_selecionado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_secao_dinheiro.add_child(_label_troco_selecionado)

	_montar_gaveta_dinheiro(_secao_dinheiro)

	var linha_botoes: HBoxContainer = HBoxContainer.new()
	linha_botoes.name = "BotoesDinheiro"
	linha_botoes.add_theme_constant_override("separation", 10)
	linha_botoes.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_secao_dinheiro.add_child(linha_botoes)

	var botao_zerar: Button = _criar_botao("Zerar Troco", Vector2(190.0, 40.0))
	botao_zerar.name = "BotaoZerarTroco"
	botao_zerar.pressed.connect(_ao_pressionar_zerar_troco)
	linha_botoes.add_child(botao_zerar)

	_botao_confirmar_dinheiro = _criar_botao("Confirmar Pagamento", Vector2(250.0, 40.0))
	_botao_confirmar_dinheiro.name = "BotaoConfirmarDinheiro"
	_botao_confirmar_dinheiro.pressed.connect(_ao_pressionar_confirmar_dinheiro)
	linha_botoes.add_child(_botao_confirmar_dinheiro)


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


func _ao_pressionar_sair() -> void:
	_tocar_clique_ui()
	fechar_solicitado.emit()


func _ao_pressionar_bipar() -> void:
	bipar_solicitado.emit()


## Clique no cartão do próximo item também passa o produto no leitor.
func _ao_clique_cartao_item(evento: InputEvent) -> void:
	if not (evento is InputEventMouseButton):
		return
	var clique: InputEventMouseButton = evento as InputEventMouseButton
	if not clique.pressed or clique.button_index != MOUSE_BUTTON_LEFT:
		return
	bipar_solicitado.emit()
	if is_inside_tree():
		get_viewport().set_input_as_handled()


func _ao_pressionar_digito(digito: String) -> void:
	_tocar_clique_ui()
	digito_pressionado.emit(digito)


func _ao_pressionar_virgula() -> void:
	_tocar_clique_ui()
	virgula_pressionada.emit()


func _ao_pressionar_limpar() -> void:
	_tocar_clique_ui()
	limpar_cartao_solicitado.emit()


func _ao_pressionar_confirmar_cartao() -> void:
	_tocar_clique_ui()
	confirmar_cartao_solicitado.emit()


func _ao_pressionar_valor(valor: float) -> void:
	_tocar_clique_ui()
	valor_gaveta_adicionado.emit(valor)


## Clique direito em cédulas e moedas da gaveta subtrai o valor.
func _ao_clique_gaveta(evento: InputEvent, valor: float) -> void:
	if not (evento is InputEventMouseButton):
		return
	var clique: InputEventMouseButton = evento as InputEventMouseButton
	if not clique.pressed or clique.button_index != MOUSE_BUTTON_RIGHT:
		return
	_tocar_clique_ui()
	valor_gaveta_subtraido.emit(valor)
	if is_inside_tree():
		get_viewport().set_input_as_handled()


func _ao_pressionar_zerar_troco() -> void:
	_tocar_clique_ui()
	zerar_troco_solicitado.emit()


func _ao_pressionar_confirmar_dinheiro() -> void:
	_tocar_clique_ui()
	confirmar_dinheiro_solicitado.emit()


# ---------------------------------------------------------------------------
# Atualização de estado da interface
# ---------------------------------------------------------------------------

## Agrupa itens iguais (mesmo nome e mesmo preço unitário) para não estourar a
## altura da lista quando o cliente leva 15 ou 20 unidades.
func _agrupar_itens(itens: Array) -> Array[Dictionary]:
	var grupos: Array[Dictionary] = []
	var posicoes: Dictionary = {}
	for item_variant in itens:
		if typeof(item_variant) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = item_variant as Dictionary
		var nome: String = str(item.get("nome", "Produto"))
		var preco: float = float(item.get("preco", 0.0))
		var chave: String = "%s|%d" % [nome, roundi(preco * 100.0)]
		if posicoes.has(chave):
			var indice: int = int(posicoes[chave])
			grupos[indice]["quantidade"] = int(grupos[indice]["quantidade"]) + 1
		else:
			posicoes[chave] = grupos.size()
			grupos.append({
				"nome": nome,
				"preco": preco,
				"quantidade": 1,
			})
	return grupos


func atualizar_itens(itens: Array) -> void:
	if _lista_itens == null:
		return

	for filho in _lista_itens.get_children():
		_lista_itens.remove_child(filho)
		filho.queue_free()

	var grupos: Array[Dictionary] = _agrupar_itens(itens)
	var total_unidades: int = 0

	for grupo in grupos:
		var nome: String = str(grupo["nome"])
		var quantidade: int = int(grupo["quantidade"])
		var subtotal: float = float(grupo["preco"]) * float(quantidade)
		total_unidades += quantidade
		var texto: String = "%s x%d — R$ %.2f" % [nome, quantidade, subtotal]
		var linha: Label = _criar_rotulo(texto, 15, Color(0.92, 0.94, 0.98))
		linha.name = "ItemCompra"
		linha.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		linha.custom_minimum_size = Vector2(0.0, ALTURA_LINHA_ITEM)
		linha.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_lista_itens.add_child(linha)

	if _titulo_itens != null:
		if total_unidades > 0:
			_titulo_itens.text = "Cupom Fiscal (%d itens)" % total_unidades
		else:
			_titulo_itens.text = "Cupom Fiscal"

	_ajustar_altura_lista_itens(grupos.size())


## Mantém o scroll curto quando há poucos itens e limita em ALTURA_MAXIMA_LISTA_ITENS.
func _ajustar_altura_lista_itens(linhas: int) -> void:
	if _rolagem_itens == null:
		return
	var altura: float = float(clampi(linhas, 1, 5)) * ALTURA_LINHA_ITEM + 4.0
	altura = clampf(altura, ALTURA_LINHA_ITEM + 4.0, ALTURA_MAXIMA_LISTA_ITENS)
	_rolagem_itens.custom_minimum_size = Vector2(0.0, altura)


func atualizar_resumo(total: float, forma_pagamento: String) -> void:
	_forma_pagamento_atual = forma_pagamento
	if _label_total != null:
		_label_total.text = "Total a Pagar: R$ %.2f" % total
	if _label_forma != null:
		_label_forma.text = "Forma de pagamento: %s" % forma_pagamento
	_atualizar_visibilidade_pagamento()


## Atualiza a etapa de leitura: painel da cesta, aviso, total parcial e
## liberação/bloqueio da área de pagamento.
func atualizar_leitura(pendentes: Array[Dictionary], total_parcial: float, total_final: float, liberado: bool) -> void:
	_pagamento_liberado = liberado
	var restantes: int = pendentes.size()

	if _painel_leitura != null:
		_painel_leitura.visible = restantes > 0
	if _titulo_cesta != null:
		_titulo_cesta.text = "Itens na Cesta (Restantes: %d)" % restantes
	if _botao_bipar != null:
		_botao_bipar.disabled = restantes <= 0

	if restantes > 0:
		var proximo: Dictionary = pendentes[0]
		var nome: String = str(proximo.get("nome", "Produto"))
		var preco: float = float(proximo.get("preco", 0.0))
		if _label_nome_item != null:
			_label_nome_item.text = nome
		if _label_preco_item != null:
			_label_preco_item.text = "Preço unitário: R$ %.2f" % preco
		if _icone_proximo_item != null:
			_icone_proximo_item.texture = TexturasProcedurais.obter_icone_produto(nome)

	if _label_aviso_pagamento != null:
		if restantes > 0:
			_label_aviso_pagamento.text = "Passe todos os produtos no leitor para cobrar"
			_label_aviso_pagamento.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35))
		else:
			_label_aviso_pagamento.text = "Todos os itens bipados! Receba o pagamento:"
			_label_aviso_pagamento.add_theme_color_override("font_color", Color(0.68, 0.95, 0.70))

	if _label_total != null:
		if restantes > 0:
			_label_total.text = "Total Parcial: R$ %.2f" % total_parcial
		else:
			_label_total.text = "Total a Pagar: R$ %.2f" % total_final

	_atualizar_visibilidade_pagamento()


func _atualizar_visibilidade_pagamento() -> void:
	var pagamento_cartao: bool = _forma_pagamento_atual == "Cartão"
	if _secao_cartao != null:
		_secao_cartao.visible = _pagamento_liberado and pagamento_cartao
	if _secao_dinheiro != null:
		_secao_dinheiro.visible = _pagamento_liberado and not pagamento_cartao


func atualizar_cartao(valor_digitado: float) -> void:
	if _label_valor_digitado == null:
		return
	_label_valor_digitado.text = "Valor digitado: R$ %.2f" % valor_digitado


func atualizar_dinheiro(entregue: float, troco_necessario: float, troco_selecionado: float, pode_confirmar: bool) -> void:
	if _label_entregue != null:
		_label_entregue.text = "Cliente entregou: R$ %.2f" % entregue
	if _label_troco_necessario != null:
		_label_troco_necessario.text = "Troco Necessário: R$ %.2f" % troco_necessario
	if _label_troco_selecionado != null:
		_label_troco_selecionado.text = "Troco Selecionado: R$ %.2f" % troco_selecionado
	if _botao_confirmar_dinheiro != null:
		_botao_confirmar_dinheiro.disabled = not pode_confirmar


func definir_status(texto: String) -> void:
	if _label_status != null:
		_label_status.text = texto
