extends StaticBody3D
## Balcão com caixa registradora. Organiza a fila de clientes e abre a tela de
## atendimento: pagamento em Cartão (teclado numérico) ou Dinheiro (cálculo de troco).

const TAMANHO_BALCAO = Vector3(1.8, 1.0, 0.8)
const TAMANHO_REGISTRADORA = Vector3(0.55, 0.35, 0.45)
const TAMANHO_VISOR = Vector3(0.38, 0.2, 0.04)
const POSICAO_FRENTE_LOCAL = Vector3(0.0, 0.0, 0.95)
const ESPACO_FILA = 0.85
const PONTO_APROXIMACAO_LOCAL = Vector3(0.0, 0.0, 3.6)

const NOTAS_ENTREGA = [20.0, 50.0, 100.0]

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

const ALTURA_MAXIMA_LISTA_ITENS: float = 110.0
const ALTURA_LINHA_ITEM: float = 20.0
const TOLERANCIA_VALOR = 0.005
const MAX_DIGITOS_CARTAO = 6
const MAX_CASAS_DECIMAIS_CARTAO: int = 2
const TEMPO_ATENDIMENTO_OPERADOR: float = 3.0
const POSICAO_OPERADOR_LOCAL: Vector3 = Vector3(0.0, 0.0, -0.78)
const COR_OPERADOR_CORPO: Color = Color(0.12, 0.45, 0.52)
const COR_OPERADOR_PELE: Color = Color(0.86, 0.68, 0.54)

# Cliente que está na frente da fila (pode ainda estar caminhando até o balcão).
var cliente_atual = null

var _fila: Array = []
var _game_manager = null
var _ponto_saida_atendimento: Vector3 = Vector3.ZERO
var _operador_npc: Node3D = null
var _cliente_operador = null
var _tempo_operador: float = 0.0

# Estado da tela de atendimento.
var _atendimento_aberto: bool = false
var _jogador = null
var _cliente_atendido = null
var _forma_pagamento: String = "Cartão"
var _total: float = 0.0
var _entregue: float = 0.0
var _troco_necessario: float = 0.0
var _troco_selecionado: float = 0.0
var _entrada_cartao: String = ""

# Nós da interface.
var _canvas: CanvasLayer
var _ui: Control
var _painel: PanelContainer
var _titulo_itens: Label
var _rolagem_itens: ScrollContainer
var _lista_itens: VBoxContainer
var _label_total: Label
var _label_forma: Label
var _secao_cartao: VBoxContainer
var _label_valor_digitado: Label
var _secao_dinheiro: VBoxContainer
var _label_entregue: Label
var _label_troco_necessario: Label
var _label_troco_selecionado: Label
var _gaveta: PanelContainer
var _botao_confirmar_dinheiro: Button
var _label_status: Label


func _ready() -> void:
	add_to_group("caixa")
	collision_layer = 1
	collision_mask = 1
	_garantir_estrutura()
	_garantir_colisao()
	_montar_interface()
	atualizar_pontos_atendimento()


func _process(delta: float) -> void:
	_atualizar_operador_npc()
	if not _operador_ativo():
		_cliente_operador = null
		_tempo_operador = 0.0
		return
	if _atendimento_aberto:
		return

	_limpar_fila_invalida()
	var cliente = cliente_atual
	if cliente == null or not is_instance_valid(cliente):
		_cliente_operador = null
		_tempo_operador = 0.0
		return
	if not cliente.tem_itens() or not cliente.esta_no_balcao():
		_cliente_operador = null
		_tempo_operador = 0.0
		return

	if cliente != _cliente_operador:
		_cliente_operador = cliente
		_tempo_operador = 0.0
	_tempo_operador += delta
	if _tempo_operador >= TEMPO_ATENDIMENTO_OPERADOR:
		_atender_cliente_operador(cliente)


func _operador_ativo() -> bool:
	var gm = _obter_game_manager()
	return gm != null and bool(gm.operador_contratado)


