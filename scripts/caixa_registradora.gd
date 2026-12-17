extends StaticBody3D
## Balcão com caixa registradora. Organiza a fila de clientes e cobra o cliente atual.

const TAMANHO_BALCAO = Vector3(1.8, 1.0, 0.8)
const TAMANHO_REGISTRADORA = Vector3(0.55, 0.35, 0.45)
const TAMANHO_VISOR = Vector3(0.38, 0.2, 0.04)
const POSICAO_FRENTE_LOCAL = Vector3(0.0, 0.0, 0.95)
const ESPACO_FILA = 0.85
const PONTO_APROXIMACAO_LOCAL = Vector3(0.0, 0.0, 3.6)

# Cliente que está na frente da fila (pode ainda estar caminhando até o balcão).
var cliente_atual = null

var _fila: Array = []
var _game_manager = null


func _ready() -> void:
	add_to_group("caixa")
	_garantir_estrutura()
	_garantir_colisao()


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
	for filho in get_children():
		if filho is CollisionShape3D:
			return

	var colisao_balcao := CollisionShape3D.new()
	colisao_balcao.name = "ColisaoBalcao"
	var forma_balcao := BoxShape3D.new()
	forma_balcao.size = TAMANHO_BALCAO
	colisao_balcao.shape = forma_balcao
	colisao_balcao.position = Vector3(0.0, TAMANHO_BALCAO.y * 0.5, 0.0)
	add_child(colisao_balcao)

	# Ajuda o raio de interação do jogador a atingir o balcão mesmo mirando na registradora.
	var colisao_registradora := CollisionShape3D.new()
	colisao_registradora.name = "ColisaoRegistradora"
	var forma_registradora := BoxShape3D.new()
	forma_registradora.size = Vector3(0.6, 0.55, 0.5)
	colisao_registradora.shape = forma_registradora
	colisao_registradora.position = Vector3(0.0, TAMANHO_BALCAO.y + 0.225, 0.0)
	add_child(colisao_registradora)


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
	var i: int = maxi(indice, 0)
	var posicao_local := Vector3(0.0, 0.0, POSICAO_FRENTE_LOCAL.z + float(i) * ESPACO_FILA)
	return to_global(posicao_local)


func ponto_aproximacao() -> Vector3:
	return to_global(PONTO_APROXIMACAO_LOCAL)


func pode_cobrar() -> bool:
	_limpar_fila_invalida()
	if cliente_atual == null:
		return false
	if not cliente_atual.tem_itens():
		return false
	return bool(cliente_atual.esta_no_balcao())


## Cobra o cliente que está esperando na frente do balcão.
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
