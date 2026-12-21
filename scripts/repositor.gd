extends CharacterBody3D
## Funcionário Repositor: coleta até 5 caixas na Zona de Descarga em um
## carrinho de carga, abastece as prateleiras/geladeiras em uma única viagem
## e devolve as sobras organizadas. Movimento leve por waypoints, sem navmesh.

enum Estado { OCIOSO, COLETANDO_CAIXAS, ABASTECENDO_LOJA, DEVOLVENDO_SOBRAS }

const VELOCIDADE: float = 2.4
const TOLERANCIA_CHEGADA: float = 0.25
const TOLERANCIA_CORREDOR: float = 0.3
const TOLERANCIA_ENTREGA: float = 0.35
const DISTANCIA_PEGAR_CAIXA: float = 1.2
const DISTANCIA_FRENTE_MOVEL: float = 1.5
const INTERVALO_BUSCA: float = 1.0
const INTERVALO_ABASTECIMENTO: float = 0.20
const ALTURA_CAIXA_DEPOSITADA: float = 0.17
const RAIO_CORPO: float = 0.3
const ALTURA_CORPO: float = 1.7
const MAX_CAIXAS_CARRINHO: int = 5
const ESCALA_CAIXA_CARRINHO: float = 0.75

const GRUPOS_MOVEIS: Array[String] = ["prateleira", "geladeira"]

# Vãos da porta automática (mesmos pontos usados pelos clientes).
const PORTA_EXTERNA: Vector3 = Vector3(5.4, 0.0, 11.8)
const PORTA_INTERNA: Vector3 = Vector3(5.4, 0.0, 9.0)
# Corredor lateral direito para alcançar móveis no fundo sem cruzar as estantes.
const LIMITE_ZONA_FUNDO: float = -2.0
const PONTO_CORREDOR_FUNDO: Vector3 = Vector3(3.4, 0.0, -4.2)
const PONTO_CORREDOR_FRENTE: Vector3 = Vector3(3.4, 0.0, -1.2)
const PONTO_CORREDOR_DIREITO: Vector3 = Vector3(6.4, 0.0, 0.8)
const LIMITE_Z_PORTA: float = 9.9
# Zona de descarga (fallback quando o grupo "zona_descarga" não está presente).
const PONTO_DESCARGA_PADRAO: Vector3 = Vector3(-2.5, 0.0, 12.7)

const POSICAO_CARRINHO: Vector3 = Vector3(0.0, 0.0, -0.65)
const COR_CARRINHO_BASE: Color = Color(0.24, 0.30, 0.38)
const COR_CARRINHO_BORDA: Color = Color(0.86, 0.56, 0.16)
const COR_CARRINHO_RODA: Color = Color(0.08, 0.08, 0.10)
const COR_CARRINHO_ALCA: Color = Color(0.72, 0.76, 0.80)

const COR_PELE: Color = Color(0.76, 0.56, 0.42)
const COR_CAMISA: Color = Color(0.82, 0.85, 0.90)
const COR_CALCA: Color = Color(0.16, 0.20, 0.32)
const COR_COLETE: Color = Color(0.14, 0.64, 0.30)
const COR_FAIXA_COLETE: Color = Color(0.95, 0.86, 0.20)

var estado: int = Estado.OCIOSO
var suporte_mao: Node3D
var caixas_no_carrinho: Array[Node3D] = []

var _caixa: RigidBody3D = null
var _caixa_alvo: RigidBody3D = null
var _caixa_ativa: Node3D = null
var _movel_alvo: Node3D = null
var _nivel_alvo: int = -1
var _produto_caixa: String = ""
var _categoria_caixa: String = ""
var _rota: Array[Vector3] = []
var _destino_atual: Vector3 = Vector3.ZERO
var _tempo_ocioso: float = 0.0
var _tempo_abastecimento: float = 0.0
var _carrinho: Node3D = null
var _slots_carrinho: Array[Node3D] = []


func _ready() -> void:
	add_to_group("repositor")
	# Camada 2: o sensor da porta automática detecta o corpo, mas o raio do
	# jogador (máscara 5) não é bloqueado pelo funcionário.
	collision_layer = 2
	collision_mask = 0
	_montar_corpo()
	_montar_colisao()
	_montar_suporte_mao()
	_montar_carrinho()
	_montar_placa()
	_reiniciar_ocioso()


