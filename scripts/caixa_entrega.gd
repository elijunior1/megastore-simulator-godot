extends RigidBody3D
## Caixa de entrega que pode ser carregada e solta pelo jogador.
## Entra no grupo "interagivel" e cria malha/colisão automaticamente.

@export var produto_nome: String = "Arroz 1kg"
@export var quantidade: int = 0
## Categoria do produto transportado: "secos" (padrão) ou "frios".
@export var categoria: String = "secos"

const TexturasProcedurais = preload("res://materials/texturas_procedurais.gd")
const CatalogoProdutos = preload("res://data/catalogo_produtos.gd")

const PRODUTO_ARROZ: String = CatalogoProdutos.PRODUTO_ARROZ_NOVO
const PRODUTO_ARROZ_ANTIGO: String = CatalogoProdutos.PRODUTO_ARROZ_ANTIGO
const TAMANHO = Vector3(0.4, 0.3, 0.4)

var _segurando: bool = false
var _pai_original: Node = null
var _camada_original: int = 0
var _mascara_original: int = 0
## True enquanto a caixa está na mão do jogador ou do Repositor.
var sendo_carregada: bool = false


func _ready() -> void:
	add_to_group("interagivel")
	if produto_nome == PRODUTO_ARROZ_ANTIGO:
		produto_nome = PRODUTO_ARROZ
	if quantidade <= 0:
		quantidade = _obter_unidades_do_produto(produto_nome)
	mass = 1.2
	_garantir_visual()
	_garantir_colisao()


func obter_unidades_do_produto(nome: String) -> int:
	return _obter_unidades_do_produto(nome)


func _obter_unidades_do_produto(nome: String) -> int:
	return CatalogoProdutos.obter_unidades(CatalogoProdutos.normalizar_nome(nome))


func _garantir_visual() -> void:
	var malha: MeshInstance3D = null
	for filho in get_children():
		if filho is MeshInstance3D:
			malha = filho
			break

	if malha == null:
		malha = MeshInstance3D.new()
		malha.name = "Malha"
		add_child(malha)

	if malha.mesh == null:
		var caixa_mesh: BoxMesh = BoxMesh.new()
		caixa_mesh.size = TAMANHO
		malha.mesh = caixa_mesh

	if produto_nome == PRODUTO_ARROZ:
		_aplicar_visual_fardo_arroz(malha)
	else:
		malha.material_override = TexturasProcedurais.material_papelao()
		malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_garantir_etiqueta()


## Fardo de arroz: filme plástico transparente envolvendo pacotes Talon 1kg.
func _aplicar_visual_fardo_arroz(malha: MeshInstance3D) -> void:
	var filme: StandardMaterial3D = StandardMaterial3D.new()
	filme.albedo_color = Color(0.86, 0.93, 0.98, 0.28)
	filme.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	filme.roughness = 0.22
	filme.metallic = 0.0
	filme.cull_mode = BaseMaterial3D.CULL_DISABLED
	malha.material_override = filme
	malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if get_node_or_null("PacotesTalon") != null:
		return

	var container: Node3D = Node3D.new()
	container.name = "PacotesTalon"
	add_child(container)

	var material_pacote: StandardMaterial3D = StandardMaterial3D.new()
	material_pacote.albedo_color = CatalogoProdutos.COR_ARROZ
	material_pacote.roughness = 0.82
	material_pacote.metallic = 0.0

	var material_rotulo: StandardMaterial3D = TexturasProcedurais.material_rotulo_produto(PRODUTO_ARROZ)
	var tamanho_pacote: Vector3 = Vector3(0.105, 0.12, 0.12)
	var tamanho_rotulo: Vector3 = Vector3(0.092, 0.108, 0.004)
	var colunas: Array[float] = [-0.115, 0.0, 0.115]
	var linhas: Array[float] = [-0.068, 0.068]
	var camadas_z: Array[float] = [-0.085, 0.085]
	var indice_pacote: int = 0
	for camada in range(camadas_z.size()):
		for linha in range(linhas.size()):
			for coluna in range(colunas.size()):
				indice_pacote += 1
				var pacote: MeshInstance3D = MeshInstance3D.new()
				pacote.name = "PacoteTalon%d" % indice_pacote
				var mesh_pacote: BoxMesh = BoxMesh.new()
				mesh_pacote.size = tamanho_pacote
				pacote.mesh = mesh_pacote
				pacote.position = Vector3(colunas[coluna], linhas[linha], camadas_z[camada])
				pacote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				pacote.material_override = material_pacote
				container.add_child(pacote)

				# Rótulo Talon apenas na camada frontal, voltado para +Z.
				if camada == camadas_z.size() - 1:
					var rotulo: MeshInstance3D = MeshInstance3D.new()
					rotulo.name = "RotuloTalon%d" % indice_pacote
					var mesh_rotulo: BoxMesh = BoxMesh.new()
					mesh_rotulo.size = tamanho_rotulo
					rotulo.mesh = mesh_rotulo
					rotulo.position = pacote.position + Vector3(0.0, 0.0, tamanho_pacote.z * 0.5 + 0.002)
					rotulo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					rotulo.material_override = material_rotulo
					container.add_child(rotulo)


