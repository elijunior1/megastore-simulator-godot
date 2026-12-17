extends StaticBody3D
## Móvel de estoque: prateleira (produtos secos) ou geladeira (produtos frios).
## Exibe cubos coloridos conforme a quantidade atual aumenta.

@export var tipo_movel: String = "prateleira"
@export var capacidade_maxima: int = 12
@export var produto_aceito: String = ""
@export var quantidade_atual: int = 0
@export var preco_venda: float = 15.0

const TAMANHO_ESTRUTURA = Vector3(1.5, 1.8, 0.5)
const TAMANHO_GELADEIRA = Vector3(1.4, 2.1, 0.65)
const POR_NIVEL = 4
const TOTAL_NIVEIS = 3
const ALTURA_NIVEIS = [0.55, 1.05, 1.55]
const COLUNAS = [-0.525, -0.175, 0.175, 0.525]
const COLUNAS_GELADEIRA = [-0.42, -0.14, 0.14, 0.42]
const TAMANHO_PRODUTO = Vector3(0.26, 0.22, 0.2)
const CORES_PRODUTO = [
	Color(0.85, 0.25, 0.22),
	Color(0.22, 0.55, 0.88),
	Color(0.95, 0.75, 0.18),
	Color(0.30, 0.72, 0.36),
	Color(0.68, 0.40, 0.82),
	Color(0.94, 0.52, 0.20),
]
const COR_ARROZ = Color(0.93, 0.92, 0.88)
const COR_FEIJAO = Color(0.45, 0.27, 0.16)
const COR_CAFE = Color(0.14, 0.11, 0.10)
const COR_LEITE = Color(0.62, 0.82, 0.96)
const COR_REFRIGERANTE = Color(0.25, 0.72, 0.38)
const COR_OLEO = Color(0.94, 0.76, 0.18)
const COR_GELADEIRA_CORPO = Color(0.90, 0.93, 0.96)
const COR_GELADEIRA_FRENTE = Color(0.72, 0.89, 0.97)
const COR_GELADEIRA_PORTA = Color(0.80, 0.92, 0.98)
const COR_GELADEIRA_PRATELEIRA = Color(0.66, 0.74, 0.80)
const COR_ESTRUTURA_METAL: Color = Color(0.64, 0.68, 0.72)
const COR_BANDEJA_PRATELEIRA: Color = Color(0.78, 0.72, 0.63)
const COR_FUNDO_PRATELEIRA: Color = Color(0.52, 0.54, 0.57)
const COR_TAMPA_LEITE: Color = Color(0.20, 0.48, 0.82)
const COR_TAMPA_REFRIGERANTE: Color = Color(0.82, 0.16, 0.16)
const COR_TAMPA_OLEO: Color = Color(0.86, 0.20, 0.16)
const COR_ROTULO_ARROZ: Color = Color(0.20, 0.42, 0.78)
const COR_ROTULO_FEIJAO: Color = Color(0.80, 0.22, 0.18)
const COR_ROTULO_CAFE: Color = Color(0.86, 0.66, 0.22)
const COR_ROTULO_GARRAFA: Color = Color(0.95, 0.94, 0.90)
const PRODUTOS_GARRAFA: Array[String] = ["Óleo 900ml", "Leite 1L", "Refrigerante 2L"]
const PRECOS_PADRAO = {
	"Arroz 5kg": 15.0,
	"Feijão 1kg": 8.0,
	"Café 500g": 12.0,
	"Óleo 900ml": 10.0,
	"Leite 1L": 7.0,
	"Refrigerante 2L": 9.0,
}
const CATEGORIAS_PRODUTO = {
	"Leite 1L": "frios",
	"Refrigerante 2L": "frios",
}
const CATEGORIA_PADRAO = "secos"

static var _cache_materiais: Dictionary = {}

var _container_produtos: Node3D
var _label_produto: Label3D


func _ready() -> void:
	if tipo_movel == "geladeira":
		add_to_group("geladeira")
		add_to_group("movel_estoque")
	else:
		add_to_group("prateleira")
		add_to_group("movel_estoque")
	_garantir_estrutura()
	_garantir_colisao()
	_garantir_container()
	_garantir_label()
	_atualizar_produtos()


