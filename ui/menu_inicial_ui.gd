extends CanvasLayer
## Menu Inicial (tela de título) e Menu de Pausa (ESC).
## Interface leve: apenas ColorRect, PanelContainer, labels e botões com
## StyleBoxFlat (sem sombras, animações ou texturas), adequada a notebooks fracos.

const GameManagerScript = preload("res://scripts/game_manager.gd")
const GerenciadorAudioScript = preload("res://audio/gerenciador_audio.gd")

## Metadado no root da árvore para reabrir a cena já dentro do jogo (Novo Jogo).
const META_PULAR_MENU: String = "megastore_pular_menu_inicial"
const CAMINHO_SAVE: String = GameManagerScript.CAMINHO_SAVE

const TEXTO_BOTAO_AUDIO_LIGADO: String = "Áudio: Ligado"
const TEXTO_BOTAO_AUDIO_MUDO: String = "Áudio: Mudo"
const TEXTO_TITULO: String = "MEGASTORE SIMULATOR"
const TEXTO_SUBTITULO: String = "Gerencie, expanda e lucre"

# Paleta visual (chapada, sem gradientes pesados).
const COR_OVERLAY: Color = Color(0.02, 0.04, 0.08, 0.62)
const COR_PAINEL: Color = Color(0.07, 0.10, 0.16, 0.95)
const COR_BORDA: Color = Color(1.0, 0.82, 0.35)
const COR_TITULO: Color = Color(1.0, 0.86, 0.38)
const COR_SUBTITULO: Color = Color(0.78, 0.86, 0.97)
const COR_TEXTO: Color = Color(0.94, 0.96, 1.0)
const COR_TEXTO_SUAVE: Color = Color(0.65, 0.74, 0.88)
const COR_AVISO_SALVO: Color = Color(0.50, 0.95, 0.60)
const COR_BOTAO_VERDE: Color = Color(0.15, 0.55, 0.32)
const COR_BOTAO_AZUL: Color = Color(0.15, 0.39, 0.74)
const COR_BOTAO_NEUTRO: Color = Color(0.16, 0.24, 0.38)
const COR_BOTAO_VERMELHO: Color = Color(0.62, 0.18, 0.18)

## Referências injetadas pelo mundo antes de entrar na árvore.
var jogador: Node = null
var game_manager: GameManagerScript = null
## Quando false, o menu já nasce fechado e o jogo começa direto (após "Novo Jogo").
var abrir_ao_iniciar: bool = true

var _painel_inicial: PanelContainer = null
var _painel_pausa: PanelContainer = null
var _botao_continuar: Button = null
var _botao_audio: Button = null
var _label_aviso_salvo: Label = null
var _menu_inicial_aberto: bool = false
var _pausa_aberta: bool = false
var _tem_save_valido: bool = false
var _tempo_aviso_salvo: float = 0.0


func _ready() -> void:
	# Precisa continuar processando e recebendo entrada com a árvore pausada.
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 40
	_construir_interface()
	if abrir_ao_iniciar:
		mostrar_menu_inicial()
	else:
		_iniciar_partida()


func _process(delta: float) -> void:
	if _tempo_aviso_salvo > 0.0:
		_tempo_aviso_salvo -= delta
		if _tempo_aviso_salvo <= 0.0:
			_tempo_aviso_salvo = 0.0
			if _label_aviso_salvo != null:
				_label_aviso_salvo.visible = false


# ---------------------------------------------------------------------------
# Construção da interface
# ---------------------------------------------------------------------------

func _construir_interface() -> void:
	visible = false

	var raiz: Control = Control.new()
	raiz.name = "Overlay"
	raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(raiz)
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var fundo: ColorRect = ColorRect.new()
	fundo.name = "FundoEscuro"
	fundo.color = COR_OVERLAY
	fundo.mouse_filter = Control.MOUSE_FILTER_STOP
	raiz.add_child(fundo)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centro: CenterContainer = CenterContainer.new()
	centro.name = "Centro"
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_painel_inicial = _criar_painel_inicial()
	_painel_inicial.visible = false
	centro.add_child(_painel_inicial)

	_painel_pausa = _criar_painel_pausa()
	_painel_pausa.visible = false
	centro.add_child(_painel_pausa)


