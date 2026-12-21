extends RefCounted
## Catálogo único de produtos do jogo: nomes, marcas paródia, categorias,
## unidades por fardo, custos de atacado, preços de mercado, elasticidade e cores.
## Todos os sistemas (computador, cliente, caixa, prateleira, caminhão e save)
## devem consultar este arquivo como fonte de verdade.

const PRODUTO_ARROZ_ANTIGO: String = "Arroz 5kg"
const PRODUTO_ARROZ_NOVO: String = "Arroz 1kg"
const PRODUTO_FARDO_INICIAL: String = "Feijão 1kg"
const CATEGORIA_PADRAO: String = "secos"
const CATEGORIA_SECOS: String = "secos"
const CATEGORIA_FRIOS: String = "frios"
const UNIDADES_POR_CAIXA: int = 6
const PRECO_PADRAO_FALLBACK: float = 15.0
const PASSO_PRECO: float = 0.25
const PRECO_MINIMO: float = 1.0
const PRECO_MAXIMO: float = 999.0

## Elasticidade de preço: cada 2% de desconto vira +1% nas vendas (até +50%).
## Acima do mercado: até +15% gera impacto proporcional; acima de +20% zera as vendas.
const IMPACTO_MINIMO: int = -100
const IMPACTO_MAXIMO: int = 50
const LIMITE_EXCESSO_MERCADO: float = 20.0
const FAIXA_EXCESSO_PROPORCIONAL: float = 15.0

## Cores oficiais dos produtos/caixas.
const COR_ARROZ: Color = Color(0.93, 0.92, 0.88)
const COR_FEIJAO: Color = Color(0.45, 0.27, 0.16)
const COR_CAFE: Color = Color(0.14, 0.11, 0.10)
const COR_LEITE: Color = Color(0.62, 0.82, 0.96)
const COR_REFRIGERANTE: Color = Color(0.25, 0.72, 0.38)
const COR_OLEO: Color = Color(0.94, 0.76, 0.18)
const COR_CAIXA: Color = Color(0.72, 0.52, 0.3)
const COR_CAIXA_PADRAO: Color = COR_CAIXA

## Tabela oficial de produtos.
## - "custo": valor do fardo no atacado
## - "preco": preço de venda inicial (referência de mercado)
## - "mercado": preço de mercado usado no cálculo de impacto nas vendas
## - "unidades": unidades por fardo/caixa
## - "categoria": "secos" (estante) ou "frios" (geladeira)
## - "cor": cor característica do produto/caixa
const CATALOGO: Array[Dictionary] = [
	{
		"nome": "Arroz 1kg",
		"marca": "Arroz Talon",
		"custo": 100.0,
		"preco": 12.0,
		"mercado": 12.0,
		"unidades": 30,
		"categoria": "secos",
		"cor": COR_ARROZ,
	},
	{
		"nome": "Feijão 1kg",
		"marca": "Feijão Kikaldo",
		"custo": 48.0,
		"preco": 16.0,
		"mercado": 16.0,
		"unidades": 10,
		"categoria": "secos",
		"cor": COR_FEIJAO,
	},
	{
		"nome": "Café 500g",
		"marca": "Café Pilãozinho",
		"custo": 520.0,
		"preco": 75.0,
		"mercado": 75.0,
		"unidades": 20,
		"categoria": "secos",
		"cor": COR_CAFE,
	},
	{
		"nome": "Óleo 900ml",
		"marca": "Óleo Soyasol",
		"custo": 182.0,
		"preco": 28.0,
		"mercado": 28.0,
		"unidades": 20,
		"categoria": "secos",
		"cor": COR_OLEO,
	},
	{
		"nome": "Leite 1L",
		"marca": "Leite Italacão",
		"custo": 85.0,
		"preco": 22.0,
		"mercado": 22.0,
		"unidades": 12,
		"categoria": "frios",
		"cor": COR_LEITE,
	},
	{
		"nome": "Refrigerante 2L",
		"marca": "Refrigerante Kuatão",
		"custo": 42.0,
		"preco": 22.0,
		"mercado": 22.0,
		"unidades": 6,
		"categoria": "frios",
		"cor": COR_REFRIGERANTE,
	},
]


## Retorna a tabela completa de produtos.
static func obter_catalogo() -> Array[Dictionary]:
	return CATALOGO


## Converte nomes legados (ex.: "Arroz 5kg") para o nome atual do catálogo.
static func normalizar_nome(nome: String) -> String:
	if nome == PRODUTO_ARROZ_ANTIGO:
		return PRODUTO_ARROZ_NOVO
	return nome


