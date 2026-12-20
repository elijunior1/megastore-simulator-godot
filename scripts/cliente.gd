extends CharacterBody3D
## Cliente simples: pega de 1 a 3 produtos em prateleiras com estoque,
## vai até o caixa, espera ser atendido e sai da loja.

const TexturasProcedurais = preload("res://scripts/texturas_procedurais.gd")

enum Estado { PEGANDO_CESTINHA, INDO_PRATELEIRA, INDO_CAIXA, AGUARDANDO_CAIXA, SEM_ESTOQUE, DEVOLVENDO_CESTINHA, SAINDO }

const VELOCIDADE = 2.4
const ALCANCE_PRATELEIRA = 1.5
const TOLERANCIA_CHEGADA = 0.2
const TOLERANCIA_CORREDOR = 0.25
const TEMPO_SEM_ESTOQUE = 2.0
const RAIO_CORPO = 0.3
const ALTURA_CORPO = 1.7
const POSICAO_CESTA_LOCAL: Vector3 = Vector3(0.0, 0.76, -0.42)
const COR_CESTA: Color = Color(0.78, 0.14, 0.12)
const COR_CESTA_BORDA: Color = Color(0.90, 0.24, 0.19)
const COR_CESTA_ALCA: Color = Color(0.55, 0.09, 0.08)
const MAX_ITENS_CESTA: int = 3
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

static var _cache_materiais: Dictionary = {}

var estado: int = Estado.PEGANDO_CESTINHA
var itens: Array = []
## Forma de pagamento sorteada para este cliente: "Cartão" ou "Dinheiro".
var forma_pagamento: String = "Cartão"

var _prateleira_alvo = null
var _caixa = null
var _suporte_cestinhas = null
var _usando_corredor := false
var _tempo_sem_estoque := 0.0
var _itens_desejados: int = 1
var _caminho_entrada: Array[Vector3] = []
var _caminho_saida: Array[Vector3] = []
var _cesta_obtida: bool = false
var _cesta_carregada: Node3D = null
var _produtos_cesta: Node3D = null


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
	_montar_cesta_carregada()
	_montar_caminho_entrada()
	_escolher_prateleira()
	estado = Estado.PEGANDO_CESTINHA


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
		Estado.PEGANDO_CESTINHA:
			_processar_pegando_cestinha(delta)
		Estado.INDO_PRATELEIRA:
			_processar_indo_prateleira(delta)
		Estado.INDO_CAIXA:
			_processar_indo_caixa(delta)
		Estado.AGUARDANDO_CAIXA:
			_processar_aguardando_caixa(delta)
		Estado.SEM_ESTOQUE:
			_processar_sem_estoque(delta)
		Estado.DEVOLVENDO_CESTINHA:
			_processar_devolvendo_cestinha(delta)
		Estado.SAINDO:
			_processar_saindo(delta)


func _movel_tem_estoque(movel: Variant) -> bool:
	if movel == null:
		return false
	var objeto: Object = movel as Object
	if objeto == null:
		return false
	if objeto.has_method("tem_estoque"):
		return bool(objeto.call("tem_estoque"))
	if objeto.has_method("obter_quantidade_total"):
		return int(objeto.call("obter_quantidade_total")) > 0
	return int(movel.quantidade_atual) > 0


func _escolher_prateleira() -> bool:
	var disponiveis: Array = []
	for grupo in ["prateleira", "geladeira"]:
		for movel in get_tree().get_nodes_in_group(str(grupo)):
			if _movel_tem_estoque(movel):
				disponiveis.append(movel)

	if disponiveis.is_empty():
		_prateleira_alvo = null
		return false

	_prateleira_alvo = disponiveis[randi() % disponiveis.size()]
	return true


func _obter_suporte_cestinhas():
	if _suporte_cestinhas != null and is_instance_valid(_suporte_cestinhas):
		return _suporte_cestinhas
	_suporte_cestinhas = get_tree().get_first_node_in_group("suporte_cestinhas")
	return _suporte_cestinhas


