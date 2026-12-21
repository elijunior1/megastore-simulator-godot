extends StaticBody3D
## Computador de gestão: mesa com monitor que abre a interface "Megastore OS"
## (construída em ui/computador_ui.gd) e concentra a lógica de compras,
## carrinho, preços, móveis/equipe e ciclo do dia. Os dados de produtos vêm
## exclusivamente de data/catalogo_produtos.gd.

const CaixaEntregaScript = preload("res://scripts/caixa_entrega.gd")
const PrateleiraScript = preload("res://scripts/prateleira.gd")
const TexturasProcedurais = preload("res://materials/texturas_procedurais.gd")
const CatalogoProdutos = preload("res://data/catalogo_produtos.gd")
const ComputadorUIScript = preload("res://ui/computador_ui.gd")

## Atalhos de compatibilidade para o catálogo oficial.
const CATALOGO: Array[Dictionary] = CatalogoProdutos.CATALOGO
const UNIDADES_POR_CAIXA: int = CatalogoProdutos.UNIDADES_POR_CAIXA
const PASSO_PRECO: float = CatalogoProdutos.PASSO_PRECO
const PRECO_MINIMO: float = CatalogoProdutos.PRECO_MINIMO
const PRECO_MAXIMO: float = CatalogoProdutos.PRECO_MAXIMO
const PRECO_PADRAO_FALLBACK: float = CatalogoProdutos.PRECO_PADRAO_FALLBACK
const IMPACTO_MINIMO: int = CatalogoProdutos.IMPACTO_MINIMO
const IMPACTO_MAXIMO: int = CatalogoProdutos.IMPACTO_MAXIMO
const LIMITE_EXCESSO_MERCADO: float = CatalogoProdutos.LIMITE_EXCESSO_MERCADO
const FAIXA_EXCESSO_PROPORCIONAL: float = CatalogoProdutos.FAIXA_EXCESSO_PROPORCIONAL
const PRODUTO_ARROZ_ANTIGO: String = CatalogoProdutos.PRODUTO_ARROZ_ANTIGO
const PRODUTO_ARROZ_NOVO: String = CatalogoProdutos.PRODUTO_ARROZ_NOVO

const SLOTS_ENTREGA = 16
const COLUNAS_ENTREGA = 4
const ESPACO_ENTREGA = 0.55
const QTD_MINIMA_CAIXAS = 1
const QTD_MAXIMA_CAIXAS = 10
const CUSTO_PRATELEIRA = 80.0
const MAX_PRATELEIRAS = 8
const CUSTO_GELADEIRA = 150.0
const MAX_GELADEIRAS = 3
const CUSTO_OPERADOR: float = 600.0
const CUSTO_FIXO_OPERADOR: float = 60.0
const DIA_MINIMO_OPERADOR: int = 3
const CUSTO_REPOSITOR: float = 450.0
const CUSTO_FIXO_REPOSITOR: float = 50.0
const DIA_MINIMO_REPOSITOR: int = 2

const TAMANHO_MESA = Vector3(1.6, 0.8, 0.8)
const ALTURA_MESA = 0.8
const TAMANHO_MONITOR = Vector3(0.7, 0.45, 0.08)
const TAMANHO_TELA = Vector3(0.62, 0.36, 0.02)
const TAMANHO_BASE_MONITOR = Vector3(0.34, 0.04, 0.22)
const TAMANHO_SUPORTE_MONITOR = Vector3(0.08, 0.22, 0.08)
const TAMANHO_TECLADO = Vector3(0.55, 0.04, 0.2)

## Onde as caixas compradas aparecem (definido pelo mundo).
@export var ponto_entrega: Vector3 = Vector3(8.3, 0.4, 6.0)
## Posições dos novos corredores onde as prateleiras compradas são instaladas.
@export var posicoes_expansao: Array = []
## Rotação (em graus no eixo Y) das prateleiras da expansão.
@export var rotacao_expansao_graus: float = 90.0
## Posições onde as geladeiras de bebidas compradas são instaladas.
@export var posicoes_geladeiras: Array = []

