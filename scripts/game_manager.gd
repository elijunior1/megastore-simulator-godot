extends Node
## Economia, ciclo de dias (relógio da loja), resumo de lucro e salvamento local.

signal dinheiro_alterado(novo_valor: float)
signal tempo_atualizado(texto: String, fechado: bool)
signal expediente_finalizado
signal resumo_dia_exibido(dados: Dictionary)
signal dia_iniciado(dia: int)
signal bloqueio_solicitado(bloqueado: bool)

const CatalogoProdutos = preload("res://data/catalogo_produtos.gd")

const HORA_INICIO: float = 8.0
const HORA_FECHAMENTO: float = 22.0
## 0.03 hora do jogo por segundo real: 14 horas de expediente duram ~467 segundos (~7min47s).
const HORAS_POR_SEGUNDO: float = 0.03
const TEMPO_AVISO: float = 4.0
const TEXTO_PREPARACAO: String = "08:00 (Preparação) — Abasteça uma prateleira para abrir a loja!"
const CAMINHO_SAVE: String = "user://savegame.json"
const INTERVALO_AUTOSAVE: float = 5.0
const DINHEIRO_INICIAL: float = 400.0
const MAX_PRATELEIRAS_TOTAL: int = 8
const MAX_GELADEIRAS_TOTAL: int = 3
const CUSTO_FIXO_BASE_DIA1: float = 20.0
const CUSTO_FIXO_BASE_DIA2: float = 30.0
const CUSTO_FIXO_BASE: float = 40.0
const CUSTO_FIXO_OPERADOR: float = 60.0
const CUSTO_FIXO_REPOSITOR: float = 50.0
const PRODUTO_ARROZ_ANTIGO: String = CatalogoProdutos.PRODUTO_ARROZ_ANTIGO
const PRODUTO_ARROZ_NOVO: String = CatalogoProdutos.PRODUTO_ARROZ_NOVO

var dinheiro: float = DINHEIRO_INICIAL

# Relógio / ciclo do dia.
var dia_atual: int = 1
var hora_atual: float = 8.0
var expediente_aberto: bool = true
var expediente_encerrado: bool = false
## A loja só abre (e o relógio/expediente começam) após o primeiro produto abastecido.
var loja_aberta: bool = false

# Estatísticas do dia atual.
var receita_dia: float = 0.0
var gastos_dia: float = 0.0
var clientes_atendidos_dia: int = 0
var custo_fixo_dia: float = CUSTO_FIXO_BASE_DIA1
var operador_contratado: bool = false
var repositor_contratado: bool = false

# Dados carregados do save para o mundo reconstruir móveis e preços.
var save_carregado: bool = false
var precos_salvos: Dictionary = {}
var prateleiras_compradas_salvas: int = 0
var estoques_salvos: Array = []
var geladeiras_compradas_salvas: int = 0
var estoques_geladeiras_salvos: Array = []
var fila_proximo_dia_salva: Array = []
# Layout personalizado dos móveis: posição (x, y, z) e rotação em Y.
var layout_prateleiras_salvo: Array = []
var layout_geladeiras_salvo: Array = []
var caixa_registradora_salvo: Dictionary = {}
var tem_layout_moveis_salvo: bool = false

var _resumo_aberto: bool = false
var _fim_do_dia_processado: bool = false
var _tempo_autosave: float = 0.0
var _ultimo_tempo_emitido: String = ""

var _canvas_resumo: CanvasLayer = null
var _label_resumo: Label = null
var _canvas_aviso: CanvasLayer = null
var _label_aviso: Label = null
var _tempo_aviso: float = 0.0


func _ready() -> void:
	add_to_group("game_manager")
	_montar_interface_resumo()
	_montar_interface_aviso()
	if FileAccess.file_exists(CAMINHO_SAVE):
		carregar_jogo()
	_emitir_tempo(true)


func _process(delta: float) -> void:
	if _tempo_aviso > 0.0:
		_tempo_aviso -= delta
		if _tempo_aviso <= 0.0:
			_tempo_aviso = 0.0
			if _canvas_aviso != null:
				_canvas_aviso.visible = false

	if _resumo_aberto:
		return

	if expediente_aberto and loja_aberta:
		hora_atual = minf(hora_atual + delta * HORAS_POR_SEGUNDO, HORA_FECHAMENTO)
		if hora_atual >= HORA_FECHAMENTO:
			hora_atual = HORA_FECHAMENTO
			expediente_aberto = false
			expediente_encerrado = true
			_fim_do_dia_processado = false
			_emitir_tempo(true)
			expediente_finalizado.emit()
		else:
			_emitir_tempo(false)

	_tempo_autosave += delta
	if _tempo_autosave >= INTERVALO_AUTOSAVE:
		_tempo_autosave = 0.0
		salvar_jogo()