func _garantir_estrutura() -> void:
	if tipo_movel == "geladeira":
		_garantir_estrutura_geladeira()
		return
	if get_node_or_null("EstruturaMetalica") != null:
		return

	# Estrutura metálica aberta: colunas finas nos cantos, travessas e bandejas.
	var estrutura: Node3D = Node3D.new()
	estrutura.name = "EstruturaMetalica"
	add_child(estrutura)

	var posicoes_colunas: Array[Vector3] = [
		Vector3(-0.72, 0.9, -0.20),
		Vector3(0.72, 0.9, -0.20),
		Vector3(-0.72, 0.9, 0.20),
		Vector3(0.72, 0.9, 0.20),
	]
	for i in range(posicoes_colunas.size()):
		_criar_bloco("Coluna%d" % (i + 1), Vector3(0.07, 1.8, 0.07), posicoes_colunas[i], COR_ESTRUTURA_METAL, 0.45, estrutura)

	_criar_bloco("TravessaFrontalInferior", Vector3(1.44, 0.06, 0.06), Vector3(0.0, 0.08, 0.20), COR_ESTRUTURA_METAL, 0.45, estrutura)
	_criar_bloco("TravessaFrontalSuperior", Vector3(1.44, 0.06, 0.06), Vector3(0.0, 1.72, 0.20), COR_ESTRUTURA_METAL, 0.45, estrutura)
	_criar_bloco("FundoPrateleira", Vector3(1.42, 1.64, 0.04), Vector3(0.0, 0.9, -0.20), COR_FUNDO_PRATELEIRA, 0.85, estrutura)

	var alturas_bandejas: Array[float] = [0.05, 0.42, 0.92, 1.42, 1.76]
	for i in range(alturas_bandejas.size()):
		_criar_bloco("Bandeja%d" % (i + 1), Vector3(1.42, 0.05, 0.42), Vector3(0.0, alturas_bandejas[i], 0.0), COR_BANDEJA_PRATELEIRA, 0.80, estrutura)


func _garantir_estrutura_geladeira() -> void:
	if get_node_or_null("CorpoGeladeira") != null:
		return
	# Geladeira vertical aberta: carcaça clara, interior azul-gelo e porta aberta.
	_criar_bloco_geladeira("CorpoGeladeira", Vector3(1.4, 2.1, 0.12), Vector3(0.0, 1.05, -0.265), COR_GELADEIRA_CORPO)
	_criar_bloco_geladeira("LateralEsquerda", Vector3(0.12, 2.1, 0.65), Vector3(-0.64, 1.05, 0.0), COR_GELADEIRA_CORPO)
	_criar_bloco_geladeira("LateralDireita", Vector3(0.12, 2.1, 0.65), Vector3(0.64, 1.05, 0.0), COR_GELADEIRA_CORPO)
	_criar_bloco_geladeira("TampaGeladeira", Vector3(1.4, 0.12, 0.65), Vector3(0.0, 2.04, 0.0), COR_GELADEIRA_CORPO)
	_criar_bloco_geladeira("BaseGeladeira", Vector3(1.4, 0.30, 0.65), Vector3(0.0, 0.15, 0.0), COR_GELADEIRA_CORPO)
	_criar_bloco_geladeira("FundoInternoGeladeira", Vector3(1.16, 1.62, 0.04), Vector3(0.0, 1.09, -0.19), COR_GELADEIRA_FRENTE)
	_criar_bloco_geladeira("PortaGeladeira", Vector3(1.16, 1.90, 0.06), Vector3(0.78, 1.10, 0.42), COR_GELADEIRA_PORTA)
	var porta: MeshInstance3D = get_node_or_null("PortaGeladeira") as MeshInstance3D
	if porta != null:
		porta.rotation_degrees = Vector3(0.0, -58.0, 0.0)
	for i in range(3):
		var y_prateleira: float = float(ALTURA_NIVEIS[i]) - 0.12
		_criar_bloco_geladeira(
			"PrateleiraGeladeira%d" % (i + 1),
			Vector3(1.16, 0.04, 0.52),
			Vector3(0.0, y_prateleira, 0.07),
			COR_GELADEIRA_PRATELEIRA
		)


func _criar_bloco_geladeira(nome: String, tamanho: Vector3, posicao: Vector3, cor: Color) -> void:
	_criar_bloco(nome, tamanho, posicao, cor, 0.85, self)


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


func _garantir_colisao() -> void:
	var colisao: CollisionShape3D = null
	for filho in get_children():
		if filho is CollisionShape3D:
			colisao = filho
			break

	var tamanho: Vector3 = TAMANHO_GELADEIRA if tipo_movel == "geladeira" else TAMANHO_ESTRUTURA

	if colisao == null:
		colisao = CollisionShape3D.new()
		colisao.name = "Colisao"
		colisao.position = Vector3(0.0, tamanho.y * 0.5, 0.0)
		add_child(colisao)

	if colisao.shape == null:
		var forma := BoxShape3D.new()
		forma.size = tamanho
		colisao.shape = forma


