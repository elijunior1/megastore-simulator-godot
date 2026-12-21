extends StaticBody3D
## Móvel de estoque completo: estante (produtos secos) ou geladeira (produtos frios).
## Cada móvel tem 5 níveis horizontais independentes, com até 15 unidades por nível
## (3 fileiras de 5), colisão própria para mira e plaquinha de preço frontal por nível.

@export var tipo_movel: String = "prateleira"
@export var num_niveis: int = 5
@export var capacidade_por_nivel: int = 15

const TexturasProcedurais = preload("res://materials/texturas_procedurais.gd")
const CatalogoProdutos = preload("res://data/catalogo_produtos.gd")
const GerenciadorAudioScript = preload("res://audio/gerenciador_audio.gd")

const TAMANHO_ESTRUTURA = Vector3(1.5, 1.8, 0.5)
const TAMANHO_GELADEIRA = Vector3(1.4, 2.1, 0.65)
const ALTURA_BANDEJA_PRATELEIRA: Array[float] = [0.04, 0.37, 0.70, 1.03, 1.36]
const ALTURA_BANDEJA_GELADEIRA: Array[float] = [0.32, 0.65, 0.98, 1.31, 1.64]
const ESPESSURA_BANDEJA_PRATELEIRA: float = 0.05
const ESPESSURA_BANDEJA_GELADEIRA: float = 0.04
const LARGURA_BANDEJA_PRATELEIRA: float = 1.42
const PROFUNDIDADE_BANDEJA_PRATELEIRA: float = 0.42
const LARGURA_BANDEJA_GELADEIRA: float = 1.16
const PROFUNDIDADE_BANDEJA_GELADEIRA: float = 0.52
const Z_CENTRO_BANDEJA_GELADEIRA: float = 0.07
const COLUNAS_POR_NIVEL: int = 5
const FILEIRAS_POR_NIVEL: int = 3
const LINHAS_PRATELEIRA: Array[float] = [0.11, 0.0, -0.11]
const LINHAS_GELADEIRA: Array[float] = [0.24, 0.07, -0.10]
const LARGURA_UTIL_PRATELEIRA: float = 1.30
const LARGURA_UTIL_GELADEIRA: float = 0.98
const ESCALA_PRODUTO_GELADEIRA: float = 0.80
const COR_ETIQUETA_FUNDO: Color = Color(0.96, 0.95, 0.91)
const COR_ETIQUETA_LARANJA: Color = Color(0.95, 0.52, 0.12)
const COR_ETIQUETA_TEXTO: Color = Color(0.08, 0.08, 0.10)
const COR_ETIQUETA_TEXTO_VAZIO: Color = Color(0.48, 0.48, 0.50)
const COR_ETIQUETA_TEXTO_SEM_ESTOQUE: Color = Color(0.78, 0.24, 0.16)
const COR_ETIQUETA_PRECO_SEM_ESTOQUE: Color = Color(1.0, 0.78, 0.48)

# Dimensões reais (largura x altura x profundidade, em metros).
const TAMANHO_ARROZ = Vector3(0.24, 0.32, 0.11)
const TAMANHO_FEIJAO = Vector3(0.14, 0.20, 0.07)
const TAMANHO_CAFE = Vector3(0.11, 0.17, 0.08)
const TAMANHO_LEITE = Vector3(0.075, 0.20, 0.075)
const RAIO_OLEO: float = 0.042
const ALTURA_OLEO: float = 0.24
const RAIO_REFRIGERANTE: float = 0.055
const ALTURA_REFRIGERANTE: float = 0.31
const PRODUTOS_GARRAFA: Array[String] = ["Óleo 900ml", "Refrigerante 2L"]
const CORES_PRODUTO = [
	Color(0.85, 0.25, 0.22),
	Color(0.22, 0.55, 0.88),
	Color(0.95, 0.75, 0.18),
	Color(0.30, 0.72, 0.36),
	Color(0.68, 0.40, 0.82),
	Color(0.94, 0.52, 0.20),
]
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
const PRODUTO_ARROZ: String = CatalogoProdutos.PRODUTO_ARROZ_NOVO
const PRODUTO_ARROZ_ANTIGO: String = CatalogoProdutos.PRODUTO_ARROZ_ANTIGO

static var _cache_materiais: Dictionary = {}

## Nó de mira de um nível horizontal: guarda o móvel pai e o índice do nível.
class NivelPrateleira extends StaticBody3D:
	var movel_pai: StaticBody3D = null
	var indice_nivel: int = 0

	func obter_movel_pai() -> StaticBody3D:
		return movel_pai

	func obter_indice_nivel() -> int:
		return indice_nivel

## Estrutura de dados independente de cada nível/prateleira horizontal.
var niveis: Array[Dictionary] = []