func _atualizar_operador_npc() -> void:
	var ativo: bool = _operador_ativo()
	if ativo and (_operador_npc == null or not is_instance_valid(_operador_npc)):
		_criar_operador_npc()
	elif not ativo and _operador_npc != null and is_instance_valid(_operador_npc):
		_operador_npc.queue_free()
		_operador_npc = null


func _criar_operador_npc() -> void:
	var npc: Node3D = Node3D.new()
	npc.name = "OperadorCaixa"
	npc.position = POSICAO_OPERADOR_LOCAL
	add_child(npc)

	var corpo: MeshInstance3D = MeshInstance3D.new()
	corpo.name = "Corpo"
	var capsula: CapsuleMesh = CapsuleMesh.new()
	capsula.radius = 0.28
	capsula.height = 1.25
	corpo.mesh = capsula
	corpo.position = Vector3(0.0, 0.62, 0.0)
	corpo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	corpo.material_override = _criar_material(COR_OPERADOR_CORPO)
	npc.add_child(corpo)

	var cabeca: MeshInstance3D = MeshInstance3D.new()
	cabeca.name = "Cabeca"
	var esfera: SphereMesh = SphereMesh.new()
	esfera.radius = 0.22
	esfera.height = 0.44
	cabeca.mesh = esfera
	cabeca.position = Vector3(0.0, 1.46, 0.0)
	cabeca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cabeca.material_override = _criar_material(COR_OPERADOR_PELE)
	npc.add_child(cabeca)

	var etiqueta: Label3D = Label3D.new()
	etiqueta.name = "EtiquetaOperador"
	etiqueta.text = "Operador de Caixa"
	etiqueta.position = Vector3(0.0, 2.0, 0.0)
	etiqueta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	etiqueta.font_size = 28
	etiqueta.pixel_size = 0.005
	etiqueta.outline_size = 8
	etiqueta.modulate = Color(0.78, 0.93, 1.0)
	etiqueta.outline_modulate = Color(0.0, 0.0, 0.0, 0.9)
	npc.add_child(etiqueta)

	_operador_npc = npc


func _atender_cliente_operador(cliente) -> void:
	if cliente == null or not is_instance_valid(cliente):
		_cliente_operador = null
		_tempo_operador = 0.0
		return

	var total: float = float(cliente.valor_total())
	if total > 0.0:
		var gm = _obter_game_manager()
		if gm != null:
			gm.adicionar_dinheiro(total)
			if gm.has_method("registrar_cliente_atendido"):
				gm.registrar_cliente_atendido()
	remover_da_fila(cliente)
	cliente.iniciar_saida()
	_cliente_operador = null
	_tempo_operador = 0.0


func _garantir_estrutura() -> void:
	if get_node_or_null("Balcao") == null:
		var balcao := MeshInstance3D.new()
		balcao.name = "Balcao"
		var mesh_balcao := BoxMesh.new()
		mesh_balcao.size = TAMANHO_BALCAO
		balcao.mesh = mesh_balcao
		balcao.position = Vector3(0.0, TAMANHO_BALCAO.y * 0.5, 0.0)
		balcao.material_override = _criar_material(Color(0.32, 0.36, 0.42))
		add_child(balcao)

	if get_node_or_null("Registradora") == null:
		var registradora := MeshInstance3D.new()
		registradora.name = "Registradora"
		var mesh_registradora := BoxMesh.new()
		mesh_registradora.size = TAMANHO_REGISTRADORA
		registradora.mesh = mesh_registradora
		registradora.position = Vector3(0.0, TAMANHO_BALCAO.y + TAMANHO_REGISTRADORA.y * 0.5, 0.0)
		registradora.material_override = _criar_material(Color(0.12, 0.13, 0.16))
		add_child(registradora)

	if get_node_or_null("Visor") == null:
		var visor := MeshInstance3D.new()
		visor.name = "Visor"
		var mesh_visor := BoxMesh.new()
		mesh_visor.size = TAMANHO_VISOR
		visor.mesh = mesh_visor
		visor.position = Vector3(0.0, TAMANHO_BALCAO.y + TAMANHO_REGISTRADORA.y + 0.11, 0.0)
		visor.rotation_degrees = Vector3(-15.0, 0.0, 0.0)
		visor.material_override = _criar_material(Color(0.35, 0.85, 0.45))
		add_child(visor)