func _garantir_container() -> void:
	_container_produtos = get_node_or_null("Produtos") as Node3D
	if _container_produtos == null:
		_container_produtos = Node3D.new()
		_container_produtos.name = "Produtos"
		add_child(_container_produtos)


func _garantir_label() -> void:
	_label_produto = get_node_or_null("LabelProduto") as Label3D
	if _label_produto == null:
		_label_produto = Label3D.new()
		_label_produto.name = "LabelProduto"
		add_child(_label_produto)

	var altura_movel: float = TAMANHO_GELADEIRA.y if tipo_movel == "geladeira" else TAMANHO_ESTRUTURA.y
	_label_produto.position = Vector3(0.0, altura_movel + 0.3, 0.0)
	_label_produto.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label_produto.font_size = 36
	_label_produto.pixel_size = 0.005
	_label_produto.outline_size = 10
	if tipo_movel == "geladeira":
		_label_produto.modulate = Color(0.78, 0.93, 1.0)
	else:
		_label_produto.modulate = Color(1.0, 0.95, 0.72)
	_label_produto.outline_modulate = Color(0.0, 0.0, 0.0, 0.9)


## Tenta adicionar uma unidade do produto informado.
## Retorna true se a prateleira estava vazia ou se o produto é o mesmo e ainda cabe.
func adicionar_produto(nome: String) -> bool:
	if not aceita_produto(nome):
		return false

	if produto_aceito.is_empty():
		produto_aceito = nome
		# Usa o preço atual do computador (ou o sugerido, se ele ainda não existir).
		preco_venda = _preco_atual_do_produto(nome)

	quantidade_atual += 1
	_atualizar_produtos()
	return true


## Atualiza o preço de venda e o texto flutuante (chamado pelo computador).
func definir_preco(novo_preco: float) -> void:
	preco_venda = novo_preco
	_atualizar_label()


## Estado atual da prateleira para o salvamento local.
func obter_estado_salvamento() -> Dictionary:
	return {
		"produto": produto_aceito,
		"quantidade": quantidade_atual,
		"preco": preco_venda,
	}


## Restaura produto, estoque e preço a partir do save.
func restaurar_estado(produto: String, quantidade: int, preco: float) -> void:
	produto_aceito = produto if quantidade > 0 else ""
	quantidade_atual = clampi(quantidade, 0, capacidade_maxima)
	if quantidade_atual <= 0:
		produto_aceito = ""
	if preco > 0.0:
		preco_venda = preco
	elif not produto_aceito.is_empty():
		preco_venda = _preco_atual_do_produto(produto_aceito)
	_atualizar_produtos()


func aceita_produto(nome: String) -> bool:
	if quantidade_atual >= capacidade_maxima:
		return false
	if not _categoria_compativel(nome):
		return false
	if produto_aceito.is_empty():
		return true
	return produto_aceito == nome


## Categoria do produto: "frios" para os refrigerados, "secos" para os demais.
func obter_categoria_produto(nome: String) -> String:
	return str(CATEGORIAS_PRODUTO.get(nome, CATEGORIA_PADRAO))


func _categoria_compativel(nome: String) -> bool:
	var categoria: String = obter_categoria_produto(nome)
	if tipo_movel == "geladeira":
		return categoria == "frios"
	return categoria == "secos"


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

	var total: int = clampi(quantidade_atual, 0, capacidade_maxima)
	var cor_base: Color = _cor_do_produto(produto_aceito)
	var colunas: Array = COLUNAS_GELADEIRA if tipo_movel == "geladeira" else COLUNAS
	var z_produto: float = 0.05 if tipo_movel == "geladeira" else 0.02

	for i in range(total):
		var nivel: int = floori(float(i) / float(POR_NIVEL))
		if nivel >= TOTAL_NIVEIS:
			break
		var coluna: int = i % POR_NIVEL
		var base_y: float = float(ALTURA_NIVEIS[nivel]) - 0.10
		var posicao: Vector3 = Vector3(float(colunas[coluna]), base_y, z_produto)
		var cor_item: Color = cor_base.darkened(0.10 * float(i % 2))
		_criar_produto_visual(i, produto_aceito, posicao, cor_item)

	_atualizar_label()


func _criar_produto_visual(indice: int, nome: String, posicao: Vector3, cor: Color) -> void:
	var produto: Node3D = Node3D.new()
	produto.name = "Produto%d" % indice
	produto.position = posicao
	_container_produtos.add_child(produto)

	if PRODUTOS_GARRAFA.has(nome):
		_criar_garrafa_produto(produto, nome, cor)
	else:
		_criar_pacote_produto(produto, nome, cor)


