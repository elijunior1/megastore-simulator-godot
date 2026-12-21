extends Node3D
## Caminhão de entregas: recebe pedidos do computador, dirige até a rua em
## frente à loja, descarrega as caixas na Zona de Descarga com um entregador
## e vai embora. Toda a geometria usa BoxMesh/CylinderMesh sem sombras.

const CaixaEntregaScript = preload("res://scripts/caixa_entrega.gd")
const CatalogoProdutos = preload("res://data/catalogo_produtos.gd")
const GerenciadorAudioScript = preload("res://audio/gerenciador_audio.gd")

enum Estado { OCULTO, CHEGANDO, ABRINDO_PORTA, PEGANDO_CAIXAS, INDO_DESCARGA, VOLTANDO_BAU, FECHANDO_E_SAINDO }

const VELOCIDADE_CHEGADA: float = 7.0
const ACELERACAO_SAIDA: float = 4.5
const VELOCIDADE_SAIDA_MAXIMA: float = 10.5
const VELOCIDADE_ENTREGADOR: float = 3.0
const TOLERANCIA_ENTREGADOR: float = 0.05
const TEMPO_PEGAR_CAIXAS: float = 0.35
const TEMPO_DEPOSITAR: float = 0.22
const VELOCIDADE_PORTAS: float = 200.0
const MAX_CAIXAS_POR_VIAGEM: int = 2
const X_INICIO_RUA: float = -27.5
const X_FIM_RUA: float = 28.5
# Waypoints locais do entregador contornando o caminhão por fora (~1m da lateral).
const POS_CABINE_LOCAL: Vector3 = Vector3(1.55, 0.0, -1.35)
const WAYPOINT_LATERAL_CABINE: Vector3 = Vector3(1.55, 0.0, -2.15)
const WAYPOINT_QUINA_TRASEIRA_BAU: Vector3 = Vector3(-3.55, 0.0, -2.15)
const WAYPOINT_ATRAS_BAU: Vector3 = Vector3(-3.55, 0.0, 0.0)
const POS_TRASEIRA_LOCAL: Vector3 = Vector3(-3.55, 0.0, 0.0)
const LIMITE_LOCAL_CALCADA: float = -2.0
const DISTANCIA_FRENTE_GRADE: float = 0.85
const RAIO_OCUPACAO_SLOT: float = 0.42
# Aproximação pelo lado da rua (+Z no mundo), de frente para a grade de caixas.
const OFFSET_APROXIMACAO_SLOT: Vector3 = Vector3(0.0, 0.0, 0.45)
const ALTURA_CAIXA_DEPOSITADA: float = 0.17

@export var ponto_parada: Vector3 = Vector3(-0.6, 0.0, 17.15)
@export var posicoes_descarga: Array = []

var zona_descarga: Node3D = null
var computador: Node = null
## Pedidos aguardando descarga; cada item tem produto_nome, categoria e quantidade_por_caixa.
var fila_pedidos: Array[Dictionary] = []
## Pedidos feitos após as 22:00, aguardando a entrega da manhã seguinte.
var fila_proximo_dia: Array[Dictionary] = []
var estado: int = Estado.OCULTO

var _fase: int = 0
var _tempo_estado: float = 0.0
var _angulo_portas: float = 0.0
var _velocidade_saida: float = 0.0
var _carga_atual: Array[Dictionary] = []
var _slot_alvo: int = -1
var _caixas_entregues: int = 0
## Lista ordenada de pontos de passagem atuais do entregador (coordenadas locais).
var waypoints: Array[Vector3] = []

var _visual: Node3D
var _porta_esq: Node3D
var _porta_dir: Node3D
var _entregador: Node3D
var _caixas_maos: Array[MeshInstance3D] = []
var _colisao_caminhao: StaticBody3D
var _corpos_colisao: Array[CollisionObject3D] = []


func _ready() -> void:
	add_to_group("caminhao_entrega")
	_resolver_posicoes_zona()
	_montar_caminhao()
	_montar_colisoes()
	_montar_entregador()
	_entregador.visible = false
	_aplicar_portas()
	_definir_colisao_ativa(false)
	visible = false