func _physics_process(delta: float) -> void:
	match estado:
		Estado.OCIOSO:
			_processar_ocioso(delta)
		Estado.COLETANDO_CAIXAS:
			_processar_coletando_caixas(delta)
		Estado.ABASTECENDO_LOJA:
			_processar_abastecendo_loja(delta)
		Estado.DEVOLVENDO_SOBRAS:
			_processar_devolvendo_sobras(delta)


func _montar_corpo() -> void:
	if get_node_or_null("Visual") != null:
		return
	var visual: Node3D = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	_criar_bloco(visual, "PernaEsquerda", Vector3(0.14, 0.72, 0.20), Vector3(-0.10, 0.36, 0.0), COR_CALCA)
	_criar_bloco(visual, "PernaDireita", Vector3(0.14, 0.72, 0.20), Vector3(0.10, 0.36, 0.0), COR_CALCA)
	_criar_bloco(visual, "Torso", Vector3(0.42, 0.56, 0.22), Vector3(0.0, 1.00, 0.0), COR_CAMISA)
	_criar_bloco(visual, "Colete", Vector3(0.45, 0.50, 0.25), Vector3(0.0, 1.00, 0.0), COR_COLETE)
	_criar_bloco(visual, "FaixaColete", Vector3(0.46, 0.07, 0.26), Vector3(0.0, 1.04, 0.0), COR_FAIXA_COLETE)
	_criar_bloco(visual, "BracoEsquerdo", Vector3(0.11, 0.52, 0.14), Vector3(-0.27, 1.00, 0.0), COR_CAMISA)
	_criar_bloco(visual, "BracoDireito", Vector3(0.11, 0.52, 0.14), Vector3(0.27, 1.00, 0.0), COR_CAMISA)
	_criar_bloco(visual, "Pescoco", Vector3(0.12, 0.10, 0.12), Vector3(0.0, 1.33, 0.0), COR_PELE)
	_criar_esfera(visual, "Cabeca", 0.15, Vector3(0.0, 1.50, 0.0), COR_PELE)


func _criar_bloco(pai: Node3D, nome: String, tamanho: Vector3, posicao: Vector3, cor: Color) -> void:
	var bloco: MeshInstance3D = MeshInstance3D.new()
	bloco.name = nome
	var malha: BoxMesh = BoxMesh.new()
	malha.size = tamanho
	bloco.mesh = malha
	bloco.position = posicao
	bloco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = cor
	material.roughness = 0.85
	material.metallic = 0.0
	bloco.material_override = material
	pai.add_child(bloco)


func _criar_esfera(pai: Node3D, nome: String, raio: float, posicao: Vector3, cor: Color) -> void:
	var esfera: MeshInstance3D = MeshInstance3D.new()
	esfera.name = nome
	var malha: SphereMesh = SphereMesh.new()
	malha.radius = raio
	malha.height = raio * 2.0
	malha.radial_segments = 12
	malha.rings = 6
	esfera.mesh = malha
	esfera.position = posicao
	esfera.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = cor
	material.roughness = 0.80
	material.metallic = 0.0
	esfera.material_override = material
	pai.add_child(esfera)


func _montar_colisao() -> void:
	for filho in get_children():
		if filho is CollisionShape3D:
			return
	var colisao: CollisionShape3D = CollisionShape3D.new()
	colisao.name = "Colisao"
	var capsula: CapsuleShape3D = CapsuleShape3D.new()
	capsula.radius = RAIO_CORPO
	capsula.height = ALTURA_CORPO
	colisao.shape = capsula
	colisao.position = Vector3(0.0, ALTURA_CORPO * 0.5, 0.0)
	add_child(colisao)


func _montar_suporte_mao() -> void:
	suporte_mao = get_node_or_null("SuporteMao") as Node3D
	if suporte_mao == null:
		suporte_mao = Node3D.new()
		suporte_mao.name = "SuporteMao"
		add_child(suporte_mao)
	suporte_mao.position = Vector3(0.30, 1.02, -0.42)


