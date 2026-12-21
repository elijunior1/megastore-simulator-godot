extends RefCounted
## Texturas procedurais leves (64x64 e 128x128) geradas em memória uma única vez
## e materiais StandardMaterial3D armazenados em cache. Sem reflexos pesados e
## sem depender de arquivos de imagem externos.

const CatalogoProdutos = preload("res://data/catalogo_produtos.gd")

const TAMANHO_PEQUENO: int = 64
const TAMANHO_MEDIO: int = 128
const LARGURA_ROTULO: int = 96
const ALTURA_ROTULO: int = 128
const TAMANHO_ICONE: int = 48

const COR_REJUNTE_PISO: Color = Color(0.68, 0.70, 0.72)
const COR_AZULEJO_CLARO: Color = Color(0.92, 0.93, 0.92)
const COR_AZULEJO_ESCURO: Color = Color(0.82, 0.86, 0.88)

const COR_CALCADA_BASE: Color = Color(0.77, 0.78, 0.77)
const COR_JUNTA_CALCADA: Color = Color(0.55, 0.57, 0.58)

const COR_ASFALTO_BASE: Color = Color(0.15, 0.15, 0.17)

const COR_PAPELAO_BASE: Color = Color(0.64, 0.45, 0.26)
const COR_FITA_ADESIVA: Color = Color(0.82, 0.72, 0.53)
const COR_BORDA_FITA: Color = Color(0.68, 0.56, 0.38)

const COR_PAREDE_BASE: Color = Color(0.93, 0.91, 0.86)
const COR_RODAPE: Color = Color(0.30, 0.42, 0.55)
const COR_TOPO_RODAPE: Color = Color(0.19, 0.27, 0.37)

const COR_LUMINARIA: Color = Color(1.0, 0.99, 0.95)
const COR_EMISSAO_LED: Color = Color(1.0, 0.98, 0.92)
const COR_VIDRO_VITRINE: Color = Color(0.60, 0.82, 0.96, 0.25)