func _resolver_posicoes_zona() -> void:
	if not posicoes_descarga.is_empty():
		return
	if zona_descarga == null:
		return
	for filho in zona_descarga.get_children():
		if filho is Marker3D:
			posicoes_descarga.append((filho as Marker3D).global_position)


## Enfileira várias caixas de um mesmo pedido. Chamado pelo computador.
## Retorna true quando o pedido foi agendado para a manhã seguinte.
func adicionar_pedido(produto_nome: String, categoria: String, quantidade_caixas: int, quantidade_por_caixa: int) -> bool:
	var agendado: bool = _expediente_encerrado()
	for _i in range(maxi(quantidade_caixas, 0)):
		var item: Dictionary = {
			"produto_nome": produto_nome,
			"categoria": categoria,
			"quantidade_por_caixa": quantidade_por_caixa,
		}
		if agendado:
			fila_proximo_dia.append(item)
		else:
			fila_pedidos.append(item)
	if agendado:
		var gm: Node = _obter_game_manager()
		if gm != null and gm.has_method("salvar_jogo"):
			gm.call("salvar_jogo")
	return agendado


## Compatibilidade com chamadas antigas.
func enfileirar_caixas(produto_nome: String, categoria: String, quantidade_caixas: int, quantidade_por_caixa: int) -> void:
	adicionar_pedido(produto_nome, categoria, quantidade_caixas, quantidade_por_caixa)


func _obter_game_manager() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group("game_manager")


func _expediente_encerrado() -> bool:
	var gm: Node = _obter_game_manager()
	if gm == null:
		return false
	var valor: Variant = gm.get("expediente_encerrado")
	if typeof(valor) == TYPE_BOOL:
		return bool(valor)
	return false


func liberar_entregas_proximo_dia() -> void:
	if fila_proximo_dia.is_empty():
		return
	for item in fila_proximo_dia:
		fila_pedidos.append(item)
	fila_proximo_dia.clear()
	if estado == Estado.OCULTO and not fila_pedidos.is_empty():
		_iniciar_chegada()


func obter_fila_proximo_dia_para_save() -> Array:
	var copia: Array = []
	for item in fila_proximo_dia:
		copia.append(item.duplicate(true))
	return copia


func restaurar_fila_proximo_dia(dados: Array) -> void:
	fila_proximo_dia.clear()
	for item_variant in dados:
		if typeof(item_variant) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = item_variant as Dictionary
		var produto_nome: String = str(item.get("produto_nome", ""))
		if produto_nome.is_empty():
			continue
		produto_nome = CatalogoProdutos.normalizar_nome(produto_nome)
		var unidades_padrao: int = CatalogoProdutos.obter_unidades(produto_nome)
		fila_proximo_dia.append({
			"produto_nome": produto_nome,
			"categoria": str(item.get("categoria", "secos")),
			"quantidade_por_caixa": int(item.get("quantidade_por_caixa", unidades_padrao)),
		})


func obter_nome_estado() -> String:
	match estado:
		Estado.OCULTO:
			return "OCULTO"
		Estado.CHEGANDO:
			return "CHEGANDO"
		Estado.ABRINDO_PORTA:
			return "ABRINDO_PORTA"
		Estado.PEGANDO_CAIXAS:
			return "PEGANDO_CAIXAS"
		Estado.INDO_DESCARGA:
			return "INDO_DESCARGA"
		Estado.VOLTANDO_BAU:
			return "VOLTANDO_BAU"
		Estado.FECHANDO_E_SAINDO:
			return "FECHANDO_E_SAINDO"
	return "DESCONHECIDO"


func _process(delta: float) -> void:
	match estado:
		Estado.OCULTO:
			if not fila_pedidos.is_empty():
				_iniciar_chegada()
		Estado.CHEGANDO:
			_processar_chegando(delta)
		Estado.ABRINDO_PORTA:
			_processar_abrindo_porta(delta)
		Estado.PEGANDO_CAIXAS:
			_processar_pegando_caixas(delta)
		Estado.INDO_DESCARGA:
			_processar_indo_descarga(delta)
		Estado.VOLTANDO_BAU:
			_processar_voltando_bau(delta)
		Estado.FECHANDO_E_SAINDO:
			_processar_fechando_saindo(delta)