func _criar_painel_inicial() -> PanelContainer:
	var painel: PanelContainer = PanelContainer.new()
	painel.name = "PainelInicial"
	painel.add_theme_stylebox_override("panel", _criar_estilo(COR_PAINEL, COR_BORDA, 14, 2, 34, 28))

	var coluna: VBoxContainer = VBoxContainer.new()
	coluna.name = "ConteudoInicial"
	coluna.custom_minimum_size = Vector2(520.0, 0.0)
	coluna.add_theme_constant_override("separation", 12)
	painel.add_child(coluna)

	var titulo: Label = _criar_rotulo(TEXTO_TITULO, 42, COR_TITULO)
	titulo.name = "TituloJogo"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	titulo.add_theme_constant_override("outline_size", 4)
	coluna.add_child(titulo)

	var subtitulo: Label = _criar_rotulo(TEXTO_SUBTITULO, 20, COR_SUBTITULO)
	subtitulo.name = "SubtituloJogo"
	subtitulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(subtitulo)

	coluna.add_child(HSeparator.new())

	_botao_continuar = _criar_botao_menu("Continuar Jogo", COR_BOTAO_VERDE, 20)
	_botao_continuar.name = "BotaoContinuar"
	_botao_continuar.pressed.connect(_ao_pressionar_continuar)
	coluna.add_child(_botao_continuar)

	var botao_novo: Button = _criar_botao_menu("Novo Jogo", COR_BOTAO_AZUL, 20)
	botao_novo.name = "BotaoNovoJogo"
	botao_novo.pressed.connect(_ao_pressionar_novo_jogo)
	coluna.add_child(botao_novo)

	_botao_audio = _criar_botao_menu(TEXTO_BOTAO_AUDIO_LIGADO, COR_BOTAO_NEUTRO, 18)
	_botao_audio.name = "BotaoAudio"
	_botao_audio.pressed.connect(_ao_pressionar_audio)
	coluna.add_child(_botao_audio)

	var botao_sair: Button = _criar_botao_menu("Sair do Jogo", COR_BOTAO_VERMELHO, 18)
	botao_sair.name = "BotaoSairInicial"
	botao_sair.pressed.connect(_ao_pressionar_sair)
	coluna.add_child(botao_sair)

	return painel


func _criar_painel_pausa() -> PanelContainer:
	var painel: PanelContainer = PanelContainer.new()
	painel.name = "PainelPausa"
	painel.add_theme_stylebox_override("panel", _criar_estilo(COR_PAINEL, COR_BORDA, 14, 2, 34, 24))

	var coluna: VBoxContainer = VBoxContainer.new()
	coluna.name = "ConteudoPausa"
	coluna.custom_minimum_size = Vector2(460.0, 0.0)
	coluna.add_theme_constant_override("separation", 10)
	painel.add_child(coluna)

	var titulo: Label = _criar_rotulo("JOGO PAUSADO", 32, COR_TITULO)
	titulo.name = "TituloPausa"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(titulo)

	var dica: Label = _criar_rotulo("O relógio e os clientes estão pausados.", 15, COR_TEXTO_SUAVE)
	dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coluna.add_child(dica)

	coluna.add_child(HSeparator.new())

	var botao_retomar: Button = _criar_botao_menu("Retomar Jogo", COR_BOTAO_VERDE, 20)
	botao_retomar.name = "BotaoRetomar"
	botao_retomar.pressed.connect(_ao_pressionar_retomar)
	coluna.add_child(botao_retomar)

	var botao_salvar: Button = _criar_botao_menu("Salvar Progresso", COR_BOTAO_AZUL, 20)
	botao_salvar.name = "BotaoSalvarProgresso"
	botao_salvar.pressed.connect(_ao_pressionar_salvar)
	coluna.add_child(botao_salvar)

	_label_aviso_salvo = _criar_rotulo("Jogo Salvo!", 18, COR_AVISO_SALVO)
	_label_aviso_salvo.name = "AvisoJogoSalvo"
	_label_aviso_salvo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_aviso_salvo.visible = false
	coluna.add_child(_label_aviso_salvo)

	var botao_menu: Button = _criar_botao_menu("Voltar ao Menu Inicial", COR_BOTAO_NEUTRO, 18)
	botao_menu.name = "BotaoVoltarMenu"
	botao_menu.pressed.connect(_ao_pressionar_voltar_menu)
	coluna.add_child(botao_menu)

	var botao_sair: Button = _criar_botao_menu("Sair do Jogo", COR_BOTAO_VERMELHO, 18)
	botao_sair.name = "BotaoSairPausa"
	botao_sair.pressed.connect(_ao_pressionar_sair)
	coluna.add_child(botao_sair)

	return painel