func _processar_pegando_cestinha(delta: float) -> void:
	# Primeiro entra pela calçada e atravessa a porta automática.
	if not _caminho_entrada.is_empty():
		var ponto_entrada: Vector3 = _caminho_entrada[0]
		_mover_para(ponto_entrada, delta)
		if _distancia_horizontal(ponto_entrada) <= TOLERANCIA_CHEGADA:
			_caminho_entrada.remove_at(0)
		return

	var suporte = _obter_suporte_cestinhas()
	if suporte != null and suporte.has_method("pegar_cestinha") and suporte.has_method("obter_ponto_uso"):
		var alvo_cesta: Vector3 = suporte.obter_ponto_uso()
		_mover_para(alvo_cesta, delta)
		if _distancia_horizontal(alvo_cesta) > TOLERANCIA_CHEGADA:
			return
		var pegou: bool = bool(suporte.pegar_cestinha())
		if pegou:
			_cesta_obtida = true
			if _cesta_carregada != null:
				_cesta_carregada.visible = true

	_sair_para_primeira_prateleira()


func _sair_para_primeira_prateleira() -> void:
	if _prateleira_alvo == null or not is_instance_valid(_prateleira_alvo):
		if not _escolher_prateleira():
			_entrar_em_espera_sem_estoque()
			return
	estado = Estado.INDO_PRATELEIRA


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

	var resultado: Dictionary = {}
	if _prateleira_alvo.has_method("retirar_produto_aleatorio"):
		resultado = _prateleira_alvo.retirar_produto_aleatorio()
	elif _prateleira_alvo.has_method("retirar_produto"):
		resultado = _prateleira_alvo.retirar_produto()
	if bool(resultado.get("sucesso", false)):
		var nome_produto: String = str(resultado.get("nome", ""))
		itens.append({
			"nome": nome_produto,
			"preco": float(resultado.get("preco", 0.0)),
		})
		_adicionar_item_cesta(nome_produto)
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
	# Com cestinha emprestada, volta ao suporte ao lado da porta antes de sair.
	if _cesta_obtida:
		var suporte = _obter_suporte_cestinhas()
		if (
			suporte != null
			and suporte.has_method("devolver_cestinha")
			and suporte.has_method("obter_ponto_uso")
			and global_position.z < 10.1
		):
			estado = Estado.DEVOLVENDO_CESTINHA
			return
		_limpar_cesta_carregada()
	_preparar_caminho_saida()
	estado = Estado.SAINDO


func _preparar_caminho_saida() -> void:
	_caminho_saida.clear()
	# Se ainda está dentro da loja, passa pelo vão da porta; se já está na
	# calçada, segue direto para a extremidade lateral.
	if global_position.z < 10.1:
		_caminho_saida.append(PORTA_INTERNA)
		_caminho_saida.append(PORTA_EXTERNA)


func _processar_devolvendo_cestinha(delta: float) -> void:
	var suporte = _obter_suporte_cestinhas()
	if suporte == null or not suporte.has_method("devolver_cestinha") or not suporte.has_method("obter_ponto_uso"):
		_limpar_cesta_carregada()
		_preparar_caminho_saida()
		estado = Estado.SAINDO
		return

	var alvo_cesta: Vector3 = suporte.obter_ponto_uso()
	_mover_para(alvo_cesta, delta)
	if _distancia_horizontal(alvo_cesta) > TOLERANCIA_CHEGADA:
		return

	suporte.devolver_cestinha()
	_limpar_cesta_carregada()
	_preparar_caminho_saida()
	estado = Estado.SAINDO


func _mover_para(alvo: Vector3, delta: float) -> void:
	var destino := Vector3(alvo.x, global_position.y, alvo.z)
	var direcao: Vector3 = destino - global_position
	direcao.y = 0.0
	if direcao.length() > 0.02:
		var angulo: float = atan2(-direcao.x, -direcao.z)
		rotation.y = lerp_angle(rotation.y, angulo, clampf(delta * 8.0, 0.0, 1.0))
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