func _mudar_estado(novo_estado: int) -> void:
	estado = novo_estado
	_fase = 0
	_tempo_estado = 0.0
	match novo_estado:
		Estado.ABRINDO_PORTA:
			_entregador.visible = true
			_entregador.position = POS_CABINE_LOCAL
			_entregador.rotation = Vector3.ZERO
			_carga_atual.clear()
			_atualizar_caixas_maos()
			_definir_rota_cabine_ate_atras()
		Estado.PEGANDO_CAIXAS:
			waypoints.clear()
			_iniciar_carga()
		Estado.INDO_DESCARGA:
			_slot_alvo = -1
			waypoints.clear()
		Estado.VOLTANDO_BAU:
			_slot_alvo = -1
			_definir_rota_ate_atras()
		Estado.FECHANDO_E_SAINDO:
			_definir_rota_ate_atras()


func _iniciar_chegada() -> void:
	_mudar_estado(Estado.CHEGANDO)
	visible = true
	_definir_colisao_ativa(true)
	position = Vector3(X_INICIO_RUA, 0.0, ponto_parada.z)
	_angulo_portas = 0.0
	_aplicar_portas()
	_velocidade_saida = 0.0
	_entregador.visible = false
	_carga_atual.clear()
	_atualizar_caixas_maos()


func _processar_chegando(delta: float) -> void:
	var distancia: float = ponto_parada.x - position.x
	var abs_dist: float = absf(distancia)
	if abs_dist <= 0.02:
		position.x = ponto_parada.x
		_tocar_som_buzina()
		_mudar_estado(Estado.ABRINDO_PORTA)
		return
	var direcao: float = signf(distancia)
	var velocidade: float = clampf(abs_dist * 1.1, 1.2, VELOCIDADE_CHEGADA)
	position.x += direcao * minf(velocidade * delta, abs_dist)


func _processar_abrindo_porta(delta: float) -> void:
	if _fase == 0:
		if _mover_entregador_waypoints(delta):
			_fase = 1
		return
	if _atualizar_portas(delta, true):
		_mudar_estado(Estado.PEGANDO_CAIXAS)


func _iniciar_carga() -> void:
	_carga_atual.clear()
	var limite: int = mini(MAX_CAIXAS_POR_VIAGEM, fila_pedidos.size())
	for _i in range(limite):
		var item: Dictionary = fila_pedidos[0]
		fila_pedidos.remove_at(0)
		_carga_atual.append(item)
	_atualizar_caixas_maos()
	_tempo_estado = 0.0


func _processar_pegando_caixas(delta: float) -> void:
	if _carga_atual.is_empty():
		if fila_pedidos.is_empty():
			_mudar_estado(Estado.FECHANDO_E_SAINDO)
		else:
			_iniciar_carga()
		return
	_tempo_estado += delta
	if _tempo_estado >= TEMPO_PEGAR_CAIXAS:
		_mudar_estado(Estado.INDO_DESCARGA)


func _processar_indo_descarga(delta: float) -> void:
	if _fase == 0:
		if _slot_alvo < 0:
			_slot_alvo = _encontrar_slot_livre()
			if _slot_alvo < 0:
				return
			_definir_rota_ate_slot(_slot_alvo)
		if _mover_entregador_waypoints(delta):
			_fase = 1
			_tempo_estado = 0.0
		return
	_tempo_estado += delta
	if _tempo_estado < TEMPO_DEPOSITAR:
		return
	_depositar_caixa(_slot_alvo)
	_slot_alvo = -1
	_tempo_estado = 0.0
	_fase = 0
	if _carga_atual.is_empty():
		if fila_pedidos.is_empty():
			_mudar_estado(Estado.FECHANDO_E_SAINDO)
		else:
			_mudar_estado(Estado.VOLTANDO_BAU)


func _processar_voltando_bau(delta: float) -> void:
	if not _mover_entregador_waypoints(delta):
		return
	if fila_pedidos.is_empty():
		_mudar_estado(Estado.FECHANDO_E_SAINDO)
	else:
		_mudar_estado(Estado.PEGANDO_CAIXAS)