func _garantir_colisao() -> void:
	# Balcão sólido: uma caixa de colisão cobrindo toda a largura e profundidade.
	var colisao_balcao: CollisionShape3D = get_node_or_null("ColisaoBalcao") as CollisionShape3D
	if colisao_balcao == null:
		colisao_balcao = CollisionShape3D.new()
		colisao_balcao.name = "ColisaoBalcao"
		add_child(colisao_balcao)
	var forma_balcao: BoxShape3D = colisao_balcao.shape as BoxShape3D
	if forma_balcao == null:
		forma_balcao = BoxShape3D.new()
		colisao_balcao.shape = forma_balcao
	forma_balcao.size = TAMANHO_BALCAO
	colisao_balcao.position = Vector3(0.0, TAMANHO_BALCAO.y * 0.5, 0.0)
	colisao_balcao.disabled = false

	# Ajuda o raio de interação do jogador a atingir o balcão mesmo mirando na registradora.
	var colisao_registradora: CollisionShape3D = get_node_or_null("ColisaoRegistradora") as CollisionShape3D
	if colisao_registradora == null:
		colisao_registradora = CollisionShape3D.new()
		colisao_registradora.name = "ColisaoRegistradora"
		add_child(colisao_registradora)
	var forma_registradora: BoxShape3D = colisao_registradora.shape as BoxShape3D
	if forma_registradora == null:
		forma_registradora = BoxShape3D.new()
		colisao_registradora.shape = forma_registradora
	forma_registradora.size = Vector3(0.6, 0.55, 0.5)
	colisao_registradora.position = Vector3(0.0, TAMANHO_BALCAO.y + 0.225, 0.0)
	colisao_registradora.disabled = false


