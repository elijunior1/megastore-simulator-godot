extends CharacterBody3D
## Cliente simples: pega de 1 a 3 produtos em prateleiras com estoque,
## vai até o caixa, espera ser atendido e sai da loja.

enum Estado { INDO_PRATELEIRA, INDO_CAIXA, AGUARDANDO_CAIXA, SEM_ESTOQUE, SAINDO }

const VELOCIDADE = 2.4
const ALCANCE_PRATELEIRA = 1.5
const TOLERANCIA_CHEGADA = 0.2
const TOLERANCIA_CORREDOR = 0.25
const TEMPO_SEM_ESTOQUE = 2.0
const RAIO_CORPO = 0.3
const ALTURA_CORPO = 1.7
# Corredor de entrada/saída pelo vão da porta, longe da Zona de Descarga e da rua.
const PORTA_EXTERNA: Vector3 = Vector3(5.4, 0.0, 11.8)
const PORTA_INTERNA: Vector3 = Vector3(5.4, 0.0, 9.0)
# Centro da calçada, onde o cliente caminha até a porta e depois até a ponta.
const CALCADA_Z_CENTRO: float = 12.55
const CORES = [
	Color(0.85, 0.35, 0.30),
	Color(0.30, 0.55, 0.85),
	Color(0.35, 0.70, 0.40),
	Color(0.85, 0.65, 0.25),
	Color(0.65, 0.40, 0.80),
]

@export var ponto_saida: Vector3 = Vector3(14.0, 0.0, CALCADA_Z_CENTRO)

var estado: int = Estado.INDO_PRATELEIRA
var itens: Array = []
## Forma de pagamento sorteada para este cliente: "Cartão" ou "Dinheiro".
var forma_pagamento: String = "Cartão"

var _prateleira_alvo = null
var _caixa = null
var _usando_corredor := false
var _tempo_sem_estoque := 0.0
var _itens_desejados: int = 1
var _caminho_entrada: Array[Vector3] = []
var _caminho_saida: Array[Vector3] = []


func _ready() -> void:
	add_to_group("clientes")
	# Camada 2 e máscara 0: o cliente não bloqueia o jogador nem o raio de interação,
	# e o movimento em linha reta não depende de colisões físicas.
	collision_layer = 2
	collision_mask = 0
	forma_pagamento = "Cartão" if randi() % 2 == 0 else "Dinheiro"
	_itens_desejados = randi_range(1, 3)
	_montar_corpo()
	_montar_colisao()
	_montar_caminho_entrada()
	if not _escolher_prateleira():
		_entrar_em_espera_sem_estoque()


func _montar_caminho_entrada() -> void:
	_caminho_entrada.clear()
	# Anda pela calçada até alinhar com a porta, atravessa o vão automático
	# e só então segue para as prateleiras.
	var alinhamento: Vector3 = Vector3(PORTA_EXTERNA.x, 0.0, global_position.z)
	if absf(global_position.x - alinhamento.x) > TOLERANCIA_CORREDOR:
		_caminho_entrada.append(alinhamento)
	_caminho_entrada.append(PORTA_EXTERNA)
	_caminho_entrada.append(PORTA_INTERNA)


func _physics_process(delta: float) -> void:
	match estado:
		Estado.INDO_PRATELEIRA:
			_processar_indo_prateleira(delta)
		Estado.INDO_CAIXA:
			_processar_indo_caixa(delta)
		Estado.AGUARDANDO_CAIXA:
			_processar_aguardando_caixa(delta)
		Estado.SEM_ESTOQUE:
			_processar_sem_estoque(delta)
		Estado.SAINDO:
			_processar_saindo(delta)


func _escolher_prateleira() -> bool:
	var disponiveis: Array = []
	for grupo in ["prateleira", "geladeira"]:
		for movel in get_tree().get_nodes_in_group(str(grupo)):
			if int(movel.quantidade_atual) > 0:
				disponiveis.append(movel)

	if disponiveis.is_empty():
		_prateleira_alvo = null
		return false

	_prateleira_alvo = disponiveis[randi() % disponiveis.size()]
	return true


func _processar_indo_prateleira(delta: float) -> void:
	# Primeiro entra pela calçada e pelo vão da porta, evitando a zona de descarga.
	if not _caminho_entrada.is_empty():
		var ponto_entrada: Vector3 = _caminho_entrada[0]
		_mover_para(ponto_entrada, delta)
		if _distancia_horizontal(ponto_entrada) <= TOLERANCIA_CHEGADA:
			_caminho_entrada.remove_at(0)
		return

	if _prateleira_alvo == null or not is_instance_valid(_prateleira_alvo):
		if not _escolher_prateleira():
			if tem_itens():
				_ir_para_caixa()
			else:
				_entrar_em_espera_sem_estoque()
			return

	var alvo: Vector3 = _prateleira_alvo.to_global(Vector3(0.0, 0.0, ALCANCE_PRATELEIRA))
	_mover_para(alvo, delta)
	if _distancia_horizontal(alvo) > TOLERANCIA_CHEGADA:
		return

	var resultado: Dictionary = _prateleira_alvo.retirar_produto()
	if bool(resultado.get("sucesso", false)):
		itens.append({
			"nome": str(resultado.get("nome", "")),
			"preco": float(resultado.get("preco", 0.0)),
		})
		# Continua comprando até completar o total sorteado (1 a 3 itens).
		if itens.size() >= _itens_desejados:
			_ir_para_caixa()
		elif not _escolher_prateleira():
			# Acabou o estoque: vai ao caixa com o que já pegou.
			_ir_para_caixa()
	elif not _escolher_prateleira():
		if tem_itens():
			_ir_para_caixa()
		else:
			_entrar_em_espera_sem_estoque()