func _montar_carrinho() -> void:
	_carrinho = get_node_or_null("CarrinhoCarga") as Node3D
	if _carrinho == null:
		_carrinho = Node3D.new()
		_carrinho.name = "CarrinhoCarga"
		add_child(_carrinho)
	_carrinho.position = POSICAO_CARRINHO
	_slots_carrinho.clear()
	if _carrinho.get_node_or_null("SlotCarrinho1") != null:
		for i in range(MAX_CAIXAS_CARRINHO):
			var existente: Node3D = _carrinho.get_node_or_null("SlotCarrinho%d" % (i + 1)) as Node3D
			if existente != null:
				_slots_carrinho.append(existente)
		return

	# Plataforma base e rodinhas (BoxMesh leve, sem sombras).
	_criar_bloco(
		_carrinho,
		"Plataforma",
		Vector3(0.96, 0.07, 0.66),
		Vector3(0.0, 0.20, 0.0),
		COR_CARRINHO_BASE
	)
	_criar_bloco(
		_carrinho,
		"BordaFrontal",
		Vector3(0.96, 0.05, 0.04),
		Vector3(0.0, 0.24, -0.33),
		COR_CARRINHO_BORDA
	)
	_criar_bloco(
		_carrinho,
		"BordaTraseira",
		Vector3(0.96, 0.05, 0.04),
		Vector3(0.0, 0.24, 0.33),
		COR_CARRINHO_BORDA
	)
	var posicoes_rodas: Array[Vector3] = [
		Vector3(-0.39, 0.085, -0.21),
		Vector3(0.39, 0.085, -0.21),
		Vector3(-0.39, 0.085, 0.21),
		Vector3(0.39, 0.085, 0.21),
	]
	for i in range(posicoes_rodas.size()):
		_criar_bloco(
			_carrinho,
			"Roda%d" % (i + 1),
			Vector3(0.07, 0.17, 0.17),
			posicoes_rodas[i],
			COR_CARRINHO_RODA
		)

	# Alça vertical traseira para conduzir o carrinho.
	_criar_bloco(
		_carrinho,
		"AlcaPosteEsquerdo",
		Vector3(0.04, 0.78, 0.04),
		Vector3(-0.40, 0.57, 0.355),
		COR_CARRINHO_ALCA
	)
	_criar_bloco(
		_carrinho,
		"AlcaPosteDireito",
		Vector3(0.04, 0.78, 0.04),
		Vector3(0.40, 0.57, 0.355),
		COR_CARRINHO_ALCA
	)
	_criar_bloco(
		_carrinho,
		"AlcaTravessa",
		Vector3(0.84, 0.05, 0.05),
		Vector3(0.0, 0.96, 0.355),
		COR_CARRINHO_ALCA
	)

	# 5 pontos de encaixe: 3 na fileira frontal e 2 na traseira.
	# As caixas acopladas recebem escala 0.75 para caber sem sobreposição.
	var posicoes_slots: Array[Vector3] = [
		Vector3(-0.31, 0.3475, -0.155),
		Vector3(0.0, 0.3475, -0.155),
		Vector3(0.31, 0.3475, -0.155),
		Vector3(-0.155, 0.3475, 0.155),
		Vector3(0.155, 0.3475, 0.155),
	]
	for i in range(MAX_CAIXAS_CARRINHO):
		var slot: Node3D = Node3D.new()
		slot.name = "SlotCarrinho%d" % (i + 1)
		slot.position = posicoes_slots[i]
		_carrinho.add_child(slot)
		_slots_carrinho.append(slot)


func _montar_placa() -> void:
	var placa: Label3D = get_node_or_null("PlacaRepositor") as Label3D
	if placa == null:
		placa = Label3D.new()
		placa.name = "PlacaRepositor"
		add_child(placa)
	placa.text = "REPOSITOR"
	placa.position = Vector3(0.0, 1.92, 0.0)
	placa.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	placa.font_size = 30
	placa.pixel_size = 0.0018
	placa.outline_size = 6
	placa.outline_modulate = Color(0.0, 0.0, 0.0, 0.85)
	placa.modulate = Color(0.90, 1.0, 0.88)
	placa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _processar_ocioso(delta: float) -> void:
	_tempo_ocioso -= delta
	if _tempo_ocioso > 0.0:
		return
	_tempo_ocioso = INTERVALO_BUSCA
	if not caixas_no_carrinho.is_empty():
		_iniciar_abastecimento_loja()
		return
	var caixa: RigidBody3D = _encontrar_caixa_para_coletar()
	if caixa == null:
		return
	estado = Estado.COLETANDO_CAIXAS
	_definir_alvo_caixa(caixa)