var _container_produtos: Node3D
var _containers_nivel: Array[Node3D] = []
var _labels_etiqueta_nome: Array[Label3D] = []
var _labels_etiqueta_preco: Array[Label3D] = []
var _label_produto: Label3D


func _ready() -> void:
	if tipo_movel == "geladeira":
		add_to_group("geladeira")
		add_to_group("movel_estoque")
	else:
		add_to_group("prateleira")
		add_to_group("movel_estoque")
	_garantir_dados_niveis()
	_garantir_estrutura()
	_garantir_colisao()
	_garantir_colisoes_niveis()
	_garantir_etiquetas_niveis()
	_garantir_container()
	_garantir_label()
	_atualizar_produtos()


func _garantir_dados_niveis() -> void:
	if num_niveis < 1:
		num_niveis = 1
	if capacidade_por_nivel < 1:
		capacidade_por_nivel = 15
	if niveis.size() == num_niveis:
		return
	var antigos: Array[Dictionary] = niveis.duplicate(true)
	niveis.clear()
	for i in range(num_niveis):
		var novo: Dictionary = _criar_nivel_vazio(i)
		if i < antigos.size():
			var origem: Dictionary = antigos[i]
			var produto: String = str(origem.get("produto_aceito", ""))
			var quantidade: int = clampi(int(origem.get("quantidade_atual", 0)), 0, capacidade_por_nivel)
			if not produto.is_empty():
				novo["produto_aceito"] = produto
				novo["quantidade_atual"] = quantidade
				novo["preco_venda"] = float(origem.get("preco_venda", 0.0))
		niveis.append(novo)


func _criar_nivel_vazio(indice: int) -> Dictionary:
	return {
		"indice": indice,
		"produto_aceito": "",
		"quantidade_atual": 0,
		"preco_venda": 0.0,
	}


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

	for i in range(niveis.size()):
		var y_bandeja: float = _obter_altura_bandeja(i)
		_criar_bloco(
			"Bandeja%d" % (i + 1),
			Vector3(LARGURA_BANDEJA_PRATELEIRA, ESPESSURA_BANDEJA_PRATELEIRA, PROFUNDIDADE_BANDEJA_PRATELEIRA),
			Vector3(0.0, y_bandeja, 0.0),
			COR_BANDEJA_PRATELEIRA,
			0.80,
			estrutura
		)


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
	for i in range(niveis.size()):
		var y_prateleira: float = _obter_altura_bandeja(i)
		_criar_bloco_geladeira(
			"PrateleiraGeladeira%d" % (i + 1),
			Vector3(
				LARGURA_BANDEJA_GELADEIRA,
				ESPESSURA_BANDEJA_GELADEIRA,
				PROFUNDIDADE_BANDEJA_GELADEIRA
			),
			Vector3(0.0, y_prateleira, Z_CENTRO_BANDEJA_GELADEIRA),
			COR_GELADEIRA_PRATELEIRA
		)


func _obter_altura_bandeja(indice: int) -> float:
	if tipo_movel == "geladeira":
		if indice >= 0 and indice < ALTURA_BANDEJA_GELADEIRA.size():
			return ALTURA_BANDEJA_GELADEIRA[indice]
		return 0.32 + float(indice) * 0.33
	if indice >= 0 and indice < ALTURA_BANDEJA_PRATELEIRA.size():
		return ALTURA_BANDEJA_PRATELEIRA[indice]
	return 0.04 + float(indice) * 0.33


func _obter_espessura_bandeja() -> float:
	if tipo_movel == "geladeira":
		return ESPESSURA_BANDEJA_GELADEIRA
	return ESPESSURA_BANDEJA_PRATELEIRA


func _obter_altura_base_nivel(indice: int) -> float:
	return _obter_altura_bandeja(indice) + _obter_espessura_bandeja() * 0.5


func _obter_borda_frontal_bandeja() -> float:
	if tipo_movel == "geladeira":
		return Z_CENTRO_BANDEJA_GELADEIRA + PROFUNDIDADE_BANDEJA_GELADEIRA * 0.5
	return PROFUNDIDADE_BANDEJA_PRATELEIRA * 0.5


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
		var forma: BoxShape3D = BoxShape3D.new()
		forma.size = tamanho
		colisao.shape = forma