func _ir_para_caixa() -> void:
	_caixa = get_tree().get_first_node_in_group("caixa")
	if _caixa == null:
		iniciar_saida()
		return
	estado = Estado.INDO_CAIXA
	_usando_corredor = false
	_caixa.entrar_na_fila(self)


func _processar_indo_caixa(delta: float) -> void:
	if _caixa == null or not is_instance_valid(_caixa):
		_caixa = null
		iniciar_saida()
		return

	var indice: int = int(_caixa.indice_na_fila(self))
	if indice < 0:
		indice = int(_caixa.entrar_na_fila(self))

	if not _usando_corredor:
		var alvo_corredor: Vector3 = _caixa.ponto_aproximacao()
		_mover_para(alvo_corredor, delta)
		if _distancia_horizontal(alvo_corredor) <= TOLERANCIA_CORREDOR:
			_usando_corredor = true
		return

	var alvo_fila: Vector3 = _caixa.posicao_na_fila(indice)
	_mover_para(alvo_fila, delta)
	if indice == 0 and _distancia_horizontal(alvo_fila) <= TOLERANCIA_CHEGADA:
		estado = Estado.AGUARDANDO_CAIXA


func _processar_aguardando_caixa(delta: float) -> void:
	if _caixa == null or not is_instance_valid(_caixa):
		_caixa = null
		iniciar_saida()
		return

	var indice: int = int(_caixa.indice_na_fila(self))
	if indice < 0:
		indice = int(_caixa.entrar_na_fila(self))
	if indice > 0:
		estado = Estado.INDO_CAIXA
		_usando_corredor = true
		return

	_mover_para(_caixa.posicao_na_fila(0), delta)


func _entrar_em_espera_sem_estoque() -> void:
	_prateleira_alvo = null
	_tempo_sem_estoque = TEMPO_SEM_ESTOQUE
	estado = Estado.SEM_ESTOQUE


func _processar_sem_estoque(delta: float) -> void:
	_tempo_sem_estoque -= delta
	if _tempo_sem_estoque <= 0.0:
		iniciar_saida()


func _processar_saindo(delta: float) -> void:
	if not _caminho_saida.is_empty():
		var ponto_saida_interno: Vector3 = _caminho_saida[0]
		_mover_para(ponto_saida_interno, delta)
		if _distancia_horizontal(ponto_saida_interno) <= TOLERANCIA_CHEGADA:
			_caminho_saida.remove_at(0)
		return
	_mover_para(ponto_saida, delta)
	if _distancia_horizontal(ponto_saida) <= TOLERANCIA_CHEGADA:
		queue_free()


func tem_itens() -> bool:
	return not itens.is_empty()


func valor_total() -> float:
	var total := 0.0
	for item in itens:
		total += float(item.get("preco", 0.0))
	return total


func esta_no_balcao() -> bool:
	return estado == Estado.AGUARDANDO_CAIXA


## Chamado pelo caixa depois de receber o pagamento.
func iniciar_saida() -> void:
	if _caixa != null and is_instance_valid(_caixa):
		_caixa.remover_da_fila(self)
	_caixa = null
	_prateleira_alvo = null
	itens.clear()
	_caminho_saida.clear()
	# Se ainda está dentro da loja, passa pelo vão da porta; se já está na
	# calçada, segue direto para a extremidade lateral.
	if global_position.z < 10.1:
		_caminho_saida.append(PORTA_INTERNA)
		_caminho_saida.append(PORTA_EXTERNA)
	estado = Estado.SAINDO


func _mover_para(alvo: Vector3, delta: float) -> void:
	var destino := Vector3(alvo.x, global_position.y, alvo.z)
	global_position = global_position.move_toward(destino, VELOCIDADE * delta)


func _distancia_horizontal(alvo: Vector3) -> float:
	var diferenca := Vector3(alvo.x - global_position.x, 0.0, alvo.z - global_position.z)
	return diferenca.length()


func _montar_corpo() -> void:
	var malha: MeshInstance3D = null
	for filho in get_children():
		if filho is MeshInstance3D:
			malha = filho
			break

	if malha == null:
		malha = MeshInstance3D.new()
		malha.name = "Corpo"
		malha.position = Vector3(0.0, ALTURA_CORPO * 0.5, 0.0)
		add_child(malha)

	if malha.mesh == null:
		var capsula_mesh := CapsuleMesh.new()
		capsula_mesh.radius = RAIO_CORPO
		capsula_mesh.height = ALTURA_CORPO
		malha.mesh = capsula_mesh

	if malha.material_override == null:
		var material := StandardMaterial3D.new()
		material.albedo_color = CORES[randi() % CORES.size()]
		material.roughness = 0.9
		malha.material_override = material


func _montar_colisao() -> void:
	for filho in get_children():
		if filho is CollisionShape3D:
			return

	var colisao := CollisionShape3D.new()
	colisao.name = "Colisao"
	var capsula := CapsuleShape3D.new()
	capsula.radius = RAIO_CORPO
	capsula.height = ALTURA_CORPO
	colisao.shape = capsula
	colisao.position = Vector3(0.0, ALTURA_CORPO * 0.5, 0.0)
	add_child(colisao)
