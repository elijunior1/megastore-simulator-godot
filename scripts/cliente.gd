extends CharacterBody3D
## Cliente simples: pega produtos em prateleiras com estoque até encher a cesta,
## reage ao preço do Arroz 1kg, vai até o caixa, espera ser atendido e sai da loja.

const TexturasProcedurais = preload("res://scripts/texturas_procedurais.gd")

enum Estado { PEGANDO_CESTINHA, INDO_PRATELEIRA, INDO_CAIXA, AGUARDANDO_CAIXA, SEM_ESTOQUE, DEVOLVENDO_CESTINHA, SAINDO }

const VELOCIDADE = 2.4
const GRAVIDADE: float = 9.8
const CAMADA_MOVEIS_CAIXA: int = 1
const TEMPO_DESVIO_LATERAL: float = 0.7
const INTERVALO_BLOQUEIO_DESVIO: float = 0.55
const ALCANCE_PRATELEIRA = 1.5
const TOLERANCIA_CHEGADA = 0.2
const TOLERANCIA_CORREDOR = 0.25
const TEMPO_SEM_ESTOQUE = 2.0
const RAIO_CORPO = 0.3
const ALTURA_CORPO = 1.7
const POSICAO_CESTA_LOCAL: Vector3 = Vector3(0.0, 0.76, -0.42)
const COR_CESTA: Color = Color(0.78, 0.14, 0.12)
const COR_CESTA_BORDA: Color = Color(0.90, 0.24, 0.19)
const COR_CESTA_ALCA: Color = Color(0.55, 0.09, 0.08)
const CAPACIDADE_MAXIMA_CESTA: int = 20
const LIMITE_POR_PRODUTO: int = 5
const MAX_VISITAS_PRATELEIRAS: int = 5
const MAX_ITENS_VISIVEIS_CESTA: int = 8
const ITENS_POR_CAMADA_CESTA: int = 4
const ESPACAMENTO_ITENS_CESTA: float = 0.078
const ALTURA_CAMADA_CESTA: float = 0.055

## Preços de mercado oficiais de cada produto (referência do impacto nas vendas).
const PRECOS_MERCADO: Dictionary = {
	"Arroz 1kg": 12.0,
	"Feijão 1kg": 16.0,
	"Café 500g": 75.0,
	"Óleo 900ml": 28.0,
	"Leite 1L": 22.0,
	"Refrigerante 2L": 22.0,
}
## Impacto nas vendas: cada 2% de desconto vira +1% (até +50%);
## acima de +20% do preço de mercado o impacto zera (-100%).
const IMPACTO_MINIMO: int = -100
const IMPACTO_MAXIMO: int = 50
const LIMITE_EXCESSO_MERCADO: float = 20.0
const FAIXA_EXCESSO_PROPORCIONAL: float = 15.0
const CHANCE_COMPRA_MEIO_CARO: float = 0.30
const CHANCE_BASE_ABAIXO_MERCADO: float = 0.60
const GANHO_CHANCE_POR_IMPACTO: float = 0.008
const CHANCE_MAXIMA_ABAIXO_MERCADO: float = 0.98
const LIMIAR_IMPACTO_PROMOCAO: int = 10
const QUANTIDADE_MINIMA_PRECO_BOM: int = 1
const QUANTIDADE_MAXIMA_PRECO_BOM: int = 2
const QUANTIDADE_MINIMA_PROMOCAO: int = 2
const QUANTIDADE_MAXIMA_PROMOCAO: int = 4
const TEMPO_REACAO: float = 2.5
const REACAO_MUITO_CARO: String = "Muito caro!"
const REACAO_MEIO_CARO: String = "Tá meio caro..."
const REACAO_PRECO_BOM: String = "Preço bom!"
const REACAO_PROMOCAO: String = "Promoção!"
const COR_REACAO_MUITO_CARO: Color = Color(1.0, 0.25, 0.25)
const COR_REACAO_MEIO_CARO: Color = Color(1.0, 0.84, 0.22)
const COR_REACAO_PRECO_BOM: Color = Color(0.35, 0.95, 0.45)
const COR_REACAO_PROMOCAO: Color = Color(0.30, 0.90, 0.80)
# Corredor de entrada/saída pelo vão da porta, longe da Zona de Descarga e da rua.
const PORTA_EXTERNA: Vector3 = Vector3(5.4, 0.0, 11.8)
const PORTA_INTERNA: Vector3 = Vector3(5.4, 0.0, 9.0)
# Centro da calçada, onde o cliente caminha até a porta e depois até a ponta.
const CALCADA_Z_CENTRO: float = 12.55
const CORES = [
	Color(0.85, 0.35, 0.30),
	Color(0.30, 0.55, 0.85),
	Color(0.35, 0.70, 0.40),
	Color(0.85, 0.65, 0.25),
	Color(0.65, 0.40, 0.80),
]

@export var ponto_saida: Vector3 = Vector3(14.0, 0.0, CALCADA_Z_CENTRO)

static var _cache_materiais: Dictionary = {}

var estado: int = Estado.PEGANDO_CESTINHA
var itens_cesta: Array = []
## Compatibilidade: o caixa registradora consulta a lista de itens da cesta.
var itens: Array:
	get:
		return itens_cesta
## Forma de pagamento sorteada para este cliente: "Cartão" ou "Dinheiro".
var forma_pagamento: String = "Cartão"

var _prateleira_alvo = null
var _caixa = null
var _suporte_cestinhas = null
var _usando_corredor: bool = false
var _tempo_sem_estoque: float = 0.0
var _visitas_prateleira: int = 0
var _caminho_entrada: Array[Vector3] = []
var _caminho_saida: Array[Vector3] = []
var _tem_saida_caixa: bool = false
var _ponto_saida_caixa_atual: Vector3 = Vector3.ZERO
var _direcao_desvio: Vector3 = Vector3.ZERO
var _tempo_desvio: float = 0.0
var _obstaculo_desvio_id: int = 0
var _sinal_desvio_alternado: float = 1.0
var _tempo_sem_progresso: float = 0.0
var _ultimo_alvo_movimento: Vector3 = Vector3.ZERO
var _cesta_obtida: bool = false
var _cesta_carregada: Node3D = null
var _produtos_cesta: Node3D = null
var _label_reacao: Label3D = null
var _tempo_reacao: float = 0.0
var _moveis_recusados: Array[int] = []


func _ready() -> void:
	add_to_group("clientes")
	# Camada 2: o sensor da porta e outros sistemas detectam o cliente, sem
	# bloquear o raio do jogador (máscara 5). Máscara 1: colisão física real
	# com paredes, chão, móveis (camada das estantes/geladeiras) e caixa.
	collision_layer = 2
	collision_mask = CAMADA_MOVEIS_CAIXA
	forma_pagamento = "Cartão" if randi() % 2 == 0 else "Dinheiro"
	_montar_corpo()
	_montar_label_reacao()
	_montar_colisao()
	_montar_cesta_carregada()
	_montar_caminho_entrada()
	_escolher_prateleira()
	estado = Estado.PEGANDO_CESTINHA


