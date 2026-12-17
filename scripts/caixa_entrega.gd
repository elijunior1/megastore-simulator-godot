extends RigidBody3D
## Caixa de entrega que pode ser carregada e solta pelo jogador.
## Entra no grupo "interagivel" e cria malha/colisão automaticamente.

@export var produto_nome: String = "Arroz 5kg"
@export var quantidade: int = 6
## Categoria do produto transportado: "secos" (padrão) ou "frios".
@export var categoria: String = "secos"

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

	if malha.material_override == null:
		var material := StandardMaterial3D.new()
		material.albedo_color = _cor_do_produto(produto_nome)
		material.roughness = 0.9
		malha.material_override = material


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
