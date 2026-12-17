extends StaticBody3D
## Prateleira que aceita um tipo de produto e exibe cubos coloridos
## conforme a quantidade atual aumenta. Entra no grupo "prateleira".

@export var capacidade_maxima: int = 12
@export var produto_aceito: String = ""
@export var quantidade_atual: int = 0
@export var preco_venda: float = 15.0

const TAMANHO_ESTRUTURA = Vector3(1.5, 1.8, 0.5)
const POR_NIVEL = 4
const TOTAL_NIVEIS = 3
const ALTURA_NIVEIS = [0.55, 1.05, 1.55]
const COLUNAS = [-0.525, -0.175, 0.175, 0.525]
const TAMANHO_PRODUTO = Vector3(0.26, 0.22, 0.2)
const CORES_PRODUTO = [
	Color(0.85, 0.25, 0.22),
	Color(0.22, 0.55, 0.88),
	Color(0.95, 0.75, 0.18),
	Color(0.30, 0.72, 0.36),
	Color(0.68, 0.40, 0.82),
	Color(0.94, 0.52, 0.20),
]

var _container_produtos: Node3D


func _ready() -> void:
	add_to_group("prateleira")
	_garantir_estrutura()
	_garantir_colisao()
	_garantir_container()
	_atualizar_produtos()


func _garantir_estrutura() -> void:
	var malha: MeshInstance3D = null
	for filho in get_children():
		if filho is MeshInstance3D:
			malha = filho
			break

	if malha == null:
		malha = MeshInstance3D.new()
		malha.name = "Estrutura"
		malha.position = Vector3(0.0, TAMANHO_ESTRUTURA.y * 0.5, 0.0)
		add_child(malha)

	if malha.mesh == null:
		var caixa_mesh := BoxMesh.new()
		caixa_mesh.size = TAMANHO_ESTRUTURA
		malha.mesh = caixa_mesh

	if malha.material_override == null:
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.45, 0.33, 0.22)
		material.roughness = 0.95
		malha.material_override = material


func _garantir_colisao() -> void:
	var colisao: CollisionShape3D = null
	for filho in get_children():
		if filho is CollisionShape3D:
			colisao = filho
			break

	if colisao == null:
		colisao = CollisionShape3D.new()
		colisao.name = "Colisao"
		colisao.position = Vector3(0.0, TAMANHO_ESTRUTURA.y * 0.5, 0.0)
		add_child(colisao)

	if colisao.shape == null:
		var forma := BoxShape3D.new()
		forma.size = TAMANHO_ESTRUTURA
		colisao.shape = forma


func _garantir_container() -> void:
	_container_produtos = get_node_or_null("Produtos") as Node3D
	if _container_produtos == null:
		_container_produtos = Node3D.new()
		_container_produtos.name = "Produtos"
		add_child(_container_produtos)


## Tenta adicionar uma unidade do produto informado.
## Retorna true se a prateleira estava vazia ou se o produto é o mesmo e ainda cabe.
func adicionar_produto(nome: String) -> bool:
	if not aceita_produto(nome):
		return false

	if produto_aceito.is_empty():
		produto_aceito = nome

	quantidade_atual += 1
	_atualizar_produtos()
	return true


func aceita_produto(nome: String) -> bool:
	if quantidade_atual >= capacidade_maxima:
		return false
	if produto_aceito.is_empty():
		return true
	return produto_aceito == nome


## Retira uma unidade do produto, se houver estoque.
## Ao esvaziar, a prateleira volta a aceitar qualquer tipo de produto.
func retirar_produto() -> Dictionary:
	if quantidade_atual <= 0:
		return {"sucesso": false}

	var nome := produto_aceito
	var preco := preco_venda
	quantidade_atual -= 1
	if quantidade_atual <= 0:
		quantidade_atual = 0
		produto_aceito = ""
	_atualizar_produtos()
	return {"sucesso": true, "nome": nome, "preco": preco}


func _atualizar_produtos() -> void:
	if _container_produtos == null:
		return

	for filho in _container_produtos.get_children():
		_container_produtos.remove_child(filho)
		filho.queue_free()

	var total := clampi(quantidade_atual, 0, capacidade_maxima)
	var cor_base := _cor_do_produto(produto_aceito)

	for i in range(total):
		var nivel := floori(float(i) / float(POR_NIVEL))
		if nivel >= TOTAL_NIVEIS:
			break
		var coluna := i % POR_NIVEL

		var cubo := MeshInstance3D.new()
		cubo.name = "Produto%d" % i
		var mesh := BoxMesh.new()
		mesh.size = TAMANHO_PRODUTO
		cubo.mesh = mesh

		var material := StandardMaterial3D.new()
		material.albedo_color = cor_base.darkened(0.08 * float(i % 2))
		material.roughness = 0.8
		cubo.material_override = material

		cubo.position = Vector3(COLUNAS[coluna], ALTURA_NIVEIS[nivel], 0.33)
		_container_produtos.add_child(cubo)


func _cor_do_produto(nome: String) -> Color:
	if nome.is_empty():
		return Color(0.65, 0.65, 0.65)
	var indice: int = abs(nome.hash()) % CORES_PRODUTO.size()
	return CORES_PRODUTO[indice]