func _montar_label_reacao() -> void:
	if _label_reacao != null and is_instance_valid(_label_reacao):
		return
	_label_reacao = Label3D.new()
	_label_reacao.name = "LabelReacao"
	_label_reacao.text = ""
	_label_reacao.visible = false
	_label_reacao.position = Vector3(0.0, ALTURA_CORPO + 0.38, 0.0)
	_label_reacao.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label_reacao.font_size = 46
	_label_reacao.pixel_size = 0.0022
	_label_reacao.outline_size = 8
	_label_reacao.outline_modulate = Color(0.0, 0.0, 0.0, 0.85)
	_label_reacao.modulate = Color(1.0, 1.0, 1.0)
	_label_reacao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_label_reacao)


func _mostrar_reacao(texto: String, cor: Color) -> void:
	if _label_reacao == null or not is_instance_valid(_label_reacao):
		return
	_label_reacao.text = texto
	_label_reacao.modulate = cor
	_label_reacao.visible = true
	_tempo_reacao = TEMPO_REACAO


func _montar_caminho_entrada() -> void:
	_caminho_entrada.clear()
	# Anda pela calçada até alinhar com a porta, atravessa o vão automático
	# e só então segue para as prateleiras.
	var alinhamento: Vector3 = Vector3(PORTA_EXTERNA.x, 0.0, global_position.z)
	if absf(global_position.x - alinhamento.x) > TOLERANCIA_CORREDOR:
		_caminho_entrada.append(alinhamento)
	_caminho_entrada.append(PORTA_EXTERNA)
	_caminho_entrada.append(PORTA_INTERNA)


func _physics_process(delta: float) -> void:
	if _tempo_reacao > 0.0:
		_tempo_reacao -= delta
		if _tempo_reacao <= 0.0:
			_tempo_reacao = 0.0
			if _label_reacao != null and is_instance_valid(_label_reacao):
				_label_reacao.visible = false
	match estado:
		Estado.PEGANDO_CESTINHA:
			_processar_pegando_cestinha(delta)
		Estado.INDO_PRATELEIRA:
			_processar_indo_prateleira(delta)
		Estado.INDO_CAIXA:
			_processar_indo_caixa(delta)
		Estado.AGUARDANDO_CAIXA:
			_processar_aguardando_caixa(delta)
		Estado.SEM_ESTOQUE:
			_processar_sem_estoque(delta)
		Estado.DEVOLVENDO_CESTINHA:
			_processar_devolvendo_cestinha(delta)
		Estado.SAINDO:
			_processar_saindo(delta)


func _movel_tem_estoque(movel: Variant) -> bool:
	if movel == null:
		return false
	var objeto: Object = movel as Object
	if objeto == null:
		return false
	if objeto.has_method("tem_estoque"):
		return bool(objeto.call("tem_estoque"))
	if objeto.has_method("obter_quantidade_total"):
		return int(objeto.call("obter_quantidade_total")) > 0
	return int(movel.quantidade_atual) > 0


func _movel_esta_recusado(movel: Variant) -> bool:
	var objeto: Object = movel as Object
	if objeto == null:
		return false
	return _moveis_recusados.has(objeto.get_instance_id())


func _marcar_movel_recusado(movel: Variant) -> void:
	var objeto: Object = movel as Object
	if objeto == null:
		return
	var id_movel: int = objeto.get_instance_id()
	if not _moveis_recusados.has(id_movel):
		_moveis_recusados.append(id_movel)


func _quantidade_produto_na_cesta(nome_produto: String) -> int:
	var quantidade: int = 0
	for item in itens_cesta:
		if item is Dictionary and str((item as Dictionary).get("nome", "")) == nome_produto:
			quantidade += 1
	return quantidade


func _movel_tem_produto_elegivel(movel: Variant) -> bool:
	if movel == null:
		return false
	var objeto: Object = movel as Object
	if objeto == null:
		return false
	if not _movel_tem_estoque(movel):
		return false
	if not objeto.has_method("obter_indices_niveis_disponiveis"):
		return true
	var indices_variant: Variant = objeto.call("obter_indices_niveis_disponiveis")
	if typeof(indices_variant) != TYPE_ARRAY:
		return false
	var indices: Array = indices_variant as Array
	for indice_variant in indices:
		var indice: int = int(indice_variant)
		var nome_produto: String = ""
		if objeto.has_method("obter_produto_no_nivel"):
			nome_produto = str(objeto.call("obter_produto_no_nivel", indice))
		if nome_produto.is_empty():
			continue
		if _quantidade_produto_na_cesta(nome_produto) < LIMITE_POR_PRODUTO:
			return true
	return false


func _escolher_prateleira() -> bool:
	if itens_cesta.size() >= CAPACIDADE_MAXIMA_CESTA:
		_prateleira_alvo = null
		return false
	var disponiveis: Array = []
	for grupo in ["prateleira", "geladeira"]:
		for movel in get_tree().get_nodes_in_group(str(grupo)):
			if _movel_esta_recusado(movel):
				continue
			if not _movel_tem_produto_elegivel(movel):
				continue
			disponiveis.append(movel)

	if disponiveis.is_empty():
		_prateleira_alvo = null
		return false

	_prateleira_alvo = disponiveis[randi() % disponiveis.size()]
	return true


func _obter_suporte_cestinhas():
	if _suporte_cestinhas != null and is_instance_valid(_suporte_cestinhas):
		return _suporte_cestinhas
	_suporte_cestinhas = get_tree().get_first_node_in_group("suporte_cestinhas")
	return _suporte_cestinhas


func _processar_pegando_cestinha(delta: float) -> void:
	# Primeiro entra pela calçada e atravessa a porta automática.
	if not _caminho_entrada.is_empty():
		var ponto_entrada: Vector3 = _caminho_entrada[0]
		_mover_para(ponto_entrada, delta)
		if _distancia_horizontal(ponto_entrada) <= TOLERANCIA_CHEGADA:
			_caminho_entrada.remove_at(0)
		return

	var suporte = _obter_suporte_cestinhas()
	if suporte != null and suporte.has_method("pegar_cestinha") and suporte.has_method("obter_ponto_uso"):
		var alvo_cesta: Vector3 = suporte.obter_ponto_uso()
		_mover_para(alvo_cesta, delta)
		if _distancia_horizontal(alvo_cesta) > TOLERANCIA_CHEGADA:
			return
		var pegou: bool = bool(suporte.pegar_cestinha())
		if pegou:
			_cesta_obtida = true
			if _cesta_carregada != null:
				_cesta_carregada.visible = true

	_sair_para_primeira_prateleira()


func _sair_para_primeira_prateleira() -> void:
	if _prateleira_alvo == null or not is_instance_valid(_prateleira_alvo):
		if not _escolher_prateleira():
			_entrar_em_espera_sem_estoque()
			return
	estado = Estado.INDO_PRATELEIRA


func _processar_indo_prateleira(delta: float) -> void:
	# Primeiro entra pela calçada e pelo vão da porta, evitando a zona de descarga.
	if not _caminho_entrada.is_empty():
		var ponto_entrada: Vector3 = _caminho_entrada[0]
		_mover_para(ponto_entrada, delta)
		if _distancia_horizontal(ponto_entrada) <= TOLERANCIA_CHEGADA:
			_caminho_entrada.remove_at(0)
		return

	if _prateleira_alvo == null or not is_instance_valid(_prateleira_alvo):
		if not _escolher_prateleira():
			if tem_itens():
				_ir_para_caixa()
			else:
				_entrar_em_espera_sem_estoque()
			return

	var alvo: Vector3 = _prateleira_alvo.to_global(Vector3(0.0, 0.0, ALCANCE_PRATELEIRA))
	_mover_para(alvo, delta)
	if _distancia_horizontal(alvo) > TOLERANCIA_CHEGADA:
		return

	_processar_chegada_prateleira()