func _processar_fechando_saindo(delta: float) -> void:
	match _fase:
		0:
			if _mover_entregador_waypoints(delta):
				if not fila_pedidos.is_empty():
					_mudar_estado(Estado.PEGANDO_CAIXAS)
				else:
					_fase = 1
		1:
			if not fila_pedidos.is_empty():
				# Novo pedido chegou antes de as portas fecharem: reabre e continua a viagem.
				estado = Estado.ABRINDO_PORTA
				_fase = 1
				_tempo_estado = 0.0
				waypoints.clear()
				return
			if _atualizar_portas(delta, false):
				_fase = 2
				_definir_rota_inversa_cabine()
		2:
			if _mover_entregador_waypoints(delta):
				_entregador.visible = false
				_fase = 3
				_velocidade_saida = 0.0
		3:
			_velocidade_saida = minf(_velocidade_saida + ACELERACAO_SAIDA * delta, VELOCIDADE_SAIDA_MAXIMA)
			position.x += _velocidade_saida * delta
			if position.x >= X_FIM_RUA:
				_ocultar_caminhao()


func _ocultar_caminhao() -> void:
	visible = false
	_definir_colisao_ativa(false)
	estado = Estado.OCULTO
	_fase = 0
	_tempo_estado = 0.0
	_angulo_portas = 0.0
	_aplicar_portas()
	_entregador.visible = false
	_carga_atual.clear()
	_atualizar_caixas_maos()
	waypoints.clear()


func _atualizar_portas(delta: float, abrir: bool) -> bool:
	var alvo: float = 90.0 if abrir else 0.0
	_angulo_portas = move_toward(_angulo_portas, alvo, VELOCIDADE_PORTAS * delta)
	_aplicar_portas()
	return absf(_angulo_portas - alvo) <= 0.01


func _aplicar_portas() -> void:
	if _porta_esq != null:
		_porta_esq.rotation_degrees = Vector3(0.0, -_angulo_portas, 0.0)
	if _porta_dir != null:
		_porta_dir.rotation_degrees = Vector3(0.0, _angulo_portas, 0.0)


func _mover_entregador_waypoints(delta: float) -> bool:
	while not waypoints.is_empty():
		var alvo_local: Vector3 = waypoints[0]
		var alvo: Vector3 = Vector3(alvo_local.x, 0.0, alvo_local.z)
		var atual: Vector3 = _entregador.position
		var diferenca: Vector3 = alvo - atual
		var distancia: float = diferenca.length()
		if distancia <= TOLERANCIA_ENTREGADOR:
			_entregador.position = alvo
			waypoints.remove_at(0)
			continue
		var passo: float = minf(VELOCIDADE_ENTREGADOR * delta, distancia)
		_entregador.position = atual + diferenca.normalized() * passo
		_girar_entregador_para_direcao(diferenca, delta)
		return false
	return true


func _girar_entregador_para_direcao(diferenca: Vector3, delta: float) -> void:
	# Equivalente a look_at apenas no eixo Y, com interpolação suave.
	var direcao_plana: Vector3 = Vector3(diferenca.x, 0.0, diferenca.z)
	if direcao_plana.length_squared() < 0.000001:
		return
	var direcao_normalizada: Vector3 = direcao_plana.normalized()
	var origem_global: Vector3 = _entregador.global_position
	var transform_alvo: Transform3D = _entregador.global_transform.looking_at(origem_global + direcao_normalizada, Vector3.UP)
	var alvo_y: float = transform_alvo.basis.get_euler().y
	var atual_y: float = _entregador.global_rotation.y
	var suave_y: float = lerp_angle(atual_y, alvo_y, clampf(delta * 10.0, 0.0, 1.0))
	_entregador.global_rotation = Vector3(0.0, suave_y, 0.0)


func _ponto_livre_calcada_local() -> Vector3:
	if posicoes_descarga.is_empty():
		return Vector3(-1.9, 0.0, -2.6)
	var soma_x: float = 0.0
	var maior_z: float = -9999.0
	for registro in posicoes_descarga:
		var posicao: Vector3 = registro
		soma_x += posicao.x
		maior_z = maxf(maior_z, posicao.z)
	var centro_x: float = soma_x / float(posicoes_descarga.size())
	var ponto_mundo: Vector3 = Vector3(centro_x, 0.0, maior_z + DISTANCIA_FRENTE_GRADE)
	var ponto_local: Vector3 = to_local(ponto_mundo)
	ponto_local.y = 0.0
	return ponto_local