func _garantir_colisoes_niveis() -> void:
	# Cada nível tem seu próprio corpo estático (camada 4) para o RayCast3D
	# identificar exatamente qual prateleira horizontal está na mira.
	var largura: float = TAMANHO_GELADEIRA.x if tipo_movel == "geladeira" else TAMANHO_ESTRUTURA.x
	var profundidade: float = TAMANHO_GELADEIRA.z if tipo_movel == "geladeira" else TAMANHO_ESTRUTURA.z
	for i in range(niveis.size()):
		var nivel_body: NivelPrateleira = NivelPrateleira.new()
		nivel_body.name = "Nivel%d" % (i + 1)
		nivel_body.movel_pai = self
		nivel_body.indice_nivel = i
		nivel_body.collision_layer = 4
		nivel_body.collision_mask = 0
		var forma: BoxShape3D = BoxShape3D.new()
		forma.size = Vector3(largura + 0.06, 0.26, profundidade + 0.08)
		var colisao: CollisionShape3D = CollisionShape3D.new()
		colisao.name = "ColisaoNivel"
		colisao.shape = forma
		colisao.position = Vector3(0.0, _obter_altura_base_nivel(i) + 0.10, 0.0)
		nivel_body.add_child(colisao)
		add_child(nivel_body)
		nivel_body.add_to_group("nivel_prateleira")


func _garantir_etiquetas_niveis() -> void:
	var etiquetas: Node3D = get_node_or_null("EtiquetasNiveis") as Node3D
	if etiquetas == null:
		etiquetas = Node3D.new()
		etiquetas.name = "EtiquetasNiveis"
		add_child(etiquetas)
	_labels_etiqueta_nome.clear()
	_labels_etiqueta_preco.clear()
	for filho in etiquetas.get_children():
		etiquetas.remove_child(filho)
		filho.queue_free()
	for i in range(niveis.size()):
		_criar_etiqueta_nivel(i, etiquetas)


func _criar_etiqueta_nivel(indice: int, pai: Node3D) -> void:
	var etiqueta: Node3D = Node3D.new()
	etiqueta.name = "EtiquetaNivel%d" % (indice + 1)
	var borda_frontal: float = _obter_borda_frontal_bandeja()
	etiqueta.position = Vector3(0.0, _obter_altura_bandeja(indice), borda_frontal + 0.0095)
	pai.add_child(etiqueta)

	_criar_bloco("Fundo", Vector3(0.26, 0.055, 0.015), Vector3.ZERO, COR_ETIQUETA_FUNDO, 0.75, etiqueta)
	_criar_bloco("BlocoPreco", Vector3(0.10, 0.055, 0.004), Vector3(0.08, 0.0, 0.0095), COR_ETIQUETA_LARANJA, 0.65, etiqueta)

	var label_nome: Label3D = Label3D.new()
	label_nome.name = "TextoNome"
	label_nome.text = "VAZIO"
	label_nome.font_size = 14
	label_nome.pixel_size = 0.00095
	label_nome.modulate = COR_ETIQUETA_TEXTO_VAZIO
	label_nome.outline_size = 0
	label_nome.double_sided = false
	label_nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_nome.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label_nome.position = Vector3(-0.05, 0.0, 0.009)
	etiqueta.add_child(label_nome)
	_labels_etiqueta_nome.append(label_nome)

	var label_preco: Label3D = Label3D.new()
	label_preco.name = "TextoPreco"
	label_preco.text = "R$ --"
	label_preco.font_size = 14
	label_preco.pixel_size = 0.00095
	label_preco.modulate = Color(1.0, 1.0, 1.0)
	label_preco.outline_size = 3
	label_preco.outline_modulate = Color(0.35, 0.12, 0.0, 0.9)
	label_preco.double_sided = false
	label_preco.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_preco.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label_preco.position = Vector3(0.08, 0.0, 0.014)
	etiqueta.add_child(label_preco)
	_labels_etiqueta_preco.append(label_preco)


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


## Abastece exclusivamente um nível horizontal, validando categoria e espaço.
func adicionar_produto_no_nivel(indice_nivel: int, nome: String, categoria_caixa: String) -> bool:
	if not is_instance_valid(self):
		return false
	if not pode_adicionar_no_nivel(indice_nivel, nome, categoria_caixa):
		return false
	var nivel: Dictionary = niveis[indice_nivel]
	var produto_atual: String = str(nivel["produto_aceito"])
	if produto_atual.is_empty():
		nivel["produto_aceito"] = nome
		nivel["preco_venda"] = _preco_atual_do_produto(nome)
		nivel["quantidade_atual"] = 0
	elif float(nivel["preco_venda"]) <= 0.0:
		nivel["preco_venda"] = _preco_atual_do_produto(nome)
	nivel["quantidade_atual"] = int(nivel["quantidade_atual"]) + 1
	_atualizar_produtos_nivel(indice_nivel)
	_atualizar_label()
	_abrir_loja_se_preparacao()
	_tocar_som_abastecer()
	return true


func _abrir_loja_se_preparacao() -> void:
	if not is_inside_tree():
		return
	var gm: Node = get_tree().get_first_node_in_group("game_manager")
	if gm == null or not gm.has_method("abrir_loja"):
		return
	var aberta_variant: Variant = gm.get("loja_aberta")
	if typeof(aberta_variant) == TYPE_BOOL and not bool(aberta_variant):
		gm.call("abrir_loja")