func _processar_coletando_caixas(delta: float) -> void:
	if caixas_no_carrinho.size() >= MAX_CAIXAS_CARRINHO:
		_concluir_coleta()
		return
	if not _caixa_alvo_valida(_caixa_alvo):
		_caixa_alvo = null
		var proxima: RigidBody3D = _encontrar_caixa_para_coletar()
		if proxima == null:
			_concluir_coleta()
			return
		_definir_alvo_caixa(proxima)
	var caixa: RigidBody3D = _caixa_alvo
	_destino_atual = Vector3(caixa.global_position.x, 0.0, caixa.global_position.z)
	_seguir_rota(delta)
	if _rota.is_empty() and _distancia_horizontal(caixa.global_position) <= DISTANCIA_PEGAR_CAIXA:
		_acoplar_caixa_no_carrinho(caixa)
		_caixa_alvo = null
		_rota.clear()
		_destino_atual = Vector3.ZERO


func _caixa_alvo_valida(caixa: RigidBody3D) -> bool:
	if caixa == null or not is_instance_valid(caixa) or caixa.is_queued_for_deletion():
		return false
	if _caixa_esta_carregada(caixa):
		return false
	if _quantidade_da_caixa(caixa) <= 0:
		return false
	var produto: String = _caixa_produto(caixa)
	if produto.is_empty():
		return false
	return _existe_movel_para(produto, _caixa_categoria(caixa))


func _definir_alvo_caixa(caixa: RigidBody3D) -> void:
	_caixa_alvo = caixa
	_destino_atual = Vector3(caixa.global_position.x, 0.0, caixa.global_position.z)
	_rota = _construir_rota(global_position, _destino_atual)


func _acoplar_caixa_no_carrinho(caixa: RigidBody3D) -> void:
	if caixas_no_carrinho.size() >= MAX_CAIXAS_CARRINHO:
		return
	var indice_slot: int = caixas_no_carrinho.size()
	if indice_slot >= _slots_carrinho.size():
		return
	var slot: Node3D = _slots_carrinho[indice_slot]
	if slot == null or not is_instance_valid(slot):
		return
	caixa.call("pegar", slot)
	if not _caixa_esta_carregada(caixa):
		return
	caixa.scale = Vector3.ONE * ESCALA_CAIXA_CARRINHO
	caixas_no_carrinho.append(caixa)


func _concluir_coleta() -> void:
	_caixa_alvo = null
	_rota.clear()
	_destino_atual = Vector3.ZERO
	if caixas_no_carrinho.is_empty():
		_reiniciar_ocioso()
		return
	_iniciar_abastecimento_loja()


func _encontrar_caixa_para_coletar() -> RigidBody3D:
	if not is_inside_tree():
		return null
	if caixas_no_carrinho.size() >= MAX_CAIXAS_CARRINHO:
		return null
	var produtos_no_carrinho: Dictionary = {}
	for caixa_carrinho in caixas_no_carrinho:
		if caixa_carrinho == null or not is_instance_valid(caixa_carrinho):
			continue
		var produto_carrinho: String = _caixa_produto(caixa_carrinho)
		if not produto_carrinho.is_empty():
			produtos_no_carrinho[produto_carrinho] = true

	var melhor_distinto: RigidBody3D = null
	var melhor_distancia_distinto: float = INF
	var melhor_repetido: RigidBody3D = null
	var melhor_distancia_repetido: float = INF
	for no in get_tree().get_nodes_in_group("interagivel"):
		if no == null or not is_instance_valid(no) or not (no is RigidBody3D):
			continue
		var caixa: RigidBody3D = no as RigidBody3D
		if caixa.is_queued_for_deletion():
			continue
		if not caixa.has_method("pegar") or not caixa.has_method("soltar"):
			continue
		if _caixa_esta_carregada(caixa):
			continue
		if _quantidade_da_caixa(caixa) <= 0:
			continue
		var produto: String = _caixa_produto(caixa)
		if produto.is_empty():
			continue
		var categoria: String = _caixa_categoria(caixa)
		if not _existe_movel_para(produto, categoria):
			continue
		var distancia: float = _distancia_horizontal(caixa.global_position)
		if not produtos_no_carrinho.has(produto):
			if distancia < melhor_distancia_distinto:
				melhor_distancia_distinto = distancia
				melhor_distinto = caixa
		elif distancia < melhor_distancia_repetido:
			melhor_distancia_repetido = distancia
			melhor_repetido = caixa
	if melhor_distinto != null:
		return melhor_distinto
	return melhor_repetido


func _iniciar_abastecimento_loja() -> void:
	_movel_alvo = null
	_nivel_alvo = -1
	_caixa_ativa = null
	_produto_caixa = ""
	_categoria_caixa = ""
	_tempo_abastecimento = 0.0
	estado = Estado.ABASTECENDO_LOJA
	_selecionar_proximo_alvo_abastecimento()