func _garantir_etiqueta() -> void:
	if get_node_or_null("EtiquetaProduto") != null:
		return

	var frente_z: float = TAMANHO.z * 0.5
	var fundo: MeshInstance3D = MeshInstance3D.new()
	fundo.name = "FundoEtiqueta"
	var mesh_fundo: BoxMesh = BoxMesh.new()
	mesh_fundo.size = Vector3(0.34, 0.13, 0.008)
	fundo.mesh = mesh_fundo
	fundo.position = Vector3(0.0, 0.0, frente_z + 0.006)
	fundo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material_fundo: StandardMaterial3D = StandardMaterial3D.new()
	material_fundo.albedo_color = Color(0.96, 0.95, 0.89)
	material_fundo.roughness = 0.95
	material_fundo.metallic = 0.0
	fundo.material_override = material_fundo
	add_child(fundo)

	# Faixa colorida no topo da etiqueta ajuda a identificar o produto.
	var faixa: MeshInstance3D = MeshInstance3D.new()
	faixa.name = "FaixaEtiqueta"
	var mesh_faixa: BoxMesh = BoxMesh.new()
	mesh_faixa.size = Vector3(0.34, 0.022, 0.006)
	faixa.mesh = mesh_faixa
	faixa.position = Vector3(0.0, 0.048, frente_z + 0.013)
	faixa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material_faixa: StandardMaterial3D = StandardMaterial3D.new()
	material_faixa.albedo_color = _cor_do_produto(produto_nome)
	material_faixa.roughness = 0.9
	material_faixa.metallic = 0.0
	faixa.material_override = material_faixa
	add_child(faixa)

	var etiqueta: Label3D = Label3D.new()
	etiqueta.name = "EtiquetaProduto"
	if produto_nome == PRODUTO_ARROZ:
		etiqueta.text = "ARROZ 1KG\n%d UN." % quantidade
		etiqueta.font_size = 21
	else:
		etiqueta.text = produto_nome.to_upper()
		etiqueta.font_size = 24
	etiqueta.pixel_size = 0.0017
	etiqueta.modulate = Color(0.10, 0.10, 0.12)
	etiqueta.outline_size = 4
	etiqueta.outline_modulate = Color(0.96, 0.95, 0.89, 0.9)
	etiqueta.double_sided = false
	etiqueta.position = Vector3(0.0, -0.01, frente_z + 0.018)
	add_child(etiqueta)


## Cor da caixa conforme o produto; nomes desconhecidos usam a cor padrão.
func _cor_do_produto(nome: String) -> Color:
	return CatalogoProdutos.obter_cor(CatalogoProdutos.normalizar_nome(nome))


func _garantir_colisao() -> void:
	var colisao: CollisionShape3D = null
	for filho in get_children():
		if filho is CollisionShape3D:
			colisao = filho
			break

	if colisao == null:
		colisao = CollisionShape3D.new()
		colisao.name = "Colisao"
		add_child(colisao)

	if colisao.shape == null:
		var forma: BoxShape3D = BoxShape3D.new()
		forma.size = TAMANHO
		colisao.shape = forma


## Prende a caixa na mão do jogador, desativando a física e as colisões.
func pegar(suporte_mao: Node3D) -> void:
	if _segurando or suporte_mao == null:
		return

	_segurando = true
	sendo_carregada = true
	_pai_original = get_parent()
	_camada_original = collision_layer
	_mascara_original = collision_mask

	freeze = true
	sleeping = false
	collision_layer = 0
	collision_mask = 0

	var pai_atual: Node = get_parent()
	if pai_atual != null:
		pai_atual.remove_child(self)
	suporte_mao.add_child(self)
	transform = Transform3D.IDENTITY
	scale = Vector3.ONE


## Devolve a caixa ao mundo e reativa a física.
func soltar() -> void:
	if not _segurando:
		return

	_segurando = false
	sendo_carregada = false

	var transform_global: Transform3D = global_transform
	var destino: Node = _pai_original
	if destino == null or not is_instance_valid(destino):
		destino = get_tree().current_scene
	if destino == null:
		destino = get_tree().root

	var pai_atual: Node = get_parent()
	if pai_atual != null:
		pai_atual.remove_child(self)
	destino.add_child(self)
	global_transform = transform_global
	# Devolve a escala normal ao chão/Zona de Descarga (o carrinho usa 0.75
	# para acomodar as caixas sem sobreposição).
	scale = Vector3.ONE

	collision_layer = _camada_original
	collision_mask = _mascara_original
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