func pode_adicionar_no_nivel(indice_nivel: int, nome: String, categoria_caixa: String) -> bool:
	if indice_nivel < 0 or indice_nivel >= niveis.size():
		return false
	if nome.strip_edges().is_empty():
		return false
	if not _categoria_caixa_compativel(categoria_caixa):
		return false
	if not _categoria_compativel(nome):
		return false
	var nivel: Dictionary = niveis[indice_nivel]
	var quantidade: int = int(nivel["quantidade_atual"])
	if quantidade >= capacidade_por_nivel:
		return false
	var produto_atual: String = str(nivel["produto_aceito"])
	if produto_atual.is_empty():
		return true
	return produto_atual == nome


## Compatibilidade com chamadas antigas: abastece o primeiro nível compatível.
func adicionar_produto(nome: String, categoria_caixa: String = "") -> bool:
	var categoria: String = categoria_caixa
	if categoria.is_empty():
		categoria = obter_categoria_produto(nome)
	for i in range(niveis.size()):
		var nivel: Dictionary = niveis[i]
		if str(nivel["produto_aceito"]) == nome and int(nivel["quantidade_atual"]) < capacidade_por_nivel:
			return adicionar_produto_no_nivel(i, nome, categoria)
	for i in range(niveis.size()):
		var nivel: Dictionary = niveis[i]
		if str(nivel["produto_aceito"]).is_empty():
			return adicionar_produto_no_nivel(i, nome, categoria)
	return false


## Atualiza o preço de venda dos níveis que contenham o produto informado.
## Sem nome_produto, atualiza todos os níveis ocupados (compatibilidade).
func definir_preco(novo_preco: float, nome_produto: String = "") -> void:
	var alterou: bool = false
	for i in range(niveis.size()):
		var nivel: Dictionary = niveis[i]
		var produto: String = str(nivel["produto_aceito"])
		if int(nivel["quantidade_atual"]) <= 0 or produto.is_empty():
			continue
		if not nome_produto.is_empty() and produto != nome_produto:
			continue
		nivel["preco_venda"] = novo_preco
		_atualizar_etiqueta_nivel(i)
		alterou = true
	if alterou:
		_atualizar_label()


func atualizar_preco_produto(nome_produto: String, novo_preco: float) -> void:
	definir_preco(novo_preco, nome_produto)


## Categoria do produto: "frios" para os refrigerados, "secos" para os demais.
func obter_categoria_produto(nome: String) -> String:
	return CatalogoProdutos.obter_categoria(CatalogoProdutos.normalizar_nome(nome))


func _categoria_compativel(nome: String) -> bool:
	var categoria: String = obter_categoria_produto(nome)
	if tipo_movel == "geladeira":
		return categoria == "frios"
	return categoria == "secos"


func _categoria_caixa_compativel(categoria_caixa: String) -> bool:
	var categoria: String = categoria_caixa.strip_edges().to_lower()
	if categoria.is_empty():
		return false
	if tipo_movel == "geladeira":
		return categoria == "frios"
	return categoria == "secos"


## Índices dos níveis que possuem estoque disponível.
func obter_indices_niveis_disponiveis() -> Array[int]:
	var indices: Array[int] = []
	for i in range(niveis.size()):
		var nivel: Dictionary = niveis[i]
		if int(nivel["quantidade_atual"]) > 0 and not str(nivel["produto_aceito"]).is_empty():
			indices.append(i)
	return indices


## Retira uma unidade de um nível específico (usado pela mecânica de reação).
func retirar_produto_do_nivel(indice_nivel: int) -> Dictionary:
	if indice_nivel < 0 or indice_nivel >= niveis.size():
		return {"sucesso": false}
	var nivel_escolhido: Dictionary = niveis[indice_nivel]
	if int(nivel_escolhido["quantidade_atual"]) <= 0 or str(nivel_escolhido["produto_aceito"]).is_empty():
		return {"sucesso": false}
	var nome: String = str(nivel_escolhido["produto_aceito"])
	var preco: float = float(nivel_escolhido["preco_venda"])
	var nova_quantidade: int = int(nivel_escolhido["quantidade_atual"]) - 1
	if nova_quantidade <= 0:
		nova_quantidade = 0
	nivel_escolhido["quantidade_atual"] = nova_quantidade
	_atualizar_produtos_nivel(indice_nivel)
	_atualizar_label()
	return {"sucesso": true, "nome": nome, "preco": preco, "indice_nivel": indice_nivel}


## Limpa a etiqueta fixa de um nível zerado, voltando a placa para "VAZIO".
func limpar_etiqueta_nivel(indice_nivel: int) -> bool:
	if indice_nivel < 0 or indice_nivel >= niveis.size():
		return false
	var nivel: Dictionary = niveis[indice_nivel]
	if int(nivel["quantidade_atual"]) > 0:
		return false
	if str(nivel["produto_aceito"]).is_empty():
		return false
	nivel["produto_aceito"] = ""
	nivel["preco_venda"] = 0.0
	_atualizar_produtos_nivel(indice_nivel)
	_atualizar_label()
	return true