func _selecionar_proximo_alvo_abastecimento() -> void:
	_caixa_ativa = null
	_movel_alvo = null
	_nivel_alvo = -1
	_produto_caixa = ""
	_categoria_caixa = ""
	_tempo_abastecimento = 0.0
	if caixas_no_carrinho.is_empty():
		_reiniciar_ocioso()
		return
	var escolha: Dictionary = _escolher_alvo_da_carga()
	if escolha.is_empty():
		_iniciar_devolucao_sobras()
		return
	var caixa_variant: Variant = escolha.get("caixa", null)
	var movel_variant: Variant = escolha.get("movel", null)
	var nivel: int = int(escolha.get("nivel", -1))
	if not (caixa_variant is Node3D) or not (movel_variant is Node3D) or nivel < 0:
		_iniciar_devolucao_sobras()
		return
	var caixa: Node3D = caixa_variant as Node3D
	var movel: Node3D = movel_variant as Node3D
	_caixa_ativa = caixa
	_movel_alvo = movel
	_nivel_alvo = nivel
	_produto_caixa = _caixa_produto(caixa)
	_categoria_caixa = _caixa_categoria(caixa)
	_destino_atual = _ponto_frente_movel(movel)
	_rota = _construir_rota(global_position, _destino_atual)
	estado = Estado.ABASTECENDO_LOJA


func _escolher_alvo_da_carga() -> Dictionary:
	if not is_inside_tree():
		return {}
	var melhor: Dictionary = {}
	var melhor_quantidade: int = 2147483647
	var melhor_distancia: float = INF
	for caixa_variant in caixas_no_carrinho:
		if caixa_variant == null or not is_instance_valid(caixa_variant):
			continue
		var caixa: Node3D = caixa_variant as Node3D
		if caixa == null:
			continue
		if _quantidade_da_caixa(caixa) <= 0:
			continue
		var produto: String = _caixa_produto(caixa)
		if produto.is_empty():
			continue
		var categoria: String = _caixa_categoria(caixa)
		for grupo in GRUPOS_MOVEIS:
			for movel_variant in get_tree().get_nodes_in_group(grupo):
				if movel_variant == null or not is_instance_valid(movel_variant) or not (movel_variant is Node3D):
					continue
				var movel: Node3D = movel_variant as Node3D
				if movel.is_queued_for_deletion():
					continue
				var nivel: int = _nivel_disponivel_no_movel(movel, produto, categoria)
				if nivel < 0:
					continue
				var quantidade_nivel: int = _quantidade_no_nivel(movel, nivel)
				var ponto_frente: Vector3 = _ponto_frente_movel(movel)
				var distancia: float = _distancia_horizontal(ponto_frente)
				# Menor estoque primeiro; distância apenas desempata.
				if (
					quantidade_nivel < melhor_quantidade
					or (quantidade_nivel == melhor_quantidade and distancia < melhor_distancia)
				):
					melhor_quantidade = quantidade_nivel
					melhor_distancia = distancia
					melhor = {
						"caixa": caixa,
						"movel": movel,
						"nivel": nivel,
						"produto": produto,
						"categoria": categoria,
					}
	return melhor


func _processar_abastecendo_loja(delta: float) -> void:
	if caixas_no_carrinho.is_empty():
		_reiniciar_ocioso()
		return
	if not _alvo_abastecimento_valido():
		_selecionar_proximo_alvo_abastecimento()
		return
	_seguir_rota(delta)
	if not _rota.is_empty():
		return
	if _distancia_horizontal(_destino_atual) > TOLERANCIA_CHEGADA:
		return
	_tempo_abastecimento -= delta
	if _tempo_abastecimento > 0.0:
		return
	_tempo_abastecimento = INTERVALO_ABASTECIMENTO
	_abastecer_uma_unidade()


func _alvo_abastecimento_valido() -> bool:
	if _caixa_ativa == null or not is_instance_valid(_caixa_ativa) or _caixa_ativa.is_queued_for_deletion():
		return false
	if _quantidade_da_caixa(_caixa_ativa) <= 0:
		return false
	if _movel_alvo == null or not is_instance_valid(_movel_alvo) or _movel_alvo.is_queued_for_deletion():
		return false
	if _nivel_alvo < 0:
		return false
	if not _nivel_aceita_produto(_movel_alvo, _nivel_alvo, _produto_caixa, _categoria_caixa):
		return false
	return true