func adicionar_dinheiro(valor: float) -> void:
	dinheiro += valor
	if valor > 0.0:
		receita_dia += valor
	elif valor < 0.0:
		gastos_dia += -valor
	dinheiro_alterado.emit(dinheiro)


func registrar_cliente_atendido() -> void:
	clientes_atendidos_dia += 1


## Atualiza o status do operador de caixa e o custo fixo diário correspondente.
func definir_operador_contratado(contratado: bool) -> void:
	operador_contratado = contratado
	_recalcular_custo_fixo()


## Atualiza o status do repositor e o custo fixo diário correspondente.
func definir_repositor_contratado(contratado: bool) -> void:
	repositor_contratado = contratado
	_recalcular_custo_fixo()


func _obter_custo_fixo_base(dia: int) -> float:
	if dia <= 1:
		return CUSTO_FIXO_BASE_DIA1
	if dia == 2:
		return CUSTO_FIXO_BASE_DIA2
	return CUSTO_FIXO_BASE


func _recalcular_custo_fixo() -> void:
	custo_fixo_dia = _obter_custo_fixo_base(dia_atual)
	if operador_contratado:
		custo_fixo_dia += CUSTO_FIXO_OPERADOR
	if repositor_contratado:
		custo_fixo_dia += CUSTO_FIXO_REPOSITOR


func obter_hora_formatada() -> String:
	var horas: int = int(floor(hora_atual))
	var minutos: int = clampi(int(floor((hora_atual - float(horas)) * 60.0)), 0, 59)
	return "%02d:%02d" % [horas, minutos]


func obter_texto_tempo() -> String:
	if not loja_aberta:
		return TEXTO_PREPARACAO
	var texto: String = "Dia %d | Hora %s" % [dia_atual, obter_hora_formatada()]
	if not expediente_aberto:
		texto += " (Fechado)"
	return texto


## Abre a loja ao abastecer o primeiro produto; o relógio então começa a correr.
func abrir_loja() -> void:
	if loja_aberta:
		return
	loja_aberta = true
	_mostrar_aviso("Loja Aberta! Bom trabalho!")
	_emitir_tempo(true)


func solicitar_fechamento_dia() -> void:
	if not expediente_encerrado:
		_mostrar_aviso("A loja ainda está aberta. O expediente encerra às 22:00.")
		return
	if _resumo_aberto:
		return
	if not _nao_ha_clientes_na_loja():
		_mostrar_aviso("Atenda os clientes restantes antes de encerrar o dia!")
		return
	_encerrar_dia()