var _aberto: bool = false
var _jogador: Node = null
var _game_manager: Node = null
var _precos: Dictionary = {}
var _carrinho: Dictionary = {}
var _quantidades_pedido: Dictionary = {}
var _entregas_realizadas: int = 0
var _prateleiras_compradas: int = 0
var _geladeiras_compradas: int = 0
var _operador_contratado: bool = false
var _repositor_contratado: bool = false
## Gerenciador do caminhão de entregas (definido pelo mundo; fallback por grupo).
var caminhao_entrega: Node = null

var _ui: ComputadorUIScript = null


func _ready() -> void:
	add_to_group("computador")
	for produto: Dictionary in CatalogoProdutos.CATALOGO:
		var nome_produto: String = str(produto["nome"])
		_precos[nome_produto] = float(produto["preco"])
		_quantidades_pedido[nome_produto] = QTD_MINIMA_CAIXAS
		_carrinho[nome_produto] = 0
	_garantir_estrutura()
	_garantir_colisao()
	_montar_interface()
	_atualizar_linhas_pedido()
	_ui.aplicar_filtro("todos")
	_atualizar_precos_ui()
	_atualizar_moveis_ui()
	_atualizar_funcionarios_ui()
	_atualizar_botao_encerrar_dia()
	_atualizar_carrinho_ui()
	_atualizar_saldo()
	_atualizar_relogio()
	_mostrar_tela(0)


func _process(_delta: float) -> void:
	if not _aberto:
		return
	_atualizar_botao_encerrar_dia()
	_atualizar_relogio()
	_atualizar_saldo()


func _garantir_estrutura() -> void:
	if get_node_or_null("Mesa") == null:
		_criar_bloco("Mesa", TAMANHO_MESA, Vector3(0.0, ALTURA_MESA * 0.5, 0.0), Color(0.30, 0.33, 0.40))
	if get_node_or_null("BaseMonitor") == null:
		_criar_bloco("BaseMonitor", TAMANHO_BASE_MONITOR, Vector3(0.0, ALTURA_MESA + 0.02, -0.08), Color(0.10, 0.11, 0.13))
	if get_node_or_null("SuporteMonitor") == null:
		_criar_bloco("SuporteMonitor", TAMANHO_SUPORTE_MONITOR, Vector3(0.0, ALTURA_MESA + 0.05 + TAMANHO_SUPORTE_MONITOR.y * 0.5, -0.08), Color(0.10, 0.11, 0.13))
	if get_node_or_null("Monitor") == null:
		_criar_bloco("Monitor", TAMANHO_MONITOR, Vector3(0.0, ALTURA_MESA + 0.22 + TAMANHO_MONITOR.y * 0.5, -0.02), Color(0.07, 0.08, 0.10))
	if get_node_or_null("Tela") == null:
		_criar_bloco("Tela", TAMANHO_TELA, Vector3(0.0, ALTURA_MESA + 0.22 + TAMANHO_MONITOR.y * 0.5, 0.03), Color(0.35, 0.80, 0.95))
	if get_node_or_null("Teclado") == null:
		_criar_bloco("Teclado", TAMANHO_TECLADO, Vector3(0.0, ALTURA_MESA + 0.02, 0.24), Color(0.15, 0.16, 0.19))


func _criar_bloco(nome: String, tamanho: Vector3, posicao: Vector3, cor: Color) -> void:
	var bloco: MeshInstance3D = MeshInstance3D.new()
	bloco.name = nome
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = tamanho
	bloco.mesh = mesh
	bloco.position = posicao
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = cor
	material.roughness = 0.85
	bloco.material_override = material
	add_child(bloco)


func _garantir_colisao() -> void:
	if get_node_or_null("ColisaoMesa") == null:
		var colisao_mesa: CollisionShape3D = CollisionShape3D.new()
		colisao_mesa.name = "ColisaoMesa"
		var forma_mesa: BoxShape3D = BoxShape3D.new()
		forma_mesa.size = TAMANHO_MESA
		colisao_mesa.shape = forma_mesa
		colisao_mesa.position = Vector3(0.0, ALTURA_MESA * 0.5, 0.0)
		add_child(colisao_mesa)

	if get_node_or_null("ColisaoMonitor") == null:
		var colisao_monitor: CollisionShape3D = CollisionShape3D.new()
		colisao_monitor.name = "ColisaoMonitor"
		var forma_monitor: BoxShape3D = BoxShape3D.new()
		forma_monitor.size = Vector3(0.8, 0.6, 0.3)
		colisao_monitor.shape = forma_monitor
		colisao_monitor.position = Vector3(0.0, ALTURA_MESA + 0.42, 0.0)
		add_child(colisao_monitor)