func _abastecer_uma_unidade() -> void:
	if not _alvo_abastecimento_valido():
		_selecionar_proximo_alvo_abastecimento()
		return
	var caixa: Node3D = _caixa_ativa
	var movel: Node3D = _movel_alvo
	var nivel: int = _nivel_alvo
	if not movel.has_method("adicionar_produto_no_nivel"):
		_selecionar_proximo_alvo_abastecimento()
		return
	var adicionou: bool = bool(movel.call("adicionar_produto_no_nivel", nivel, _produto_caixa, _categoria_caixa))
	if not adicionou:
		_selecionar_proximo_alvo_abastecimento()
		return
	var restante: int = _quantidade_da_caixa(caixa) - 1
	caixa.set("quantidade", restante)
	if restante <= 0:
		_remover_caixa_do_carrinho(caixa)
		_selecionar_proximo_alvo_abastecimento()
		return
	if not _nivel_aceita_produto(movel, nivel, _produto_caixa, _categoria_caixa):
		_selecionar_proximo_alvo_abastecimento()


func _remover_caixa_do_carrinho(caixa: Node3D) -> void:
	if caixa != null:
		caixas_no_carrinho.erase(caixa)
		if is_instance_valid(caixa):
			caixa.queue_free()
	_reorganizar_caixas_nos_slots()


func _reorganizar_caixas_nos_slots() -> void:
	for i in range(caixas_no_carrinho.size()):
		if i >= _slots_carrinho.size():
			break
		var caixa: Node3D = caixas_no_carrinho[i]
		if caixa == null or not is_instance_valid(caixa):
			continue
		var slot: Node3D = _slots_carrinho[i]
		if slot == null or not is_instance_valid(slot):
			continue
		if caixa.get_parent() == slot:
			continue
		if caixa.has_method("soltar"):
			caixa.call("soltar")
		if caixa.has_method("pegar"):
			caixa.call("pegar", slot)
			caixa.scale = Vector3.ONE * ESCALA_CAIXA_CARRINHO


func _iniciar_devolucao_sobras() -> void:
	_movel_alvo = null
	_nivel_alvo = -1
	_caixa_ativa = null
	_produto_caixa = ""
	_categoria_caixa = ""
	_tempo_abastecimento = 0.0
	_destino_atual = _obter_ponto_descarga()
	_rota = _construir_rota(global_position, _destino_atual)
	estado = Estado.DEVOLVENDO_SOBRAS


func _processar_devolvendo_sobras(delta: float) -> void:
	if caixas_no_carrinho.is_empty():
		_reiniciar_ocioso()
		return
	_seguir_rota(delta)
	if _rota.is_empty() and _distancia_horizontal(_destino_atual) <= TOLERANCIA_ENTREGA:
		_depositar_sobras_na_descarga()
		_reiniciar_ocioso()


func _depositar_sobras_na_descarga() -> void:
	var restantes: Array[Node3D] = []
	for caixa_variant in caixas_no_carrinho:
		if caixa_variant != null and is_instance_valid(caixa_variant):
			restantes.append(caixa_variant)
	caixas_no_carrinho.clear()
	for caixa in restantes:
		var ponto: Vector3 = _obter_ponto_descarga()
		caixa.call("soltar")
		caixa.global_position = ponto + Vector3(0.0, ALTURA_CAIXA_DEPOSITADA, 0.0)
		caixa.global_rotation = Vector3.ZERO
		caixa.scale = Vector3.ONE
		var corpo: RigidBody3D = caixa as RigidBody3D
		if corpo != null:
			corpo.linear_velocity = Vector3.ZERO
			corpo.angular_velocity = Vector3.ZERO
			corpo.sleeping = false


func _reiniciar_ocioso() -> void:
	estado = Estado.OCIOSO
	_caixa = null
	_caixa_alvo = null
	_caixa_ativa = null
	_movel_alvo = null
	_nivel_alvo = -1
	_produto_caixa = ""
	_categoria_caixa = ""
	_rota.clear()
	_destino_atual = Vector3.ZERO
	_tempo_ocioso = 0.0
	_tempo_abastecimento = 0.0


func _existe_movel_para(produto: String, categoria: String) -> bool:
	if not is_inside_tree():
		return false
	for grupo in GRUPOS_MOVEIS:
		for movel_variant in get_tree().get_nodes_in_group(grupo):
			if movel_variant == null or not is_instance_valid(movel_variant) or not (movel_variant is Node3D):
				continue
			var movel: Node3D = movel_variant as Node3D
			if movel.is_queued_for_deletion():
				continue
			if _nivel_disponivel_no_movel(movel, produto, categoria) >= 0:
				return true
	return false