## Retira uma unidade de um nível aleatório que tenha estoque (usado pelos clientes).
func retirar_produto_aleatorio() -> Dictionary:
	var indices_disponiveis: Array[int] = obter_indices_niveis_disponiveis()
	if indices_disponiveis.is_empty():
		return {"sucesso": false}
	var escolhido: int = indices_disponiveis[randi() % indices_disponiveis.size()]
	return retirar_produto_do_nivel(escolhido)


## Compatibilidade: retira de qualquer nível com estoque.
func retirar_produto() -> Dictionary:
	return retirar_produto_aleatorio()


func tem_estoque() -> bool:
	for i in range(niveis.size()):
		var nivel: Dictionary = niveis[i]
		if int(nivel["quantidade_atual"]) > 0 and not str(nivel["produto_aceito"]).is_empty():
			return true
	return false


func obter_quantidade_total() -> int:
	var total: int = 0
	for i in range(niveis.size()):
		total += int(niveis[i]["quantidade_atual"])
	return total


func obter_indice_do_produto(nome: String) -> int:
	for i in range(niveis.size()):
		if str(niveis[i]["produto_aceito"]) == nome:
			return i
	return -1


func obter_produto_no_nivel(indice_nivel: int) -> String:
	if indice_nivel < 0 or indice_nivel >= niveis.size():
		return ""
	return str(niveis[indice_nivel]["produto_aceito"])


func obter_quantidade_no_nivel(indice_nivel: int) -> int:
	if indice_nivel < 0 or indice_nivel >= niveis.size():
		return 0
	return int(niveis[indice_nivel]["quantidade_atual"])


func obter_preco_no_nivel(indice_nivel: int) -> float:
	if indice_nivel < 0 or indice_nivel >= niveis.size():
		return 0.0
	return float(niveis[indice_nivel]["preco_venda"])


func obter_capacidade_por_nivel() -> int:
	return capacidade_por_nivel


func obter_dados_nivel(indice_nivel: int) -> Dictionary:
	if indice_nivel < 0 or indice_nivel >= niveis.size():
		return {}
	return (niveis[indice_nivel] as Dictionary).duplicate(true)


## Compatibilidade com a lógica antiga de aceitar produto por móvel inteiro.
func aceita_produto(nome: String) -> bool:
	if not _categoria_compativel(nome):
		return false
	for i in range(niveis.size()):
		var nivel: Dictionary = niveis[i]
		var quantidade: int = int(nivel["quantidade_atual"])
		var produto_atual: String = str(nivel["produto_aceito"])
		if quantidade >= capacidade_por_nivel:
			continue
		if quantidade <= 0 or produto_atual.is_empty() or produto_atual == nome:
			return true
	return false


## Exporta todos os níveis para o salvamento local (user://savegame.json).
func exportar_estado() -> Dictionary:
	var lista: Array[Dictionary] = []
	for i in range(niveis.size()):
		var nivel: Dictionary = niveis[i]
		lista.append({
			"indice": i,
			"produto_aceito": str(nivel["produto_aceito"]),
			"quantidade_atual": int(nivel["quantidade_atual"]),
			"preco_venda": float(nivel["preco_venda"]),
		})
	return {"niveis": lista}


func obter_estado_salvamento() -> Dictionary:
	return exportar_estado()


func _resetar_niveis() -> void:
	for i in range(niveis.size()):
		var nivel: Dictionary = niveis[i]
		nivel["indice"] = i
		nivel["produto_aceito"] = ""
		nivel["quantidade_atual"] = 0
		nivel["preco_venda"] = 0.0


## Restaura o estado a partir do save novo (dicionário com "niveis"),
## do save antigo (dicionário produto/quantidade/preco) ou dos 3 parâmetros antigos.
func restaurar_estado(produto_ou_dados: Variant = null, quantidade: int = 0, preco: float = 0.0) -> void:
	_garantir_dados_niveis()
	_resetar_niveis()
	if typeof(produto_ou_dados) == TYPE_DICTIONARY:
		var dados: Dictionary = produto_ou_dados as Dictionary
		var niveis_brutos: Variant = dados.get("niveis", null)
		if typeof(niveis_brutos) == TYPE_ARRAY:
			_restaurar_niveis_salvos(niveis_brutos as Array)
		else:
			_restaurar_formato_antigo(
				str(dados.get("produto", "")),
				int(dados.get("quantidade", 0)),
				float(dados.get("preco", 0.0))
			)
	elif typeof(produto_ou_dados) == TYPE_STRING:
		_restaurar_formato_antigo(str(produto_ou_dados), quantidade, preco)
	_atualizar_produtos()


