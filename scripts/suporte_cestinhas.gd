extends StaticBody3D
## Suporte metálico de cestinhas de compras posicionado ao lado da porta
## automática. Controla o estoque visual de cestinhas empilhadas: cada
## empréstimo reduz a pilha e cada devolução aumenta novamente.

const ESTOQUE_INICIAL: int = 12
const ALTURA_BANCADA: float = 0.48
const PASSO_EMPILHAMENTO: float = 0.055
const LARGURA_BANCADA: float = 0.58
const PROFUNDIDADE_BANCADA: float = 0.44
const PONTO_USO_LOCAL: Vector3 = Vector3(0.0, 0.0, 0.62)

const COR_METAL: Color = Color(0.62, 0.65, 0.69)
const COR_METAL_ESCURO: Color = Color(0.38, 0.41, 0.45)
const COR_PLACA: Color = Color(0.09, 0.22, 0.42)
const COR_CESTA: Color = Color(0.78, 0.14, 0.12)
const COR_CESTA_BORDA: Color = Color(0.90, 0.24, 0.19)
const COR_CESTA_ALCA: Color = Color(0.55, 0.09, 0.08)

static var _cache_materiais: Dictionary = {}

var estoque_atual: int = ESTOQUE_INICIAL
var _camadas_cestas: Array[Node3D] = []
var _alca_topo: Node3D = null


func _ready() -> void:
	add_to_group("suporte_cestinhas")
	estoque_atual = clampi(estoque_atual, 0, ESTOQUE_INICIAL)
	_montar_estrutura()
	_montar_cestas()
	_montar_colisao()
	_atualizar_visual()


## Empresta uma cestinha, se houver estoque. Retorna true quando o cliente
## fica com uma cestinha.
func pegar_cestinha() -> bool:
	if estoque_atual <= 0:
		return false
	estoque_atual -= 1
	_atualizar_visual()
	return true


## Devolve uma cestinha à pilha, sem ultrapassar o estoque inicial.
func devolver_cestinha() -> void:
	if estoque_atual < ESTOQUE_INICIAL:
		estoque_atual += 1
	_atualizar_visual()


func quantidade_disponivel() -> int:
	return estoque_atual


## Ponto no chão, em coordenadas globais, onde o cliente para para pegar ou
## devolver a cestinha.
func obter_ponto_uso() -> Vector3:
	return to_global(PONTO_USO_LOCAL)


func _montar_estrutura() -> void:
	if get_node_or_null("EstruturaSuporte") != null:
		return

	var estrutura: Node3D = Node3D.new()
	estrutura.name = "EstruturaSuporte"
	add_child(estrutura)

	# Quatro pernas metálicas finas.
	var posicoes_pernas: Array[Vector3] = [
		Vector3(-0.25, 0.24, -0.17),
		Vector3(0.25, 0.24, -0.17),
		Vector3(-0.25, 0.24, 0.17),
		Vector3(0.25, 0.24, 0.17),
	]
	for i in range(posicoes_pernas.size()):
		_criar_bloco("Perna%d" % (i + 1), Vector3(0.04, 0.48, 0.04), posicoes_pernas[i], COR_METAL_ESCURO, 0.45, estrutura)

	# Bandeja inferior e tampo metálico onde as cestinhas ficam empilhadas.
	_criar_bloco("BandejaInferior", Vector3(0.52, 0.03, 0.36), Vector3(0.0, 0.16, 0.0), COR_METAL, 0.45, estrutura)
	_criar_bloco("Tampo", Vector3(LARGURA_BANCADA, 0.05, PROFUNDIDADE_BANCADA), Vector3(0.0, ALTURA_BANCADA - 0.025, 0.0), COR_METAL, 0.40, estrutura)
	_criar_bloco("BordaFrontal", Vector3(LARGURA_BANCADA, 0.035, 0.02), Vector3(0.0, ALTURA_BANCADA + 0.0175, PROFUNDIDADE_BANCADA * 0.5 + 0.005), COR_METAL_ESCURO, 0.45, estrutura)

	# Placa frontal com o aviso "CESTINHAS".
	_criar_bloco("PlacaCestinhas", Vector3(0.38, 0.10, 0.025), Vector3(0.0, 0.33, 0.205), COR_PLACA, 0.55, estrutura)
	var aviso: Label3D = Label3D.new()
	aviso.name = "AvisoCestinhas"
	aviso.text = "CESTINHAS"
	aviso.position = Vector3(0.0, 0.33, 0.2205)
	aviso.font_size = 32
	aviso.pixel_size = 0.0022
	aviso.modulate = Color(0.96, 0.92, 0.78)
	aviso.outline_size = 4
	aviso.outline_modulate = Color(0.0, 0.0, 0.0, 0.8)
	estrutura.add_child(aviso)


