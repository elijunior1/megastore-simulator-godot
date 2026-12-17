extends RigidBody3D
## Caixa de entrega que pode ser carregada e solta pelo jogador.
## Entra no grupo "interagivel" e cria malha/colisão automaticamente.

@export var produto_nome: String = "Arroz 5kg"
@export var quantidade: int = 6
## Categoria do produto transportado: "secos" (padrão) ou "frios".
@export var categoria: String = "secos"

const TexturasProcedurais = preload("res://scripts/texturas_procedurais.gd")
const TAMANHO = Vector3(0.4, 0.3, 0.4)
const COR_CAIXA = Color(0.72, 0.52, 0.3)
const COR_ARROZ = Color(0.93, 0.92, 0.88)
const COR_FEIJAO = Color(0.45, 0.27, 0.16)
const COR_CAFE = Color(0.14, 0.11, 0.10)
const COR_LEITE = Color(0.62, 0.82, 0.96)
const COR_REFRIGERANTE = Color(0.25, 0.72, 0.38)
const COR_OLEO = Color(0.94, 0.76, 0.18)

var _segurando := false
var _pai_original: Node = null
var _camada_original := 0
var _mascara_original := 0


func _ready() -> void:
	add_to_group("interagivel")
	mass = 1.2
	_garantir_visual()
	_garantir_colisao()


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
		var caixa_mesh := BoxMesh.new()
		caixa_mesh.size = TAMANHO
		malha.mesh = caixa_mesh

	malha.material_override = TexturasProcedurais.material_papelao()
	_garantir_etiqueta()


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
	return COR_CAIXA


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
		var forma := BoxShape3D.new()
		forma.size = TAMANHO
		colisao.shape = forma


## Prende a caixa na mão do jogador, desativando a física e as colisões.
func pegar(suporte_mao: Node3D) -> void:
	if _segurando or suporte_mao == null:
		return

	_segurando = true
	_pai_original = get_parent()
	_camada_original = collision_layer
	_mascara_original = collision_mask

	freeze = true
	sleeping = false
	collision_layer = 0
	collision_mask = 0

	var pai_atual := get_parent()
	if pai_atual != null:
		pai_atual.remove_child(self)
	suporte_mao.add_child(self)
	transform = Transform3D.IDENTITY


## Devolve a caixa ao mundo e reativa a física.
func soltar() -> void:
	if not _segurando:
		return

	_segurando = false

	var transform_global := global_transform
	var destino := _pai_original
	if destino == null or not is_instance_valid(destino):
		destino = get_tree().current_scene
	if destino == null:
		destino = get_tree().root

	var pai_atual := get_parent()
	if pai_atual != null:
		pai_atual.remove_child(self)
	destino.add_child(self)
	global_transform = transform_global

	collision_layer = _camada_original
	collision_mask = _mascara_original
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