func _restaurar_niveis_salvos(lista: Array) -> void:
	for pos in range(mini(lista.size(), niveis.size())):
		if typeof(lista[pos]) != TYPE_DICTIONARY:
			continue
		var origem: Dictionary = lista[pos] as Dictionary
		var indice_salvo: int = int(origem.get("indice", pos))
		var indice: int = indice_salvo if indice_salvo >= 0 and indice_salvo < niveis.size() else pos
		var produto_bruto: String = str(origem.get("produto_aceito", origem.get("produto", "")))
		var migrou_arroz: bool = produto_bruto == PRODUTO_ARROZ_ANTIGO
		var produto: String = PRODUTO_ARROZ if migrou_arroz else produto_bruto
		var quantidade_nivel: int = clampi(
			int(origem.get("quantidade_atual", origem.get("quantidade", 0))),
			0,
			capacidade_por_nivel
		)
		var preco_salvo: float = float(origem.get("preco_venda", origem.get("preco", 0.0)))
		if migrou_arroz:
			preco_salvo = 0.0
		if produto.is_empty():
			continue
		if not _categoria_compativel(produto):
			continue
		if preco_salvo <= 0.0:
			preco_salvo = _preco_atual_do_produto(produto)
		var nivel: Dictionary = niveis[indice]
		nivel["indice"] = indice
		nivel["produto_aceito"] = produto
		nivel["quantidade_atual"] = quantidade_nivel
		nivel["preco_venda"] = preco_salvo


func _restaurar_formato_antigo(produto: String, quantidade: int, preco: float) -> void:
	if quantidade <= 0 or produto.is_empty():
		return
	if produto == PRODUTO_ARROZ_ANTIGO:
		produto = PRODUTO_ARROZ
		preco = 0.0
	if not _categoria_compativel(produto):
		return
	var preco_final: float = preco if preco > 0.0 else _preco_atual_do_produto(produto)
	var restante: int = quantidade
	for i in range(niveis.size()):
		if restante <= 0:
			break
		var quantidade_nivel: int = mini(restante, capacidade_por_nivel)
		var nivel: Dictionary = niveis[i]
		nivel["indice"] = i
		nivel["produto_aceito"] = produto
		nivel["quantidade_atual"] = quantidade_nivel
		nivel["preco_venda"] = preco_final
		restante -= quantidade_nivel


func _atualizar_produtos() -> void:
	if _container_produtos == null:
		return
	for i in range(niveis.size()):
		_atualizar_produtos_nivel(i)
	_atualizar_label()


func _obter_container_nivel(indice: int) -> Node3D:
	while _containers_nivel.size() <= indice:
		var container: Node3D = Node3D.new()
		container.name = "ItensNivel%d" % _containers_nivel.size()
		_container_produtos.add_child(container)
		_containers_nivel.append(container)
	return _containers_nivel[indice]


func _atualizar_produtos_nivel(indice: int) -> void:
	if _container_produtos == null or indice < 0 or indice >= niveis.size():
		return
	var container: Node3D = _obter_container_nivel(indice)
	for filho in container.get_children():
		container.remove_child(filho)
		filho.queue_free()
	var nivel: Dictionary = niveis[indice]
	var nome: String = str(nivel["produto_aceito"])
	var total: int = clampi(int(nivel["quantidade_atual"]), 0, capacidade_por_nivel)
	if total > 0 and not nome.is_empty():
		var colunas: Array[float] = _posicoes_colunas(COLUNAS_POR_NIVEL)
		var linhas: Array[float] = _linhas_profundidade()
		var base_y: float = _obter_altura_base_nivel(indice)
		for i in range(total):
			var linha: int = floori(float(i) / float(COLUNAS_POR_NIVEL))
			if linha >= linhas.size():
				break
			var coluna: int = i % COLUNAS_POR_NIVEL
			var posicao: Vector3 = Vector3(colunas[coluna], base_y, linhas[linha])
			_criar_produto_visual(indice * capacidade_por_nivel + i, nome, posicao, container)
	_atualizar_etiqueta_nivel(indice)


func _atualizar_etiqueta_nivel(indice: int) -> void:
	if indice < 0 or indice >= niveis.size():
		return
	if indice >= _labels_etiqueta_nome.size() or indice >= _labels_etiqueta_preco.size():
		return
	var nivel: Dictionary = niveis[indice]
	var produto: String = str(nivel["produto_aceito"])
	var quantidade: int = int(nivel["quantidade_atual"])
	var preco: float = float(nivel["preco_venda"])
	var label_nome: Label3D = _labels_etiqueta_nome[indice]
	var label_preco: Label3D = _labels_etiqueta_preco[indice]
	if produto.is_empty():
		label_nome.text = "VAZIO"
		label_nome.modulate = COR_ETIQUETA_TEXTO_VAZIO
		label_preco.text = "R$ --"
		label_preco.modulate = Color(0.95, 0.90, 0.86)
	elif quantidade <= 0:
		# Etiqueta fixa permanece no nível zerado para o Repositor repor o item certo.
		label_nome.text = "%s\n0/%d" % [produto, capacidade_por_nivel]
		label_nome.modulate = COR_ETIQUETA_TEXTO_SEM_ESTOQUE
		label_preco.text = "REPOR"
		label_preco.modulate = COR_ETIQUETA_PRECO_SEM_ESTOQUE
	else:
		label_nome.text = "%s\n%d/%d" % [produto, quantidade, capacidade_por_nivel]
		label_nome.modulate = COR_ETIQUETA_TEXTO
		label_preco.text = "R$ %.2f" % preco
		label_preco.modulate = Color(1.0, 1.0, 1.0)