## Busca a configuração completa de um produto (dicionário vazio se desconhecido).
static func obter_produto(nome: String) -> Dictionary:
	var nome_normalizado: String = normalizar_nome(nome)
	for produto: Dictionary in CATALOGO:
		if str(produto.get("nome", "")) == nome_normalizado:
			return produto
	return {}


## Lista com os nomes oficiais de todos os produtos na ordem do catálogo.
static func obter_nomes() -> Array[String]:
	var nomes: Array[String] = []
	for produto: Dictionary in CATALOGO:
		nomes.append(str(produto.get("nome", "")))
	return nomes


## Unidades por fardo/caixa do produto (fallback: UNIDADES_POR_CAIXA).
static func obter_unidades(nome: String) -> int:
	var produto: Dictionary = obter_produto(nome)
	if produto.is_empty():
		return UNIDADES_POR_CAIXA
	return int(produto.get("unidades", UNIDADES_POR_CAIXA))


## Mapa nome do produto -> unidades por fardo/caixa.
static func obter_unidades_por_produto() -> Dictionary:
	var mapa: Dictionary = {}
	for produto: Dictionary in CATALOGO:
		mapa[str(produto.get("nome", ""))] = int(produto.get("unidades", UNIDADES_POR_CAIXA))
	return mapa


## Valor do fardo no atacado.
static func obter_custo_fardo(nome: String) -> float:
	var produto: Dictionary = obter_produto(nome)
	if produto.is_empty():
		return 0.0
	return float(produto.get("custo", 0.0))


## Custo unitário do produto (valor do fardo dividido pelas unidades).
static func obter_custo_unitario(nome: String) -> float:
	var produto: Dictionary = obter_produto(nome)
	if produto.is_empty():
		return 0.0
	var unidades: int = int(produto.get("unidades", UNIDADES_POR_CAIXA))
	if unidades <= 0:
		return 0.0
	return float(produto.get("custo", 0.0)) / float(unidades)


## Preço de venda inicial/padrão do produto.
static func obter_preco_padrao(nome: String) -> float:
	var produto: Dictionary = obter_produto(nome)
	if produto.is_empty():
		return PRECO_PADRAO_FALLBACK
	return float(produto.get("preco", PRECO_PADRAO_FALLBACK))


## Preço de mercado oficial do produto (referência do impacto nas vendas).
static func obter_preco_mercado(nome: String) -> float:
	var produto: Dictionary = obter_produto(nome)
	if produto.is_empty():
		return 0.0
	var preco_sugerido: float = float(produto.get("preco", PRECO_PADRAO_FALLBACK))
	return float(produto.get("mercado", preco_sugerido))


## Mapa nome do produto -> preço de mercado.
static func obter_precos_mercado() -> Dictionary:
	var mapa: Dictionary = {}
	for produto: Dictionary in CATALOGO:
		var nome: String = str(produto.get("nome", ""))
		var preco_sugerido: float = float(produto.get("preco", PRECO_PADRAO_FALLBACK))
		mapa[nome] = float(produto.get("mercado", preco_sugerido))
	return mapa


## Categoria do produto ("secos" ou "frios").
static func obter_categoria(nome: String) -> String:
	var produto: Dictionary = obter_produto(nome)
	if produto.is_empty():
		return CATEGORIA_PADRAO
	return str(produto.get("categoria", CATEGORIA_PADRAO))


## Tipo de móvel que expõe o produto: "Geladeira" para frios, "Estante" para secos.
static func obter_movel(nome: String) -> String:
	if obter_categoria(nome) == CATEGORIA_FRIOS:
		return "Geladeira"
	return "Estante"


## Cor característica do produto/caixa.
static func obter_cor(nome: String) -> Color:
	var produto: Dictionary = obter_produto(nome)
	if produto.is_empty():
		return COR_CAIXA
	var cor_variant: Variant = produto.get("cor", COR_CAIXA)
	if typeof(cor_variant) == TYPE_COLOR:
		return cor_variant as Color
	return COR_CAIXA


## Impacto percentual nas vendas comparado ao preço de mercado:
## desconto de ~2% = +1% (até +50%); acima do mercado o impacto é negativo
## e zera (-100%) quando o preço passa de +20% do valor de mercado.
static func calcular_impacto_vendas(preco_atual: float, preco_mercado: float) -> int:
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
