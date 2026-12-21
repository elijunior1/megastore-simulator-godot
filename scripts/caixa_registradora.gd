extends StaticBody3D
## Balcão com caixa registradora. Organiza a fila de clientes e comanda a tela
## de atendimento (construída em ui/caixa_ui.gd): pagamento em Cartão (teclado
## numérico) ou Dinheiro (cálculo de troco) e operador automático.

const CaixaUIScript = preload("res://ui/caixa_ui.gd")
const GerenciadorAudioScript = preload("res://audio/gerenciador_audio.gd")

const TAMANHO_BALCAO = Vector3(1.8, 1.0, 0.8)
const TAMANHO_REGISTRADORA = Vector3(0.55, 0.35, 0.45)
const TAMANHO_VISOR = Vector3(0.38, 0.2, 0.04)
const POSICAO_FRENTE_LOCAL = Vector3(0.0, 0.0, 0.95)
const ESPACO_FILA = 0.85
const PONTO_APROXIMACAO_LOCAL = Vector3(0.0, 0.0, 3.6)

const NOTAS_ENTREGA: Array[float] = [20.0, 50.0, 100.0]
const TOLERANCIA_VALOR: float = 0.005
const MAX_DIGITOS_CARTAO: int = 6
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
var _total_bipado: float = 0.0
var _entregue: float = 0.0
var _troco_necessario: float = 0.0
var _troco_selecionado: float = 0.0
var _entrada_cartao: String = ""
var itens_pendentes: Array[Dictionary] = []
var itens_bipados: Array[Dictionary] = []

var _ui: CaixaUIScript = null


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
		_tocar_som_dinheiro()
	remover_da_fila(cliente)
	cliente.iniciar_saida()
	_cliente_operador = null
	_tempo_operador = 0.0


func _garantir_estrutura() -> void:
	if get_node_or_null("Balcao") == null:
		var balcao: MeshInstance3D = MeshInstance3D.new()
		balcao.name = "Balcao"
		var mesh_balcao: BoxMesh = BoxMesh.new()
		mesh_balcao.size = TAMANHO_BALCAO
		balcao.mesh = mesh_balcao
		balcao.position = Vector3(0.0, TAMANHO_BALCAO.y * 0.5, 0.0)
		balcao.material_override = _criar_material(Color(0.32, 0.36, 0.42))
		add_child(balcao)

	if get_node_or_null("Registradora") == null:
		var registradora: MeshInstance3D = MeshInstance3D.new()
		registradora.name = "Registradora"
		var mesh_registradora: BoxMesh = BoxMesh.new()
		mesh_registradora.size = TAMANHO_REGISTRADORA
		registradora.mesh = mesh_registradora
		registradora.position = Vector3(0.0, TAMANHO_BALCAO.y + TAMANHO_REGISTRADORA.y * 0.5, 0.0)
		registradora.material_override = _criar_material(Color(0.12, 0.13, 0.16))
		add_child(registradora)

	if get_node_or_null("Visor") == null:
		var visor: MeshInstance3D = MeshInstance3D.new()
		visor.name = "Visor"
		var mesh_visor: BoxMesh = BoxMesh.new()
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
	var material: StandardMaterial3D = StandardMaterial3D.new()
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
	_tocar_som_dinheiro()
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


func _montar_interface() -> void:
	_ui = CaixaUIScript.new()
	add_child(_ui)
	_ui.construir()
	_ui.fechar_solicitado.connect(fechar_atendimento)
	_ui.bipar_solicitado.connect(_ao_solicitar_bipe)
	_ui.digito_pressionado.connect(_ao_digitar_digito)
	_ui.virgula_pressionada.connect(_ao_digitar_virgula)
	_ui.limpar_cartao_solicitado.connect(_ao_limpar_cartao)
	_ui.confirmar_cartao_solicitado.connect(_ao_confirmar_cartao)
	_ui.valor_gaveta_adicionado.connect(_adicionar_troco)
	_ui.valor_gaveta_subtraido.connect(_remover_troco)
	_ui.zerar_troco_solicitado.connect(_ao_zerar_troco)
	_ui.confirmar_dinheiro_solicitado.connect(_ao_confirmar_dinheiro)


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
	if not itens_pendentes.is_empty():
		if tecla == KEY_SPACE or event.is_action_pressed("ui_accept"):
			bipar_proximo_item()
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
	_total_bipado = 0.0
	itens_pendentes.clear()
	itens_bipados.clear()
	var itens_cliente: Array = cliente.itens
	for item_variant in itens_cliente:
		if typeof(item_variant) != TYPE_DICTIONARY:
			continue
		var item_copia: Dictionary = (item_variant as Dictionary).duplicate()
		itens_pendentes.append(item_copia)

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
	if _ui != null:
		_ui.visible = true
	_tocar_som_bipe_caixa()
	return true