func _definir_rota_cabine_ate_atras() -> void:
	waypoints.clear()
	waypoints.append(WAYPOINT_LATERAL_CABINE)
	waypoints.append(WAYPOINT_QUINA_TRASEIRA_BAU)
	waypoints.append(POS_TRASEIRA_LOCAL)


func _definir_rota_ate_atras() -> void:
	waypoints.clear()
	if _entregador.position.z < LIMITE_LOCAL_CALCADA:
		waypoints.append(_ponto_livre_calcada_local())
		waypoints.append(WAYPOINT_QUINA_TRASEIRA_BAU)
	waypoints.append(POS_TRASEIRA_LOCAL)


func _definir_rota_ate_slot(indice_slot: int) -> void:
	var pos_slot: Vector3 = _obter_posicao_slot(indice_slot)
	var alvo_mundo: Vector3 = pos_slot + OFFSET_APROXIMACAO_SLOT
	var alvo_local: Vector3 = to_local(alvo_mundo)
	alvo_local.y = 0.0
	waypoints.clear()
	if _entregador.position.z > LIMITE_LOCAL_CALCADA:
		waypoints.append(WAYPOINT_QUINA_TRASEIRA_BAU)
		waypoints.append(_ponto_livre_calcada_local())
	waypoints.append(alvo_local)


func _definir_rota_inversa_cabine() -> void:
	var rota_ida: Array[Vector3] = [
		POS_CABINE_LOCAL,
		WAYPOINT_LATERAL_CABINE,
		WAYPOINT_QUINA_TRASEIRA_BAU,
		POS_TRASEIRA_LOCAL,
	]
	waypoints.clear()
	for i in range(rota_ida.size() - 1, -1, -1):
		waypoints.append(rota_ida[i])


func _obter_posicao_slot(indice: int) -> Vector3:
	if indice < 0 or indice >= posicoes_descarga.size():
		return ponto_parada + Vector3(-1.5, 0.0, -4.0)
	var posicao: Vector3 = posicoes_descarga[indice]
	return posicao


func _slot_ocupado(indice: int) -> bool:
	var pos_slot: Vector3 = _obter_posicao_slot(indice)
	for no in get_tree().get_nodes_in_group("interagivel"):
		if no == null or not is_instance_valid(no):
			continue
		if not no.has_method("pegar"):
			continue
		var no3d: Node3D = no as Node3D
		if no3d == null:
			continue
		var p: Vector3 = no3d.global_position
		var dx: float = p.x - pos_slot.x
		var dz: float = p.z - pos_slot.z
		if dx * dx + dz * dz < RAIO_OCUPACAO_SLOT * RAIO_OCUPACAO_SLOT:
			return true
	return false


func _encontrar_slot_livre() -> int:
	for i in range(posicoes_descarga.size()):
		if not _slot_ocupado(i):
			return i
	return -1


func _depositar_caixa(indice_slot: int) -> void:
	if _carga_atual.is_empty():
		return
	var dados: Dictionary = _carga_atual[0]
	_carga_atual.remove_at(0)
	_atualizar_caixas_maos()
	var pai: Node = get_parent()
	if pai == null:
		pai = get_tree().current_scene
	if pai == null:
		return
	var caixa = CaixaEntregaScript.new()
	_caixas_entregues += 1
	caixa.name = "CaixaEntregue%d" % _caixas_entregues
	var nome_produto: String = CatalogoProdutos.normalizar_nome(str(dados.get("produto_nome", CatalogoProdutos.PRODUTO_ARROZ_NOVO)))
	caixa.produto_nome = nome_produto
	caixa.categoria = str(dados.get("categoria", CatalogoProdutos.obter_categoria(nome_produto)))
	var unidades_padrao: int = CatalogoProdutos.obter_unidades(nome_produto)
	caixa.quantidade = int(dados.get("quantidade_por_caixa", unidades_padrao))
	pai.add_child(caixa)
	var pos_slot: Vector3 = _obter_posicao_slot(indice_slot)
	caixa.global_position = pos_slot + Vector3(0.0, ALTURA_CAIXA_DEPOSITADA, 0.0)