func _processar_chegada_prateleira() -> void:
	var movel: Variant = _prateleira_alvo
	if movel == null or not is_instance_valid(movel):
		_tratar_falha_compra_padrao()
		return
	_visitas_prateleira += 1
	if itens_cesta.size() >= CAPACIDADE_MAXIMA_CESTA:
		_ir_para_caixa()
		return
	var info_nivel: Dictionary = _obter_info_nivel_disponivel(movel)
	if info_nivel.is_empty():
		var objeto: Object = movel as Object
		if objeto != null and objeto.has_method("obter_indices_niveis_disponiveis"):
			_procurar_outro_produto_ou_caixa()
		else:
			_comprar_fallback_sem_nivel(movel)
		return
	var indice_nivel: int = int(info_nivel.get("indice", -1))
	var nome_produto: String = str(info_nivel.get("nome", ""))
	var preco_produto: float = float(info_nivel.get("preco", 0.0))
	var espaco_cesta: int = CAPACIDADE_MAXIMA_CESTA - itens_cesta.size()
	var espaco_item: int = LIMITE_POR_PRODUTO - _quantidade_produto_na_cesta(nome_produto)
	if espaco_cesta <= 0 or espaco_item <= 0:
		_procurar_outro_produto_ou_caixa()
		return
	if _tem_preco_mercado(nome_produto):
		_processar_compra_com_reacao(movel, indice_nivel, nome_produto, preco_produto)
		return
	var quantidade_desejada: int = randi_range(1, LIMITE_POR_PRODUTO)
	var pegos: int = _tentar_pegar_unidades(movel, indice_nivel, nome_produto, quantidade_desejada)
	if pegos > 0:
		_continuar_apos_compra_padrao()
	else:
		_tratar_falha_compra_padrao()


func _obter_info_nivel_disponivel(movel: Variant) -> Dictionary:
	if movel == null:
		return {}
	if itens_cesta.size() >= CAPACIDADE_MAXIMA_CESTA:
		return {}
	var objeto: Object = movel as Object
	if objeto == null:
		return {}
	if not objeto.has_method("obter_indices_niveis_disponiveis"):
		return {}
	var indices_variant: Variant = objeto.call("obter_indices_niveis_disponiveis")
	if typeof(indices_variant) != TYPE_ARRAY:
		return {}
	var indices: Array = indices_variant as Array
	if indices.is_empty():
		return {}
	var indices_elegiveis: Array[int] = []
	for indice_variant in indices:
		var indice_candidato: int = int(indice_variant)
		var nome_candidato: String = ""
		if objeto.has_method("obter_produto_no_nivel"):
			nome_candidato = str(objeto.call("obter_produto_no_nivel", indice_candidato))
		if nome_candidato.is_empty():
			continue
		if _quantidade_produto_na_cesta(nome_candidato) >= LIMITE_POR_PRODUTO:
			continue
		indices_elegiveis.append(indice_candidato)
	if indices_elegiveis.is_empty():
		return {}
	var indice_escolhido: int = indices_elegiveis[randi() % indices_elegiveis.size()]
	var nome_produto: String = ""
	var preco: float = 0.0
	var quantidade_nivel: int = 0
	if objeto.has_method("obter_produto_no_nivel"):
		nome_produto = str(objeto.call("obter_produto_no_nivel", indice_escolhido))
	if objeto.has_method("obter_preco_no_nivel"):
		preco = float(objeto.call("obter_preco_no_nivel", indice_escolhido))
	if objeto.has_method("obter_quantidade_no_nivel"):
		quantidade_nivel = int(objeto.call("obter_quantidade_no_nivel", indice_escolhido))
	if nome_produto.is_empty() or quantidade_nivel <= 0:
		return {}
	return {
		"indice": indice_escolhido,
		"nome": nome_produto,
		"preco": preco,
		"quantidade": quantidade_nivel,
	}


func _retirar_produto_do_nivel(movel: Variant, indice_nivel: int) -> Dictionary:
	if movel == null:
		return {"sucesso": false}
	var objeto: Object = movel as Object
	if objeto == null:
		return {"sucesso": false}
	var resultado_variant: Variant = null
	if objeto.has_method("retirar_produto_do_nivel"):
		resultado_variant = objeto.call("retirar_produto_do_nivel", indice_nivel)
	elif objeto.has_method("retirar_produto_aleatorio"):
		resultado_variant = objeto.call("retirar_produto_aleatorio")
	elif objeto.has_method("retirar_produto"):
		resultado_variant = objeto.call("retirar_produto")
	if typeof(resultado_variant) != TYPE_DICTIONARY:
		return {"sucesso": false}
	return resultado_variant as Dictionary


func _registrar_item(nome_produto: String, preco: float) -> void:
	itens_cesta.append({
		"nome": nome_produto,
		"preco": preco,
	})
	_adicionar_item_cesta(nome_produto)


func _continuar_apos_compra_padrao() -> void:
	# Continua comprando enquanto houver espaço na cesta, visitas e produtos elegíveis.
	_procurar_outro_produto_ou_caixa()


func _tratar_falha_compra_padrao() -> void:
	_procurar_outro_produto_ou_caixa()


func _procurar_outro_produto_ou_caixa() -> void:
	if itens_cesta.size() >= CAPACIDADE_MAXIMA_CESTA or _visitas_prateleira >= MAX_VISITAS_PRATELEIRAS:
		if tem_itens():
			_ir_para_caixa()
		else:
			_entrar_em_espera_sem_estoque()
		return
	if _escolher_prateleira():
		estado = Estado.INDO_PRATELEIRA
	elif tem_itens():
		# Acabou o estoque ou não há mais produtos elegíveis: vai ao caixa com o que já pegou.
		_ir_para_caixa()
	else:
		_entrar_em_espera_sem_estoque()


func _comprar_fallback_sem_nivel(movel: Variant) -> void:
	var resultado: Dictionary = {}
	var objeto: Object = movel as Object
	if objeto == null:
		_tratar_falha_compra_padrao()
		return
	if itens_cesta.size() >= CAPACIDADE_MAXIMA_CESTA:
		_ir_para_caixa()
		return
	var resultado_variant: Variant = null
	if objeto.has_method("retirar_produto_aleatorio"):
		resultado_variant = objeto.call("retirar_produto_aleatorio")
	elif objeto.has_method("retirar_produto"):
		resultado_variant = objeto.call("retirar_produto")
	if typeof(resultado_variant) == TYPE_DICTIONARY:
		resultado = resultado_variant as Dictionary
	if bool(resultado.get("sucesso", false)):
		var nome_produto: String = str(resultado.get("nome", ""))
		var preco_produto: float = float(resultado.get("preco", 0.0))
		if _quantidade_produto_na_cesta(nome_produto) >= LIMITE_POR_PRODUTO:
			_tratar_falha_compra_padrao()
			return
		if _tem_preco_mercado(nome_produto):
			_processar_reacao_sem_nivel(movel, nome_produto, preco_produto)
			return
		_registrar_item(nome_produto, preco_produto)
		_continuar_apos_compra_padrao()
	else:
		_tratar_falha_compra_padrao()