func iniciar_proximo_dia() -> void:
	if not _resumo_aberto:
		return

	_resumo_aberto = false
	if _canvas_resumo != null:
		_canvas_resumo.visible = false

	dia_atual += 1
	hora_atual = HORA_INICIO
	receita_dia = 0.0
	gastos_dia = 0.0
	clientes_atendidos_dia = 0
	expediente_aberto = true
	expediente_encerrado = false
	_fim_do_dia_processado = false
	_tempo_autosave = 0.0
	_recalcular_custo_fixo()
	loja_aberta = _ha_estoque_em_moveis()

	if is_inside_tree():
		var caminhao: Node = get_tree().get_first_node_in_group("caminhao_entrega")
		if caminhao != null and caminhao.has_method("liberar_entregas_proximo_dia"):
			caminhao.liberar_entregas_proximo_dia()
			fila_proximo_dia_salva.clear()

	_emitir_tempo(true)
	salvar_jogo()

	bloqueio_solicitado.emit(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	dia_iniciado.emit(dia_atual)


func salvar_jogo() -> bool:
	var precos: Dictionary = {}
	var prateleiras_compradas: int = prateleiras_compradas_salvas
	var geladeiras_compradas: int = geladeiras_compradas_salvas
	if is_inside_tree():
		var computador: Node = get_tree().get_first_node_in_group("computador")
		if computador != null and computador.has_method("obter_precos_para_save"):
			precos = computador.obter_precos_para_save() as Dictionary
		if computador != null and computador.has_method("obter_prateleiras_compradas"):
			prateleiras_compradas = int(computador.obter_prateleiras_compradas())
		if computador != null and computador.has_method("obter_geladeiras_compradas"):
			geladeiras_compradas = int(computador.obter_geladeiras_compradas())
	if precos.is_empty() and not precos_salvos.is_empty():
		precos = precos_salvos.duplicate(true)

	var estoque_prateleiras: Array = []
	var estoque_geladeiras: Array = []
	var layout_prateleiras: Array = []
	var layout_geladeiras: Array = []
	var layout_caixa: Dictionary = {}
	var fila_proximo_dia: Array = []
	var caminhao: Node = null
	if is_inside_tree():
		for prateleira in get_tree().get_nodes_in_group("prateleira"):
			if prateleira.has_method("obter_estado_salvamento"):
				estoque_prateleiras.append(prateleira.obter_estado_salvamento())
			if prateleira is Node3D:
				layout_prateleiras.append(_empacotar_transform_movel(prateleira as Node3D))
		for geladeira in get_tree().get_nodes_in_group("geladeira"):
			if geladeira.has_method("obter_estado_salvamento"):
				estoque_geladeiras.append(geladeira.obter_estado_salvamento())
			if geladeira is Node3D:
				layout_geladeiras.append(_empacotar_transform_movel(geladeira as Node3D))
		var caixa_no: Node = get_tree().get_first_node_in_group("caixa")
		if caixa_no is Node3D:
			layout_caixa = _empacotar_transform_movel(caixa_no as Node3D)
		caminhao = get_tree().get_first_node_in_group("caminhao_entrega")
	if caminhao != null and caminhao.has_method("obter_fila_proximo_dia_para_save"):
		var fila_variant: Variant = caminhao.call("obter_fila_proximo_dia_para_save")
		if typeof(fila_variant) == TYPE_ARRAY:
			fila_proximo_dia = (fila_variant as Array).duplicate(true)
	else:
		fila_proximo_dia = fila_proximo_dia_salva.duplicate(true)
	fila_proximo_dia_salva = fila_proximo_dia.duplicate(true)
	layout_prateleiras_salvo = layout_prateleiras.duplicate(true)
	layout_geladeiras_salvo = layout_geladeiras.duplicate(true)
	caixa_registradora_salvo = layout_caixa.duplicate(true)
	tem_layout_moveis_salvo = true

	var dados: Dictionary = {
		"dinheiro": dinheiro,
		"dia_atual": dia_atual,
		"hora_atual": hora_atual,
		"expediente_encerrado": expediente_encerrado,
		"loja_aberta": loja_aberta,
		"receita_dia": receita_dia,
		"gastos_dia": gastos_dia,
		"clientes_atendidos_dia": clientes_atendidos_dia,
		"precos": precos,
		"prateleiras_compradas": clampi(prateleiras_compradas, 0, MAX_PRATELEIRAS_TOTAL),
		"estoque_prateleiras": estoque_prateleiras,
		"geladeiras_compradas": clampi(geladeiras_compradas, 0, MAX_GELADEIRAS_TOTAL),
		"estoque_geladeiras": estoque_geladeiras,
		"layout_prateleiras": layout_prateleiras,
		"layout_geladeiras": layout_geladeiras,
		"caixa_registradora": layout_caixa,
		"operador_contratado": operador_contratado,
		"repositor_contratado": repositor_contratado,
		"fila_proximo_dia": fila_proximo_dia,
	}

	var arquivo: FileAccess = FileAccess.open(CAMINHO_SAVE, FileAccess.WRITE)
	if arquivo == null:
		push_warning("Não foi possível gravar o save em %s." % CAMINHO_SAVE)
		return false
	arquivo.store_string(JSON.stringify(dados, "\t"))
	arquivo.close()
	return true


func _empacotar_transform_movel(movel: Node3D) -> Dictionary:
	return {
		"x": movel.position.x,
		"y": movel.position.y,
		"z": movel.position.z,
		"rotation_y": movel.rotation.y,
	}


func _interpretar_transform_movel(item_variant: Variant) -> Dictionary:
	if typeof(item_variant) != TYPE_DICTIONARY:
		return {}
	var item: Dictionary = item_variant as Dictionary
	if not item.has("x") or not item.has("y") or not item.has("z"):
		return {}
	return {
		"x": float(item.get("x", 0.0)),
		"y": float(item.get("y", 0.0)),
		"z": float(item.get("z", 0.0)),
		"rotation_y": float(item.get("rotation_y", 0.0)),
	}


func carregar_jogo() -> bool:
	if not FileAccess.file_exists(CAMINHO_SAVE):
		return false

	var arquivo: FileAccess = FileAccess.open(CAMINHO_SAVE, FileAccess.READ)
	if arquivo == null:
		return false
	var conteudo: String = arquivo.get_as_text()
	arquivo.close()

	var resultado: Variant = JSON.parse_string(conteudo)
	if typeof(resultado) != TYPE_DICTIONARY:
		return false
	var dados: Dictionary = resultado as Dictionary

	dinheiro = float(dados.get("dinheiro", DINHEIRO_INICIAL))
	dia_atual = maxi(int(dados.get("dia_atual", 1)), 1)
	hora_atual = clampf(float(dados.get("hora_atual", HORA_INICIO)), HORA_INICIO, HORA_FECHAMENTO)
	expediente_encerrado = bool(dados.get("expediente_encerrado", false)) or hora_atual >= HORA_FECHAMENTO
	if hora_atual >= HORA_FECHAMENTO:
		hora_atual = HORA_FECHAMENTO
	if expediente_encerrado and hora_atual < HORA_FECHAMENTO:
		hora_atual = HORA_FECHAMENTO
	receita_dia = maxf(float(dados.get("receita_dia", 0.0)), 0.0)
	gastos_dia = maxf(float(dados.get("gastos_dia", 0.0)), 0.0)
	clientes_atendidos_dia = maxi(int(dados.get("clientes_atendidos_dia", 0)), 0)

	precos_salvos = {}
	var precos_brutos: Variant = dados.get("precos", {})
	if typeof(precos_brutos) == TYPE_DICTIONARY:
		var dic_precos: Dictionary = precos_brutos as Dictionary
		var tinha_arroz_antigo: bool = false
		for chave in dic_precos.keys():
			var nome_chave: String = str(chave)
			if nome_chave == PRODUTO_ARROZ_ANTIGO:
				tinha_arroz_antigo = true
				continue
			precos_salvos[nome_chave] = float(dic_precos[chave])
		# Save antigo tinha "Arroz 5kg" em outra escala de preço: reinicia no padrão.
		if tinha_arroz_antigo and not precos_salvos.has(PRODUTO_ARROZ_NOVO):
			precos_salvos[PRODUTO_ARROZ_NOVO] = CatalogoProdutos.obter_preco_padrao(PRODUTO_ARROZ_NOVO)

	prateleiras_compradas_salvas = clampi(int(dados.get("prateleiras_compradas", 0)), 0, MAX_PRATELEIRAS_TOTAL)

	estoques_salvos = []
	var estoque_bruto: Variant = dados.get("estoque_prateleiras", [])
	if typeof(estoque_bruto) == TYPE_ARRAY:
		for item in (estoque_bruto as Array):
			if typeof(item) == TYPE_DICTIONARY:
				estoques_salvos.append(_interpretar_item_estoque(item as Dictionary))

	geladeiras_compradas_salvas = clampi(int(dados.get("geladeiras_compradas", 0)), 0, MAX_GELADEIRAS_TOTAL)
	estoques_geladeiras_salvos = []
	var estoque_geladeiras_bruto: Variant = dados.get("estoque_geladeiras", [])
	if typeof(estoque_geladeiras_bruto) == TYPE_ARRAY:
		for item in (estoque_geladeiras_bruto as Array):
			if typeof(item) == TYPE_DICTIONARY:
				estoques_geladeiras_salvos.append(_interpretar_item_estoque(item as Dictionary))

	layout_prateleiras_salvo = []
	var layout_prateleiras_bruto: Variant = dados.get("layout_prateleiras", null)
	if typeof(layout_prateleiras_bruto) == TYPE_ARRAY:
		for item_layout in (layout_prateleiras_bruto as Array):
			var transform_lido: Dictionary = _interpretar_transform_movel(item_layout)
			if not transform_lido.is_empty():
				layout_prateleiras_salvo.append(transform_lido)
	layout_geladeiras_salvo = []
	var layout_geladeiras_bruto: Variant = dados.get("layout_geladeiras", null)
	if typeof(layout_geladeiras_bruto) == TYPE_ARRAY:
		for item_layout_geladeira in (layout_geladeiras_bruto as Array):
			var transform_geladeira: Dictionary = _interpretar_transform_movel(item_layout_geladeira)
			if not transform_geladeira.is_empty():
				layout_geladeiras_salvo.append(transform_geladeira)
	caixa_registradora_salvo = {}
	var caixa_registradora_bruto: Variant = dados.get("caixa_registradora", null)
	if typeof(caixa_registradora_bruto) == TYPE_DICTIONARY:
		caixa_registradora_salvo = _interpretar_transform_movel(caixa_registradora_bruto)
	tem_layout_moveis_salvo = (
		dados.has("layout_prateleiras")
		or dados.has("layout_geladeiras")
		or dados.has("caixa_registradora")
	)

	if dados.has("loja_aberta"):
		loja_aberta = bool(dados.get("loja_aberta", false))
	else:
		# Compatibilidade com saves antigos: se já havia itens ou dia > 1, a loja já operava.
		loja_aberta = dia_atual > 1 or _estoques_salvos_tem_itens()
	if not loja_aberta:
		hora_atual = HORA_INICIO
		expediente_encerrado = false

	operador_contratado = bool(dados.get("operador_contratado", false))
	repositor_contratado = bool(dados.get("repositor_contratado", false))
	_recalcular_custo_fixo()

	fila_proximo_dia_salva = []
	var fila_bruta: Variant = dados.get("fila_proximo_dia", [])
	if typeof(fila_bruta) == TYPE_ARRAY:
		for item_variant in (fila_bruta as Array):
			if typeof(item_variant) != TYPE_DICTIONARY:
				continue
			var item: Dictionary = item_variant as Dictionary
			var produto_nome: String = str(item.get("produto_nome", ""))
			if produto_nome.is_empty():
				continue
			produto_nome = CatalogoProdutos.normalizar_nome(produto_nome)
			var unidades_padrao: int = CatalogoProdutos.obter_unidades(produto_nome)
			fila_proximo_dia_salva.append({
				"produto_nome": produto_nome,
				"categoria": str(item.get("categoria", CatalogoProdutos.obter_categoria(produto_nome))),
				"quantidade_por_caixa": int(item.get("quantidade_por_caixa", unidades_padrao)),
			})

	expediente_aberto = not expediente_encerrado
	_fim_do_dia_processado = false
	_resumo_aberto = false
	_tempo_autosave = 0.0
	_tempo_aviso = 0.0
	if _canvas_aviso != null:
		_canvas_aviso.visible = false
	save_carregado = true
	dinheiro_alterado.emit(dinheiro)
	return true


func _normalizar_nome_produto(nome: String) -> String:
	return CatalogoProdutos.normalizar_nome(nome)


## Mantém tanto o formato novo (array "niveis") quanto o antigo (produto/quantidade/preco).
func _interpretar_item_estoque(dic_item: Dictionary) -> Dictionary:
	var produto_bruto: String = str(dic_item.get("produto", ""))
	var migrou_arroz: bool = produto_bruto == PRODUTO_ARROZ_ANTIGO
	var preco_item: float = float(dic_item.get("preco", 0.0))
	if migrou_arroz:
		preco_item = 0.0
	var entrada: Dictionary = {
		"produto": _normalizar_nome_produto(produto_bruto),
		"quantidade": int(dic_item.get("quantidade", 0)),
		"preco": preco_item,
	}
	var niveis_brutos: Variant = dic_item.get("niveis", null)
	if typeof(niveis_brutos) == TYPE_ARRAY:
		var niveis_lidos: Array = []
		for nivel_bruto in (niveis_brutos as Array):
			if typeof(nivel_bruto) != TYPE_DICTIONARY:
				continue
			var dic_nivel: Dictionary = nivel_bruto as Dictionary
			var produto_nivel_bruto: String = str(dic_nivel.get("produto_aceito", ""))
			var migrou_nivel: bool = produto_nivel_bruto == PRODUTO_ARROZ_ANTIGO
			var preco_nivel: float = float(dic_nivel.get("preco_venda", 0.0))
			if migrou_nivel:
				preco_nivel = 0.0
			niveis_lidos.append({
				"indice": int(dic_nivel.get("indice", 0)),
				"produto_aceito": _normalizar_nome_produto(produto_nivel_bruto),
				"quantidade_atual": int(dic_nivel.get("quantidade_atual", 0)),
				"preco_venda": preco_nivel,
			})
		entrada["niveis"] = niveis_lidos
	return entrada


func reiniciar_save() -> void:
	var diretorio: DirAccess = DirAccess.open("user://")
	if diretorio != null and diretorio.file_exists("savegame.json"):
		diretorio.remove("savegame.json")

	dinheiro = DINHEIRO_INICIAL
	dia_atual = 1
	hora_atual = HORA_INICIO
	loja_aberta = false
	receita_dia = 0.0
	gastos_dia = 0.0
	clientes_atendidos_dia = 0
	operador_contratado = false
	repositor_contratado = false
	custo_fixo_dia = CUSTO_FIXO_BASE_DIA1
	expediente_aberto = true
	expediente_encerrado = false
	_fim_do_dia_processado = false
	_resumo_aberto = false
	save_carregado = false
	precos_salvos = {}
	prateleiras_compradas_salvas = 0
	estoques_salvos = []
	geladeiras_compradas_salvas = 0
	estoques_geladeiras_salvos = []
	fila_proximo_dia_salva = []
	layout_prateleiras_salvo = []
	layout_geladeiras_salvo = []
	caixa_registradora_salvo = {}
	tem_layout_moveis_salvo = false
	_tempo_aviso = 0.0
	if _canvas_aviso != null:
		_canvas_aviso.visible = false
	_ultimo_tempo_emitido = ""


func _ha_estoque_em_moveis() -> bool:
	if not is_inside_tree():
		return false
	for prateleira in get_tree().get_nodes_in_group("prateleira"):
		if prateleira.has_method("tem_estoque") and bool(prateleira.call("tem_estoque")):
			return true
	for geladeira in get_tree().get_nodes_in_group("geladeira"):
		if geladeira.has_method("tem_estoque") and bool(geladeira.call("tem_estoque")):
			return true
	return false


func _estoques_salvos_tem_itens() -> bool:
	for entrada_variant in estoques_salvos:
		if typeof(entrada_variant) != TYPE_DICTIONARY:
			continue
		if _entrada_estoque_tem_itens(entrada_variant as Dictionary):
			return true
	for entrada_geladeira_variant in estoques_geladeiras_salvos:
		if typeof(entrada_geladeira_variant) != TYPE_DICTIONARY:
			continue
		if _entrada_estoque_tem_itens(entrada_geladeira_variant as Dictionary):
			return true
	return false


func _entrada_estoque_tem_itens(entrada: Dictionary) -> bool:
	var niveis_brutos: Variant = entrada.get("niveis", null)
	if typeof(niveis_brutos) == TYPE_ARRAY:
		for nivel_variant in (niveis_brutos as Array):
			if typeof(nivel_variant) != TYPE_DICTIONARY:
				continue
			var nivel: Dictionary = nivel_variant as Dictionary
			if int(nivel.get("quantidade_atual", 0)) > 0 and not str(nivel.get("produto_aceito", "")).is_empty():
				return true
		return false
	return int(entrada.get("quantidade", 0)) > 0 and not str(entrada.get("produto", "")).is_empty()


func _nao_ha_clientes_na_loja() -> bool:
	for cliente in get_tree().get_nodes_in_group("clientes"):
		if is_instance_valid(cliente) and not cliente.is_queued_for_deletion():
			return false
	return true


func _mostrar_aviso(texto: String) -> void:
	if _label_aviso != null:
		_label_aviso.text = texto
	if _canvas_aviso != null:
		_canvas_aviso.visible = true
	_tempo_aviso = TEMPO_AVISO


func _encerrar_dia() -> void:
	if _resumo_aberto:
		return
	_fim_do_dia_processado = true
	_resumo_aberto = true
	if _canvas_aviso != null:
		_canvas_aviso.visible = false
	_tempo_aviso = 0.0

	# Custo fixo do dia (energia/aluguel).
	dinheiro -= custo_fixo_dia
	dinheiro_alterado.emit(dinheiro)

	var lucro_liquido: float = receita_dia - gastos_dia - custo_fixo_dia
	if _label_resumo != null:
		_label_resumo.text = (
			"Dia: %d\n\n"
			+ "Receita: R$ %.2f\n"
			+ "Gastos: R$ %.2f\n"
			+ "Custo Fixo: R$ %.2f\n"
			+ "Lucro Líquido: R$ %.2f\n"
			+ "Clientes Atendidos: %d"
		) % [dia_atual, receita_dia, gastos_dia, custo_fixo_dia, lucro_liquido, clientes_atendidos_dia]
	if _canvas_resumo != null:
		_canvas_resumo.visible = true

	bloqueio_solicitado.emit(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	resumo_dia_exibido.emit({
		"dia": dia_atual,
		"receita": receita_dia,
		"gastos": gastos_dia,
		"custo_fixo": custo_fixo_dia,
		"lucro_liquido": lucro_liquido,
		"clientes_atendidos": clientes_atendidos_dia,
	})


func _emitir_tempo(forcar: bool) -> void:
	var texto: String = obter_texto_tempo()
	if forcar or texto != _ultimo_tempo_emitido:
		_ultimo_tempo_emitido = texto
		tempo_atualizado.emit(texto, not expediente_aberto)


func _montar_interface_aviso() -> void:
	_canvas_aviso = CanvasLayer.new()
	_canvas_aviso.name = "InterfaceAviso"
	_canvas_aviso.layer = 25
	_canvas_aviso.visible = false
	add_child(_canvas_aviso)

	_label_aviso = Label.new()
	_label_aviso.name = "Aviso"
	_label_aviso.text = ""
	_label_aviso.anchor_left = 0.5
	_label_aviso.anchor_right = 0.5
	_label_aviso.offset_left = -380.0
	_label_aviso.offset_right = 380.0
	_label_aviso.offset_top = 86.0
	_label_aviso.offset_bottom = 134.0
	_label_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_aviso.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label_aviso.add_theme_font_size_override("font_size", 22)
	_label_aviso.add_theme_color_override("font_color", Color(1.0, 0.82, 0.25))
	_label_aviso.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_label_aviso.add_theme_constant_override("outline_size", 6)
	_label_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas_aviso.add_child(_label_aviso)


func _montar_interface_resumo() -> void:
	_canvas_resumo = CanvasLayer.new()
	_canvas_resumo.name = "InterfaceResumoDia"
	_canvas_resumo.layer = 20
	_canvas_resumo.visible = false
	add_child(_canvas_resumo)

	var ui: Control = Control.new()
	ui.name = "PainelResumo"
	ui.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas_resumo.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var fundo: ColorRect = ColorRect.new()
	fundo.name = "Fundo"
	fundo.color = Color(0.0, 0.0, 0.0, 0.65)
	fundo.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(fundo)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centro: CenterContainer = CenterContainer.new()
	centro.name = "Centro"
	ui.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var painel: PanelContainer = PanelContainer.new()
	painel.name = "Janela"
	var estilo: StyleBoxFlat = StyleBoxFlat.new()
	estilo.bg_color = Color(0.11, 0.13, 0.17, 0.97)
	estilo.border_color = Color(1.0, 0.82, 0.35)
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(10)
	estilo.set_content_margin_all(26)
	painel.add_theme_stylebox_override("panel", estilo)
	centro.add_child(painel)

	var coluna: VBoxContainer = VBoxContainer.new()
	coluna.name = "Conteudo"
	coluna.custom_minimum_size = Vector2(500.0, 0.0)
	coluna.add_theme_constant_override("separation", 14)
	painel.add_child(coluna)

	var titulo: Label = Label.new()
	titulo.name = "Titulo"
	titulo.text = "Resumo do Dia"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 30)
	titulo.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
	coluna.add_child(titulo)

	coluna.add_child(HSeparator.new())

	_label_resumo = Label.new()
	_label_resumo.name = "Detalhes"
	_label_resumo.text = ""
	_label_resumo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_resumo.add_theme_font_size_override("font_size", 21)
	_label_resumo.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	coluna.add_child(_label_resumo)

	coluna.add_child(HSeparator.new())

	var botao_proximo: Button = Button.new()
	botao_proximo.name = "BotaoProximoDia"
	botao_proximo.text = "Iniciar Próximo Dia"
	botao_proximo.custom_minimum_size = Vector2(280.0, 48.0)
	botao_proximo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	botao_proximo.pressed.connect(iniciar_proximo_dia)
	coluna.add_child(botao_proximo)