func _linhas_profundidade() -> Array[float]:
	if tipo_movel == "geladeira":
		return LINHAS_GELADEIRA
	return LINHAS_PRATELEIRA


func _posicoes_colunas(quantidade: int) -> Array[float]:
	var posicoes: Array[float] = []
	if quantidade <= 0:
		return posicoes
	var largura_util: float = LARGURA_UTIL_GELADEIRA if tipo_movel == "geladeira" else LARGURA_UTIL_PRATELEIRA
	var passo: float = largura_util / float(quantidade)
	for i in range(quantidade):
		posicoes.append(-largura_util * 0.5 + (float(i) + 0.5) * passo)
	return posicoes


func _criar_produto_visual(indice: int, nome: String, posicao: Vector3, pai: Node3D) -> void:
	var produto: Node3D = Node3D.new()
	produto.name = "ProdutoN%d" % indice
	produto.position = posicao
	if tipo_movel == "geladeira":
		produto.scale = Vector3.ONE * ESCALA_PRODUTO_GELADEIRA
	pai.add_child(produto)
	if PRODUTOS_GARRAFA.has(nome):
		_criar_garrafa_produto(produto, nome)
	else:
		_criar_pacote_produto(produto, nome)


func _criar_garrafa_produto(produto: Node3D, nome: String) -> void:
	if nome == "Óleo 900ml":
		_criar_oleo_produto(produto, nome)
	else:
		_criar_refrigerante_produto(produto, nome)


func _criar_oleo_produto(produto: Node3D, nome: String) -> void:
	# Óleo 900ml: frasco fino (raio 0,042 m, altura 0,24 m) com tampa vermelha.
	_criar_cilindro(
		"Corpo",
		RAIO_OLEO * 0.94,
		RAIO_OLEO,
		ALTURA_OLEO,
		Vector3(0.0, ALTURA_OLEO * 0.5, 0.0),
		Color(0.90, 0.69, 0.14),
		0.35,
		10,
		produto
	)
	_criar_cilindro(
		"Gargalo",
		0.020,
		0.024,
		0.026,
		Vector3(0.0, ALTURA_OLEO + 0.013, 0.0),
		Color(0.86, 0.64, 0.12),
		0.40,
		8,
		produto
	)
	_criar_cilindro(
		"Tampa",
		0.022,
		0.022,
		0.028,
		Vector3(0.0, ALTURA_OLEO + 0.026 + 0.014, 0.0),
		COR_TAMPA_OLEO,
		0.50,
		8,
		produto
	)
	_criar_painel_rotulo(
		"Rotulo",
		Vector3(0.062, 0.083, 0.006),
		Vector3(0.0, 0.112, RAIO_OLEO),
		produto,
		nome
	)


func _criar_refrigerante_produto(produto: Node3D, nome: String) -> void:
	# Refrigerante 2L: garrafa PET (raio 0,055 m, altura 0,31 m) com ombro e tampa.
	_criar_cilindro(
		"Corpo",
		RAIO_REFRIGERANTE,
		RAIO_REFRIGERANTE,
		ALTURA_REFRIGERANTE,
		Vector3(0.0, ALTURA_REFRIGERANTE * 0.5, 0.0),
		Color(0.55, 0.30, 0.08),
		0.28,
		12,
		produto
	)
	_criar_cilindro(
		"Ombro",
		0.023,
		0.052,
		0.045,
		Vector3(0.0, ALTURA_REFRIGERANTE + 0.0225, 0.0),
		Color(0.55, 0.30, 0.08),
		0.28,
		12,
		produto
	)
	_criar_cilindro(
		"Tampa",
		0.026,
		0.026,
		0.028,
		Vector3(0.0, ALTURA_REFRIGERANTE + 0.045 + 0.014, 0.0),
		COR_TAMPA_REFRIGERANTE,
		0.50,
		8,
		produto
	)
	_criar_painel_rotulo(
		"Rotulo",
		Vector3(0.078, 0.104, 0.006),
		Vector3(0.0, 0.145, RAIO_REFRIGERANTE),
		produto,
		nome
	)