func _obter_preco_mercado(nome_produto: String) -> float:
	var mercado_variant: Variant = PRECOS_MERCADO.get(nome_produto, null)
	if typeof(mercado_variant) == TYPE_FLOAT or typeof(mercado_variant) == TYPE_INT:
		return float(mercado_variant)
	return 0.0


func _tem_preco_mercado(nome_produto: String) -> bool:
	return _obter_preco_mercado(nome_produto) > 0.0


## Impacto percentual nas vendas comparado ao preço de mercado:
## desconto de ~2% = +1% (até +50%); acima do mercado o impacto é negativo
## e zera (-100%) quando o preço passa de +20% do valor de mercado.
func calcular_impacto_vendas(preco_atual: float, preco_mercado: float) -> int:
	if preco_mercado <= 0.0:
		return 0
	if is_equal_approx(preco_atual, preco_mercado):
		return 0
	if preco_atual < preco_mercado:
		var desconto_pct: float = ((preco_mercado - preco_atual) / preco_mercado) * 100.0
		var impacto_positivo: int = int(round(desconto_pct / 2.0))
		return clampi(maxi(impacto_positivo, 1), 1, IMPACTO_MAXIMO)
	var excesso_pct: float = ((preco_atual - preco_mercado) / preco_mercado) * 100.0
	if excesso_pct > LIMITE_EXCESSO_MERCADO:
		return IMPACTO_MINIMO
	var impacto_negativo: int = 0
	if excesso_pct <= FAIXA_EXCESSO_PROPORCIONAL:
		impacto_negativo = int(round(excesso_pct * 2.0))
	else:
		var fator: float = (excesso_pct - FAIXA_EXCESSO_PROPORCIONAL) / (LIMITE_EXCESSO_MERCADO - FAIXA_EXCESSO_PROPORCIONAL)
		impacto_negativo = int(round(lerpf(30.0, 100.0, clampf(fator, 0.0, 1.0))))
	impacto_negativo = maxi(impacto_negativo, 1)
	return -clampi(impacto_negativo, 1, 100)


## Mecânica de reação/demanda baseada no impacto nas vendas em relação ao mercado.
func _processar_compra_com_reacao(movel: Variant, indice_nivel: int, nome_produto: String, preco: float) -> void:
	var espaco_cesta: int = CAPACIDADE_MAXIMA_CESTA - itens_cesta.size()
	var espaco_item: int = LIMITE_POR_PRODUTO - _quantidade_produto_na_cesta(nome_produto)
	if espaco_cesta <= 0 or espaco_item <= 0:
		_procurar_outro_produto_ou_caixa()
		return
	var preco_mercado: float = _obter_preco_mercado(nome_produto)
	if preco_mercado <= 0.0:
		_processar_compra_padrao(movel, indice_nivel, nome_produto)
		return
	var impacto: int = calcular_impacto_vendas(preco, preco_mercado)
	if impacto <= IMPACTO_MINIMO:
		_mostrar_reacao(REACAO_MUITO_CARO, COR_REACAO_MUITO_CARO)
		_rejeitar_compra_e_seguir(movel)
		return
	if impacto < 0:
		_mostrar_reacao(REACAO_MEIO_CARO, COR_REACAO_MEIO_CARO)
		var chance_caro: float = CHANCE_COMPRA_MEIO_CARO * clampf(1.0 + float(impacto) / 100.0, 0.05, 1.0)
		if randf() >= chance_caro:
			_rejeitar_compra_e_seguir(movel)
			return
		var pegos_meio_caro: int = _tentar_pegar_unidades(movel, indice_nivel, nome_produto, 1)
		if pegos_meio_caro > 0:
			_continuar_apos_compra_padrao()
		else:
			_rejeitar_compra_e_seguir(movel)
		return
	if impacto == 0:
		_mostrar_reacao(REACAO_PRECO_BOM, COR_REACAO_PRECO_BOM)
		var quantidade_bom: int = randi_range(QUANTIDADE_MINIMA_PRECO_BOM, QUANTIDADE_MAXIMA_PRECO_BOM)
		var pegos_bom: int = _tentar_pegar_unidades(movel, indice_nivel, nome_produto, quantidade_bom)
		if pegos_bom > 0:
			_continuar_apos_compra_padrao()
		else:
			_rejeitar_compra_e_seguir(movel)
		return
	var chance_promocao: float = clampf(
		CHANCE_BASE_ABAIXO_MERCADO + GANHO_CHANCE_POR_IMPACTO * float(impacto),
		CHANCE_BASE_ABAIXO_MERCADO,
		CHANCE_MAXIMA_ABAIXO_MERCADO
	)
	if randf() >= chance_promocao:
		_rejeitar_compra_e_seguir(movel)
		return
	if impacto >= LIMIAR_IMPACTO_PROMOCAO:
		_mostrar_reacao(REACAO_PROMOCAO, COR_REACAO_PROMOCAO)
	else:
		_mostrar_reacao(REACAO_PRECO_BOM, COR_REACAO_PRECO_BOM)
	var quantidade_promocao: int = randi_range(QUANTIDADE_MINIMA_PROMOCAO, QUANTIDADE_MAXIMA_PROMOCAO)
	var pegos_promocao: int = _tentar_pegar_unidades(movel, indice_nivel, nome_produto, quantidade_promocao)
	if pegos_promocao > 0:
		_continuar_apos_compra_padrao()
	else:
		_rejeitar_compra_e_seguir(movel)


func _processar_compra_padrao(movel: Variant, indice_nivel: int, nome_produto: String) -> void:
	var quantidade_desejada: int = randi_range(1, LIMITE_POR_PRODUTO)
	var pegos: int = _tentar_pegar_unidades(movel, indice_nivel, nome_produto, quantidade_desejada)
	if pegos > 0:
		_continuar_apos_compra_padrao()
	else:
		_rejeitar_compra_e_seguir(movel)