func _criar_estilo(cor_fundo: Color, cor_borda: Color, raio: int, largura_borda: int, margem_h: int, margem_v: int) -> StyleBoxFlat:
	var estilo: StyleBoxFlat = StyleBoxFlat.new()
	estilo.bg_color = cor_fundo
	estilo.border_color = cor_borda
	estilo.set_border_width_all(largura_borda)
	estilo.set_corner_radius_all(raio)
	estilo.content_margin_left = float(margem_h)
	estilo.content_margin_right = float(margem_h)
	estilo.content_margin_top = float(margem_v)
	estilo.content_margin_bottom = float(margem_v)
	estilo.shadow_size = 0
	estilo.anti_aliasing = true
	return estilo


func _criar_rotulo(texto: String, tamanho_fonte: int, cor: Color) -> Label:
	var label: Label = Label.new()
	label.text = texto
	label.add_theme_font_size_override("font_size", tamanho_fonte)
	label.add_theme_color_override("font_color", cor)
	return label


func _criar_botao_menu(texto: String, cor_fundo: Color, tamanho_fonte: int) -> Button:
	var botao: Button = Button.new()
	botao.text = texto
	botao.custom_minimum_size = Vector2(420.0, 48.0)
	botao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	botao.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_estilizar_botao(botao, cor_fundo, Color.WHITE, tamanho_fonte)
	return botao


func _estilizar_botao(botao: Button, cor_fundo: Color, cor_texto: Color, tamanho_fonte: int) -> void:
	botao.add_theme_font_size_override("font_size", tamanho_fonte)
	botao.add_theme_color_override("font_color", cor_texto)
	botao.add_theme_color_override("font_hover_color", cor_texto)
	botao.add_theme_color_override("font_pressed_color", cor_texto)
	botao.add_theme_color_override("font_focus_color", cor_texto)
	botao.add_theme_color_override("font_disabled_color", Color(0.60, 0.66, 0.75))
	var normal: StyleBoxFlat = _criar_estilo(cor_fundo, cor_fundo.lightened(0.22), 8, 1, 12, 6)
	var hover: StyleBoxFlat = _criar_estilo(cor_fundo.lightened(0.12), cor_fundo.lightened(0.36), 8, 1, 12, 6)
	var pressed: StyleBoxFlat = _criar_estilo(cor_fundo.darkened(0.16), cor_fundo.lightened(0.10), 8, 1, 12, 6)
	var disabled: StyleBoxFlat = _criar_estilo(Color(cor_fundo.r * 0.42, cor_fundo.g * 0.45, cor_fundo.b * 0.50, 0.90), Color(0.24, 0.29, 0.38), 8, 1, 12, 6)
	botao.add_theme_stylebox_override("normal", normal)
	botao.add_theme_stylebox_override("hover", hover)
	botao.add_theme_stylebox_override("pressed", pressed)
	botao.add_theme_stylebox_override("disabled", disabled)
	botao.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


# ---------------------------------------------------------------------------
# Fluxo do Menu Inicial
# ---------------------------------------------------------------------------