func _montar_cesta_carregada() -> void:
	if _cesta_carregada != null:
		return

	_cesta_carregada = Node3D.new()
	_cesta_carregada.name = "CestaCarregada"
	_cesta_carregada.position = POSICAO_CESTA_LOCAL
	_cesta_carregada.visible = false
	add_child(_cesta_carregada)

	# Cesta aberta em vermelho, com base e paredes finas para mostrar os produtos.
	_criar_bloco_cesta("Base", Vector3(0.32, 0.025, 0.20), Vector3(0.0, 0.0125, 0.0), COR_CESTA, _cesta_carregada)
	_criar_bloco_cesta("ParedeFrente", Vector3(0.34, 0.115, 0.015), Vector3(0.0, 0.075, -0.11), COR_CESTA, _cesta_carregada)
	_criar_bloco_cesta("ParedeTras", Vector3(0.34, 0.115, 0.015), Vector3(0.0, 0.075, 0.11), COR_CESTA, _cesta_carregada)
	_criar_bloco_cesta("ParedeEsquerda", Vector3(0.015, 0.115, 0.22), Vector3(-0.17, 0.075, 0.0), COR_CESTA, _cesta_carregada)
	_criar_bloco_cesta("ParedeDireita", Vector3(0.015, 0.115, 0.22), Vector3(0.17, 0.075, 0.0), COR_CESTA, _cesta_carregada)
	_criar_bloco_cesta("BordaFrente", Vector3(0.365, 0.022, 0.025), Vector3(0.0, 0.14, -0.11), COR_CESTA_BORDA, _cesta_carregada)
	_criar_bloco_cesta("BordaTras", Vector3(0.365, 0.022, 0.025), Vector3(0.0, 0.14, 0.11), COR_CESTA_BORDA, _cesta_carregada)
	_criar_bloco_cesta("BordaEsquerda", Vector3(0.025, 0.022, 0.245), Vector3(-0.17, 0.14, 0.0), COR_CESTA_BORDA, _cesta_carregada)
	_criar_bloco_cesta("BordaDireita", Vector3(0.025, 0.022, 0.245), Vector3(0.17, 0.14, 0.0), COR_CESTA_BORDA, _cesta_carregada)
	# Alça dobrada junto à traseira (lado do corpo do cliente).
	_criar_bloco_cesta("AlcaPosteEsquerdo", Vector3(0.016, 0.10, 0.02), Vector3(-0.10, 0.19, 0.115), COR_CESTA_ALCA, _cesta_carregada)
	_criar_bloco_cesta("AlcaPosteDireito", Vector3(0.016, 0.10, 0.02), Vector3(0.10, 0.19, 0.115), COR_CESTA_ALCA, _cesta_carregada)
	_criar_bloco_cesta("AlcaPegador", Vector3(0.216, 0.018, 0.022), Vector3(0.0, 0.24, 0.115), COR_CESTA_ALCA, _cesta_carregada)

	_produtos_cesta = Node3D.new()
	_produtos_cesta.name = "ProdutosCesta"
	_produtos_cesta.position = Vector3(0.0, 0.045, 0.0)
	_cesta_carregada.add_child(_produtos_cesta)


func _adicionar_item_cesta(nome: String) -> void:
	if not _cesta_obtida or _produtos_cesta == null:
		return
	var indice: int = _produtos_cesta.get_child_count()
	if indice >= MAX_ITENS_CESTA:
		return
	var mini: Node3D = _criar_mini_produto(nome)
	mini.name = "ItemCesta%d" % (indice + 1)
	mini.position = Vector3(-0.095 + float(indice) * 0.095, 0.0, 0.0)
	mini.rotation = Vector3(0.0, PI, 0.0)
	_produtos_cesta.add_child(mini)


func _limpar_cesta_carregada() -> void:
	_cesta_obtida = false
	if _produtos_cesta != null:
		for filho in _produtos_cesta.get_children():
			_produtos_cesta.remove_child(filho)
			filho.queue_free()
	if _cesta_carregada != null:
		_cesta_carregada.visible = false


func _criar_mini_produto(nome: String) -> Node3D:
	var raiz: Node3D = Node3D.new()
	match nome:
		"Óleo 900ml":
			_criar_mini_garrafa(
				raiz,
				nome,
				0.021,
				0.132,
				0.032,
				0.043,
				Color(0.90, 0.69, 0.14),
				Color(0.86, 0.20, 0.16)
			)
		"Refrigerante 2L":
			_criar_mini_garrafa(
				raiz,
				nome,
				0.028,
				0.152,
				0.040,
				0.053,
				Color(0.55, 0.30, 0.08),
				Color(0.82, 0.16, 0.16)
			)
		"Arroz 5kg":
			_criar_mini_pacote(raiz, nome, Vector3(0.084, 0.120, 0.036), Color(0.93, 0.92, 0.88))
		"Feijão 1kg":
			_criar_mini_pacote(raiz, nome, Vector3(0.072, 0.104, 0.038), Color(0.45, 0.27, 0.16))
		"Café 500g":
			_criar_mini_pacote(raiz, nome, Vector3(0.060, 0.102, 0.042), Color(0.14, 0.11, 0.10))
		"Leite 1L":
			_criar_mini_pacote(raiz, nome, Vector3(0.052, 0.134, 0.052), Color(0.93, 0.96, 0.99))
		_:
			_criar_mini_pacote(raiz, nome, Vector3(0.070, 0.105, 0.038), Color(0.70, 0.70, 0.70))
	return raiz