## Fecha a tela sem finalizar o cliente (botão "Sair do Caixa" ou ESC).
func fechar_atendimento() -> void:
	if not _atendimento_aberto:
		return
	_atendimento_aberto = false
	if _ui != null:
		_ui.visible = false
	if _jogador != null and is_instance_valid(_jogador) and _jogador.has_method("definir_bloqueado"):
		_jogador.definir_bloqueado(false)
	_jogador = null
	_cliente_atendido = null
	_entrada_cartao = ""
	_troco_selecionado = 0.0
	_total_bipado = 0.0
	itens_pendentes.clear()
	itens_bipados.clear()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _preencher_lista_itens() -> void:
	if _ui == null:
		return
	_ui.atualizar_itens(itens_bipados)


func _preencher_atendimento(_cliente) -> void:
	if _ui == null:
		return
	_preencher_lista_itens()
	_ui.atualizar_resumo(_total, _forma_pagamento)
	_atualizar_ui_leitura()
	_atualizar_ui_cartao()
	_atualizar_ui_dinheiro()

	if itens_pendentes.is_empty():
		_definir_status_pagamento()
	else:
		_definir_status("Pressione ESPAÇO ou clique no item para passar no leitor.")


func _definir_status_pagamento() -> void:
	if _forma_pagamento == "Cartão":
		_definir_status("Digite o valor exato da compra e clique em Confirmar.")
	else:
		_definir_status("Selecione as notas e moedas para formar o troco necessário.")


func _pode_receber_pagamento() -> bool:
	return _atendimento_aberto and itens_pendentes.is_empty()


func _atualizar_ui_leitura() -> void:
	if _ui == null:
		return
	var liberado: bool = itens_pendentes.is_empty()
	_ui.atualizar_leitura(itens_pendentes, _total_bipado, _total, liberado)


func _ao_solicitar_bipe() -> void:
	bipar_proximo_item()


## Passa 1 unidade do próximo item pendente no leitor, atualiza o cupom e o
## total parcial. Retorna true se havia item para bipar.
func bipar_proximo_item() -> bool:
	if not _atendimento_aberto:
		return false
	if itens_pendentes.is_empty():
		return false

	var item: Dictionary = itens_pendentes[0]
	itens_pendentes.remove_at(0)
	itens_bipados.append(item)
	_total_bipado += float(item.get("preco", 0.0))
	_tocar_som_bipe_caixa()

	_preencher_lista_itens()
	_atualizar_ui_leitura()

	if itens_pendentes.is_empty():
		_definir_status_pagamento()
	else:
		_definir_status("Pressione ESPAÇO ou clique no item para passar no leitor.")
	return true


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
	if _ui == null:
		return
	_ui.atualizar_cartao(_valor_cartao_digitado())


func _atualizar_ui_dinheiro() -> void:
	if _ui == null:
		return
	var pode_confirmar: bool = _em_centavos(_troco_selecionado) == _em_centavos(_troco_necessario)
	_ui.atualizar_dinheiro(_entregue, _troco_necessario, _troco_selecionado, pode_confirmar)


func _ao_digitar_digito(digito: String) -> void:
	if not _pode_receber_pagamento() or _forma_pagamento != "Cartão":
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
	if not _pode_receber_pagamento() or _forma_pagamento != "Cartão":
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
	if not _pode_receber_pagamento() or _forma_pagamento != "Cartão":
		return
	_entrada_cartao = ""
	_atualizar_ui_cartao()
	_definir_status("Valor apagado. Digite novamente o valor da compra.")


func _ao_confirmar_cartao() -> void:
	if not _pode_receber_pagamento() or _forma_pagamento != "Cartão":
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
	if not _pode_receber_pagamento() or _forma_pagamento != "Dinheiro":
		return
	_troco_selecionado = float(_em_centavos(_troco_selecionado + valor)) / 100.0
	_atualizar_ui_dinheiro()
	_definir_status(_mensagem_troco())


## Clique direito na gaveta: subtrai o valor da cédula/moeda sem ficar negativo.
func _remover_troco(valor: float) -> void:
	if not _pode_receber_pagamento() or _forma_pagamento != "Dinheiro":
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


func _ao_zerar_troco() -> void:
	if not _pode_receber_pagamento() or _forma_pagamento != "Dinheiro":
		return
	_troco_selecionado = 0.0
	_atualizar_ui_dinheiro()
	if _em_centavos(_troco_necessario) == 0:
		_definir_status("Troco correto! Clique em Confirmar Pagamento.")
	else:
		_definir_status("Troco zerado. Selecione R$ %.2f." % _troco_necessario)


func _ao_confirmar_dinheiro() -> void:
	if not _pode_receber_pagamento() or _forma_pagamento != "Dinheiro":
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
	_tocar_som_dinheiro()
	fechar_atendimento()


func _definir_status(texto: String) -> void:
	if _ui != null:
		_ui.definir_status(texto)


func _obter_gerenciador_audio() -> GerenciadorAudioScript:
	if not is_inside_tree():
		return null
	var no: Node = get_tree().get_first_node_in_group("gerenciador_audio")
	if no == null:
		return null
	return no as GerenciadorAudioScript


func _tocar_som_bipe_caixa() -> void:
	var audio: GerenciadorAudioScript = _obter_gerenciador_audio()
	if audio != null:
		audio.tocar_bipe_caixa()


func _tocar_som_dinheiro() -> void:
	var audio: GerenciadorAudioScript = _obter_gerenciador_audio()
	if audio != null:
		audio.tocar_dinheiro()