func _cor_do_produto(nome: String) -> Color:
	return CatalogoProdutos.obter_cor(CatalogoProdutos.normalizar_nome(nome))


func _atualizar_caixas_maos() -> void:
	for i in range(_caixas_maos.size()):
		var visual: MeshInstance3D = _caixas_maos[i]
		if visual == null:
			continue
		var mostrar: bool = i < _carga_atual.size()
		visual.visible = mostrar
		if not mostrar:
			continue
		var dados: Dictionary = _carga_atual[i]
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = _cor_do_produto(str(dados.get("produto_nome", "")))
		material.roughness = 0.9
		visual.material_override = material


func _criar_box(no_pai: Node3D, nome: String, tamanho: Vector3, posicao: Vector3, cor: Color) -> MeshInstance3D:
	var bloco: MeshInstance3D = MeshInstance3D.new()
	bloco.name = nome
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = tamanho
	bloco.mesh = mesh
	bloco.position = posicao
	bloco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = cor
	material.roughness = 0.9
	bloco.material_override = material
	no_pai.add_child(bloco)
	return bloco


func _criar_cilindro(no_pai: Node3D, nome: String, raio: float, altura: float, posicao: Vector3, cor: Color) -> MeshInstance3D:
	var bloco: MeshInstance3D = MeshInstance3D.new()
	bloco.name = nome
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = raio
	mesh.bottom_radius = raio
	mesh.height = altura
	mesh.radial_segments = 12
	mesh.rings = 1
	bloco.mesh = mesh
	bloco.position = posicao
	bloco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = cor
	material.roughness = 0.9
	bloco.material_override = material
	no_pai.add_child(bloco)
	return bloco


func _montar_caminhao() -> void:
	_visual = Node3D.new()
	_visual.name = "VisualCaminhao"
	add_child(_visual)

	var cor_cabine: Color = Color(0.16, 0.42, 0.72)
	var cor_bau: Color = Color(0.88, 0.88, 0.85)
	var cor_escura: Color = Color(0.10, 0.10, 0.12)
	var cor_roda: Color = Color(0.07, 0.07, 0.08)
	var cor_vidro: Color = Color(0.45, 0.72, 0.88)
	var cor_porta: Color = Color(0.74, 0.76, 0.79)

	# Chassi, cabine e baú.
	_criar_box(_visual, "Chassi", Vector3(4.7, 0.18, 1.75), Vector3(0.1, 0.55, 0.0), cor_escura)
	_criar_box(_visual, "Cabine", Vector3(1.45, 1.55, 1.95), Vector3(1.58, 1.25, 0.0), cor_cabine)
	_criar_box(_visual, "ParaBrisa", Vector3(0.05, 0.58, 1.55), Vector3(2.32, 1.58, 0.0), cor_vidro)
	_criar_box(_visual, "JanelaLadoEsq", Vector3(0.72, 0.5, 0.04), Vector3(1.72, 1.6, -0.99), cor_vidro)
	_criar_box(_visual, "JanelaLadoDir", Vector3(0.72, 0.5, 0.04), Vector3(1.72, 1.6, 0.99), cor_vidro)
	_criar_box(_visual, "ParaChoque", Vector3(0.16, 0.28, 1.9), Vector3(2.34, 0.62, 0.0), cor_escura)
	_criar_box(_visual, "FarolEsq", Vector3(0.06, 0.18, 0.32), Vector3(2.34, 0.98, -0.68), Color(0.98, 0.9, 0.55))
	_criar_box(_visual, "FarolDir", Vector3(0.06, 0.18, 0.32), Vector3(2.34, 0.98, 0.68), Color(0.98, 0.9, 0.55))

	_criar_box(_visual, "Bau", Vector3(3.0, 2.0, 2.05), Vector3(-0.75, 1.62, 0.0), cor_bau)
	_criar_box(_visual, "FaixaBau", Vector3(3.02, 0.28, 2.06), Vector3(-0.75, 1.08, 0.0), cor_cabine)
	_criar_box(_visual, "InteriorBau", Vector3(0.04, 1.78, 1.86), Vector3(-2.255, 1.62, 0.0), Color(0.09, 0.09, 0.11))

	# Quatro rodas (CylinderMesh deitado no eixo Z).
	var posicoes_rodas: Array[Vector3] = [
		Vector3(1.45, 0.42, -0.98),
		Vector3(1.45, 0.42, 0.98),
		Vector3(-1.05, 0.42, -0.98),
		Vector3(-1.05, 0.42, 0.98),
	]
	for i in range(posicoes_rodas.size()):
		var roda: MeshInstance3D = _criar_cilindro(_visual, "Roda%d" % (i + 1), 0.42, 0.26, posicoes_rodas[i], cor_roda)
		roda.rotation_degrees = Vector3(90.0, 0.0, 0.0)

	# Duas portas traseiras articuladas em pivôs (abrem 90 graus para fora).
	_porta_esq = Node3D.new()
	_porta_esq.name = "PortaTraseiraEsquerda"
	_porta_esq.position = Vector3(-2.29, 1.62, -1.0)
	_visual.add_child(_porta_esq)
	_criar_box(_porta_esq, "PainelPortaEsq", Vector3(0.07, 1.86, 0.98), Vector3(0.0, 0.0, 0.49), cor_porta)
	_criar_box(_porta_esq, "TravessaPortaEsq", Vector3(0.09, 0.1, 0.98), Vector3(0.0, 0.55, 0.49), cor_cabine)
	_criar_box(_porta_esq, "PuxadorPortaEsq", Vector3(0.11, 0.22, 0.06), Vector3(-0.02, -0.05, 0.88), cor_escura)

	_porta_dir = Node3D.new()
	_porta_dir.name = "PortaTraseiraDireita"
	_porta_dir.position = Vector3(-2.29, 1.62, 1.0)
	_visual.add_child(_porta_dir)
	_criar_box(_porta_dir, "PainelPortaDir", Vector3(0.07, 1.86, 0.98), Vector3(0.0, 0.0, -0.49), cor_porta)
	_criar_box(_porta_dir, "TravessaPortaDir", Vector3(0.09, 0.1, 0.98), Vector3(0.0, 0.55, -0.49), cor_cabine)
	_criar_box(_porta_dir, "PuxadorPortaDir", Vector3(0.11, 0.22, 0.06), Vector3(-0.02, -0.05, -0.88), cor_escura)