func _processar_reacao_sem_nivel(movel: Variant, nome_produto: String, preco: float) -> void:
	# Fallback para móveis sem consulta de nível: decide pelo impacto do preço retornado.
	var espaco_cesta: int = CAPACIDADE_MAXIMA_CESTA - itens_cesta.size()
	var espaco_item: int = LIMITE_POR_PRODUTO - _quantidade_produto_na_cesta(nome_produto)
	if espaco_cesta <= 0 or espaco_item <= 0:
		_procurar_outro_produto_ou_caixa()
		return
	var preco_mercado: float = _obter_preco_mercado(nome_produto)
	if preco_mercado <= 0.0:
		_processar_compra_padrao_sem_nivel(movel, nome_produto, preco)
		return
	var impacto: int = calcular_impacto_vendas(preco, preco_mercado)
	if impacto <= IMPACTO_MINIMO:
		_mostrar_reacao(REACAO_MUITO_CARO, COR_REACAO_MUITO_CARO)
		_rejeitar_compra_e_seguir(movel)
		return
	var quantidade_desejada: int = 0
	if impacto < 0:
		_mostrar_reacao(REACAO_MEIO_CARO, COR_REACAO_MEIO_CARO)
		var chance_caro: float = CHANCE_COMPRA_MEIO_CARO * clampf(1.0 + float(impacto) / 100.0, 0.05, 1.0)
		if randf() >= chance_caro:
			_rejeitar_compra_e_seguir(movel)
			return
		quantidade_desejada = 1
	elif impacto == 0:
		_mostrar_reacao(REACAO_PRECO_BOM, COR_REACAO_PRECO_BOM)
		quantidade_desejada = randi_range(QUANTIDADE_MINIMA_PRECO_BOM, QUANTIDADE_MAXIMA_PRECO_BOM)
	else:
		var chance_promocao: float = clampf(
			CHANCE_BASE_ABAIXO_MERCADO + GANHO_CHANCE_POR_IMPACTO * float(impacto),
			CHANCE_BASE_ABAIXO_MERCADO,
			CHANCE_MAXIMA_ABAIXO_MERCADO
		)
		if randf() >= chance_promocao:
			_rejeitar_compra_e_seguir(movel)
			return
		if impacto >= LIMIAR_IMPACTO_PROMOCAO:
			_mostrar_reacao(REACAO_PROMOCAO, COR_REACAO_PROMOCAO)
		else:
			_mostrar_reacao(REACAO_PRECO_BOM, COR_REACAO_PRECO_BOM)
		quantidade_desejada = randi_range(QUANTIDADE_MINIMA_PROMOCAO, QUANTIDADE_MAXIMA_PROMOCAO)
	var pegos: int = _registrar_unidades_sem_nivel(nome_produto, preco, quantidade_desejada)
	if pegos > 0:
		_continuar_apos_compra_padrao()
	else:
		_rejeitar_compra_e_seguir(movel)


func _processar_compra_padrao_sem_nivel(movel: Variant, nome_produto: String, preco: float) -> void:
	var quantidade_desejada: int = randi_range(1, LIMITE_POR_PRODUTO)
	var pegos: int = _registrar_unidades_sem_nivel(nome_produto, preco, quantidade_desejada)
	if pegos > 0:
		_continuar_apos_compra_padrao()
	else:
		_rejeitar_compra_e_seguir(movel)


func _registrar_unidades_sem_nivel(nome_produto: String, preco: float, quantidade_desejada: int) -> int:
	var pegos: int = 0
	while pegos < quantidade_desejada:
		if itens_cesta.size() >= CAPACIDADE_MAXIMA_CESTA:
			break
		if _quantidade_produto_na_cesta(nome_produto) >= LIMITE_POR_PRODUTO:
			break
		_registrar_item(nome_produto, preco)
		pegos += 1
	return pegos


func _tentar_pegar_unidades(movel: Variant, indice_nivel: int, nome_produto: String, quantidade_desejada: int) -> int:
	var espaco_cesta: int = CAPACIDADE_MAXIMA_CESTA - itens_cesta.size()
	var espaco_item: int = LIMITE_POR_PRODUTO - _quantidade_produto_na_cesta(nome_produto)
	if espaco_cesta <= 0 or espaco_item <= 0:
		return 0
	var estoque_nivel: int = 0
	if movel != null:
		var objeto: Object = movel as Object
		if objeto != null and objeto.has_method("obter_quantidade_no_nivel"):
			estoque_nivel = int(objeto.call("obter_quantidade_no_nivel", indice_nivel))
	var limite: int = mini(quantidade_desejada, mini(estoque_nivel, mini(espaco_item, espaco_cesta)))
	if limite <= 0:
		return 0
	var pegos: int = 0
	while pegos < limite:
		var resultado: Dictionary = _retirar_produto_do_nivel(movel, indice_nivel)
		if not bool(resultado.get("sucesso", false)):
			break
		var nome_resultado: String = str(resultado.get("nome", nome_produto))
		var preco_resultado: float = float(resultado.get("preco", 0.0))
		if nome_resultado != nome_produto:
			break
		_registrar_item(nome_resultado, preco_resultado)
		pegos += 1
	return pegos


func _rejeitar_compra_e_seguir(movel: Variant) -> void:
	_marcar_movel_recusado(movel)
	_procurar_outro_produto_ou_caixa()


func _ir_para_caixa() -> void:
	_caixa = get_tree().get_first_node_in_group("caixa")
	if _caixa == null:
		iniciar_saida()
		return
	estado = Estado.INDO_CAIXA
	_usando_corredor = false
	_caixa.entrar_na_fila(self)


func _processar_indo_caixa(delta: float) -> void:
	if _caixa == null or not is_instance_valid(_caixa):
		_caixa = null
		iniciar_saida()
		return

	var indice: int = int(_caixa.indice_na_fila(self))
	if indice < 0:
		indice = int(_caixa.entrar_na_fila(self))

	if not _usando_corredor:
		var alvo_corredor: Vector3 = _caixa.ponto_aproximacao()
		_mover_para(alvo_corredor, delta)
		if _distancia_horizontal(alvo_corredor) <= TOLERANCIA_CORREDOR:
			_usando_corredor = true
		return

	var alvo_fila: Vector3 = _obter_ponto_fila_caixa(_caixa, indice)
	_mover_para(alvo_fila, delta)
	if indice == 0 and _distancia_horizontal(alvo_fila) <= TOLERANCIA_CHEGADA:
		estado = Estado.AGUARDANDO_CAIXA


func _processar_aguardando_caixa(delta: float) -> void:
	if _caixa == null or not is_instance_valid(_caixa):
		_caixa = null
		iniciar_saida()
		return

	var indice: int = int(_caixa.indice_na_fila(self))
	if indice < 0:
		indice = int(_caixa.entrar_na_fila(self))
	if indice > 0:
		estado = Estado.INDO_CAIXA
		_usando_corredor = true
		return

	_mover_para(_obter_ponto_fila_caixa(_caixa, 0), delta)


func _entrar_em_espera_sem_estoque() -> void:
	_prateleira_alvo = null
	_tempo_sem_estoque = TEMPO_SEM_ESTOQUE
	estado = Estado.SEM_ESTOQUE


func _processar_sem_estoque(delta: float) -> void:
	_tempo_sem_estoque -= delta
	if _tempo_sem_estoque <= 0.0:
		iniciar_saida()


func _processar_saindo(delta: float) -> void:
	if not _caminho_saida.is_empty():
		var ponto_saida_interno: Vector3 = _caminho_saida[0]
		_mover_para(ponto_saida_interno, delta)
		if _distancia_horizontal(ponto_saida_interno) <= TOLERANCIA_CHEGADA:
			_caminho_saida.remove_at(0)
		return
	_mover_para(ponto_saida, delta)
	if _distancia_horizontal(ponto_saida) <= TOLERANCIA_CHEGADA:
		queue_free()


func tem_itens() -> bool:
	return not itens_cesta.is_empty()


func valor_total() -> float:
	var total: float = 0.0
	for item in itens_cesta:
		total += float(item.get("preco", 0.0))
	return total


func esta_no_balcao() -> bool:
	return estado == Estado.AGUARDANDO_CAIXA