func _montar_interface() -> void:
	_ui = ComputadorUIScript.new()
	add_child(_ui)
	_ui.construir()
	_ui.fechar_solicitado.connect(fechar_sistema)
	_ui.tela_selecionada.connect(_mostrar_tela)
	_ui.filtro_selecionado.connect(_definir_filtro)
	_ui.quantidade_pedido_alterada.connect(_alterar_quantidade_pedido)
	_ui.produto_adicionado_ao_carrinho.connect(_adicionar_ao_carrinho)
	_ui.compra_carrinho_solicitada.connect(_comprar_carrinho)
	_ui.limpeza_carrinho_solicitada.connect(_limpar_carrinho)
	_ui.compra_prateleira_solicitada.connect(_comprar_prateleira)
	_ui.compra_geladeira_solicitada.connect(_comprar_geladeira)
	_ui.contrato_repositor_solicitado.connect(_comprar_repositor)
	_ui.contrato_operador_solicitado.connect(_comprar_operador)
	_ui.encerramento_dia_solicitado.connect(_solicitar_encerramento_dia)
	_ui.preco_alterado.connect(_alterar_preco)


func _definir_filtro(categoria: String) -> void:
	if _ui != null:
		_ui.aplicar_filtro(categoria)


func _mostrar_tela(indice: int) -> void:
	if _ui != null:
		_ui.mostrar_tela(indice)


func _unhandled_input(event: InputEvent) -> void:
	if not _aberto:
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
		fechar_sistema()
		get_viewport().set_input_as_handled()


