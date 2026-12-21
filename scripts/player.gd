extends CharacterBody3D
## Jogador em primeira pessoa com coleta de caixas e abastecimento de prateleiras.
## WASD move, Shift corre, E interage, G solta a caixa e ESC abre o menu de pausa.

signal prompt_atualizado(texto: String)
signal pausa_solicitada

const GerenciadorAudioScript = preload("res://audio/gerenciador_audio.gd")

const VELOCIDADE_CAMINHADA = 4.0
const VELOCIDADE_CORRIDA = 6.5
const ACELERACAO = 12.0
const GRAVIDADE = 9.8
const SENSIBILIDADE_MOUSE = 0.0025
const ALCANCE_INTERACAO = 2.5
const ALTURA_CAMERA = 1.6
const LIMITE_PITCH = 1.45
const INTERVALO_ABASTECIMENTO: float = 0.12
const DISTANCIA_POSICIONAMENTO_MOVEL: float = 2.2
const PASSO_GRADE_MOVEL: float = 0.5
const LIMITE_PAREDE_INTERNA: float = 9.8

var camera: Camera3D
var raycast: RayCast3D
var ponto_mao: Node3D

# Sem tipagem estática: o objeto é uma caixa (RigidBody3D) acessada por duck typing.
var caixa_na_mao = null

## Também sem tipagem estática: pode ser uma prateleira, geladeira ou o caixa.
var movel_sendo_movido: Node3D = null

## Enquanto true (usando o computador), o jogador não anda, não gira a câmera nem interage.
var bloqueado: bool = false

var _pitch: float = 0.0
var _prompt_atual: String = ""
var _tempo_recarga_e: float = 0.0
var _camada_colisao_original_movel: int = 1


## Liga/desliga o bloqueio do jogador (usado pela interface do computador).
func definir_bloqueado(valor: bool) -> void:
	if valor and movel_sendo_movido != null:
		_confirmar_movimento_movel()
	bloqueado = valor
	if bloqueado:
		velocity.x = 0.0
		velocity.z = 0.0


func _ready() -> void:
	_montar_colisao()
	_montar_camera()
	_montar_raycast()
	_montar_ponto_mao()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _montar_colisao() -> void:
	for filho in get_children():
		if filho is CollisionShape3D:
			return

	var colisao: CollisionShape3D = CollisionShape3D.new()
	colisao.name = "Colisao"
	var capsula: CapsuleShape3D = CapsuleShape3D.new()
	capsula.radius = 0.35
	capsula.height = 1.8
	colisao.shape = capsula
	colisao.position = Vector3(0.0, 0.9, 0.0)
	add_child(colisao)


func _montar_camera() -> void:
	camera = get_node_or_null("Camera") as Camera3D
	if camera == null:
		camera = Camera3D.new()
		camera.name = "Camera"
		add_child(camera)
	camera.position = Vector3(0.0, ALTURA_CAMERA, 0.0)
	camera.fov = 75.0
	camera.near = 0.05
	camera.current = true


func _montar_raycast() -> void:
	raycast = camera.get_node_or_null("RaycastInteracao") as RayCast3D
	if raycast == null:
		raycast = RayCast3D.new()
		raycast.name = "RaycastInteracao"
		camera.add_child(raycast)
	raycast.target_position = Vector3(0.0, 0.0, -ALCANCE_INTERACAO)
	raycast.enabled = true
	raycast.collide_with_areas = false
	raycast.collide_with_bodies = true
	# Camada 1 (mundo/interagíveis) + camada 4 (níveis de prateleira/geladeira).
	raycast.collision_mask = 5
	raycast.add_exception(self)


func _montar_ponto_mao() -> void:
	ponto_mao = camera.get_node_or_null("PontoMao") as Node3D
	if ponto_mao == null:
		ponto_mao = Node3D.new()
		ponto_mao.name = "PontoMao"
		camera.add_child(ponto_mao)
	ponto_mao.position = Vector3(0.32, -0.32, -0.9)


func _physics_process(delta: float) -> void:
	_aplicar_gravidade(delta)
	if bloqueado:
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		_mover(delta)
	move_and_slide()
	_processar_abastecimento_continuo(delta)
	_atualizar_movel_em_movimento()
	_atualizar_prompt()