func _criar_cilindro(
	nome: String,
	raio_topo: float,
	raio_base: float,
	altura: float,
	posicao: Vector3,
	cor: Color,
	rugosidade: float,
	segmentos: int,
	pai: Node3D
) -> MeshInstance3D:
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.name = nome
	var cilindro: CylinderMesh = CylinderMesh.new()
	cilindro.top_radius = raio_topo
	cilindro.bottom_radius = raio_base
	cilindro.height = altura
	cilindro.radial_segments = segmentos
	cilindro.rings = 1
	malha.mesh = cilindro
	malha.position = posicao
	malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	malha.material_override = _obter_material(cor, rugosidade)
	pai.add_child(malha)
	return malha


func _criar_pacote_produto(produto: Node3D, nome: String) -> void:
	var tamanho: Vector3 = TAMANHO_ARROZ
	match nome:
		"Feijão 1kg":
			tamanho = TAMANHO_FEIJAO
		"Café 500g":
			tamanho = TAMANHO_CAFE
		"Leite 1L":
			tamanho = TAMANHO_LEITE
	var cor: Color = _cor_do_produto(nome)
	var rugosidade: float = 0.78 if nome == "Leite 1L" else 0.86
	_criar_bloco("Corpo", tamanho, Vector3(0.0, tamanho.y * 0.5, 0.0), cor, rugosidade, produto)

	# Rótulo frontal com a marca falsificada, mantendo a proporção 96x128.
	var largura_rotulo: float = tamanho.x * 0.80
	var altura_rotulo: float = largura_rotulo / 0.75
	if altura_rotulo > tamanho.y * 0.86:
		altura_rotulo = tamanho.y * 0.86
		largura_rotulo = altura_rotulo * 0.75
	_criar_painel_rotulo(
		"Rotulo",
		Vector3(largura_rotulo, altura_rotulo, 0.006),
		Vector3(0.0, tamanho.y * 0.53, tamanho.z * 0.5 + 0.001),
		produto,
		nome
	)

	if nome == "Leite 1L":
		_criar_bloco(
			"FaixaTopo",
			Vector3(tamanho.x + 0.002, 0.024, tamanho.z + 0.002),
			Vector3(0.0, tamanho.y - 0.012, 0.0),
			COR_TAMPA_LEITE,
			0.80,
			produto
		)


func _criar_painel_rotulo(nome_no: String, tamanho: Vector3, posicao: Vector3, pai: Node3D, produto: String) -> MeshInstance3D:
	var painel: MeshInstance3D = MeshInstance3D.new()
	painel.name = nome_no
	var caixa: BoxMesh = BoxMesh.new()
	caixa.size = tamanho
	painel.mesh = caixa
	painel.position = posicao
	painel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	painel.material_override = TexturasProcedurais.material_rotulo_produto(produto)
	pai.add_child(painel)
	return painel


func _cor_tampa_produto(nome: String) -> Color:
	match nome:
		"Leite 1L":
			return COR_TAMPA_LEITE
		"Refrigerante 2L":
			return COR_TAMPA_REFRIGERANTE
		"Óleo 900ml":
			return COR_TAMPA_OLEO
	return Color(0.85, 0.85, 0.85)


func _atualizar_label() -> void:
	if _label_produto == null:
		return
	var total: int = obter_quantidade_total()
	var capacidade_total: int = num_niveis * capacidade_por_nivel
	var titulo: String = "Geladeira" if tipo_movel == "geladeira" else "Estante"
	_label_produto.text = "%s\nEstoque: %d/%d" % [titulo, total, capacidade_total]


func _preco_atual_do_produto(nome: String) -> float:
	if is_inside_tree():
		for computador in get_tree().get_nodes_in_group("computador"):
			if computador.has_method("obter_preco"):
				return float(computador.obter_preco(nome))
	return CatalogoProdutos.obter_preco_padrao(nome)


func _cor_do_produto(nome: String) -> Color:
	var nome_normalizado: String = CatalogoProdutos.normalizar_nome(nome)
	if not CatalogoProdutos.obter_produto(nome_normalizado).is_empty():
		return CatalogoProdutos.obter_cor(nome_normalizado)
	if nome_normalizado.is_empty():
		return Color(0.65, 0.65, 0.65)
	var indice: int = abs(nome_normalizado.hash()) % CORES_PRODUTO.size()
	return CORES_PRODUTO[indice]


func _obter_gerenciador_audio() -> GerenciadorAudioScript:
	if not is_inside_tree():
		return null
	var no: Node = get_tree().get_first_node_in_group("gerenciador_audio")
	if no == null:
		return null
	return no as GerenciadorAudioScript


func _tocar_som_abastecer() -> void:
	var audio: GerenciadorAudioScript = _obter_gerenciador_audio()
	if audio != null:
		audio.tocar_abastecer()