func _obter_ponto_fila_caixa(caixa: Variant, indice: int) -> Vector3:
	if caixa == null or not is_instance_valid(caixa):
		return global_position
	var objeto: Object = caixa as Object
	if objeto == null:
		return global_position
	if objeto.has_method("obter_ponto_fila"):
		var ponto_variant: Variant = objeto.call("obter_ponto_fila", indice)
		if typeof(ponto_variant) == TYPE_VECTOR3:
			return ponto_variant as Vector3
	if objeto.has_method("posicao_na_fila"):
		var ponto_fila_variant: Variant = objeto.call("posicao_na_fila", indice)
		if typeof(ponto_fila_variant) == TYPE_VECTOR3:
			return ponto_fila_variant as Vector3
	return global_position


## Chamado pelo caixa depois de receber o pagamento.
func iniciar_saida() -> void:
	if _caixa != null and is_instance_valid(_caixa):
		if global_position.z < 10.1 and _caixa.has_method("obter_ponto_saida_caixa"):
			var saida_variant: Variant = _caixa.call("obter_ponto_saida_caixa")
			if typeof(saida_variant) == TYPE_VECTOR3:
				_ponto_saida_caixa_atual = saida_variant as Vector3
				_tem_saida_caixa = true
		_caixa.remover_da_fila(self)
	_caixa = null
	_prateleira_alvo = null
	itens_cesta.clear()
	_caminho_saida.clear()
	# Com cestinha emprestada, volta ao suporte ao lado da porta antes de sair.
	if _cesta_obtida:
		var suporte = _obter_suporte_cestinhas()
		if (
			suporte != null
			and suporte.has_method("devolver_cestinha")
			and suporte.has_method("obter_ponto_uso")
			and global_position.z < 10.1
		):
			estado = Estado.DEVOLVENDO_CESTINHA
			return
		_limpar_cesta_carregada()
	_preparar_caminho_saida()
	estado = Estado.SAINDO


func _preparar_caminho_saida() -> void:
	_caminho_saida.clear()
	# Se ainda está dentro da loja, passa pelo vão da porta; se já está na
	# calçada, segue direto para a extremidade lateral.
	if global_position.z < 10.1:
		if _tem_saida_caixa:
			_caminho_saida.append(_ponto_saida_caixa_atual)
		_caminho_saida.append(PORTA_INTERNA)
		_caminho_saida.append(PORTA_EXTERNA)
	_tem_saida_caixa = false


func _processar_devolvendo_cestinha(delta: float) -> void:
	var suporte = _obter_suporte_cestinhas()
	if suporte == null or not suporte.has_method("devolver_cestinha") or not suporte.has_method("obter_ponto_uso"):
		_limpar_cesta_carregada()
		_preparar_caminho_saida()
		estado = Estado.SAINDO
		return

	var alvo_cesta: Vector3 = suporte.obter_ponto_uso()
	_mover_para(alvo_cesta, delta)
	if _distancia_horizontal(alvo_cesta) > TOLERANCIA_CHEGADA:
		return

	suporte.devolver_cestinha()
	_limpar_cesta_carregada()
	_preparar_caminho_saida()
	estado = Estado.SAINDO


func _mover_para(alvo: Vector3, delta: float) -> void:
	var destino: Vector3 = Vector3(alvo.x, global_position.y, alvo.z)
	var delta_destino: Vector3 = destino - global_position
	delta_destino.y = 0.0
	var distancia: float = delta_destino.length()
	var direcao_desejada: Vector3 = Vector3.ZERO
	if distancia > 0.02:
		direcao_desejada = delta_destino / distancia

	if _ultimo_alvo_movimento.distance_to(alvo) > 0.5:
		_ultimo_alvo_movimento = alvo
		_tempo_desvio = 0.0
		_obstaculo_desvio_id = 0
		_tempo_sem_progresso = 0.0

	var direcao_movimento: Vector3 = direcao_desejada
	if _tempo_desvio > 0.0 and direcao_desejada.length_squared() > 0.0001:
		_tempo_desvio = maxf(_tempo_desvio - delta, 0.0)
		if _direcao_desvio.length_squared() > 0.0001:
			var combinada: Vector3 = _direcao_desvio * 0.9 + direcao_desejada * 0.35
			if combinada.length_squared() > 0.0001:
				direcao_movimento = combinada.normalized()

	if direcao_movimento.length_squared() > 0.0001:
		var angulo: float = atan2(-direcao_movimento.x, -direcao_movimento.z)
		rotation.y = lerp_angle(rotation.y, angulo, clampf(delta * 8.0, 0.0, 1.0))
		velocity.x = direcao_movimento.x * VELOCIDADE
		velocity.z = direcao_movimento.z * VELOCIDADE
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	if not is_on_floor():
		velocity.y -= GRAVIDADE * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	var posicao_antes: Vector3 = global_position
	move_and_slide()
	_processar_colisoes_desvio(direcao_desejada)

	if distancia > TOLERANCIA_CHEGADA and direcao_desejada.length_squared() > 0.0001:
		var deslocamento: Vector3 = global_position - posicao_antes
		deslocamento.y = 0.0
		if deslocamento.length() < VELOCIDADE * delta * 0.2:
			_tempo_sem_progresso += delta
			if _tempo_sem_progresso >= INTERVALO_BLOQUEIO_DESVIO:
				_tempo_sem_progresso = 0.0
				_iniciar_desvio_generico(direcao_desejada)
		else:
			_tempo_sem_progresso = 0.0
	else:
		_tempo_sem_progresso = 0.0


func _processar_colisoes_desvio(direcao_desejada: Vector3) -> void:
	if direcao_desejada.length_squared() < 0.0001:
		return
	var total_colisoes: int = get_slide_collision_count()
	for i in range(total_colisoes):
		var colisao: KinematicCollision3D = get_slide_collision(i)
		if colisao == null:
			continue
		var colisor_variant: Variant = colisao.get_collider()
		if not (colisor_variant is Object):
			continue
		var colisor: Object = colisor_variant as Object
		if _eh_obstaculo_de_moveis(colisor):
			var obstaculo: Node3D = colisor as Node3D
			var normal_colisao: Vector3 = colisao.get_normal()
			_iniciar_desvio_para_obstaculo(obstaculo, normal_colisao, direcao_desejada)
			break


func _eh_obstaculo_de_moveis(objeto: Object) -> bool:
	if objeto == null or not (objeto is Node3D):
		return false
	var no: Node3D = objeto as Node3D
	if (
		no.is_in_group("caixa")
		or no.is_in_group("prateleira")
		or no.is_in_group("geladeira")
		or no.is_in_group("movel_estoque")
	):
		return true
	var pai: Node = no.get_parent()
	if pai is Node3D:
		var pai_3d: Node3D = pai as Node3D
		if pai_3d.is_in_group("prateleira") or pai_3d.is_in_group("geladeira"):
			return true
	return false