func _nivel_disponivel_no_movel(movel: Node3D, produto: String, categoria: String) -> int:
	if movel == null or not is_instance_valid(movel):
		return -1
	if produto.is_empty() or not _movel_aceita_categoria(movel, categoria):
		return -1
	var niveis_variant: Variant = movel.get("niveis")
	if typeof(niveis_variant) != TYPE_ARRAY:
		return -1
	var niveis: Array = niveis_variant as Array
	var capacidade: int = 10
	var capacidade_variant: Variant = movel.get("capacidade_por_nivel")
	if typeof(capacidade_variant) == TYPE_INT:
		capacidade = int(capacidade_variant)
	elif typeof(capacidade_variant) == TYPE_FLOAT:
		capacidade = int(capacidade_variant)
	if capacidade < 1:
		capacidade = 10
	# Só abastece níveis com etiqueta fixa do produto e espaço livre,
	# escolhendo o de menor quantidade para zerados serem repostos primeiro.
	var melhor_indice: int = -1
	var menor_quantidade: int = capacidade
	for i in range(niveis.size()):
		if typeof(niveis[i]) != TYPE_DICTIONARY:
			continue
		var nivel: Dictionary = niveis[i] as Dictionary
		var produto_nivel: String = str(nivel.get("produto_aceito", ""))
		if produto_nivel.is_empty() or produto_nivel != produto:
			continue
		var quantidade: int = int(nivel.get("quantidade_atual", 0))
		if quantidade < 0:
			quantidade = 0
		if quantidade >= capacidade:
			continue
		if melhor_indice >= 0 and quantidade >= menor_quantidade:
			continue
		if not _nivel_aceita_produto(movel, i, produto, categoria):
			continue
		melhor_indice = i
		menor_quantidade = quantidade
	return melhor_indice


func _quantidade_no_nivel(movel: Node3D, indice: int) -> int:
	if movel == null or not is_instance_valid(movel) or indice < 0:
		return 0
	if movel.has_method("obter_quantidade_no_nivel"):
		return int(movel.call("obter_quantidade_no_nivel", indice))
	var niveis_variant: Variant = movel.get("niveis")
	if typeof(niveis_variant) != TYPE_ARRAY:
		return 0
	var niveis: Array = niveis_variant as Array
	if indice >= niveis.size() or typeof(niveis[indice]) != TYPE_DICTIONARY:
		return 0
	var nivel: Dictionary = niveis[indice] as Dictionary
	return int(nivel.get("quantidade_atual", 0))


func _movel_aceita_categoria(movel: Node3D, categoria: String) -> bool:
	var cat: String = categoria.strip_edges().to_lower()
	if cat.is_empty():
		return false
	var eh_geladeira: bool = movel.is_in_group("geladeira")
	if not eh_geladeira:
		var tipo_variant: Variant = movel.get("tipo_movel")
		if typeof(tipo_variant) == TYPE_STRING and str(tipo_variant) == "geladeira":
			eh_geladeira = true
	if eh_geladeira:
		return cat == "frios"
	return cat == "secos"


func _nivel_aceita_produto(movel: Node3D, indice: int, produto: String, categoria: String) -> bool:
	if movel == null or not is_instance_valid(movel) or indice < 0:
		return false
	if not _movel_aceita_categoria(movel, categoria):
		return false
	if movel.has_method("pode_adicionar_no_nivel"):
		return bool(movel.call("pode_adicionar_no_nivel", indice, produto, categoria))
	return true


func _ponto_frente_movel(movel: Node3D) -> Vector3:
	var ponto: Vector3 = movel.to_global(Vector3(0.0, 0.0, DISTANCIA_FRENTE_MOVEL))
	ponto.y = 0.0
	return ponto


func _quantidade_da_caixa(caixa: Object) -> int:
	if caixa == null:
		return 0
	var valor: Variant = caixa.get("quantidade")
	if typeof(valor) == TYPE_INT:
		return int(valor)
	if typeof(valor) == TYPE_FLOAT:
		return int(valor)
	return 0


func _caixa_esta_carregada(caixa: Object) -> bool:
	if caixa == null:
		return false
	var valor: Variant = caixa.get("sendo_carregada")
	if typeof(valor) == TYPE_BOOL:
		return bool(valor)
	return false