func _aplicar_gravidade(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVIDADE * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0


func _mover(delta: float) -> void:
	var entrada: Vector2 = Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		entrada.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		entrada.y += 1.0
	if Input.is_physical_key_pressed(KEY_A):
		entrada.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		entrada.x += 1.0
	entrada = entrada.normalized()

	var direcao: Vector3 = (transform.basis * Vector3(entrada.x, 0.0, entrada.y)).normalized()
	var velocidade: float = VELOCIDADE_CORRIDA if Input.is_key_pressed(KEY_SHIFT) else VELOCIDADE_CAMINHADA
	var alvo: Vector3 = direcao * velocidade

	var fator: float = clampf(ACELERACAO * delta, 0.0, 1.0)
	velocity.x = lerpf(velocity.x, alvo.x, fator)
	velocity.z = lerpf(velocity.z, alvo.z, fator)


func _unhandled_input(event: InputEvent) -> void:
	if bloqueado:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var movimento: InputEventMouseMotion = event as InputEventMouseMotion
		rotate_y(-movimento.relative.x * SENSIBILIDADE_MOUSE)
		_pitch = clampf(_pitch - movimento.relative.y * SENSIBILIDADE_MOUSE, -LIMITE_PITCH, LIMITE_PITCH)
		camera.rotation.x = _pitch
		return

	if event.is_action_pressed("ui_cancel"):
		# ESC abre o menu de pausa, exceto enquanto posiciona um móvel.
		# Usando computador/caixa o jogador já está bloqueado e o retorno
		# antecipado acima deixa a própria interface tratar o ESC.
		if movel_sendo_movido == null:
			pausa_solicitada.emit()
			get_viewport().set_input_as_handled()
		return

	if movel_sendo_movido != null:
		if event is InputEventMouseButton:
			var botao_movel: InputEventMouseButton = event as InputEventMouseButton
			if botao_movel.pressed:
				if botao_movel.button_index == MOUSE_BUTTON_LEFT:
					_confirmar_movimento_movel()
				elif botao_movel.button_index == MOUSE_BUTTON_RIGHT:
					_girar_movel_em_movimento()
			return
		if event is InputEventKey:
			var tecla_evento_movel: InputEventKey = event as InputEventKey
			if not tecla_evento_movel.pressed or tecla_evento_movel.echo:
				return
			var tecla_movel: int = tecla_evento_movel.keycode
			if tecla_movel == 0:
				tecla_movel = tecla_evento_movel.physical_keycode
			if tecla_movel == KEY_E or tecla_movel == KEY_M:
				_confirmar_movimento_movel()
			elif tecla_movel == KEY_R:
				_girar_movel_em_movimento()
			return
		return

	if event is InputEventMouseButton:
		var botao: InputEventMouseButton = event as InputEventMouseButton
		if botao.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return

	if event is InputEventKey:
		var tecla_evento: InputEventKey = event as InputEventKey
		if not tecla_evento.pressed or tecla_evento.echo:
			return
		var tecla: int = tecla_evento.keycode
		if tecla == 0:
			tecla = tecla_evento.physical_keycode
		match tecla:
			KEY_E:
				_tempo_recarga_e = INTERVALO_ABASTECIMENTO
				_interagir()
			KEY_C:
				_limpar_etiqueta_na_mira()
			KEY_G:
				_soltar_caixa()
			KEY_M:
				_tentar_iniciar_movimento_movel()


func _alvo_na_mira():
	if raycast == null:
		return null
	raycast.force_raycast_update()
	if not raycast.is_colliding():
		return null
	return raycast.get_collider()


## Extrai móvel pai e índice quando o alvo é um corpo de nível de prateleira.
func _extrair_info_nivel(alvo: Variant) -> Dictionary:
	if alvo == null:
		return {}
	var objeto: Object = alvo as Object
	if objeto == null:
		return {}
	if not objeto.is_in_group("nivel_prateleira"):
		return {}
	if not objeto.has_method("obter_movel_pai") or not objeto.has_method("obter_indice_nivel"):
		return {}
	var movel: Variant = objeto.call("obter_movel_pai")
	if movel == null or not is_instance_valid(movel):
		return {}
	var indice: int = int(objeto.call("obter_indice_nivel"))
	return {"movel": movel, "indice": indice}


func _obter_categoria_caixa() -> String:
	if caixa_na_mao == null or not is_instance_valid(caixa_na_mao):
		return ""
	var categoria: Variant = caixa_na_mao.get("categoria")
	if categoria == null:
		return ""
	return str(categoria)


func _interagir() -> void:
	if bloqueado:
		return
	if movel_sendo_movido != null:
		_confirmar_movimento_movel()
		return
	if caixa_na_mao != null and not is_instance_valid(caixa_na_mao):
		caixa_na_mao = null

	var alvo = _alvo_na_mira()

	if alvo != null and alvo.is_in_group("computador") and alvo.has_method("abrir_sistema"):
		# Abre a interface de gestão (compras e preços).
		alvo.abrir_sistema(self)
	elif alvo != null and alvo.is_in_group("caixa") and alvo.has_method("cobrar"):
		# Abre a tela de atendimento do caixa (ou cobra direto se não houver interface).
		if alvo.has_method("abrir_atendimento"):
			alvo.abrir_atendimento(self)
		else:
			alvo.cobrar()
	elif caixa_na_mao == null:
		# Pega uma caixa de entrega que esteja na mira.
		if alvo != null and alvo.is_in_group("interagivel") and alvo.has_method("pegar"):
			caixa_na_mao = alvo
			caixa_na_mao.pegar(ponto_mao)
			if raycast != null:
				raycast.add_exception(caixa_na_mao)
			_tocar_som_abastecer()
	else:
		# Transfere uma unidade da caixa para o nível específico na mira.
		_tentar_abastecer_com_caixa()

	_atualizar_prompt()


## Limpa a etiqueta fixa do nível zerado na mira, permitindo trocar o produto.
func _limpar_etiqueta_na_mira() -> void:
	if bloqueado:
		return
	var alvo: Variant = _alvo_na_mira()
	var info_nivel: Dictionary = _extrair_info_nivel(alvo)
	if info_nivel.is_empty():
		return
	var movel: Variant = info_nivel.get("movel", null)
	var indice: int = int(info_nivel.get("indice", -1))
	if movel == null or not is_instance_valid(movel) or indice < 0:
		return
	if not movel.has_method("limpar_etiqueta_nivel"):
		return
	var limpou: bool = bool(movel.call("limpar_etiqueta_nivel", indice))
	if limpou:
		_tocar_som_abastecer()
	_atualizar_prompt()


## Transfere uma unidade do fardo/caixa na mão para a prateleira/geladeira na mira.
func _tentar_abastecer_com_caixa() -> bool:
	if caixa_na_mao == null or not is_instance_valid(caixa_na_mao):
		caixa_na_mao = null
		return false
	var alvo: Variant = _alvo_na_mira()
	var abasteceu: bool = false
	var info_nivel: Dictionary = _extrair_info_nivel(alvo)
	if not info_nivel.is_empty():
		var movel_nivel: Variant = info_nivel.get("movel", null)
		var indice_nivel: int = int(info_nivel.get("indice", -1))
		if (
			movel_nivel != null
			and is_instance_valid(movel_nivel)
			and movel_nivel.has_method("adicionar_produto_no_nivel")
		):
			var nome_produto: String = str(caixa_na_mao.produto_nome)
			abasteceu = bool(movel_nivel.adicionar_produto_no_nivel(
				indice_nivel,
				nome_produto,
				_obter_categoria_caixa()
			))
	elif _eh_movel_estoque(alvo) and alvo.has_method("adicionar_produto"):
		var nome_caixa: String = str(caixa_na_mao.produto_nome)
		abasteceu = bool(alvo.adicionar_produto(nome_caixa))
	if abasteceu:
		caixa_na_mao.quantidade -= 1
		if caixa_na_mao.quantidade <= 0:
			_descartar_caixa_vazia()
	return abasteceu


## Segurando E olhando para uma prateleira com caixa na mão, abastece a cada 0.12s.
func _processar_abastecimento_continuo(delta: float) -> void:
	if bloqueado or caixa_na_mao == null or not is_instance_valid(caixa_na_mao):
		_tempo_recarga_e = 0.0
		return
	if not Input.is_physical_key_pressed(KEY_E):
		_tempo_recarga_e = 0.0
		return
	_tempo_recarga_e -= delta
	if _tempo_recarga_e > 0.0:
		return
	_tempo_recarga_e = INTERVALO_ABASTECIMENTO
	var alvo: Variant = _alvo_na_mira()
	var info_nivel: Dictionary = _extrair_info_nivel(alvo)
	if info_nivel.is_empty() and not _eh_movel_estoque(alvo):
		return
	_tentar_abastecer_com_caixa()
	_atualizar_prompt()


func _soltar_caixa() -> void:
	if caixa_na_mao == null or not is_instance_valid(caixa_na_mao):
		caixa_na_mao = null
		return

	var caixa = caixa_na_mao
	caixa_na_mao = null

	if raycast != null:
		raycast.remove_exception(caixa)

	var frente: Vector3 = -camera.global_transform.basis.z
	caixa.soltar()
	caixa.global_position = ponto_mao.global_position + frente * 0.35
	caixa.linear_velocity = frente * 1.2
	caixa.angular_velocity = Vector3.ZERO
	_tocar_som_abastecer()

	_atualizar_prompt()


func _descartar_caixa_vazia() -> void:
	if caixa_na_mao == null:
		return

	var caixa = caixa_na_mao
	caixa_na_mao = null
	if raycast != null:
		raycast.remove_exception(caixa)
	caixa.queue_free()
	_tocar_som_abastecer()
	_atualizar_prompt()


func _atualizar_movel_em_movimento() -> void:
	if movel_sendo_movido == null:
		return
	if not is_instance_valid(movel_sendo_movido):
		movel_sendo_movido = null
		return
	_posicionar_movel_em_movimento()


func _obter_movel_movivel(alvo: Variant) -> Node3D:
	if alvo == null:
		return null
	var objeto: Object = alvo as Object
	if objeto == null:
		return null
	if objeto.has_method("obter_movel_pai"):
		var pai_variant: Variant = objeto.call("obter_movel_pai")
		if pai_variant is Node3D:
			return pai_variant as Node3D
	if not (objeto is Node3D):
		return null
	var no: Node3D = objeto as Node3D
	if no.is_in_group("prateleira") or no.is_in_group("geladeira") or no.is_in_group("caixa"):
		return no
	return null


func _tentar_iniciar_movimento_movel() -> void:
	if bloqueado or movel_sendo_movido != null:
		return
	if caixa_na_mao != null and not is_instance_valid(caixa_na_mao):
		caixa_na_mao = null
	if caixa_na_mao != null:
		return
	var alvo: Variant = _alvo_na_mira()
	var movel: Node3D = _obter_movel_movivel(alvo)
	if movel == null:
		return
	_iniciar_movimento_movel(movel)


func _iniciar_movimento_movel(movel: Node3D) -> void:
	if movel == null or not is_instance_valid(movel):
		return
	var corpo: CollisionObject3D = movel as CollisionObject3D
	if corpo == null:
		return
	movel_sendo_movido = movel
	_camada_colisao_original_movel = corpo.collision_layer
	corpo.collision_layer = 0
	_aplicar_transparencia_movel(movel, true)
	_posicionar_movel_em_movimento()
	_atualizar_prompt()


func _girar_movel_em_movimento() -> void:
	if movel_sendo_movido == null or not is_instance_valid(movel_sendo_movido):
		movel_sendo_movido = null
		return
	movel_sendo_movido.rotate_y(deg_to_rad(90.0))
	_posicionar_movel_em_movimento()


func _confirmar_movimento_movel() -> void:
	if movel_sendo_movido == null or not is_instance_valid(movel_sendo_movido):
		movel_sendo_movido = null
		_atualizar_prompt()
		return
	var movel: Node3D = movel_sendo_movido
	movel_sendo_movido = null
	var corpo: CollisionObject3D = movel as CollisionObject3D
	if corpo != null:
		corpo.collision_layer = _camada_colisao_original_movel
	_camada_colisao_original_movel = 1
	_aplicar_transparencia_movel(movel, false)
	if movel.is_in_group("caixa") and movel.has_method("atualizar_pontos_atendimento"):
		movel.call("atualizar_pontos_atendimento")
	var gm: Node = get_tree().get_first_node_in_group("game_manager")
	if gm != null and gm.has_method("salvar_jogo"):
		gm.call("salvar_jogo")
	_atualizar_prompt()


func _obter_extensao_movel(movel: Node3D) -> Vector2:
	var meia_largura: float = 0.75
	var meia_profundidade: float = 0.25
	if movel.is_in_group("caixa"):
		meia_largura = 0.9
		meia_profundidade = 0.4
	elif movel.is_in_group("geladeira"):
		meia_largura = 0.7
		meia_profundidade = 0.325
	var rotacao: float = movel.rotation.y
	var cosseno: float = absf(cos(rotacao))
	var seno: float = absf(sin(rotacao))
	return Vector2(
		cosseno * meia_largura + seno * meia_profundidade,
		seno * meia_largura + cosseno * meia_profundidade
	)


func _posicionar_movel_em_movimento() -> void:
	if movel_sendo_movido == null or not is_instance_valid(movel_sendo_movido):
		return
	var frente: Vector3 = -global_transform.basis.z
	frente.y = 0.0
	if frente.length_squared() < 0.0001:
		frente = Vector3(0.0, 0.0, -1.0)
	frente = frente.normalized()
	var posicao: Vector3 = global_position + frente * DISTANCIA_POSICIONAMENTO_MOVEL
	posicao.y = 0.0
	posicao.x = snappedf(posicao.x, PASSO_GRADE_MOVEL)
	posicao.z = snappedf(posicao.z, PASSO_GRADE_MOVEL)
	var extensao: Vector2 = _obter_extensao_movel(movel_sendo_movido)
	var min_x: float = -LIMITE_PAREDE_INTERNA + extensao.x
	var max_x: float = LIMITE_PAREDE_INTERNA - extensao.x
	var min_z: float = -LIMITE_PAREDE_INTERNA + extensao.y
	var max_z: float = LIMITE_PAREDE_INTERNA - extensao.y
	var min_x_grade: float = ceilf(min_x / PASSO_GRADE_MOVEL) * PASSO_GRADE_MOVEL
	var max_x_grade: float = floorf(max_x / PASSO_GRADE_MOVEL) * PASSO_GRADE_MOVEL
	var min_z_grade: float = ceilf(min_z / PASSO_GRADE_MOVEL) * PASSO_GRADE_MOVEL
	var max_z_grade: float = floorf(max_z / PASSO_GRADE_MOVEL) * PASSO_GRADE_MOVEL
	if min_x_grade > max_x_grade:
		min_x_grade = clampf(0.0, min_x, max_x)
		max_x_grade = min_x_grade
	if min_z_grade > max_z_grade:
		min_z_grade = clampf(0.0, min_z, max_z)
		max_z_grade = min_z_grade
	posicao.x = clampf(posicao.x, min_x_grade, max_x_grade)
	posicao.z = clampf(posicao.z, min_z_grade, max_z_grade)
	movel_sendo_movido.global_position = posicao


func _aplicar_transparencia_movel(no: Node3D, ativo: bool) -> void:
	if no == null:
		return
	if no is GeometryInstance3D:
		var geometria: GeometryInstance3D = no as GeometryInstance3D
		geometria.transparency = 0.35 if ativo else 0.0
	for filho in no.get_children():
		if filho is Node3D:
			var filho_3d: Node3D = filho as Node3D
			_aplicar_transparencia_movel(filho_3d, ativo)


func _atualizar_prompt() -> void:
	if bloqueado:
		return
	if movel_sendo_movido != null and not is_instance_valid(movel_sendo_movido):
		movel_sendo_movido = null
	if movel_sendo_movido != null:
		_definir_prompt("[R] Girar  |  [E/Clique/M] Confirmar")
		return
	if caixa_na_mao != null and not is_instance_valid(caixa_na_mao):
		caixa_na_mao = null

	var alvo = _alvo_na_mira()
	var texto: String = ""
	var info_nivel: Dictionary = _extrair_info_nivel(alvo)

	var no_caixa: bool = alvo != null and alvo.is_in_group("caixa") and alvo.has_method("cobrar")
	var no_computador: bool = alvo != null and alvo.is_in_group("computador") and alvo.has_method("abrir_sistema")
	var cobranca_disponivel: bool = false
	if no_caixa:
		if alvo.has_method("pode_cobrar"):
			cobranca_disponivel = bool(alvo.pode_cobrar())
		else:
			cobranca_disponivel = true

	if cobranca_disponivel:
		texto = "[E] Cobrar Cliente"
	elif no_computador:
		texto = "[E] Usar Computador"
	elif not info_nivel.is_empty():
		texto = _montar_prompt_nivel(info_nivel)
	elif caixa_na_mao == null:
		if alvo != null and alvo.is_in_group("interagivel") and alvo.has_method("pegar"):
			texto = "[E] Pegar Caixa"
	else:
		if _eh_movel_estoque(alvo):
			var eh_geladeira: bool = alvo.is_in_group("geladeira")
			var aceita: bool = true
			if alvo.has_method("aceita_produto"):
				aceita = bool(alvo.aceita_produto(caixa_na_mao.produto_nome))
			if aceita:
				texto = "[E] Abastecer Geladeira" if eh_geladeira else "[E] Abastecer Prateleira"
			else:
				texto = "Produto incompatível"
		else:
			texto = "[G] Soltar Caixa"

	if caixa_na_mao == null:
		var movel_movivel: Node3D = _obter_movel_movivel(alvo)
		if movel_movivel != null and texto != "[E] Abastecer | [C] Limpar Etiqueta":
			if texto.is_empty():
				texto = "[M] Mover Móvel"
			else:
				texto += "  |  [M] Mover Móvel"

	_definir_prompt(texto)


func _definir_prompt(texto: String) -> void:
	if texto != _prompt_atual:
		_prompt_atual = texto
		prompt_atualizado.emit(texto)


func _montar_prompt_nivel(info_nivel: Dictionary) -> String:
	var movel: Variant = info_nivel.get("movel", null)
	var indice: int = int(info_nivel.get("indice", -1))
	if movel == null or not is_instance_valid(movel) or indice < 0:
		return ""
	var numero_nivel: int = indice + 1
	var produto_nivel: String = ""
	var qtd_nivel: int = 0
	var capacidade_nivel: int = 10
	if movel.has_method("obter_produto_no_nivel"):
		produto_nivel = str(movel.obter_produto_no_nivel(indice))
	if movel.has_method("obter_quantidade_no_nivel"):
		qtd_nivel = int(movel.obter_quantidade_no_nivel(indice))
	if movel.has_method("obter_capacidade_por_nivel"):
		capacidade_nivel = int(movel.obter_capacidade_por_nivel())
	var nivel_vazio: bool = produto_nivel.is_empty() or qtd_nivel <= 0

	if qtd_nivel <= 0 and not produto_nivel.is_empty():
		return "[E] Abastecer | [C] Limpar Etiqueta"

	if caixa_na_mao == null:
		if nivel_vazio:
			return "Nível %d (Vazio)" % numero_nivel
		return "Nível %d: %s (%d/%d)" % [numero_nivel, produto_nivel, qtd_nivel, capacidade_nivel]

	var nome_caixa: String = str(caixa_na_mao.produto_nome)
	var categoria_caixa: String = _obter_categoria_caixa()
	var pode: bool = false
	if movel.has_method("pode_adicionar_no_nivel"):
		pode = bool(movel.pode_adicionar_no_nivel(indice, nome_caixa, categoria_caixa))
	elif movel.has_method("aceita_produto"):
		pode = bool(movel.aceita_produto(nome_caixa))
	if pode:
		if nivel_vazio:
			return "[E] Colocar %s no Nível %d (Vazio)" % [nome_caixa, numero_nivel]
		return "[E] Abastecer Nível %d (%s - %d/%d)" % [
			numero_nivel,
			produto_nivel,
			qtd_nivel,
			capacidade_nivel,
		]
	if qtd_nivel >= capacidade_nivel:
		return "Nível %d cheio" % numero_nivel
	if not nivel_vazio and produto_nivel != nome_caixa:
		return "Nível %d ocupado com %s" % [numero_nivel, produto_nivel]
	return "Produto incompatível com o Nível %d" % numero_nivel


func _eh_movel_estoque(alvo: Variant) -> bool:
	if alvo == null:
		return false
	var objeto: Object = alvo as Object
	if objeto == null:
		return false
	return objeto.is_in_group("prateleira") or objeto.is_in_group("geladeira")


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