func _montar_colisoes() -> void:
	_colisao_caminhao = StaticBody3D.new()
	_colisao_caminhao.name = "ColisaoCaminhao"
	add_child(_colisao_caminhao)
	_corpos_colisao.append(_colisao_caminhao)

	# Cabine e chassi (bloqueiam jogador e objetos).
	_criar_forma_colisao(_colisao_caminhao, Vector3(1.58, 1.25, 0.0), Vector3(1.45, 1.55, 1.95), "ColisaoCabine")
	_criar_forma_colisao(_colisao_caminhao, Vector3(0.1, 0.45, 0.0), Vector3(4.7, 0.5, 1.85), "ColisaoChassi")

	# Baú em casca (laterais, teto, piso e frente), com a abertura traseira livre.
	_criar_forma_colisao(_colisao_caminhao, Vector3(-0.75, 0.66, 0.0), Vector3(3.0, 0.08, 2.05), "ColisaoBauPiso")
	_criar_forma_colisao(_colisao_caminhao, Vector3(-0.75, 2.58, 0.0), Vector3(3.0, 0.08, 2.05), "ColisaoBauTeto")
	_criar_forma_colisao(_colisao_caminhao, Vector3(-0.75, 1.62, -0.985), Vector3(3.0, 2.0, 0.08), "ColisaoBauLateralEsq")
	_criar_forma_colisao(_colisao_caminhao, Vector3(-0.75, 1.62, 0.985), Vector3(3.0, 2.0, 0.08), "ColisaoBauLateralDir")
	_criar_forma_colisao(_colisao_caminhao, Vector3(0.71, 1.62, 0.0), Vector3(0.08, 2.0, 2.05), "ColisaoBauFrente")

	# Portas traseiras com colisão própria, girando junto com os pivôs.
	_criar_colisao_porta(_porta_esq, "ColisaoPortaEsquerda", Vector3(0.0, 0.0, 0.49), Vector3(0.09, 1.86, 0.98))
	_criar_colisao_porta(_porta_dir, "ColisaoPortaDireita", Vector3(0.0, 0.0, -0.49), Vector3(0.09, 1.86, 0.98))