func _caixa_produto(caixa: Object) -> String:
	if caixa == null:
		return ""
	var valor: Variant = caixa.get("produto_nome")
	if typeof(valor) == TYPE_STRING:
		return str(valor)
	return ""


func _caixa_categoria(caixa: Object) -> String:
	if caixa == null:
		return "secos"
	var valor: Variant = caixa.get("categoria")
	if typeof(valor) == TYPE_STRING:
		var texto: String = str(valor).strip_edges().to_lower()
		if not texto.is_empty():
			return texto
	return "secos"


func _obter_ponto_descarga() -> Vector3:
	if is_inside_tree():
		var zonas: Array = get_tree().get_nodes_in_group("zona_descarga")
		for zona_variant in zonas:
			if not (zona_variant is Node3D):
				continue
			var zona: Node3D = zona_variant as Node3D
			for filho in zona.get_children():
				if not (filho is Marker3D):
					continue
				var marcador: Marker3D = filho as Marker3D
				var ponto: Vector3 = marcador.global_position
				var ponto_chao: Vector3 = Vector3(ponto.x, 0.0, ponto.z)
				if not _ponto_tem_caixa(ponto_chao):
					return ponto_chao
	return PONTO_DESCARGA_PADRAO


func _ponto_tem_caixa(ponto: Vector3) -> bool:
	if not is_inside_tree():
		return false
	for no in get_tree().get_nodes_in_group("interagivel"):
		if no == null or not is_instance_valid(no) or not (no is Node3D):
			continue
		# Caixas ainda presas ao carrinho/à mão não ocupam um slot do chão.
		if _caixa_esta_carregada(no):
			continue
		var no3d: Node3D = no as Node3D
		var dx: float = no3d.global_position.x - ponto.x
		var dz: float = no3d.global_position.z - ponto.z
		if dx * dx + dz * dz < 0.42 * 0.42:
			return true
	return false


func _esta_dentro(ponto: Vector3) -> bool:
	return ponto.z < LIMITE_Z_PORTA


func _construir_rota(origem: Vector3, destino: Vector3) -> Array[Vector3]:
	var rota: Array[Vector3] = []
	var origem_dentro: bool = _esta_dentro(origem)
	var destino_dentro: bool = _esta_dentro(destino)
	var origem_fundo: bool = origem_dentro and origem.z < LIMITE_ZONA_FUNDO
	var destino_fundo: bool = destino_dentro and destino.z < LIMITE_ZONA_FUNDO
	if origem_fundo and not destino_fundo:
		rota.append(PONTO_CORREDOR_FUNDO)
		rota.append(PONTO_CORREDOR_FRENTE)
		if origem_dentro and not destino_dentro:
			rota.append(PONTO_CORREDOR_DIREITO)
	if origem_dentro and not destino_dentro:
		rota.append(PORTA_INTERNA)
		rota.append(PORTA_EXTERNA)
	elif not origem_dentro and destino_dentro:
		rota.append(PORTA_EXTERNA)
		rota.append(PORTA_INTERNA)
	if destino_fundo and not origem_fundo:
		if not origem_dentro and destino_dentro:
			rota.append(PONTO_CORREDOR_DIREITO)
		rota.append(PONTO_CORREDOR_FRENTE)
		rota.append(PONTO_CORREDOR_FUNDO)
	return rota


func _seguir_rota(delta: float) -> void:
	if not _rota.is_empty():
		var ponto: Vector3 = _rota[0]
		_mover_para(ponto, delta)
		if _distancia_horizontal(ponto) <= TOLERANCIA_CORREDOR:
			_rota.remove_at(0)
		return
	_mover_para(_destino_atual, delta)


func _mover_para(alvo: Vector3, delta: float) -> void:
	var destino: Vector3 = Vector3(alvo.x, global_position.y, alvo.z)
	var direcao: Vector3 = destino - global_position
	direcao.y = 0.0
	if direcao.length() > 0.02:
		var angulo: float = atan2(-direcao.x, -direcao.z)
		rotation.y = lerp_angle(rotation.y, angulo, clampf(delta * 8.0, 0.0, 1.0))
	global_position = global_position.move_toward(destino, VELOCIDADE * delta)


func _distancia_horizontal(alvo: Vector3) -> float:
	var diferenca: Vector3 = Vector3(alvo.x - global_position.x, 0.0, alvo.z - global_position.z)
	return diferenca.length()