# Fonte 5x7 desenhada pixel a pixel para os rótulos falsos dos produtos.
const FONTE_PIXEL: Dictionary = {
	"A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
	"C": [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."],
	"D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
	"E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
	"F": ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
	"G": [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".###."],
	"H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"I": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "#####"],
	"J": ["..###", "...#.", "...#.", "...#.", "...#.", "#..#.", ".##.."],
	"K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
	"L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
	"M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
	"N": ["#...#", "##..#", "#.#.#", "#.#.#", "#..##", "#...#", "#...#"],
	"O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
	"Q": [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"],
	"R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
	"S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
	"T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
	"U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"V": ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
	"W": ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "##.##", "#...#"],
	"X": ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"],
	"Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
	"Z": ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
	"0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
	"1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
	"2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
	"3": ["####.", "....#", "....#", ".###.", "....#", "....#", "####."],
	"4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
	"5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
	"6": [".###.", "#....", "#....", "####.", "#...#", "#...#", ".###."],
	"7": ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
	"8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
	"9": [".###.", "#...#", "#...#", ".####", "....#", "....#", ".###."],
	" ": [".....", ".....", ".....", ".....", ".....", ".....", "....."],
}

const ACENTOS_PIXEL: Dictionary = {
	"Ã": ["A", "til"],
	"Ç": ["C", "cedilha"],
	"Á": ["A", "agudo"],
	"É": ["E", "agudo"],
	"Í": ["I", "agudo"],
	"Ó": ["O", "agudo"],
	"Ú": ["U", "agudo"],
}

static var _cache_materiais: Dictionary = {}
static var _cache_icones: Dictionary = {}


## Piso interno do supermercado: azulejos claros quadriculados com rejunte.
static func material_piso_loja() -> StandardMaterial3D:
	if _cache_materiais.has("piso_loja"):
		return _cache_materiais["piso_loja"] as StandardMaterial3D

	var imagem: Image = _gerar_imagem_piso_loja()
	# BoxMesh mapeia cada face em 1/3 x 1/2 do atlas de UV; (15, 10) repete o
	# azulejo 5x em cada eixo no piso 20x20 (azulejos de 1 m).
	var material: StandardMaterial3D = _criar_material_textura(imagem, Vector3(15.0, 10.0, 1.0), 0.78)
	_cache_materiais["piso_loja"] = material
	return material


## Calçada externa: concreto cinza claro com juntas e granulação leve.
static func material_calcada() -> StandardMaterial3D:
	if _cache_materiais.has("calcada"):
		return _cache_materiais["calcada"] as StandardMaterial3D

	var imagem: Image = _gerar_imagem_calcada()
	var material: StandardMaterial3D = _criar_material_textura(imagem, Vector3(34.0, 2.0, 1.0), 0.95)
	_cache_materiais["calcada"] = material
	return material


## Rua de asfalto: textura escura granulada.
static func material_asfalto() -> StandardMaterial3D:
	if _cache_materiais.has("asfalto"):
		return _cache_materiais["asfalto"] as StandardMaterial3D

	var imagem: Image = _gerar_imagem_asfalto()
	var material: StandardMaterial3D = _criar_material_textura(imagem, Vector3(56.0, 4.0, 1.0), 1.0)
	_cache_materiais["asfalto"] = material
	return material


## Papelão das caixas de entrega, com faixa central simulando fita adesiva.
static func material_papelao() -> StandardMaterial3D:
	if _cache_materiais.has("papelao"):
		return _cache_materiais["papelao"] as StandardMaterial3D

	# Escala (3, 2) faz cada face do BoxMesh usar a textura inteira, com a fita
	# adesiva centralizada em todos os lados da caixa.
	var imagem: Image = _gerar_imagem_papelao()
	var material: StandardMaterial3D = _criar_material_textura(imagem, Vector3(3.0, 2.0, 1.0), 0.88)
	_cache_materiais["papelao"] = material
	return material


## Parede interna em tom creme/branco com rodapé azul/cinza na base.
static func material_parede_loja() -> StandardMaterial3D:
	if _cache_materiais.has("parede_loja"):
		return _cache_materiais["parede_loja"] as StandardMaterial3D

	# Repete 4x na horizontal e mostra a textura inteira na altura da parede
	# (face do BoxMesh usa 1/3 em U e 1/2 em V), deixando o rodapé na base.
	var imagem: Image = _gerar_imagem_parede_loja()
	var material: StandardMaterial3D = _criar_material_textura(imagem, Vector3(12.0, 2.0, 1.0), 0.92)
	_cache_materiais["parede_loja"] = material
	return material


## Parede lisa em tom creme (sem rodapé), para vergas e trechos acima das janelas.
static func material_parede_lisa() -> StandardMaterial3D:
	if _cache_materiais.has("parede_lisa"):
		return _cache_materiais["parede_lisa"] as StandardMaterial3D

	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = COR_PAREDE_BASE
	material.roughness = 0.92
	material.metallic = 0.0
	material.metallic_specular = 0.15
	_cache_materiais["parede_lisa"] = material
	return material


## Luminária LED: branco suave com emissão, sem Light3D extra.
static func material_luminaria_led() -> StandardMaterial3D:
	if _cache_materiais.has("luminaria_led"):
		return _cache_materiais["luminaria_led"] as StandardMaterial3D

	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = COR_LUMINARIA
	material.roughness = 0.55
	material.metallic = 0.0
	material.emission_enabled = true
	material.emission = COR_EMISSAO_LED
	material.emission_energy_multiplier = 1.35
	_cache_materiais["luminaria_led"] = material
	return material


## Vidro azulado translúcido para as vitrines da fachada.
static func material_vidro_vitrine() -> StandardMaterial3D:
	if _cache_materiais.has("vidro_vitrine"):
		return _cache_materiais["vidro_vitrine"] as StandardMaterial3D

	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = COR_VIDRO_VITRINE
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.25
	material.metallic = 0.0
	material.metallic_specular = 0.2
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache_materiais["vidro_vitrine"] = material
	return material


static func _criar_material_textura(imagem: Image, escala_uv: Vector3, rugosidade: float) -> StandardMaterial3D:
	imagem.generate_mipmaps()
	var textura: ImageTexture = ImageTexture.create_from_image(imagem)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.albedo_texture = textura
	material.uv1_scale = escala_uv
	material.roughness = rugosidade
	material.metallic = 0.0
	material.metallic_specular = 0.15
	return material


static func _gerar_imagem_piso_loja() -> Image:
	var imagem: Image = Image.create_empty(TAMANHO_MEDIO, TAMANHO_MEDIO, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261
	var lado_azulejo: int = TAMANHO_MEDIO / 4
	for y in range(TAMANHO_MEDIO):
		for x in range(TAMANHO_MEDIO):
			var lx: int = x % lado_azulejo
			var ly: int = y % lado_azulejo
			var cor: Color
			if lx < 2 or ly < 2:
				cor = COR_REJUNTE_PISO
			else:
				var tx: int = x / lado_azulejo
				var ty: int = y / lado_azulejo
				if (tx + ty) % 2 == 0:
					cor = COR_AZULEJO_CLARO
				else:
					cor = COR_AZULEJO_ESCURO
				var variacao: float = (rng.randf() - 0.5) * 0.02
				cor = Color(cor.r + variacao, cor.g + variacao, cor.b + variacao, 1.0)
			imagem.set_pixel(x, y, cor)
	return imagem


static func _gerar_imagem_calcada() -> Image:
	var imagem: Image = Image.create_empty(TAMANHO_MEDIO, TAMANHO_MEDIO, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20262
	var lado_placa: int = TAMANHO_MEDIO / 2
	for y in range(TAMANHO_MEDIO):
		for x in range(TAMANHO_MEDIO):
			var lx: int = x % lado_placa
			var ly: int = y % lado_placa
			var cor: Color
			if lx < 2 or ly < 2:
				cor = COR_JUNTA_CALCADA
			else:
				var variacao: float = (rng.randf() - 0.5) * 0.06
				cor = Color(COR_CALCADA_BASE.r + variacao, COR_CALCADA_BASE.g + variacao, COR_CALCADA_BASE.b + variacao, 1.0)
				if rng.randf() < 0.06:
					cor = cor.darkened(0.08)
			imagem.set_pixel(x, y, cor)
	return imagem


static func _gerar_imagem_asfalto() -> Image:
	var imagem: Image = Image.create_empty(TAMANHO_PEQUENO, TAMANHO_PEQUENO, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20263
	for y in range(TAMANHO_PEQUENO):
		for x in range(TAMANHO_PEQUENO):
			var brilho: float = rng.randf() * 0.05
			if rng.randf() < 0.08:
				brilho += 0.09
			var cor: Color = Color(COR_ASFALTO_BASE.r + brilho, COR_ASFALTO_BASE.g + brilho, COR_ASFALTO_BASE.b + brilho, 1.0)
			imagem.set_pixel(x, y, cor)
	return imagem


static func _gerar_imagem_papelao() -> Image:
	var imagem: Image = Image.create_empty(TAMANHO_PEQUENO, TAMANHO_PEQUENO, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20264
	for y in range(TAMANHO_PEQUENO):
		for x in range(TAMANHO_PEQUENO):
			var cor: Color
			if x >= 25 and x <= 38:
				if x == 25 or x == 38:
					cor = COR_BORDA_FITA
				else:
					cor = COR_FITA_ADESIVA
				var variacao_fita: float = (rng.randf() - 0.5) * 0.02
				cor = Color(cor.r + variacao_fita, cor.g + variacao_fita, cor.b + variacao_fita, 1.0)
			else:
				var variacao: float = (rng.randf() - 0.5) * 0.04
				cor = Color(COR_PAPELAO_BASE.r + variacao, COR_PAPELAO_BASE.g + variacao, COR_PAPELAO_BASE.b + variacao, 1.0)
				if x % 4 == 0:
					cor = cor.darkened(0.03)
			imagem.set_pixel(x, y, cor)
	return imagem


static func _gerar_imagem_parede_loja() -> Image:
	var imagem: Image = Image.create_empty(TAMANHO_MEDIO, TAMANHO_MEDIO, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20265
	# As últimas linhas da imagem (v perto de 1) ficam na base da parede.
	var inicio_rodape: int = TAMANHO_MEDIO - 18
	for y in range(TAMANHO_MEDIO):
		for x in range(TAMANHO_MEDIO):
			var cor: Color
			if y >= inicio_rodape:
				if y <= inicio_rodape + 1:
					cor = COR_TOPO_RODAPE
				else:
					var variacao_rodape: float = (rng.randf() - 0.5) * 0.02
					cor = Color(COR_RODAPE.r + variacao_rodape, COR_RODAPE.g + variacao_rodape, COR_RODAPE.b + variacao_rodape, 1.0)
					if y == TAMANHO_MEDIO - 1:
						cor = cor.darkened(0.12)
			else:
				var variacao: float = (rng.randf() - 0.5) * 0.015
				cor = Color(COR_PAREDE_BASE.r + variacao, COR_PAREDE_BASE.g + variacao, COR_PAREDE_BASE.b + variacao, 1.0)
				if x % 16 == 0:
					cor = cor.darkened(0.025)
			imagem.set_pixel(x, y, cor)
	return imagem


## Rótulo frontal falsificado de um produto (96x128), com faixas e nome próprios.
## O material usa uv1_scale (3, 2) para preencher a face de um BoxMesh fino.
static func material_rotulo_produto(nome: String) -> StandardMaterial3D:
	var nome_normalizado: String = CatalogoProdutos.normalizar_nome(nome)
	var chave: String = "rotulo_produto_" + nome_normalizado
	if _cache_materiais.has(chave):
		return _cache_materiais[chave] as StandardMaterial3D

	var imagem: Image
	match nome_normalizado:
		"Arroz 1kg":
			imagem = _gerar_imagem_rotulo_talon()
		"Feijão 1kg":
			imagem = _gerar_imagem_rotulo_kikaldo()
		"Café 500g":
			imagem = _gerar_imagem_rotulo_pilaozinho()
		"Óleo 900ml":
			imagem = _gerar_imagem_rotulo_soyasol()
		"Leite 1L":
			imagem = _gerar_imagem_rotulo_italacao()
		"Refrigerante 2L":
			imagem = _gerar_imagem_rotulo_kuatao()
		_:
			imagem = _criar_imagem_rotulo(Color(0.86, 0.84, 0.78))
			_desenhar_texto_pixel(imagem, "PRODUTO", 56, Color(0.20, 0.22, 0.26), 1, LARGURA_ROTULO)

	var material: StandardMaterial3D = _criar_material_textura(imagem, Vector3(3.0, 2.0, 1.0), 0.74)
	_cache_materiais[chave] = material
	return material


static func _criar_imagem_rotulo(cor_fundo: Color) -> Image:
	var imagem: Image = Image.create_empty(LARGURA_ROTULO, ALTURA_ROTULO, false, Image.FORMAT_RGBA8)
	imagem.fill_rect(Rect2i(0, 0, LARGURA_ROTULO, ALTURA_ROTULO), cor_fundo)
	return imagem


static func _preencher_retangulo(imagem: Image, x0: int, y0: int, x1: int, y1: int, cor: Color) -> void:
	var xi: int = clampi(x0, 0, imagem.get_width())
	var yi: int = clampi(y0, 0, imagem.get_height())
	var xf: int = clampi(x1, 0, imagem.get_width())
	var yf: int = clampi(y1, 0, imagem.get_height())
	if xf <= xi or yf <= yi:
		return
	imagem.fill_rect(Rect2i(xi, yi, xf - xi, yf - yi), cor)


static func _definir_pixel(imagem: Image, x: int, y: int, cor: Color) -> void:
	if x < 0 or y < 0 or x >= imagem.get_width() or y >= imagem.get_height():
		return
	# Pixels semitransparentes são mesclados sobre a cor de fundo atual.
	if cor.a < 0.999:
		var atual: Color = imagem.get_pixel(x, y)
		var misturada: Color = atual.lerp(cor, cor.a)
		imagem.set_pixel(x, y, Color(misturada.r, misturada.g, misturada.b, 1.0))
	else:
		imagem.set_pixel(x, y, cor)


static func _pintar_pixel_escalado(imagem: Image, x: int, y: int, escala: int, cor: Color) -> void:
	for py in range(escala):
		for px in range(escala):
			_definir_pixel(imagem, x + px, y + py, cor)


static func _desenhar_padrao(imagem: Image, padrao: Array, x_inicio: int, y_topo: int, escala: int, cor: Color) -> void:
	for iy in range(padrao.size()):
		var linha: String = str(padrao[iy])
		for ix in range(linha.length()):
			if linha.substr(ix, 1) == "#":
				_pintar_pixel_escalado(imagem, x_inicio + ix * escala, y_topo + iy * escala, escala, cor)


static func _desenhar_texto_pixel(
	imagem: Image,
	texto: String,
	y_topo: int,
	cor: Color,
	escala: int,
	largura: int,
	cor_sombra: Color = Color(0.0, 0.0, 0.0, 0.0)
) -> void:
	var texto_maiusculo: String = texto.to_upper()
	var total_largura: int = texto_maiusculo.length() * 6 * escala - escala
	var x_inicio: int = int((largura - total_largura) / 2)
	if cor_sombra.a > 0.0:
		_desenhar_texto_base(imagem, texto_maiusculo, x_inicio + escala, y_topo + escala, cor_sombra, escala)
	_desenhar_texto_base(imagem, texto_maiusculo, x_inicio, y_topo, cor, escala)


static func _desenhar_texto_base(imagem: Image, texto: String, x_inicio: int, y_topo: int, cor: Color, escala: int) -> void:
	var x_atual: int = x_inicio
	for i in range(texto.length()):
		var caractere: String = texto.substr(i, 1)
		var base: String = caractere
		var acento: String = ""
		if ACENTOS_PIXEL.has(caractere):
			var dados_acento: Array = ACENTOS_PIXEL[caractere] as Array
			base = str(dados_acento[0])
			acento = str(dados_acento[1])
		var glifo: Array = FONTE_PIXEL.get(base, []) as Array
		if not glifo.is_empty():
			for gy in range(glifo.size()):
				var linha: String = str(glifo[gy])
				for gx in range(linha.length()):
					if linha.substr(gx, 1) == "#":
						_pintar_pixel_escalado(imagem, x_atual + gx * escala, y_topo + gy * escala, escala, cor)
			if acento == "til":
				_desenhar_padrao(imagem, [".##.#", "#.##."], x_atual, y_topo - 2 * escala, escala, cor)
			elif acento == "agudo":
				_desenhar_padrao(imagem, ["...#.", "..#.."], x_atual, y_topo - 2 * escala, escala, cor)
			elif acento == "cedilha":
				_desenhar_padrao(imagem, ["..#..", ".##.."], x_atual, y_topo + 7 * escala, escala, cor)
		x_atual += 6 * escala


static func _gerar_imagem_rotulo_talon() -> Image:
	# Arroz: fundo branco, faixa azul no topo, faixa vermelha e base azul.
	var imagem: Image = _criar_imagem_rotulo(Color(0.95, 0.95, 0.91))
	var azul: Color = Color(0.08, 0.27, 0.64)
	var vermelho: Color = Color(0.78, 0.13, 0.11)
	var creme: Color = Color(0.97, 0.96, 0.90)
	_preencher_retangulo(imagem, 0, 0, LARGURA_ROTULO, 30, azul)
	_preencher_retangulo(imagem, 0, 30, LARGURA_ROTULO, 34, vermelho)
	_preencher_retangulo(imagem, 0, 96, LARGURA_ROTULO, 115, vermelho)
	_preencher_retangulo(imagem, 0, 115, LARGURA_ROTULO, ALTURA_ROTULO, azul)
	# Grãos de arroz estilizados nas laterais da área clara.
	var dourado: Color = Color(0.88, 0.70, 0.24)
	for gx in [16, 74]:
		_preencher_retangulo(imagem, gx, 48, gx + 6, 50, dourado)
		_preencher_retangulo(imagem, gx + 2, 53, gx + 8, 55, dourado)
		_preencher_retangulo(imagem, gx, 68, gx + 6, 70, dourado)
		_preencher_retangulo(imagem, gx + 2, 73, gx + 8, 75, dourado)
	_desenhar_texto_pixel(imagem, "ARROZ 1KG", 11, creme, 1, LARGURA_ROTULO)
	_desenhar_texto_pixel(imagem, "TALON", 56, azul, 2, LARGURA_ROTULO, Color(0.76, 0.80, 0.88))
	_desenhar_texto_pixel(imagem, "TIPO 1", 102, creme, 1, LARGURA_ROTULO)
	return imagem


static func _gerar_imagem_rotulo_kikaldo() -> Image:
	# Feijão: fundo marrom/vermelho, faixa amarela e nome em amarelo.
	var imagem: Image = _criar_imagem_rotulo(Color(0.35, 0.15, 0.08))
	var vermelho: Color = Color(0.70, 0.13, 0.11)
	var amarelo: Color = Color(0.96, 0.78, 0.20)
	var creme: Color = Color(0.98, 0.93, 0.80)
	var marrom_escuro: Color = Color(0.20, 0.07, 0.03)
	_preencher_retangulo(imagem, 0, 0, LARGURA_ROTULO, 26, vermelho)
	_preencher_retangulo(imagem, 0, 26, LARGURA_ROTULO, 30, amarelo)
	_preencher_retangulo(imagem, 0, 30, LARGURA_ROTULO, 36, Color(0.50, 0.20, 0.09))
	_preencher_retangulo(imagem, 0, 90, LARGURA_ROTULO, 115, amarelo)
	_preencher_retangulo(imagem, 0, 115, LARGURA_ROTULO, ALTURA_ROTULO, marrom_escuro)
	# Grãos de feijão escuros decorando o fundo.
	var grao: Color = Color(0.26, 0.09, 0.04)
	for pos_grao in [Vector2i(14, 48), Vector2i(78, 44), Vector2i(20, 76), Vector2i(74, 78)]:
		_preencher_retangulo(imagem, pos_grao.x, pos_grao.y, pos_grao.x + 5, pos_grao.y + 3, grao)
		_preencher_retangulo(imagem, pos_grao.x + 1, pos_grao.y - 1, pos_grao.x + 4, pos_grao.y, grao)
	_desenhar_texto_pixel(imagem, "FEIJÃO", 9, creme, 1, LARGURA_ROTULO)
	_desenhar_texto_pixel(imagem, "KIKALDO", 52, amarelo, 2, LARGURA_ROTULO, marrom_escuro)
	_desenhar_texto_pixel(imagem, "FEIJÃO 1KG", 99, marrom_escuro, 1, LARGURA_ROTULO)
	return imagem


static func _gerar_imagem_rotulo_pilaozinho() -> Image:
	# Café: fundo preto/vermelho escuro com detalhes dourados.
	var imagem: Image = _criar_imagem_rotulo(Color(0.05, 0.04, 0.035))
	var vermelho: Color = Color(0.42, 0.06, 0.05)
	var ouro: Color = Color(0.94, 0.75, 0.26)
	var creme: Color = Color(0.96, 0.88, 0.68)
	_preencher_retangulo(imagem, 0, 20, LARGURA_ROTULO, 108, vermelho)
	_preencher_retangulo(imagem, 0, 12, LARGURA_ROTULO, 17, ouro)
	_preencher_retangulo(imagem, 0, 107, LARGURA_ROTULO, 112, ouro)
	_preencher_retangulo(imagem, 10, 22, 12, 106, ouro)
	_preencher_retangulo(imagem, 84, 22, 86, 106, ouro)
	_desenhar_texto_pixel(imagem, "PILÃO", 36, ouro, 2, LARGURA_ROTULO, Color(0.10, 0.02, 0.02))
	_desenhar_texto_pixel(imagem, "ZINHO", 68, ouro, 2, LARGURA_ROTULO, Color(0.10, 0.02, 0.02))
	_preencher_retangulo(imagem, 22, 60, 74, 62, creme)
	_desenhar_texto_pixel(imagem, "CAFÉ TORRADO", 94, creme, 1, LARGURA_ROTULO)
	# Grão de café estilizado no topo.
	_preencher_retangulo(imagem, 43, 3, 53, 10, ouro)
	_preencher_retangulo(imagem, 47, 4, 49, 9, Color(0.05, 0.04, 0.035))
	return imagem


static func _gerar_imagem_rotulo_soyasol() -> Image:
	# Óleo: rótulo amarelo vibrante com detalhes verdes.
	var imagem: Image = _criar_imagem_rotulo(Color(0.98, 0.82, 0.12))
	var verde: Color = Color(0.08, 0.47, 0.21)
	var verde_escuro: Color = Color(0.04, 0.32, 0.12)
	var creme: Color = Color(0.98, 0.96, 0.84)
	var verde_claro: Color = Color(0.52, 0.74, 0.18)
	_preencher_retangulo(imagem, 0, 0, LARGURA_ROTULO, 20, verde)
	_preencher_retangulo(imagem, 0, 20, LARGURA_ROTULO, 25, verde_claro)
	_preencher_retangulo(imagem, 0, 100, LARGURA_ROTULO, ALTURA_ROTULO, verde)
	_preencher_retangulo(imagem, 0, 100, LARGURA_ROTULO, 103, verde_claro)
	_desenhar_texto_pixel(imagem, "ÓLEO DE SOJA", 7, creme, 1, LARGURA_ROTULO)
	_desenhar_texto_pixel(imagem, "SOYASOL", 54, verde_escuro, 2, LARGURA_ROTULO, Color(0.86, 0.70, 0.08))
	# Grãos de soja estilizados abaixo do nome.
	for gx in [26, 40, 54, 68]:
		_preencher_retangulo(imagem, gx, 84, gx + 6, 88, verde_claro)
		_preencher_retangulo(imagem, gx + 1, 82, gx + 5, 84, verde_claro)
	_desenhar_texto_pixel(imagem, "100% VEGETAL", 111, creme, 1, LARGURA_ROTULO)
	return imagem


static func _gerar_imagem_rotulo_italacao() -> Image:
	# Leite: caixa branca/azul com onda azul na parte inferior.
	var imagem: Image = _criar_imagem_rotulo(Color(0.95, 0.97, 1.0))
	var azul: Color = Color(0.07, 0.31, 0.70)
	var azul_claro: Color = Color(0.40, 0.69, 0.93)
	var azul_escuro: Color = Color(0.05, 0.25, 0.60)
	var creme: Color = Color(0.97, 0.98, 1.0)
	_preencher_retangulo(imagem, 0, 0, LARGURA_ROTULO, 25, azul)
	_preencher_retangulo(imagem, 0, 25, LARGURA_ROTULO, 28, azul_claro)
	for x in range(LARGURA_ROTULO):
		var onda: int = int(round(4.0 * sin(float(x) * 0.20)))
		var y_claro: int = 78 + onda
		_preencher_retangulo(imagem, x, y_claro, x + 1, ALTURA_ROTULO, azul_claro)
		var y_escuro: int = 92 + onda
		_preencher_retangulo(imagem, x, y_escuro, x + 1, ALTURA_ROTULO, azul_escuro)
	_desenhar_texto_pixel(imagem, "LEITE UHT", 9, creme, 1, LARGURA_ROTULO)
	_desenhar_texto_pixel(imagem, "ITALACÃO", 42, azul, 1, LARGURA_ROTULO)
	_desenhar_texto_pixel(imagem, "INTEGRAL", 58, Color(0.30, 0.50, 0.78), 1, LARGURA_ROTULO)
	_desenhar_texto_pixel(imagem, "1 LITRO", 108, creme, 1, LARGURA_ROTULO)
	return imagem


static func _gerar_imagem_rotulo_kuatao() -> Image:
	# Refrigerante: rótulo verde com detalhes laranja.
	var imagem: Image = _criar_imagem_rotulo(Color(0.08, 0.52, 0.22))
	var laranja: Color = Color(0.98, 0.55, 0.10)
	var laranja_escuro: Color = Color(0.82, 0.36, 0.05)
	var creme: Color = Color(0.99, 0.98, 0.92)
	var verde_escuro: Color = Color(0.04, 0.30, 0.12)
	_preencher_retangulo(imagem, 0, 0, LARGURA_ROTULO, 18, laranja)
	_preencher_retangulo(imagem, 0, 18, LARGURA_ROTULO, 22, laranja_escuro)
	_preencher_retangulo(imagem, 0, 82, LARGURA_ROTULO, 90, laranja)
	_preencher_retangulo(imagem, 0, 104, LARGURA_ROTULO, ALTURA_ROTULO, laranja)
	_preencher_retangulo(imagem, 0, 104, LARGURA_ROTULO, 108, laranja_escuro)
	_desenhar_texto_pixel(imagem, "REFRIGERANTE", 6, creme, 1, LARGURA_ROTULO)
	_desenhar_texto_pixel(imagem, "KUATÃO", 50, creme, 2, LARGURA_ROTULO, verde_escuro)
	_desenhar_texto_pixel(imagem, "GUARANÁ 2L", 112, verde_escuro, 1, LARGURA_ROTULO)
	# Bolhas claras nas laterais.
	var bolha: Color = Color(0.45, 0.80, 0.45)
	for p in [Vector2i(12, 44), Vector2i(80, 40), Vector2i(16, 68), Vector2i(76, 70)]:
		_preencher_retangulo(imagem, p.x, p.y, p.x + 4, p.y + 4, bolha)
		_preencher_retangulo(imagem, p.x + 1, p.y + 1, p.x + 3, p.y + 2, Color(0.85, 0.96, 0.80))
	return imagem


## Ícone pequeno (48x48) para a interface do computador, gerado uma única vez
## e guardado em cache. Cada produto tem uma embalagem/garrafa própria.
static func obter_icone_produto(nome_produto: String) -> ImageTexture:
	var nome: String = CatalogoProdutos.normalizar_nome(nome_produto)
	if _cache_icones.has(nome):
		return _cache_icones[nome] as ImageTexture
	var imagem: Image = _gerar_imagem_icone_produto(nome)
	var textura: ImageTexture = ImageTexture.create_from_image(imagem)
	_cache_icones[nome] = textura
	return textura


static func _gerar_imagem_icone_produto(nome_produto: String) -> Image:
	var imagem: Image = Image.create_empty(TAMANHO_ICONE, TAMANHO_ICONE, false, Image.FORMAT_RGBA8)
	imagem.fill_rect(Rect2i(0, 0, TAMANHO_ICONE, TAMANHO_ICONE), Color(0.0, 0.0, 0.0, 0.0))
	match CatalogoProdutos.normalizar_nome(nome_produto):
		"Arroz 1kg":
			_desenhar_icone_arroz_talon(imagem)
		"Feijão 1kg":
			_desenhar_icone_feijao_kikaldo(imagem)
		"Café 500g":
			_desenhar_icone_cafe_pilaozinho(imagem)
		"Óleo 900ml":
			_desenhar_icone_oleo_soyasol(imagem)
		"Leite 1L":
			_desenhar_icone_leite_italacao(imagem)
		"Refrigerante 2L":
			_desenhar_icone_refrigerante_kuatao(imagem)
		_:
			_preencher_retangulo(imagem, 12, 10, 36, 42, Color(0.80, 0.82, 0.86))
			_preencher_retangulo(imagem, 14, 20, 34, 30, Color(0.25, 0.45, 0.75))
	return imagem


static func _preencher_retangulo_arredondado(imagem: Image, x0: int, y0: int, x1: int, y1: int, cor: Color, raio: int) -> void:
	var r: int = maxi(raio, 0)
	for y in range(y0, y1):
		for x in range(x0, x1):
			var dx: int = 0
			if x < x0 + r:
				dx = (x0 + r) - x
			elif x >= x1 - r:
				dx = x - (x1 - r - 1)
			var dy: int = 0
			if y < y0 + r:
				dy = (y0 + r) - y
			elif y >= y1 - r:
				dy = y - (y1 - r - 1)
			if dx * dx + dy * dy <= r * r:
				_definir_pixel(imagem, x, y, cor)


static func _desenhar_icone_arroz_talon(imagem: Image) -> void:
	var azul_escuro: Color = Color(0.05, 0.18, 0.48)
	var azul: Color = Color(0.08, 0.31, 0.72)
	var azul_claro: Color = Color(0.42, 0.66, 0.94)
	var branco: Color = Color(0.95, 0.96, 0.99)
	var vermelho: Color = Color(0.80, 0.14, 0.12)
	var dourado: Color = Color(0.90, 0.72, 0.26)
	# Lacre superior azul.
	_preencher_retangulo(imagem, 10, 4, 38, 11, azul)
	_preencher_retangulo(imagem, 12, 5, 36, 6, azul_claro)
	_preencher_retangulo(imagem, 10, 10, 38, 12, azul_escuro)
	# Corpo do pacote (contorno + preenchimento branco).
	_preencher_retangulo_arredondado(imagem, 10, 10, 38, 45, azul_escuro, 4)
	_preencher_retangulo_arredondado(imagem, 12, 12, 36, 43, branco, 3)
	# Faixa azul do rótulo com a letra T.
	_preencher_retangulo(imagem, 12, 21, 36, 33, azul)
	_preencher_retangulo(imagem, 12, 21, 36, 22, azul_claro)
	_desenhar_padrao(imagem, ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."], 21, 22, 1, branco)
	# Faixa vermelha e base azul.
	_preencher_retangulo(imagem, 12, 33, 36, 36, vermelho)
	_preencher_retangulo(imagem, 12, 38, 36, 43, azul)
	# Grãos de arroz estilizados no topo.
	_preencher_retangulo(imagem, 16, 15, 21, 17, dourado)
	_preencher_retangulo(imagem, 27, 15, 32, 17, dourado)
	_preencher_retangulo(imagem, 18, 17, 20, 18, dourado)
	_preencher_retangulo(imagem, 29, 17, 31, 18, dourado)


static func _desenhar_icone_feijao_kikaldo(imagem: Image) -> void:
	var marrom_escuro: Color = Color(0.20, 0.08, 0.03)
	var marrom: Color = Color(0.42, 0.20, 0.09)
	var amarelo: Color = Color(0.96, 0.78, 0.20)
	var amarelo_claro: Color = Color(1.0, 0.90, 0.50)
	# Lacre amarelo.
	_preencher_retangulo(imagem, 10, 4, 38, 11, amarelo)
	_preencher_retangulo(imagem, 12, 5, 36, 6, amarelo_claro)
	_preencher_retangulo(imagem, 10, 10, 38, 12, marrom_escuro)
	# Corpo marrom.
	_preencher_retangulo_arredondado(imagem, 10, 10, 38, 45, marrom_escuro, 4)
	_preencher_retangulo_arredondado(imagem, 12, 12, 36, 43, marrom, 3)
	# Grãos escuros no topo.
	_preencher_retangulo(imagem, 15, 15, 20, 18, marrom_escuro)
	_preencher_retangulo(imagem, 28, 15, 33, 18, marrom_escuro)
	_preencher_retangulo(imagem, 16, 14, 19, 15, marrom_escuro)
	_preencher_retangulo(imagem, 29, 14, 32, 15, marrom_escuro)
	# Rótulo amarelo com a letra K.
	_preencher_retangulo_arredondado(imagem, 13, 20, 35, 37, amarelo, 2)
	_desenhar_padrao(imagem, ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"], 21, 25, 1, marrom_escuro)
	# Faixa inferior e base.
	_preencher_retangulo(imagem, 12, 39, 36, 41, amarelo)
	_preencher_retangulo(imagem, 12, 41, 36, 43, marrom_escuro)


static func _desenhar_icone_cafe_pilaozinho(imagem: Image) -> void:
	var ouro_escuro: Color = Color(0.70, 0.50, 0.12)
	var ouro: Color = Color(0.95, 0.77, 0.28)
	var ouro_claro: Color = Color(1.0, 0.90, 0.55)
	var vermelho_escuro: Color = Color(0.28, 0.04, 0.03)
	var vermelho: Color = Color(0.74, 0.11, 0.09)
	var vermelho_claro: Color = Color(0.88, 0.20, 0.14)
	# Lacre dourado.
	_preencher_retangulo(imagem, 10, 4, 38, 11, ouro_escuro)
	_preencher_retangulo(imagem, 12, 5, 36, 7, ouro)
	_preencher_retangulo(imagem, 10, 10, 38, 12, vermelho_escuro)
	# Corpo vermelho.
	_preencher_retangulo_arredondado(imagem, 10, 10, 38, 45, vermelho_escuro, 4)
	_preencher_retangulo_arredondado(imagem, 12, 12, 36, 43, vermelho, 3)
	_preencher_retangulo(imagem, 12, 12, 36, 15, vermelho_claro)
	# Moldura dourada e painel escuro com grão de café.
	_preencher_retangulo(imagem, 14, 17, 34, 38, ouro)
	_preencher_retangulo(imagem, 14, 17, 34, 18, ouro_claro)
	_preencher_retangulo(imagem, 16, 19, 32, 36, vermelho_escuro)
	_desenhar_padrao(imagem, ["..###..", ".#####.", "###.###", "##..###", "###.###", ".#####.", "..###.."], 20, 22, 1, ouro)
	_preencher_retangulo(imagem, 12, 39, 36, 41, ouro_escuro)
	_preencher_retangulo(imagem, 18, 41, 30, 42, ouro_escuro)


static func _desenhar_icone_oleo_soyasol(imagem: Image) -> void:
	var verde_escuro: Color = Color(0.03, 0.27, 0.11)
	var verde: Color = Color(0.08, 0.48, 0.21)
	var amarelo: Color = Color(0.99, 0.82, 0.10)
	var amarelo_claro: Color = Color(1.0, 0.94, 0.55)
	var creme: Color = Color(0.98, 0.96, 0.82)
	# Tampa verde-escura.
	_preencher_retangulo(imagem, 20, 2, 28, 8, verde_escuro)
	_preencher_retangulo(imagem, 21, 3, 23, 7, verde)
	# Gargalo.
	_preencher_retangulo(imagem, 19, 7, 29, 15, verde_escuro)
	_preencher_retangulo(imagem, 21, 8, 27, 15, amarelo)
	# Corpo da garrafa.
	_preencher_retangulo_arredondado(imagem, 12, 13, 36, 46, verde_escuro, 5)
	_preencher_retangulo_arredondado(imagem, 14, 15, 34, 44, amarelo, 4)
	_preencher_retangulo(imagem, 17, 17, 19, 40, amarelo_claro)
	# Rótulo verde com letra S.
	_preencher_retangulo(imagem, 14, 23, 34, 36, verde)
	_preencher_retangulo(imagem, 16, 25, 32, 34, creme)
	_desenhar_padrao(imagem, [".####", "#....", "#....", ".###.", "....#", "....#", "####."], 21, 26, 1, verde_escuro)
	_preencher_retangulo(imagem, 14, 38, 34, 40, verde)


static func _desenhar_icone_leite_italacao(imagem: Image) -> void:
	var azul_escuro: Color = Color(0.04, 0.22, 0.55)
	var azul: Color = Color(0.07, 0.34, 0.76)
	var azul_claro: Color = Color(0.42, 0.70, 0.94)
	var branco: Color = Color(0.95, 0.97, 1.0)
	# Topo em formato de telhado (triângulo azul).
	for y in range(4, 16):
		var meia_largura: int = int(round(float(y - 4) * 12.0 / 11.0))
		_preencher_retangulo(imagem, 24 - meia_largura, y, 24 + meia_largura + 1, y + 1, azul)
	_preencher_retangulo(imagem, 22, 2, 26, 5, azul_escuro)
	_preencher_retangulo(imagem, 23, 5, 25, 15, azul_claro)
	_preencher_retangulo(imagem, 12, 14, 36, 16, azul_escuro)
	# Corpo da caixinha branca.
	_preencher_retangulo(imagem, 11, 15, 37, 46, azul_escuro)
	_preencher_retangulo(imagem, 13, 16, 35, 44, branco)
	_preencher_retangulo(imagem, 13, 16, 16, 44, azul_claro)
	# Onda azul na base.
	for x in range(13, 35):
		var onda: int = int(round(2.0 * sin(float(x) * 0.55)))
		var y_onda: int = 33 + onda
		_preencher_retangulo(imagem, x, y_onda, x + 1, y_onda + 2, azul_claro)
		_preencher_retangulo(imagem, x, y_onda + 2, x + 1, 44, azul)
	# Letra I azul e linhas do rótulo.
	_desenhar_padrao(imagem, ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "#####"], 23, 18, 1, azul)
	_preencher_retangulo(imagem, 19, 26, 31, 27, azul)
	_preencher_retangulo(imagem, 21, 28, 29, 29, azul_claro)


static func _desenhar_icone_refrigerante_kuatao(imagem: Image) -> void:
	var verde_escuro: Color = Color(0.03, 0.25, 0.10)
	var verde: Color = Color(0.08, 0.52, 0.22)
	var verde_claro: Color = Color(0.36, 0.76, 0.44)
	var laranja: Color = Color(0.98, 0.55, 0.10)
	var laranja_escuro: Color = Color(0.74, 0.32, 0.04)
	var laranja_claro: Color = Color(1.0, 0.74, 0.36)
	var creme: Color = Color(0.99, 0.97, 0.88)
	# Tampa laranja.
	_preencher_retangulo(imagem, 20, 2, 28, 8, laranja)
	_preencher_retangulo(imagem, 21, 3, 23, 7, laranja_claro)
	_preencher_retangulo(imagem, 20, 7, 28, 8, laranja_escuro)
	# Gargalo verde.
	_preencher_retangulo(imagem, 19, 7, 29, 15, verde_escuro)
	_preencher_retangulo(imagem, 21, 8, 27, 15, verde)
	# Corpo da garrafa.
	_preencher_retangulo_arredondado(imagem, 12, 13, 36, 46, verde_escuro, 5)
	_preencher_retangulo_arredondado(imagem, 14, 15, 34, 44, verde, 4)
	_preencher_retangulo(imagem, 17, 17, 19, 40, verde_claro)
	# Rótulo laranja/creme com letra K verde.
	_preencher_retangulo(imagem, 14, 23, 34, 36, laranja)
	_preencher_retangulo(imagem, 14, 23, 34, 24, laranja_escuro)
	_preencher_retangulo(imagem, 16, 25, 32, 34, creme)
	_desenhar_padrao(imagem, ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"], 21, 26, 1, verde_escuro)
	_preencher_retangulo(imagem, 14, 38, 34, 40, laranja)