## Exibe a tela de título, bloqueia o jogador e pausa o relógio/clientes.
func mostrar_menu_inicial() -> void:
	_menu_inicial_aberto = true
	_pausa_aberta = false
	_tempo_aviso_salvo = 0.0
	if _label_aviso_salvo != null:
		_label_aviso_salvo.visible = false
	if _painel_inicial != null:
		_painel_inicial.visible = true
	if _painel_pausa != null:
		_painel_pausa.visible = false
	visible = true
	_atualizar_info_save()
	_atualizar_botao_audio()
	_aplicar_pausa_do_jogo(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _botao_continuar != null and not _botao_continuar.disabled:
		_botao_continuar.grab_focus()


## Fecha o menu e devolve o controle ao jogador com o mouse capturado.
func _iniciar_partida() -> void:
	_menu_inicial_aberto = false
	_pausa_aberta = false
	_tempo_aviso_salvo = 0.0
	if _label_aviso_salvo != null:
		_label_aviso_salvo.visible = false
	if _painel_pausa != null:
		_painel_pausa.visible = false
	visible = false
	_aplicar_pausa_do_jogo(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _ao_pressionar_continuar() -> void:
	if not _tem_save_valido:
		return
	_tocar_clique_ui()
	_iniciar_partida()


func _ao_pressionar_novo_jogo() -> void:
	_tocar_clique_ui()
	var gm: GameManagerScript = _obter_game_manager()
	if gm != null:
		gm.reiniciar_save()
	if not is_inside_tree():
		return
	# Recarrega a cena para reconstruir a loja no estado inicial padrão.
	# O metadado faz o menu nascer fechado na cena recarregada.
	var arvore: SceneTree = get_tree()
	arvore.root.set_meta(META_PULAR_MENU, true)
	_menu_inicial_aberto = false
	visible = false
	arvore.paused = false
	var resultado: Error = arvore.reload_current_scene()
	if resultado != OK:
		arvore.root.remove_meta(META_PULAR_MENU)
		mostrar_menu_inicial()


func _ao_pressionar_audio() -> void:
	var audio: GerenciadorAudioScript = _obter_gerenciador_audio()
	if audio == null:
		return
	audio.alternar_mute()
	_atualizar_botao_audio()
	audio.tocar_clique_ui()


func _ao_pressionar_sair() -> void:
	_tocar_clique_ui()
	if is_inside_tree():
		get_tree().quit()


# ---------------------------------------------------------------------------
# Fluxo do Menu de Pausa
# ---------------------------------------------------------------------------

## Abre o menu de pausa (chamado pela tecla ESC do jogador).
func abrir_menu_pausa() -> void:
	if _pausa_aberta or _menu_inicial_aberto:
		return
	_pausa_aberta = true
	_tempo_aviso_salvo = 0.0
	if _label_aviso_salvo != null:
		_label_aviso_salvo.visible = false
	if _painel_inicial != null:
		_painel_inicial.visible = false
	if _painel_pausa != null:
		_painel_pausa.visible = true
	visible = true
	_aplicar_pausa_do_jogo(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Fecha o menu de pausa e retoma relógio, clientes e controle do jogador.
func retomar_jogo() -> void:
	if not _pausa_aberta:
		return
	_pausa_aberta = false
	_tempo_aviso_salvo = 0.0
	if _label_aviso_salvo != null:
		_label_aviso_salvo.visible = false
	if _painel_pausa != null:
		_painel_pausa.visible = false
	visible = false
	_aplicar_pausa_do_jogo(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _ao_pressionar_retomar() -> void:
	_tocar_clique_ui()
	retomar_jogo()


func _ao_pressionar_salvar() -> void:
	_tocar_clique_ui()
	var gm: GameManagerScript = _obter_game_manager()
	var salvou: bool = false
	if gm != null:
		salvou = gm.salvar_jogo()
	if _label_aviso_salvo != null:
		_label_aviso_salvo.text = "Jogo Salvo!" if salvou else "Falha ao salvar!"
		_label_aviso_salvo.add_theme_color_override("font_color", COR_AVISO_SALVO if salvou else Color(1.0, 0.45, 0.40))
		_label_aviso_salvo.visible = true
	_tempo_aviso_salvo = 2.5 if salvou else 3.0
	_atualizar_info_save()


func _ao_pressionar_voltar_menu() -> void:
	_tocar_clique_ui()
	if not is_inside_tree():
		return
	_pausa_aberta = false
	visible = false
	var arvore: SceneTree = get_tree()
	arvore.paused = false
	# Sem o metadado, a cena recarregada exibe o Menu Inicial novamente.
	arvore.reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:
	if not _pausa_aberta:
		return
	if not (event is InputEventKey):
		return
	var tecla_evento: InputEventKey = event as InputEventKey
	if not tecla_evento.pressed or tecla_evento.echo:
		return
	var tecla: int = tecla_evento.keycode
	if tecla == 0:
		tecla = tecla_evento.physical_keycode
	if tecla == KEY_ESCAPE or event.is_action_pressed("ui_cancel"):
		retomar_jogo()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# Estado / utilidades
# ---------------------------------------------------------------------------

func _aplicar_pausa_do_jogo(pausado: bool) -> void:
	if is_inside_tree():
		get_tree().paused = pausado
	_definir_jogador_bloqueado(pausado)


func _definir_jogador_bloqueado(bloqueado: bool) -> void:
	var no_jogador: Node = _obter_jogador()
	if no_jogador != null and is_instance_valid(no_jogador) and no_jogador.has_method("definir_bloqueado"):
		no_jogador.call("definir_bloqueado", bloqueado)


func _obter_jogador() -> Node:
	if jogador != null and is_instance_valid(jogador):
		return jogador
	if is_inside_tree():
		var cena: Node = get_tree().current_scene
		if cena != null:
			jogador = cena.get_node_or_null("Jogador")
	return jogador


func _obter_game_manager() -> GameManagerScript:
	if game_manager != null and is_instance_valid(game_manager):
		return game_manager
	if is_inside_tree():
		var no: Node = get_tree().get_first_node_in_group("game_manager")
		if no != null:
			game_manager = no as GameManagerScript
	return game_manager


func _obter_gerenciador_audio() -> GerenciadorAudioScript:
	if not is_inside_tree():
		return null
	var no: Node = get_tree().get_first_node_in_group("gerenciador_audio")
	if no == null:
		return null
	return no as GerenciadorAudioScript


func _tocar_clique_ui() -> void:
	var audio: GerenciadorAudioScript = _obter_gerenciador_audio()
	if audio != null:
		audio.tocar_clique_ui()


func _atualizar_botao_audio() -> void:
	if _botao_audio == null:
		return
	var audio: GerenciadorAudioScript = _obter_gerenciador_audio()
	var mudo: bool = audio != null and audio.esta_mutado()
	_botao_audio.text = TEXTO_BOTAO_AUDIO_MUDO if mudo else TEXTO_BOTAO_AUDIO_LIGADO


func _atualizar_info_save() -> void:
	var info: Dictionary = _ler_info_save()
	_tem_save_valido = not info.is_empty()
	if _botao_continuar == null:
		return
	_botao_continuar.disabled = not _tem_save_valido
	if _tem_save_valido:
		var dia: int = int(info.get("dia", 1))
		var dinheiro: float = float(info.get("dinheiro", GameManagerScript.DINHEIRO_INICIAL))
		_botao_continuar.text = "Continuar Jogo (Dia %d — R$ %.2f)" % [dia, dinheiro]
		_botao_continuar.tooltip_text = "Continuar a partir do progresso salvo"
	else:
		_botao_continuar.text = "Continuar Jogo (Sem save)"
		_botao_continuar.tooltip_text = "Nenhum save válido encontrado"


## Lê user://savegame.json e devolve {dia, dinheiro}; vazio se não houver save válido.
func _ler_info_save() -> Dictionary:
	if not FileAccess.file_exists(CAMINHO_SAVE):
		return {}
	var arquivo: FileAccess = FileAccess.open(CAMINHO_SAVE, FileAccess.READ)
	if arquivo == null:
		return {}
	var conteudo: String = arquivo.get_as_text()
	arquivo.close()
	var resultado: Variant = JSON.parse_string(conteudo)
	if typeof(resultado) != TYPE_DICTIONARY:
		return {}
	var dados: Dictionary = resultado as Dictionary
	if dados.has("dia_atual") and not _eh_numero(dados["dia_atual"]):
		return {}
	if dados.has("dinheiro") and not _eh_numero(dados["dinheiro"]):
		return {}
	var dia: int = maxi(int(dados.get("dia_atual", 1)), 1)
	var dinheiro: float = float(dados.get("dinheiro", GameManagerScript.DINHEIRO_INICIAL))
	return {"dia": dia, "dinheiro": dinheiro}


func _eh_numero(valor: Variant) -> bool:
	var tipo: int = typeof(valor)
	return tipo == TYPE_INT or tipo == TYPE_FLOAT