func _criar_garrafa_produto(produto: Node3D, nome: String, cor: Color) -> void:
	var corpo: MeshInstance3D = MeshInstance3D.new()
	corpo.name = "Corpo"
	var cilindro: CylinderMesh = CylinderMesh.new()
	cilindro.top_radius = 0.065
	cilindro.bottom_radius = 0.075
	cilindro.height = 0.25
	cilindro.radial_segments = 10
	cilindro.rings = 1
	corpo.mesh = cilindro
	corpo.position = Vector3(0.0, 0.125, 0.0)
	corpo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	corpo.material_override = _obter_material(cor, 0.55)
	produto.add_child(corpo)

	# Rótulo claro envolvendo o corpo da garrafa.
	var rotulo: MeshInstance3D = MeshInstance3D.new()
	rotulo.name = "Rotulo"
	var cilindro_rotulo: CylinderMesh = CylinderMesh.new()
	cilindro_rotulo.top_radius = 0.077
	cilindro_rotulo.bottom_radius = 0.078
	cilindro_rotulo.height = 0.10
	cilindro_rotulo.radial_segments = 10
	cilindro_rotulo.rings = 1
	rotulo.mesh = cilindro_rotulo
	rotulo.position = Vector3(0.0, 0.11, 0.0)
	rotulo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rotulo.material_override = _obter_material(COR_ROTULO_GARRAFA, 0.8)
	produto.add_child(rotulo)

	# Tampa colorida no topo.
	var tampa: MeshInstance3D = MeshInstance3D.new()
	tampa.name = "Tampa"
	var cilindro_tampa: CylinderMesh = CylinderMesh.new()
	cilindro_tampa.top_radius = 0.035
	cilindro_tampa.bottom_radius = 0.035
	cilindro_tampa.height = 0.05
	cilindro_tampa.radial_segments = 8
	cilindro_tampa.rings = 1
	tampa.mesh = cilindro_tampa
	tampa.position = Vector3(0.0, 0.275, 0.0)
	tampa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tampa.material_override = _obter_material(_cor_tampa_produto(nome), 0.5)
	produto.add_child(tampa)


func _criar_pacote_produto(produto: Node3D, nome: String, cor: Color) -> void:
	_criar_bloco("Corpo", Vector3(0.22, 0.26, 0.12), Vector3(0.0, 0.13, 0.0), cor, 0.85, produto)
	var cor_rotulo: Color = _cor_rotulo_produto(nome)
	_criar_bloco("Rotulo", Vector3(0.17, 0.15, 0.012), Vector3(0.0, 0.14, 0.066), cor_rotulo, 0.70, produto)
	_criar_bloco("FaixaRotulo", Vector3(0.17, 0.035, 0.006), Vector3(0.0, 0.095, 0.073), Color(0.96, 0.95, 0.90), 0.75, produto)


func _cor_tampa_produto(nome: String) -> Color:
	match nome:
		"Leite 1L":
			return COR_TAMPA_LEITE
		"Refrigerante 2L":
			return COR_TAMPA_REFRIGERANTE
		"Óleo 900ml":
			return COR_TAMPA_OLEO
	return Color(0.85, 0.85, 0.85)


func _cor_rotulo_produto(nome: String) -> Color:
	match nome:
		"Arroz 5kg":
			return COR_ROTULO_ARROZ
		"Feijão 1kg":
			return COR_ROTULO_FEIJAO
		"Café 500g":
			return COR_ROTULO_CAFE
	return Color(0.92, 0.90, 0.84)


func _atualizar_label() -> void:
	if _label_produto == null:
		return
	var nome_exibido: String = produto_aceito
	if nome_exibido.is_empty():
		nome_exibido = "Vazio"
	_label_produto.text = "%s\nQtd: %d/%d\nR$ %.2f" % [nome_exibido, quantidade_atual, capacidade_maxima, preco_venda]


func _preco_atual_do_produto(nome: String) -> float:
	for computador in get_tree().get_nodes_in_group("computador"):
		if computador.has_method("obter_preco"):
			return float(computador.obter_preco(nome))
	return float(PRECOS_PADRAO.get(nome, preco_venda))


func _cor_do_produto(nome: String) -> Color:
	match nome:
		"Arroz 5kg":
			return COR_ARROZ
		"Feijão 1kg":
			return COR_FEIJAO
		"Café 500g":
			return COR_CAFE
		"Leite 1L":
			return COR_LEITE
		"Refrigerante 2L":
			return COR_REFRIGERANTE
		"Óleo 900ml":
			return COR_OLEO
	if nome.is_empty():
		return Color(0.65, 0.65, 0.65)
	var indice: int = abs(nome.hash()) % CORES_PRODUTO.size()
	return CORES_PRODUTO[indice]