func _criar_material(cor: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = cor
	material.roughness = 0.9
	return material


## Coloca o cliente no fim da fila e retorna a posição dele (0 = frente do balcão).
func entrar_na_fila(cliente) -> int:
	if cliente == null:
		return -1
	_limpar_fila_invalida()
	var indice: int = _fila.find(cliente)
	if indice == -1:
		_fila.append(cliente)
		indice = _fila.size() - 1
	if cliente_atual == null:
		cliente_atual = _fila[0]
	return indice


func indice_na_fila(cliente) -> int:
	return _fila.find(cliente)


func remover_da_fila(cliente) -> void:
	var indice: int = _fila.find(cliente)
	if indice == -1:
		return
	_fila.remove_at(indice)
	if cliente_atual == cliente:
		if _fila.is_empty():
			cliente_atual = null
		else:
			cliente_atual = _fila[0]


func posicao_na_fila(indice: int) -> Vector3:
	return obter_ponto_fila(indice)


## Ponto global de espera na fila, calculado a partir da posição e rotação
## atuais do balcão (global_transform), indexado a partir de 0 (frente).
func obter_ponto_fila(indice_fila: int) -> Vector3:
	var i: int = maxi(indice_fila, 0)
	var ponto_local: Vector3 = Vector3(0.0, 0.0, POSICAO_FRENTE_LOCAL.z + float(i) * ESPACO_FILA)
	return global_transform.origin + global_transform.basis * ponto_local


## Ponto global ao lado da frente do balcão para o cliente sair após o
## atendimento sem atravessar o móvel, acompanhando posição e rotação atuais.
func obter_ponto_saida_caixa() -> Vector3:
	var lateral: float = TAMANHO_BALCAO.x * 0.5 + 0.85
	var ponto_local: Vector3 = Vector3(lateral, 0.0, POSICAO_FRENTE_LOCAL.z)
	return global_transform.origin + global_transform.basis * ponto_local


## Recalcula os pontos de atendimento após o jogador mover ou girar o caixa.
func atualizar_pontos_atendimento() -> void:
	_ponto_saida_atendimento = obter_ponto_saida_caixa()


func ponto_aproximacao() -> Vector3:
	return global_transform.origin + global_transform.basis * PONTO_APROXIMACAO_LOCAL


func pode_cobrar() -> bool:
	_limpar_fila_invalida()
	if _atendimento_aberto:
		return false
	if cliente_atual == null:
		return false
	if not cliente_atual.tem_itens():
		return false
	return bool(cliente_atual.esta_no_balcao())


## Cobrança direta, sem interface (mantida para compatibilidade e testes).
func cobrar() -> bool:
	_limpar_fila_invalida()
	if not pode_cobrar():
		return false

	var cliente = cliente_atual
	var total: float = float(cliente.valor_total())
	if total <= 0.0:
		return false

	var game_manager = _obter_game_manager()
	if game_manager != null:
		game_manager.adicionar_dinheiro(total)
		if game_manager.has_method("registrar_cliente_atendido"):
			game_manager.registrar_cliente_atendido()

	remover_da_fila(cliente)
	cliente.iniciar_saida()
	return true


func _obter_game_manager():
	if _game_manager != null and is_instance_valid(_game_manager):
		return _game_manager
	_game_manager = get_tree().get_first_node_in_group("game_manager")
	return _game_manager


func _limpar_fila_invalida() -> void:
	var fila_valida: Array = []
	for cliente in _fila:
		if is_instance_valid(cliente):
			fila_valida.append(cliente)
	_fila = fila_valida

	if cliente_atual != null and (not is_instance_valid(cliente_atual) or not _fila.has(cliente_atual)):
		cliente_atual = null
	if cliente_atual == null and not _fila.is_empty():
		cliente_atual = _fila[0]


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


func _montar_interface() -> void:
	_canvas = CanvasLayer.new()
	_canvas.name = "InterfaceCaixa"
	_canvas.layer = 10
	_canvas.visible = false
	add_child(_canvas)

	_ui = Control.new()
	_ui.name = "PainelAtendimento"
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

	_titulo_itens = _criar_rotulo("Itens da Compra", 14, Color(0.75, 0.80, 0.88))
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

	_montar_secao_cartao(coluna)
	_montar_secao_dinheiro(coluna)

	coluna.add_child(HSeparator.new())

	_label_status = _criar_rotulo("", 14, Color(0.88, 0.92, 1.0))
	_label_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coluna.add_child(_label_status)

	var botao_sair: Button = _criar_botao("Sair do Caixa [ESC]", Vector2(220.0, 38.0))
	botao_sair.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	botao_sair.pressed.connect(fechar_atendimento)
	coluna.add_child(botao_sair)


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
		botao_numero.pressed.connect(_ao_digitar_digito.bind(texto_numero))
		teclado.add_child(botao_numero)

	var botao_virgula: Button = _criar_botao(",", Vector2(130.0, 40.0))
	botao_virgula.name = "BotaoVirgula"
	botao_virgula.pressed.connect(_ao_digitar_virgula)
	teclado.add_child(botao_virgula)

	var botao_zero: Button = _criar_botao("0", Vector2(130.0, 40.0))
	botao_zero.pressed.connect(_ao_digitar_digito.bind("0"))
	teclado.add_child(botao_zero)

	var botao_limpar: Button = _criar_botao("Limpar", Vector2(130.0, 40.0))
	botao_limpar.pressed.connect(_ao_limpar_cartao)
	teclado.add_child(botao_limpar)

	var botao_confirmar: Button = _criar_botao("Confirmar", Vector2(260.0, 42.0))
	botao_confirmar.name = "BotaoConfirmarCartao"
	botao_confirmar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	botao_confirmar.pressed.connect(_ao_confirmar_cartao)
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

	botao.pressed.connect(_adicionar_troco.bind(valor))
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
	botao_zerar.pressed.connect(_ao_zerar_troco)
	linha_botoes.add_child(botao_zerar)

	_botao_confirmar_dinheiro = _criar_botao("Confirmar Pagamento", Vector2(250.0, 40.0))
	_botao_confirmar_dinheiro.name = "BotaoConfirmarDinheiro"
	_botao_confirmar_dinheiro.pressed.connect(_ao_confirmar_dinheiro)
	linha_botoes.add_child(_botao_confirmar_dinheiro)


func _unhandled_input(event: InputEvent) -> void:
	if not _atendimento_aberto:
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
		fechar_atendimento()
		get_viewport().set_input_as_handled()
		return
	if _forma_pagamento != "Cartão":
		return
	var codigo_digitado: int = tecla_evento.unicode
	if tecla == KEY_COMMA or tecla == KEY_PERIOD or tecla == KEY_KP_PERIOD or codigo_digitado == 44 or codigo_digitado == 46:
		_ao_digitar_virgula()
		get_viewport().set_input_as_handled()
		return
	if tecla >= KEY_0 and tecla <= KEY_9:
		_ao_digitar_digito(str(tecla - KEY_0))
		get_viewport().set_input_as_handled()
		return
	if codigo_digitado >= 48 and codigo_digitado <= 57:
		_ao_digitar_digito(str(codigo_digitado - 48))
		get_viewport().set_input_as_handled()


## Abre a tela de atendimento para o cliente que está esperando no balcão.
## Retorna true se a tela foi aberta.
func abrir_atendimento(player_ref: Node) -> bool:
	if _atendimento_aberto:
		return false
	_limpar_fila_invalida()
	if not pode_cobrar():
		return false

	var cliente = cliente_atual
	var total_cliente: float = float(cliente.valor_total())
	if total_cliente <= 0.0:
		return false

	_cliente_atendido = cliente
	_jogador = player_ref
	_total = total_cliente

	# Forma de pagamento sorteada para o cliente (Cartão ou Dinheiro).
	var forma_sorteada = cliente.get("forma_pagamento")
	_forma_pagamento = ""
	if typeof(forma_sorteada) == TYPE_STRING:
		_forma_pagamento = str(forma_sorteada)
	if _forma_pagamento != "Cartão" and _forma_pagamento != "Dinheiro":
		_forma_pagamento = "Cartão" if randi() % 2 == 0 else "Dinheiro"

	_entrada_cartao = ""
	_troco_selecionado = 0.0
	_entregue = _calcular_nota_entregue(_total)
	_troco_necessario = maxf(_entregue - _total, 0.0)

	_preencher_atendimento(cliente)
	_atendimento_aberto = true
	if _jogador != null and is_instance_valid(_jogador) and _jogador.has_method("definir_bloqueado"):
		_jogador.definir_bloqueado(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _canvas != null:
		_canvas.visible = true
	return true


## Fecha a tela sem finalizar o cliente (botão "Sair do Caixa" ou ESC).
func fechar_atendimento() -> void:
	if not _atendimento_aberto:
		return
	_atendimento_aberto = false
	if _canvas != null:
		_canvas.visible = false
	if _jogador != null and is_instance_valid(_jogador) and _jogador.has_method("definir_bloqueado"):
		_jogador.definir_bloqueado(false)
	_jogador = null
	_cliente_atendido = null
	_entrada_cartao = ""
	_troco_selecionado = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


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


func _preencher_lista_itens(cliente) -> void:
	if _lista_itens == null:
		return

	for filho in _lista_itens.get_children():
		_lista_itens.remove_child(filho)
		filho.queue_free()

	var itens: Array = []
	if cliente != null and is_instance_valid(cliente):
		itens = cliente.itens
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
			_titulo_itens.text = "Itens da Compra (%d itens)" % total_unidades
		else:
			_titulo_itens.text = "Itens da Compra"

	_ajustar_altura_lista_itens(grupos.size())


## Mantém o scroll curto quando há poucos itens e limita em ALTURA_MAXIMA_LISTA_ITENS.
func _ajustar_altura_lista_itens(linhas: int) -> void:
	if _rolagem_itens == null:
		return
	var altura: float = float(clampi(linhas, 1, 5)) * ALTURA_LINHA_ITEM + 4.0
	altura = clampf(altura, ALTURA_LINHA_ITEM + 4.0, ALTURA_MAXIMA_LISTA_ITENS)
	_rolagem_itens.custom_minimum_size = Vector2(0.0, altura)


func _preencher_atendimento(cliente) -> void:
	_preencher_lista_itens(cliente)

	if _label_total != null:
		_label_total.text = "Total a Pagar: R$ %.2f" % _total
	if _label_forma != null:
		_label_forma.text = "Forma de pagamento: %s" % _forma_pagamento

	var pagamento_cartao: bool = _forma_pagamento == "Cartão"
	if _secao_cartao != null:
		_secao_cartao.visible = pagamento_cartao
	if _secao_dinheiro != null:
		_secao_dinheiro.visible = not pagamento_cartao

	_atualizar_ui_cartao()
	_atualizar_ui_dinheiro()

	if pagamento_cartao:
		_definir_status("Digite o valor exato da compra e clique em Confirmar.")
	else:
		_definir_status("Selecione as notas e moedas para formar o troco necessário.")


func _em_centavos(valor: float) -> int:
	return roundi(valor * 100.0)


func _valor_cartao_digitado() -> float:
	if _entrada_cartao.is_empty():
		return 0.0
	var texto: String = _entrada_cartao.replace(",", ".")
	if texto.ends_with("."):
		texto += "0"
	if not texto.is_valid_float():
		return 0.0
	return float(texto)


func _atualizar_ui_cartao() -> void:
	if _label_valor_digitado == null:
		return
	_label_valor_digitado.text = "Valor digitado: R$ %.2f" % _valor_cartao_digitado()


func _atualizar_ui_dinheiro() -> void:
	if _label_entregue != null:
		_label_entregue.text = "Cliente entregou: R$ %.2f" % _entregue
	if _label_troco_necessario != null:
		_label_troco_necessario.text = "Troco Necessário: R$ %.2f" % _troco_necessario
	if _label_troco_selecionado != null:
		_label_troco_selecionado.text = "Troco Selecionado: R$ %.2f" % _troco_selecionado
	if _botao_confirmar_dinheiro != null:
		_botao_confirmar_dinheiro.disabled = _em_centavos(_troco_selecionado) != _em_centavos(_troco_necessario)


func _ao_digitar_digito(digito: String) -> void:
	if not _atendimento_aberto or _forma_pagamento != "Cartão":
		return
	if not digito.is_valid_int():
		return
	var posicao_virgula: int = _entrada_cartao.find(",")
	if posicao_virgula >= 0:
		var casas_decimais: int = _entrada_cartao.length() - posicao_virgula - 1
		if casas_decimais >= MAX_CASAS_DECIMAIS_CARTAO:
			return
	else:
		if _entrada_cartao == "0":
			_entrada_cartao = ""
		if _entrada_cartao.length() >= MAX_DIGITOS_CARTAO:
			return
	_entrada_cartao += digito
	_atualizar_ui_cartao()
	_definir_status("")


func _ao_digitar_virgula() -> void:
	if not _atendimento_aberto or _forma_pagamento != "Cartão":
		return
	if _entrada_cartao.contains(","):
		return
	if _entrada_cartao.is_empty():
		_entrada_cartao = "0,"
	else:
		_entrada_cartao += ","
	_atualizar_ui_cartao()
	_definir_status("")


func _ao_limpar_cartao() -> void:
	if not _atendimento_aberto or _forma_pagamento != "Cartão":
		return
	_entrada_cartao = ""
	_atualizar_ui_cartao()
	_definir_status("Valor apagado. Digite novamente o valor da compra.")


func _ao_confirmar_cartao() -> void:
	if not _atendimento_aberto or _forma_pagamento != "Cartão":
		return
	if _entrada_cartao.is_empty():
		_definir_status("Digite o valor da compra antes de confirmar.")
		return
	var valor_digitado: float = _valor_cartao_digitado()
	var total_compra: float = _total
	if roundi(valor_digitado * 100.0) != roundi(total_compra * 100.0):
		_definir_status("Valor incorreto. O total a pagar é R$ %.2f." % _total)
		return
	_finalizar_atendimento()


func _adicionar_troco(valor: float) -> void:
	if not _atendimento_aberto or _forma_pagamento != "Dinheiro":
		return
	_troco_selecionado = float(_em_centavos(_troco_selecionado + valor)) / 100.0
	_atualizar_ui_dinheiro()
	_definir_status(_mensagem_troco())


## Clique direito na gaveta: subtrai o valor da cédula/moeda sem ficar negativo.
func _remover_troco(valor: float) -> void:
	if not _atendimento_aberto or _forma_pagamento != "Dinheiro":
		return
	var centavos_atual: int = _em_centavos(_troco_selecionado)
	if centavos_atual <= 0:
		_definir_status("Troco já estava zerado. Nada foi subtraído.")
		return
	var centavos_valor: int = _em_centavos(valor)
	var centavos_novo: int = maxi(centavos_atual - centavos_valor, 0)
	_troco_selecionado = float(centavos_novo) / 100.0
	_atualizar_ui_dinheiro()
	var subtraido: float = float(centavos_atual - centavos_novo) / 100.0
	if centavos_novo == 0 and centavos_atual < centavos_valor:
		_definir_status("Subtraído R$ %.2f (troco zerado)." % subtraido)
	else:
		_definir_status("Subtraído R$ %.2f do troco. %s" % [subtraido, _mensagem_troco()])


func _mensagem_troco() -> String:
	var diferenca_centavos: int = _em_centavos(_troco_necessario) - _em_centavos(_troco_selecionado)
	if diferenca_centavos == 0:
		return "Troco correto! Clique em Confirmar Pagamento."
	if diferenca_centavos > 0:
		return "Ainda faltam R$ %.2f no troco." % (float(diferenca_centavos) / 100.0)
	return "O troco passou do necessário em R$ %.2f. Clique direito para subtrair ou use Zerar Troco." % (float(-diferenca_centavos) / 100.0)


## Clique direito em cédulas e moedas da gaveta subtrai o valor.
func _ao_clique_gaveta(evento: InputEvent, valor: float) -> void:
	if not (evento is InputEventMouseButton):
		return
	var clique: InputEventMouseButton = evento as InputEventMouseButton
	if not clique.pressed or clique.button_index != MOUSE_BUTTON_RIGHT:
		return
	_remover_troco(valor)
	get_viewport().set_input_as_handled()


func _ao_zerar_troco() -> void:
	if not _atendimento_aberto or _forma_pagamento != "Dinheiro":
		return
	_troco_selecionado = 0.0
	_atualizar_ui_dinheiro()
	if _em_centavos(_troco_necessario) == 0:
		_definir_status("Troco correto! Clique em Confirmar Pagamento.")
	else:
		_definir_status("Troco zerado. Selecione R$ %.2f." % _troco_necessario)


func _ao_confirmar_dinheiro() -> void:
	if not _atendimento_aberto or _forma_pagamento != "Dinheiro":
		return
	if _em_centavos(_troco_selecionado) != _em_centavos(_troco_necessario):
		_definir_status("Troco incorreto. O troco necessário é R$ %.2f." % _troco_necessario)
		return
	_finalizar_atendimento()


## Menor nota de R$ 20, R$ 50 ou R$ 100 que cobre o total (acima de R$ 100, múltiplo de 100).
func _calcular_nota_entregue(total: float) -> float:
	for nota in NOTAS_ENTREGA:
		var valor_nota: float = float(nota)
		if total <= valor_nota + TOLERANCIA_VALOR:
			return valor_nota
	return ceil((total - TOLERANCIA_VALOR) / 100.0) * 100.0


func _finalizar_atendimento() -> void:
	var cliente = _cliente_atendido
	if cliente == null or not is_instance_valid(cliente):
		fechar_atendimento()
		return

	var total_venda: float = _total
	var game_manager = _obter_game_manager()
	if game_manager != null and total_venda > 0.0:
		game_manager.adicionar_dinheiro(total_venda)
		if game_manager.has_method("registrar_cliente_atendido"):
			game_manager.registrar_cliente_atendido()

	remover_da_fila(cliente)
	cliente.iniciar_saida()
	fechar_atendimento()


func _definir_status(texto: String) -> void:
	if _label_status != null:
		_label_status.text = texto