func _iniciar_desvio_para_obstaculo(obstaculo: Node3D, normal_colisao: Vector3, direcao_desejada: Vector3) -> void:
	var id_obstaculo: int = 0
	if obstaculo != null and is_instance_valid(obstaculo):
		id_obstaculo = obstaculo.get_instance_id()
	# Mantém o mesmo lado de contorno enquanto o obstáculo continua bloqueando,
	# evitando oscilar de um lado para o outro no meio da face.
	if id_obstaculo != 0 and id_obstaculo == _obstaculo_desvio_id and _tempo_desvio > 0.0 and _direcao_desvio.length_squared() > 0.0001:
		_tempo_desvio = maxf(_tempo_desvio, TEMPO_DESVIO_LATERAL)
		return

	var normal: Vector3 = Vector3(normal_colisao.x, 0.0, normal_colisao.z)
	if normal.length_squared() < 0.0001:
		if obstaculo != null and is_instance_valid(obstaculo):
			var centro: Vector3 = Vector3(obstaculo.global_position.x, global_position.y, obstaculo.global_position.z)
			normal = global_position - centro
			normal.y = 0.0
	if normal.length_squared() < 0.0001:
		_iniciar_desvio_generico(direcao_desejada)
		return
	normal = normal.normalized()
	var tangente: Vector3 = Vector3(-normal.z, 0.0, normal.x)
	if tangente.length_squared() < 0.0001:
		_iniciar_desvio_generico(direcao_desejada)
		return
	tangente = tangente.normalized()
	var alinhamento: float = tangente.dot(direcao_desejada)
	if absf(alinhamento) >= 0.35:
		if alinhamento < 0.0:
			tangente = -tangente
	elif obstaculo != null and is_instance_valid(obstaculo):
		var deslocamento_centro: Vector3 = global_position - obstaculo.global_position
		deslocamento_centro.y = 0.0
		var projecao: float = deslocamento_centro.dot(tangente)
		if absf(projecao) >= 0.15:
			if projecao < 0.0:
				tangente = -tangente
		else:
			var direita: Vector3 = obstaculo.global_transform.basis.x
			direita.y = 0.0
			if direita.length_squared() < 0.0001:
				direita = Vector3(1.0, 0.0, 0.0)
			direita = direita.normalized()
			if tangente.dot(direita) < 0.0:
				tangente = -tangente
	_direcao_desvio = tangente
	_obstaculo_desvio_id = id_obstaculo
	_tempo_desvio = maxf(_tempo_desvio, TEMPO_DESVIO_LATERAL)


func _iniciar_desvio_generico(direcao_desejada: Vector3) -> void:
	if direcao_desejada.length_squared() < 0.0001:
		return
	if _direcao_desvio.length_squared() > 0.0001 and _tempo_desvio > 0.0:
		_direcao_desvio = -_direcao_desvio
	else:
		var perpendicular: Vector3 = Vector3(-direcao_desejada.z, 0.0, direcao_desejada.x).normalized()
		_direcao_desvio = perpendicular * _sinal_desvio_alternado
		_sinal_desvio_alternado = -_sinal_desvio_alternado
	_obstaculo_desvio_id = 0
	_tempo_desvio = TEMPO_DESVIO_LATERAL


func _distancia_horizontal(alvo: Vector3) -> float:
	var diferenca: Vector3 = Vector3(alvo.x - global_position.x, 0.0, alvo.z - global_position.z)
	return diferenca.length()


func _montar_corpo() -> void:
	var malha: MeshInstance3D = null
	for filho in get_children():
		if filho is MeshInstance3D:
			malha = filho
			break

	if malha == null:
		malha = MeshInstance3D.new()
		malha.name = "Corpo"
		malha.position = Vector3(0.0, ALTURA_CORPO * 0.5, 0.0)
		add_child(malha)

	if malha.mesh == null:
		var capsula_mesh: CapsuleMesh = CapsuleMesh.new()
		capsula_mesh.radius = RAIO_CORPO
		capsula_mesh.height = ALTURA_CORPO
		malha.mesh = capsula_mesh

	if malha.material_override == null:
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = CORES[randi() % CORES.size()]
		material.roughness = 0.9
		malha.material_override = material


func _montar_colisao() -> void:
	for filho in get_children():
		if filho is CollisionShape3D:
			return

	var colisao: CollisionShape3D = CollisionShape3D.new()
	colisao.name = "Colisao"
	var capsula: CapsuleShape3D = CapsuleShape3D.new()
	capsula.radius = RAIO_CORPO
	capsula.height = ALTURA_CORPO
	colisao.shape = capsula
	colisao.position = Vector3(0.0, ALTURA_CORPO * 0.5, 0.0)
	add_child(colisao)


func _montar_cesta_carregada() -> void:
	if _cesta_carregada != null:
		return

	_cesta_carregada = Node3D.new()
	_cesta_carregada.name = "CestaCarregada"
	_cesta_carregada.position = POSICAO_CESTA_LOCAL
	_cesta_carregada.visible = false
	add_child(_cesta_carregada)

	# Cesta aberta em vermelho, com base e paredes finas para mostrar os produtos.
	_criar_bloco_cesta("Base", Vector3(0.32, 0.025, 0.20), Vector3(0.0, 0.0125, 0.0), COR_CESTA, _cesta_carregada)
	_criar_bloco_cesta("ParedeFrente", Vector3(0.34, 0.115, 0.015), Vector3(0.0, 0.075, -0.11), COR_CESTA, _cesta_carregada)
	_criar_bloco_cesta("ParedeTras", Vector3(0.34, 0.115, 0.015), Vector3(0.0, 0.075, 0.11), COR_CESTA, _cesta_carregada)
	_criar_bloco_cesta("ParedeEsquerda", Vector3(0.015, 0.115, 0.22), Vector3(-0.17, 0.075, 0.0), COR_CESTA, _cesta_carregada)
	_criar_bloco_cesta("ParedeDireita", Vector3(0.015, 0.115, 0.22), Vector3(0.17, 0.075, 0.0), COR_CESTA, _cesta_carregada)
	_criar_bloco_cesta("BordaFrente", Vector3(0.365, 0.022, 0.025), Vector3(0.0, 0.14, -0.11), COR_CESTA_BORDA, _cesta_carregada)
	_criar_bloco_cesta("BordaTras", Vector3(0.365, 0.022, 0.025), Vector3(0.0, 0.14, 0.11), COR_CESTA_BORDA, _cesta_carregada)
	_criar_bloco_cesta("BordaEsquerda", Vector3(0.025, 0.022, 0.245), Vector3(-0.17, 0.14, 0.0), COR_CESTA_BORDA, _cesta_carregada)
	_criar_bloco_cesta("BordaDireita", Vector3(0.025, 0.022, 0.245), Vector3(0.17, 0.14, 0.0), COR_CESTA_BORDA, _cesta_carregada)
	# Alça dobrada junto à traseira (lado do corpo do cliente).
	_criar_bloco_cesta("AlcaPosteEsquerdo", Vector3(0.016, 0.10, 0.02), Vector3(-0.10, 0.19, 0.115), COR_CESTA_ALCA, _cesta_carregada)
	_criar_bloco_cesta("AlcaPosteDireito", Vector3(0.016, 0.10, 0.02), Vector3(0.10, 0.19, 0.115), COR_CESTA_ALCA, _cesta_carregada)
	_criar_bloco_cesta("AlcaPegador", Vector3(0.216, 0.018, 0.022), Vector3(0.0, 0.24, 0.115), COR_CESTA_ALCA, _cesta_carregada)

	_produtos_cesta = Node3D.new()
	_produtos_cesta.name = "ProdutosCesta"
	_produtos_cesta.position = Vector3(0.0, 0.045, 0.0)
	_cesta_carregada.add_child(_produtos_cesta)


