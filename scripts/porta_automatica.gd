extends Node3D
## Porta automática de vidro com duas folhas deslizantes. Um sensor Area3D cobre
## o vão antes e depois da porta e abre as folhas quando qualquer CharacterBody3D
## (jogador ou cliente) se aproxima. Geometria leve, sem sombras dinâmicas.

const TexturasProcedurais = preload("res://materials/texturas_procedurais.gd")
const GerenciadorAudioScript = preload("res://audio/gerenciador_audio.gd")

@export var largura_vao: float = 4.0
@export var altura_vao: float = 2.8
## Comprimento total do sensor ao longo de Z (2,5 m antes e 2,5 m depois).
@export var profundidade_sensor: float = 5.0
@export var velocidade_abertura: float = 6.0

## 0.0 = folhas fechadas; 1.0 = folhas totalmente abertas.
var abertura: float = 0.0
var area_sensor: Area3D
var folha_esquerda: AnimatableBody3D
var folha_direita: AnimatableBody3D

var _largura_folha: float = 2.0
var _altura_folha: float = 2.72
var _deslocamento_abertura: float = 1.9
var _x_esquerda_fechada: float = -1.0
var _x_direita_fechada: float = 1.0
var _material_moldura: StandardMaterial3D
var _sensor_ocupado_anterior: bool = false


func _ready() -> void:
	add_to_group("porta_automatica")
	_material_moldura = StandardMaterial3D.new()
	_material_moldura.albedo_color = Color(0.15, 0.18, 0.22)
	_material_moldura.roughness = 0.5
	_material_moldura.metallic = 0.0

	_largura_folha = largura_vao * 0.5
	_altura_folha = maxf(altura_vao - 0.08, 2.0)
	_deslocamento_abertura = _largura_folha * 0.95
	_x_esquerda_fechada = -_largura_folha * 0.5
	_x_direita_fechada = _largura_folha * 0.5

	folha_esquerda = _criar_folha("FolhaEsquerda", _x_esquerda_fechada)
	folha_direita = _criar_folha("FolhaDireita", _x_direita_fechada)
	_criar_sensor()
	_atualizar_folhas()


func _physics_process(delta: float) -> void:
	if area_sensor == null:
		return
	var tem_pessoa: bool = _ha_character_body_no_sensor()
	if tem_pessoa and not _sensor_ocupado_anterior:
		_tocar_som_porta()
	_sensor_ocupado_anterior = tem_pessoa
	var alvo: float = 1.0 if tem_pessoa else 0.0
	if is_equal_approx(abertura, alvo):
		return
	abertura = lerpf(abertura, alvo, clampf(delta * velocidade_abertura, 0.0, 1.0))
	if absf(abertura - alvo) <= 0.002:
		abertura = alvo
	_atualizar_folhas()


func _ha_character_body_no_sensor() -> bool:
	if not is_instance_valid(area_sensor):
		return false
	for corpo in area_sensor.get_overlapping_bodies():
		if corpo is CharacterBody3D:
			return true
	return false


func _atualizar_folhas() -> void:
	if folha_esquerda != null:
		folha_esquerda.position.x = _x_esquerda_fechada - _deslocamento_abertura * abertura
	if folha_direita != null:
		folha_direita.position.x = _x_direita_fechada + _deslocamento_abertura * abertura


func _criar_folha(nome: String, x_inicial: float) -> AnimatableBody3D:
	var folha: AnimatableBody3D = AnimatableBody3D.new()
	folha.name = nome
	folha.position = Vector3(x_inicial, 0.0, 0.0)
	folha.sync_to_physics = true
	add_child(folha)

	var forma: BoxShape3D = BoxShape3D.new()
	forma.size = Vector3(_largura_folha, _altura_folha, 0.10)
	var colisao: CollisionShape3D = CollisionShape3D.new()
	colisao.name = "Colisao"
	colisao.shape = forma
	colisao.position = Vector3(0.0, _altura_folha * 0.5, 0.0)
	folha.add_child(colisao)

	var vidro: MeshInstance3D = MeshInstance3D.new()
	vidro.name = "Vidro"
	var mesh_vidro: BoxMesh = BoxMesh.new()
	mesh_vidro.size = Vector3(_largura_folha - 0.14, _altura_folha - 0.14, 0.035)
	vidro.mesh = mesh_vidro
	vidro.position = Vector3(0.0, _altura_folha * 0.5, 0.0)
	vidro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vidro.material_override = TexturasProcedurais.material_vidro_vitrine()
	folha.add_child(vidro)

	var espessura: float = 0.07
	var profundidade: float = 0.08
	_criar_barra_folha(folha, "MolduraTopo", Vector3(_largura_folha, espessura, profundidade), Vector3(0.0, _altura_folha - espessura * 0.5, 0.0))
	_criar_barra_folha(folha, "MolduraBase", Vector3(_largura_folha, espessura, profundidade), Vector3(0.0, espessura * 0.5, 0.0))
	_criar_barra_folha(folha, "MolduraEsq", Vector3(espessura, _altura_folha, profundidade), Vector3(-_largura_folha * 0.5 + espessura * 0.5, _altura_folha * 0.5, 0.0))
	_criar_barra_folha(folha, "MolduraDir", Vector3(espessura, _altura_folha, profundidade), Vector3(_largura_folha * 0.5 - espessura * 0.5, _altura_folha * 0.5, 0.0))

	# Puxador vertical próximo ao encontro central das duas folhas.
	var sinal_centro: float = 1.0 if x_inicial < 0.0 else -1.0
	var x_puxador: float = sinal_centro * (_largura_folha * 0.5 - 0.18)
	_criar_barra_folha(folha, "Puxador", Vector3(0.045, 0.55, 0.16), Vector3(x_puxador, 1.05, 0.0))
	return folha


func _criar_barra_folha(folha: Node3D, nome: String, tamanho: Vector3, posicao: Vector3) -> void:
	var barra: MeshInstance3D = MeshInstance3D.new()
	barra.name = nome
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = tamanho
	barra.mesh = mesh
	barra.position = posicao
	barra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	barra.material_override = _material_moldura
	folha.add_child(barra)


func _criar_sensor() -> void:
	area_sensor = Area3D.new()
	area_sensor.name = "SensorPorta"
	area_sensor.position = Vector3(0.0, 1.3, 0.0)
	area_sensor.collision_layer = 0
	# Detecta a camada 1 (jogador) e a camada 2 (clientes).
	area_sensor.collision_mask = 3
	area_sensor.monitoring = true
	area_sensor.monitorable = false
	add_child(area_sensor)

	var forma_sensor: BoxShape3D = BoxShape3D.new()
	forma_sensor.size = Vector3(largura_vao + 0.3, 2.6, profundidade_sensor)
	var colisao_sensor: CollisionShape3D = CollisionShape3D.new()
	colisao_sensor.name = "ColisaoSensor"
	colisao_sensor.shape = forma_sensor
	area_sensor.add_child(colisao_sensor)


func _obter_gerenciador_audio() -> GerenciadorAudioScript:
	if not is_inside_tree():
		return null
	var no: Node = get_tree().get_first_node_in_group("gerenciador_audio")
	if no == null:
		return null
	return no as GerenciadorAudioScript


func _tocar_som_porta() -> void:
	var audio: GerenciadorAudioScript = _obter_gerenciador_audio()
	if audio != null:
		audio.tocar_porta()