func _criar_forma_colisao(corpo: CollisionObject3D, posicao: Vector3, tamanho: Vector3, nome: String) -> void:
	var colisao: CollisionShape3D = CollisionShape3D.new()
	colisao.name = nome
	var forma: BoxShape3D = BoxShape3D.new()
	forma.size = tamanho
	colisao.shape = forma
	colisao.position = posicao
	corpo.add_child(colisao)


func _criar_colisao_porta(porta: Node3D, nome: String, posicao_painel: Vector3, tamanho: Vector3) -> void:
	var corpo: AnimatableBody3D = AnimatableBody3D.new()
	corpo.name = nome
	corpo.position = posicao_painel
	corpo.sync_to_physics = true
	porta.add_child(corpo)
	_criar_forma_colisao(corpo, Vector3.ZERO, tamanho, "Colisao")
	_corpos_colisao.append(corpo)


func _definir_colisao_ativa(ativa: bool) -> void:
	var camada: int = 1 if ativa else 0
	for corpo in _corpos_colisao:
		if corpo == null or not is_instance_valid(corpo):
			continue
		corpo.collision_layer = camada
		corpo.collision_mask = 0


func _montar_entregador() -> void:
	_entregador = Node3D.new()
	_entregador.name = "Entregador"
	_entregador.position = POS_CABINE_LOCAL
	add_child(_entregador)

	var cor_uniforme: Color = Color(0.95, 0.52, 0.12)
	var cor_refletivo: Color = Color(0.96, 0.93, 0.62)
	var cor_calca: Color = Color(0.16, 0.20, 0.30)
	var cor_pele: Color = Color(0.82, 0.63, 0.49)
	var cor_bone: Color = Color(0.16, 0.42, 0.72)

	_criar_box(_entregador, "PernaEsq", Vector3(0.16, 0.75, 0.18), Vector3(-0.14, 0.375, 0.0), cor_calca)
	_criar_box(_entregador, "PernaDir", Vector3(0.16, 0.75, 0.18), Vector3(0.14, 0.375, 0.0), cor_calca)
	_criar_box(_entregador, "TroncoUniforme", Vector3(0.52, 0.72, 0.30), Vector3(0.0, 1.11, 0.0), cor_uniforme)
	_criar_box(_entregador, "FaixaRefletiva", Vector3(0.54, 0.12, 0.32), Vector3(0.0, 1.08, 0.0), cor_refletivo)
	_criar_box(_entregador, "BracoEsq", Vector3(0.14, 0.58, 0.16), Vector3(-0.36, 1.10, -0.10), cor_uniforme)
	_criar_box(_entregador, "BracoDir", Vector3(0.14, 0.58, 0.16), Vector3(0.36, 1.10, -0.10), cor_uniforme)
	_criar_cilindro(_entregador, "Cabeca", 0.18, 0.34, Vector3(0.0, 1.66, 0.0), cor_pele)
	_criar_box(_entregador, "Bone", Vector3(0.40, 0.12, 0.40), Vector3(0.0, 1.88, 0.0), cor_bone)

	# Espaços visuais para até 2 caixas carregadas nos braços.
	for i in range(MAX_CAIXAS_POR_VIAGEM):
		var x_caixa: float = -0.19 if i == 0 else 0.19
		var caixa_visual: MeshInstance3D = _criar_box(_entregador, "CaixaMao%d" % (i + 1), Vector3(0.34, 0.26, 0.34), Vector3(x_caixa, 1.02, -0.34), Color(0.72, 0.52, 0.3))
		caixa_visual.visible = false
		_caixas_maos.append(caixa_visual)


func _obter_gerenciador_audio() -> GerenciadorAudioScript:
	if not is_inside_tree():
		return null
	var no: Node = get_tree().get_first_node_in_group("gerenciador_audio")
	if no == null:
		return null
	return no as GerenciadorAudioScript


func _tocar_som_buzina() -> void:
	var audio: GerenciadorAudioScript = _obter_gerenciador_audio()
	if audio != null:
		audio.tocar_buzina_caminhao()