func _adicionar_item_cesta(nome: String) -> void:
	if not _cesta_obtida or _produtos_cesta == null:
		return
	var indice: int = _produtos_cesta.get_child_count()
	if indice >= MAX_ITENS_VISIVEIS_CESTA:
		return
	var mini: Node3D = _criar_mini_produto(nome)
	mini.name = "ItemCesta%d" % (indice + 1)
	var camada: int = int(indice / ITENS_POR_CAMADA_CESTA)
	var posicao_camada: int = indice % ITENS_POR_CAMADA_CESTA
	var x_inicial: float = -ESPACAMENTO_ITENS_CESTA * float(ITENS_POR_CAMADA_CESTA - 1) * 0.5
	var posicao_x: float = x_inicial + float(posicao_camada) * ESPACAMENTO_ITENS_CESTA
	var posicao_y: float = float(camada) * ALTURA_CAMADA_CESTA
	mini.position = Vector3(posicao_x, posicao_y, 0.0)
	mini.rotation = Vector3(0.0, PI, 0.0)
	_produtos_cesta.add_child(mini)


func _limpar_cesta_carregada() -> void:
	_cesta_obtida = false
	if _produtos_cesta != null:
		for filho in _produtos_cesta.get_children():
			_produtos_cesta.remove_child(filho)
			filho.queue_free()
	if _cesta_carregada != null:
		_cesta_carregada.visible = false


func _criar_mini_produto(nome: String) -> Node3D:
	var raiz: Node3D = Node3D.new()
	match nome:
		"Óleo 900ml":
			_criar_mini_garrafa(
				raiz,
				nome,
				0.021,
				0.132,
				0.032,
				0.043,
				Color(0.90, 0.69, 0.14),
				Color(0.86, 0.20, 0.16)
			)
		"Refrigerante 2L":
			_criar_mini_garrafa(
				raiz,
				nome,
				0.028,
				0.152,
				0.040,
				0.053,
				Color(0.55, 0.30, 0.08),
				Color(0.82, 0.16, 0.16)
			)
		"Arroz 1kg":
			_criar_mini_pacote(raiz, nome, Vector3(0.070, 0.105, 0.038), Color(0.93, 0.92, 0.88))
		"Feijão 1kg":
			_criar_mini_pacote(raiz, nome, Vector3(0.072, 0.104, 0.038), Color(0.45, 0.27, 0.16))
		"Café 500g":
			_criar_mini_pacote(raiz, nome, Vector3(0.060, 0.102, 0.042), Color(0.14, 0.11, 0.10))
		"Leite 1L":
			_criar_mini_pacote(raiz, nome, Vector3(0.052, 0.134, 0.052), Color(0.93, 0.96, 0.99))
		_:
			_criar_mini_pacote(raiz, nome, Vector3(0.070, 0.105, 0.038), Color(0.70, 0.70, 0.70))
	return raiz


func _criar_mini_pacote(raiz: Node3D, nome: String, tamanho: Vector3, cor: Color) -> void:
	_criar_bloco_cesta("Corpo", tamanho, Vector3(0.0, tamanho.y * 0.5, 0.0), cor, raiz, 0.82)
	var largura_rotulo: float = tamanho.x * 0.82
	var altura_rotulo: float = largura_rotulo / 0.75
	if altura_rotulo > tamanho.y * 0.86:
		altura_rotulo = tamanho.y * 0.86
		largura_rotulo = altura_rotulo * 0.75
	_criar_painel_mini(
		raiz,
		nome,
		Vector3(largura_rotulo, altura_rotulo, 0.003),
		Vector3(0.0, tamanho.y * 0.53, tamanho.z * 0.5 + 0.0005)
	)


func _criar_mini_garrafa(
	raiz: Node3D,
	nome: String,
	raio: float,
	altura: float,
	largura_rotulo: float,
	altura_rotulo: float,
	cor_corpo: Color,
	cor_tampa: Color
) -> void:
	_criar_cilindro_mini(
		"Corpo",
		raio * 0.95,
		raio,
		altura,
		Vector3(0.0, altura * 0.5, 0.0),
		cor_corpo,
		raiz
	)
	var altura_gargalo: float = altura * 0.10
	_criar_cilindro_mini(
		"Gargalo",
		raio * 0.50,
		raio * 0.62,
		altura_gargalo,
		Vector3(0.0, altura + altura_gargalo * 0.5, 0.0),
		cor_corpo,
		raiz
	)
	var altura_tampa: float = altura * 0.11
	_criar_cilindro_mini(
		"Tampa",
		raio * 0.55,
		raio * 0.55,
		altura_tampa,
		Vector3(0.0, altura + altura_gargalo + altura_tampa * 0.5, 0.0),
		cor_tampa,
		raiz
	)
	_criar_painel_mini(
		raiz,
		nome,
		Vector3(largura_rotulo, altura_rotulo, 0.003),
		Vector3(0.0, altura * 0.45, raio)
	)


func _criar_painel_mini(raiz: Node3D, produto: String, tamanho: Vector3, posicao: Vector3) -> void:
	var painel: MeshInstance3D = MeshInstance3D.new()
	painel.name = "Rotulo"
	var caixa: BoxMesh = BoxMesh.new()
	caixa.size = tamanho
	painel.mesh = caixa
	painel.position = posicao
	painel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	painel.material_override = TexturasProcedurais.material_rotulo_produto(produto)
	raiz.add_child(painel)


func _criar_cilindro_mini(nome: String, raio_topo: float, raio_base: float, altura: float, posicao: Vector3, cor: Color, pai: Node3D) -> MeshInstance3D:
	var malha: MeshInstance3D = MeshInstance3D.new()
	malha.name = nome
	var cilindro: CylinderMesh = CylinderMesh.new()
	cilindro.top_radius = raio_topo
	cilindro.bottom_radius = raio_base
	cilindro.height = altura
	cilindro.radial_segments = 8
	cilindro.rings = 1
	malha.mesh = cilindro
	malha.position = posicao
	malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	malha.material_override = _obter_material_cor(cor, 0.40)
	pai.add_child(malha)
	return malha


func _criar_bloco_cesta(nome: String, tamanho: Vector3, posicao: Vector3, cor: Color, pai: Node3D, rugosidade: float = 0.65) -> MeshInstance3D:
	var bloco: MeshInstance3D = MeshInstance3D.new()
	bloco.name = nome
	var caixa: BoxMesh = BoxMesh.new()
	caixa.size = tamanho
	bloco.mesh = caixa
	bloco.position = posicao
	bloco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bloco.material_override = _obter_material_cor(cor, rugosidade)
	pai.add_child(bloco)
	return bloco


func _obter_material_cor(cor: Color, rugosidade: float) -> StandardMaterial3D:
	var chave: String = "%s_%.2f" % [cor.to_html(false), rugosidade]
	if _cache_materiais.has(chave):
		return _cache_materiais[chave] as StandardMaterial3D
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = cor
	material.roughness = rugosidade
	material.metallic = 0.0
	_cache_materiais[chave] = material
	return material