func _montar_cestas() -> void:
	if not _camadas_cestas.is_empty():
		return

	var malha_corpo: BoxMesh = BoxMesh.new()
	malha_corpo.size = Vector3(0.38, 0.06, 0.28)
	var malha_borda: BoxMesh = BoxMesh.new()
	malha_borda.size = Vector3(0.40, 0.018, 0.30)
	var material_corpo: StandardMaterial3D = _obter_material(COR_CESTA, 0.55)
	var material_borda: StandardMaterial3D = _obter_material(COR_CESTA_BORDA, 0.50)

	for i in range(ESTOQUE_INICIAL):
		var camada: Node3D = Node3D.new()
		camada.name = "CamadaCesta%d" % (i + 1)
		camada.position = Vector3(0.0, ALTURA_BANCADA + float(i) * PASSO_EMPILHAMENTO, 0.0)
		add_child(camada)

		var corpo: MeshInstance3D = MeshInstance3D.new()
		corpo.name = "Corpo"
		corpo.mesh = malha_corpo
		corpo.position = Vector3(0.0, 0.03, 0.0)
		corpo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		corpo.material_override = material_corpo
		camada.add_child(corpo)

		var borda: MeshInstance3D = MeshInstance3D.new()
		borda.name = "Borda"
		borda.mesh = malha_borda
		borda.position = Vector3(0.0, 0.058, 0.0)
		borda.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		borda.material_override = material_borda
		camada.add_child(borda)

		_camadas_cestas.append(camada)

	# Alça da cestinha do topo, acompanha a altura da pilha.
	_alca_topo = Node3D.new()
	_alca_topo.name = "AlcaCestaTopo"
	add_child(_alca_topo)
	_criar_bloco("PosteEsquerdo", Vector3(0.018, 0.09, 0.022), Vector3(-0.14, 0.045, 0.0), COR_CESTA_ALCA, 0.50, _alca_topo)
	_criar_bloco("PosteDireito", Vector3(0.018, 0.09, 0.022), Vector3(0.14, 0.045, 0.0), COR_CESTA_ALCA, 0.50, _alca_topo)
	_criar_bloco("Pegador", Vector3(0.298, 0.018, 0.022), Vector3(0.0, 0.095, 0.0), COR_CESTA_ALCA, 0.45, _alca_topo)


func _montar_colisao() -> void:
	for filho in get_children():
		if filho is CollisionShape3D:
			return

	var colisao: CollisionShape3D = CollisionShape3D.new()
	colisao.name = "Colisao"
	colisao.position = Vector3(0.0, 0.33, 0.0)
	var forma: BoxShape3D = BoxShape3D.new()
	forma.size = Vector3(LARGURA_BANCADA, 0.66, PROFUNDIDADE_BANCADA)
	colisao.shape = forma
	add_child(colisao)


func _atualizar_visual() -> void:
	for i in range(_camadas_cestas.size()):
		_camadas_cestas[i].visible = i < estoque_atual
	if _alca_topo != null:
		_alca_topo.visible = estoque_atual > 0
		if estoque_atual > 0:
			_alca_topo.position = Vector3(
				0.0,
				ALTURA_BANCADA + float(estoque_atual - 1) * PASSO_EMPILHAMENTO + 0.06,
				0.0
			)


func _criar_bloco(nome: String, tamanho: Vector3, posicao: Vector3, cor: Color, rugosidade: float, pai: Node3D) -> MeshInstance3D:
	var bloco: MeshInstance3D = MeshInstance3D.new()
	bloco.name = nome
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = tamanho
	bloco.mesh = mesh
	bloco.position = posicao
	bloco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bloco.material_override = _obter_material(cor, rugosidade)
	pai.add_child(bloco)
	return bloco


func _obter_material(cor: Color, rugosidade: float) -> StandardMaterial3D:
	var chave: String = "%s_%.2f" % [cor.to_html(false), rugosidade]
	if _cache_materiais.has(chave):
		return _cache_materiais[chave] as StandardMaterial3D
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = cor
	material.roughness = rugosidade
	material.metallic = 0.0
	_cache_materiais[chave] = material
	return material