## Abre a interface, libera o mouse e bloqueia movimento/câmera do jogador.
func abrir_sistema(player_ref: Node) -> void:
	if _aberto:
		return
	_jogador = player_ref
	_aberto = true
	if _jogador != null and is_instance_valid(_jogador) and _jogador.has_method("definir_bloqueado"):
		_jogador.call("definir_bloqueado", true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_atualizar_saldo()
	_atualizar_relogio()
	_atualizar_carrinho_ui()
	_atualizar_linhas_pedido()
	_atualizar_precos_ui()
	_atualizar_moveis_ui()
	_atualizar_funcionarios_ui()
	_atualizar_botao_encerrar_dia()
	_mostrar_tela(0)
	_definir_status("Encomende caixas, ajuste preços, compre móveis ou contrate um funcionário.")
	if _ui != null:
		_ui.visible = true


func fechar_sistema() -> void:
	if not _aberto:
		return
	_aberto = false
	if _ui != null:
		_ui.visible = false
	if _jogador != null and is_instance_valid(_jogador) and _jogador.has_method("definir_bloqueado"):
		_jogador.call("definir_bloqueado", false)
	_jogador = null
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _atualizar_relogio() -> void:
	if _ui == null:
		return
	var gm: Node = _obter_game_manager()
	var texto: String = "Dia 1 | 08:00"
	if gm != null:
		var dia: int = _obter_dia_atual()
		var hora: String = "08:00"
		if gm.has_method("obter_hora_formatada"):
			hora = str(gm.call("obter_hora_formatada"))
		texto = "Dia %d | %s" % [dia, hora]
		if _obter_bool_gm(gm, "expediente_encerrado"):
			texto += " (Fechado)"
	_ui.atualizar_relogio(texto)


func _atualizar_saldo() -> void:
	if _ui == null:
		return
	var gm: Node = _obter_game_manager()
	var saldo: float = 0.0
	if gm != null:
		saldo = _obter_dinheiro_gm(gm)
	_ui.atualizar_saldo(saldo)


func _definir_status(texto: String) -> void:
	if _ui != null:
		_ui.definir_status(texto)


## Preço de venda atual do produto (usado pelas prateleiras ao receber estoque).
func obter_preco(nome: String) -> float:
	var nome_normalizado: String = CatalogoProdutos.normalizar_nome(nome)
	if _precos.has(nome_normalizado):
		return float(_precos[nome_normalizado])
	return CatalogoProdutos.obter_preco_padrao(nome_normalizado)


func _custo_unitario_produto(nome: String) -> float:
	return CatalogoProdutos.obter_custo_unitario(nome)


func _preco_mercado_produto(nome: String) -> float:
	var preco_mercado: float = CatalogoProdutos.obter_preco_mercado(nome)
	if preco_mercado <= 0.0:
		return PRECO_PADRAO_FALLBACK
	return preco_mercado


## Impacto percentual nas vendas comparado ao preço de mercado.
func calcular_impacto_vendas(preco_atual: float, preco_mercado: float) -> int:
	return CatalogoProdutos.calcular_impacto_vendas(preco_atual, preco_mercado)


## Cópia dos preços atuais para o salvamento local.
func obter_precos_para_save() -> Dictionary:
	return _precos.duplicate(true)


func obter_prateleiras_compradas() -> int:
	return _prateleiras_compradas


func obter_geladeiras_compradas() -> int:
	return _geladeiras_compradas


func obter_operador_contratado() -> bool:
	return _operador_contratado


func obter_repositor_contratado() -> bool:
	return _repositor_contratado


## Restaura preços, móveis comprados e funcionários a partir do save.
func aplicar_dados_salvamento(precos: Dictionary, prateleiras_compradas: int, geladeiras_compradas: int = 0, operador_contratado: bool = false, repositor_contratado: bool = false) -> void:
	for chave in precos.keys():
		var nome_original: String = str(chave)
		# Save antigo com "Arroz 5kg" em outra escala: mantém o preço padrão de mercado.
		if nome_original == PRODUTO_ARROZ_ANTIGO:
			continue
		var nome: String = CatalogoProdutos.normalizar_nome(nome_original)
		if _precos.has(nome):
			_precos[nome] = clampf(float(precos[chave]), PRECO_MINIMO, PRECO_MAXIMO)
	_prateleiras_compradas = clampi(prateleiras_compradas, 0, posicoes_expansao.size())
	_geladeiras_compradas = clampi(geladeiras_compradas, 0, posicoes_geladeiras.size())
	_operador_contratado = operador_contratado
	_repositor_contratado = repositor_contratado
	_atualizar_precos_ui()
	_atualizar_moveis_ui()
	_atualizar_funcionarios_ui()


func _obter_quantidade_pedido(nome: String) -> int:
	if _quantidades_pedido.has(nome):
		return clampi(int(_quantidades_pedido[nome]), QTD_MINIMA_CAIXAS, QTD_MAXIMA_CAIXAS)
	return QTD_MINIMA_CAIXAS


func _definir_quantidade_pedido(nome: String, quantidade: int) -> void:
	_quantidades_pedido[nome] = clampi(quantidade, QTD_MINIMA_CAIXAS, QTD_MAXIMA_CAIXAS)
	_atualizar_linha_pedido(nome)


func _alterar_quantidade_pedido(nome: String, delta: int) -> void:
	_definir_quantidade_pedido(nome, _obter_quantidade_pedido(nome) + delta)


func _custo_caixa_do_produto(nome: String) -> float:
	return CatalogoProdutos.obter_custo_fardo(nome)


func _categoria_do_produto(nome: String) -> String:
	return CatalogoProdutos.obter_categoria(nome)


func _atualizar_linhas_pedido() -> void:
	for produto: Dictionary in CatalogoProdutos.CATALOGO:
		_atualizar_linha_pedido(str(produto["nome"]))


func _atualizar_linha_pedido(nome: String) -> void:
	if _ui == null:
		return
	var quantidade: int = _obter_quantidade_pedido(nome)
	var total: float = float(quantidade) * _custo_caixa_do_produto(nome)
	_ui.atualizar_linha_pedido(nome, quantidade, total, QTD_MINIMA_CAIXAS, QTD_MAXIMA_CAIXAS)


# ---------------------------------------------------------------------------
# Carrinho unificado
# ---------------------------------------------------------------------------

func _caixas_carrinho() -> int:
	var total_caixas: int = 0
	for chave in _carrinho.keys():
		total_caixas += maxi(int(_carrinho[chave]), 0)
	return total_caixas


func _total_carrinho() -> float:
	var total: float = 0.0
	for chave in _carrinho.keys():
		var quantidade: int = maxi(int(_carrinho[chave]), 0)
		if quantidade > 0:
			total += float(quantidade) * _custo_caixa_do_produto(str(chave))
	return total


func _atualizar_carrinho_ui() -> void:
	if _ui == null:
		return
	_ui.atualizar_carrinho(_total_carrinho(), _caixas_carrinho())


func _adicionar_ao_carrinho(nome: String) -> void:
	var quantidade: int = _obter_quantidade_pedido(nome)
	var atual: int = int(_carrinho.get(nome, 0))
	_carrinho[nome] = atual + quantidade
	_atualizar_carrinho_ui()
	_definir_status("%d caixa(s) de %s adicionada(s) ao carrinho." % [quantidade, nome])


func _limpar_carrinho() -> void:
	for chave in _carrinho.keys():
		_carrinho[chave] = 0
	_atualizar_carrinho_ui()
	_definir_status("Carrinho esvaziado.")


func _comprar_carrinho() -> void:
	var gm: Node = _obter_game_manager()
	if gm == null:
		_definir_status("Sistema de economia indisponível.")
		return

	var caixas: int = _caixas_carrinho()
	if caixas <= 0:
		_definir_status("Seu carrinho está vazio. Adicione caixas antes de comprar.")
		return

	var total_compra: float = _total_carrinho()
	var saldo: float = _obter_dinheiro_gm(gm)
	if saldo + 0.001 < total_compra:
		_definir_status("Saldo insuficiente para finalizar o carrinho (faltam R$ %.2f)." % (total_compra - saldo))
		return

	var caminhao: Node = _obter_caminhao()
	if caminhao == null or (not caminhao.has_method("adicionar_pedido") and not caminhao.has_method("enfileirar_caixas")):
		_definir_status("Caminhão de entrega indisponível no momento.")
		return

	# Instantâneo dos itens na ordem do catálogo para manter a entrega determinística.
	var itens: Array[Dictionary] = []
	for produto: Dictionary in CatalogoProdutos.CATALOGO:
		var nome: String = str(produto["nome"])
		var quantidade: int = maxi(int(_carrinho.get(nome, 0)), 0)
		if quantidade > 0:
			itens.append({
				"nome": nome,
				"quantidade": quantidade,
			})
	if itens.is_empty():
		_atualizar_carrinho_ui()
		_definir_status("Seu carrinho está vazio. Adicione caixas antes de comprar.")
		return

	if gm.has_method("adicionar_dinheiro"):
		gm.call("adicionar_dinheiro", -total_compra)

	var agendado: bool = false
	for item: Dictionary in itens:
		var nome_item: String = str(item["nome"])
		var quantidade_item: int = int(item["quantidade"])
		var categoria_item: String = _categoria_do_produto(nome_item)
		var unidades_item: int = CatalogoProdutos.obter_unidades(nome_item)
		if caminhao.has_method("adicionar_pedido"):
			var pedido_agendado: Variant = caminhao.call("adicionar_pedido", nome_item, categoria_item, quantidade_item, unidades_item)
			if bool(pedido_agendado):
				agendado = true
		else:
			caminhao.call("enfileirar_caixas", nome_item, categoria_item, quantidade_item, unidades_item)
			if _obter_bool_gm(gm, "expediente_encerrado"):
				agendado = true
		_carrinho[nome_item] = 0

	_atualizar_carrinho_ui()
	_atualizar_saldo()
	if agendado:
		_definir_status("Compra agendada! %d caixa(s) serão entregues às 08:00 do próximo dia." % caixas)
	else:
		_definir_status("Compra enviada! %d caixa(s) a caminho da loja." % caixas)


# ---------------------------------------------------------------------------
# Móveis, funcionários e ciclo do dia
# ---------------------------------------------------------------------------

func _atualizar_botao_encerrar_dia() -> void:
	if _ui == null:
		return
	var encerrado: bool = false
	var gm: Node = _obter_game_manager()
	if gm != null:
		encerrado = _obter_bool_gm(gm, "expediente_encerrado")
	_ui.atualizar_botao_encerrar_dia(encerrado)


func _solicitar_encerramento_dia() -> void:
	var gm: Node = _obter_game_manager()
	if gm == null or not gm.has_method("solicitar_fechamento_dia"):
		_definir_status("Sistema de economia indisponível.")
		return
	gm.call("solicitar_fechamento_dia")
	_atualizar_botao_encerrar_dia()


func _obter_caminhao() -> Node:
	if caminhao_entrega != null and is_instance_valid(caminhao_entrega):
		return caminhao_entrega
	if not is_inside_tree():
		return null
	caminhao_entrega = get_tree().get_first_node_in_group("caminhao_entrega")
	return caminhao_entrega


func _comprar_prateleira() -> void:
	var gm: Node = _obter_game_manager()
	if gm == null:
		_definir_status("Sistema de economia indisponível.")
		return

	var total_prateleiras: int = get_tree().get_nodes_in_group("prateleira").size()
	if total_prateleiras >= MAX_PRATELEIRAS or _prateleiras_compradas >= posicoes_expansao.size():
		_definir_status("Limite de %d prateleiras na loja atingido." % MAX_PRATELEIRAS)
		_atualizar_moveis_ui()
		return

	var pai: Node = get_parent()
	if pai == null:
		pai = get_tree().current_scene
	if pai == null:
		_definir_status("Não foi possível instalar a prateleira agora.")
		return

	var saldo: float = _obter_dinheiro_gm(gm)
	if saldo + 0.001 < CUSTO_PRATELEIRA:
		_definir_status("Saldo insuficiente para comprar uma Nova Estante (faltam R$ %.2f)." % (CUSTO_PRATELEIRA - saldo))
		return

	if gm.has_method("adicionar_dinheiro"):
		gm.call("adicionar_dinheiro", -CUSTO_PRATELEIRA)

	var prateleira: Variant = PrateleiraScript.new()
	prateleira.name = "Prateleira%d" % (total_prateleiras + 1)
	var posicao_slot: Vector3 = posicoes_expansao[_prateleiras_compradas] as Vector3
	prateleira.position = Vector3(posicao_slot.x, posicao_slot.y, posicao_slot.z)
	prateleira.rotation_degrees = Vector3(0.0, rotacao_expansao_graus, 0.0)
	_prateleiras_compradas += 1
	pai.add_child(prateleira as Node)

	_atualizar_saldo()
	_atualizar_moveis_ui()
	_definir_status("Nova estante instalada no corredor de expansão (%d/%d na loja)." % [total_prateleiras + 1, MAX_PRATELEIRAS])


func _comprar_geladeira() -> void:
	var gm: Node = _obter_game_manager()
	if gm == null:
		_definir_status("Sistema de economia indisponível.")
		return

	var total_geladeiras: int = 0
	if is_inside_tree():
		total_geladeiras = get_tree().get_nodes_in_group("geladeira").size()
	if total_geladeiras >= MAX_GELADEIRAS or _geladeiras_compradas >= posicoes_geladeiras.size():
		_definir_status("Limite de %d geladeiras na loja atingido." % MAX_GELADEIRAS)
		_atualizar_moveis_ui()
		return

	var pai: Node = get_parent()
	if pai == null:
		pai = get_tree().current_scene
	if pai == null:
		_definir_status("Não foi possível instalar a geladeira agora.")
		return

	var saldo: float = _obter_dinheiro_gm(gm)
	if saldo + 0.001 < CUSTO_GELADEIRA:
		_definir_status("Saldo insuficiente para comprar uma Geladeira de Bebidas (faltam R$ %.2f)." % (CUSTO_GELADEIRA - saldo))
		return

	if gm.has_method("adicionar_dinheiro"):
		gm.call("adicionar_dinheiro", -CUSTO_GELADEIRA)

	var geladeira: Variant = PrateleiraScript.new()
	geladeira.tipo_movel = "geladeira"
	geladeira.name = "Geladeira%d" % (total_geladeiras + 1)
	var posicao_slot: Vector3 = posicoes_geladeiras[_geladeiras_compradas] as Vector3
	geladeira.position = posicao_slot
	_geladeiras_compradas += 1
	pai.add_child(geladeira as Node)

	_atualizar_saldo()
	_atualizar_moveis_ui()
	_definir_status("Geladeira de Bebidas instalada (%d/%d na loja)." % [total_geladeiras + 1, MAX_GELADEIRAS])


func _comprar_repositor() -> void:
	var gm: Node = _obter_game_manager()
	if gm == null:
		_definir_status("Sistema de economia indisponível.")
		return

	if _repositor_contratado or _obter_bool_gm(gm, "repositor_contratado"):
		_definir_status("O Repositor já foi contratado.")
		_atualizar_funcionarios_ui()
		return

	if _obter_dia_atual() < DIA_MINIMO_REPOSITOR:
		_definir_status("O Repositor estará disponível a partir do Dia %d." % DIA_MINIMO_REPOSITOR)
		_atualizar_funcionarios_ui()
		return

	var saldo: float = _obter_dinheiro_gm(gm)
	if saldo + 0.001 < CUSTO_REPOSITOR:
		_definir_status("Saldo insuficiente para contratar o Repositor (faltam R$ %.2f)." % (CUSTO_REPOSITOR - saldo))
		return

	if gm.has_method("adicionar_dinheiro"):
		gm.call("adicionar_dinheiro", -CUSTO_REPOSITOR)
	_repositor_contratado = true
	if gm.has_method("definir_repositor_contratado"):
		gm.call("definir_repositor_contratado", true)
	else:
		gm.set("repositor_contratado", true)

	_atualizar_saldo()
	_atualizar_funcionarios_ui()
	_definir_status("Repositor contratado! Ele abastece prateleiras e geladeiras automaticamente (+R$ %.2f/dia de custo fixo)." % CUSTO_FIXO_REPOSITOR)


func _comprar_operador() -> void:
	var gm: Node = _obter_game_manager()
	if gm == null:
		_definir_status("Sistema de economia indisponível.")
		return

	if _operador_contratado or _obter_bool_gm(gm, "operador_contratado"):
		_definir_status("O Operador de Caixa já foi contratado.")
		_atualizar_funcionarios_ui()
		return

	if _obter_dia_atual() < DIA_MINIMO_OPERADOR:
		_definir_status("O Operador de Caixa estará disponível a partir do Dia %d." % DIA_MINIMO_OPERADOR)
		_atualizar_funcionarios_ui()
		return

	var saldo: float = _obter_dinheiro_gm(gm)
	if saldo + 0.001 < CUSTO_OPERADOR:
		_definir_status("Saldo insuficiente para contratar o Operador de Caixa (faltam R$ %.2f)." % (CUSTO_OPERADOR - saldo))
		return

	if gm.has_method("adicionar_dinheiro"):
		gm.call("adicionar_dinheiro", -CUSTO_OPERADOR)
	_operador_contratado = true
	if gm.has_method("definir_operador_contratado"):
		gm.call("definir_operador_contratado", true)
	else:
		gm.set("operador_contratado", true)

	_atualizar_saldo()
	_atualizar_funcionarios_ui()
	_definir_status("Operador de Caixa contratado! Ele atende a fila automaticamente (+R$ %.2f/dia de custo fixo)." % CUSTO_FIXO_OPERADOR)


func _atualizar_moveis_ui() -> void:
	if _ui == null:
		return
	var total_prateleiras: int = 0
	var total_geladeiras: int = 0
	if is_inside_tree():
		total_prateleiras = get_tree().get_nodes_in_group("prateleira").size()
		total_geladeiras = get_tree().get_nodes_in_group("geladeira").size()
	_ui.atualizar_moveis(total_prateleiras, MAX_PRATELEIRAS, total_geladeiras, MAX_GELADEIRAS)


func _atualizar_funcionarios_ui() -> void:
	if _ui == null:
		return
	var contratado: bool = _operador_contratado
	var repositor_contratado: bool = _repositor_contratado
	var gm: Node = _obter_game_manager()
	if gm != null and _obter_bool_gm(gm, "operador_contratado"):
		contratado = true
		_operador_contratado = true
	if gm != null and _obter_bool_gm(gm, "repositor_contratado"):
		repositor_contratado = true
		_repositor_contratado = true
	var dia_atual: int = _obter_dia_atual()
	_ui.atualizar_repositor(dia_atual, repositor_contratado, CUSTO_REPOSITOR, CUSTO_FIXO_REPOSITOR, DIA_MINIMO_REPOSITOR)
	_ui.atualizar_operador(dia_atual, contratado, CUSTO_OPERADOR, CUSTO_FIXO_OPERADOR, DIA_MINIMO_OPERADOR)


func _alterar_preco(nome: String, delta: float) -> void:
	var nome_normalizado: String = CatalogoProdutos.normalizar_nome(nome)
	var preco_atual: float = obter_preco(nome_normalizado)
	var novo_preco: float = clampf(snappedf(preco_atual + delta, 0.01), PRECO_MINIMO, PRECO_MAXIMO)
	if is_equal_approx(novo_preco, preco_atual):
		_definir_status("Preço de %s já está no limite (R$ %.2f)." % [nome_normalizado, novo_preco])
		return

	_precos[nome_normalizado] = novo_preco
	# Percorre estantes e geladeiras e atualiza todos os níveis com esse produto.
	for grupo in ["prateleira", "geladeira"]:
		for movel in get_tree().get_nodes_in_group(str(grupo)):
			if movel.has_method("definir_preco"):
				movel.call("definir_preco", novo_preco, nome_normalizado)

	_atualizar_precos_ui()
	_definir_status("Preço de %s ajustado para R$ %.2f." % [nome_normalizado, novo_preco])


func _atualizar_precos_ui() -> void:
	if _ui == null:
		return
	var estado_por_produto: Dictionary = {}
	for produto: Dictionary in CatalogoProdutos.CATALOGO:
		var nome: String = str(produto["nome"])
		var preco_atual: float = obter_preco(nome)
		var custo_unitario: float = _custo_unitario_produto(nome)
		var preco_mercado: float = _preco_mercado_produto(nome)
		var impacto: int = calcular_impacto_vendas(preco_atual, preco_mercado)
		estado_por_produto[nome] = {
			"preco": preco_atual,
			"custo_unitario": custo_unitario,
			"mercado": preco_mercado,
			"lucro": preco_atual - custo_unitario,
			"impacto": impacto,
		}
	_ui.atualizar_precos(estado_por_produto)


# ---------------------------------------------------------------------------
# Acesso ao GameManager
# ---------------------------------------------------------------------------

func _obter_bool_gm(gm: Node, propriedade: String) -> bool:
	if gm == null:
		return false
	var valor: Variant = gm.get(propriedade)
	if typeof(valor) == TYPE_BOOL:
		return bool(valor)
	return false


func _obter_dinheiro_gm(gm: Node) -> float:
	if gm == null:
		return 0.0
	var valor: Variant = gm.get("dinheiro")
	if typeof(valor) == TYPE_FLOAT or typeof(valor) == TYPE_INT:
		return float(valor)
	return 0.0


func _obter_dia_atual() -> int:
	var gm: Node = _obter_game_manager()
	if gm == null:
		return 1
	var dia_variant: Variant = gm.get("dia_atual")
	if typeof(dia_variant) == TYPE_INT or typeof(dia_variant) == TYPE_FLOAT:
		return maxi(int(dia_variant), 1)
	return 1


func _obter_game_manager() -> Node:
	if _game_manager != null and is_instance_valid(_game_manager):
		return _game_manager
	if not is_inside_tree():
		return null
	_game_manager = get_tree().get_first_node_in_group("game_manager")
	return _game_manager