func _criar_mini_pacote(raiz: Node3D, nome: String, tamanho: Vector3, cor: Color) -> void:
	_criar_bloco_cesta("Corpo", tamanho, Vector3(0.0, tamanho.y * 0.5, 0.0), cor, raiz, 0.82)
	var largura_rotulo: float = tamanho.x * 0.82
	var altura_rotulo: float = largura_rotulo / 0.75
	if altura_rotulo > tamanho.y * 0.86:
		altura_rotulo = tamanho.y * 0.86
		largura_rotulo = altura_rotulo * 0.75
	_criar_painel_mini(
		raiz,
		nome,
		Vector3(largura_rotulo, altura_rotulo, 0.003),
		Vector3(0.0, tamanho.y * 0.53, tamanho.z * 0.5 + 0.0005)
	)


func _criar_mini_garrafa(
	raiz: Node3D,
	nome: String,
	raio: float,
	altura: float,
	largura_rotulo: float,
	altura_rotulo: float,
	cor_corpo: Color,
	cor_tampa: Color
) -> void:
	_criar_cilindro_mini(
		"Corpo",
		raio * 0.95,
		raio,
		altura,
		Vector3(0.0, altura * 0.5, 0.0),
		cor_corpo,
		raiz
	)
	var altura_gargalo: float = altura * 0.10
	_criar_cilindro_mini(
		"Gargalo",
		raio * 0.50,
		raio * 0.62,
		altura_gargalo,
		Vector3(0.0, altura + altura_gargalo * 0.5, 0.0),
		cor_corpo,
		raiz
	)
	var altura_tampa: float = altura * 0.11
	_criar_cilindro_mini(
		"Tampa",
		raio * 0.55,
		raio * 0.55,
		altura_tampa,
		Vector3(0.0, altura + altura_gargalo + altura_tampa * 0.5, 0.0),
		cor_tampa,
		raiz
	)
	_criar_painel_mini(
		raiz,
		nome,
		Vector3(largura_rotulo, altura_rotulo, 0.003),
		Vector3(0.0, altura * 0.45, raio)
	)


func _criar_painel_mini(raiz: Node3D, produto: String, tamanho: Vector3, posicao: Vector3) -> void:
	var painel: MeshInstance3D = MeshInstance3D.new()
	painel.name = "Rotulo"
	var caixa: BoxMesh = BoxMesh.new()
	caixa.size = tamanho
	painel.mesh = caixa
	painel.position = posicao
	painel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	painel.material_override = TexturasProcedurais.material_rotulo_produto(produto)
	raiz.add_child(painel)


func _criar_cilindro_mini(nome: String, raio_topo: float, raio_base: float, altura: float, posicao: Vector3, cor: Color, pai: Node3D) -> MeshInstance3D:
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.name = nome
	var cilindro: CylinderMesh = CylinderMesh.new()
	cilindro.top_radius = raio_topo
	cilindro.bottom_radius = raio_base
	cilindro.height = altura
	cilindro.radial_segments = 8
	cilindro.rings = 1
	malha.mesh = cilindro
	malha.position = posicao
	malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	malha.material_override = _obter_material_cor(cor, 0.40)
	pai.add_child(malha)
	return malha


func _criar_bloco_cesta(nome: String, tamanho: Vector3, posicao: Vector3, cor: Color, pai: Node3D, rugosidade: float = 0.65) -> MeshInstance3D:
	var bloco: MeshInstance3D = MeshInstance3D.new()
	bloco.name = nome
	var caixa: BoxMesh = BoxMesh.new()
	caixa.size = tamanho
	bloco.mesh = caixa
	bloco.position = posicao
	bloco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bloco.material_override = _obter_material_cor(cor, rugosidade)
	pai.add_child(bloco)
	return bloco


func _obter_material_cor(cor: Color, rugosidade: float) -> StandardMaterial3D:
	var chave: String = "%s_%.2f" % [cor.to_html(false), rugosidade]
	if _cache_materiais.has(chave):
		return _cache_materiais[chave] as StandardMaterial3D
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = cor
	material.roughness = rugosidade
	material.metallic = 0.0
	_cache_materiais[chave] = material
	return material
