extends RefCounted
## Texturas procedurais leves (64x64 e 128x128) geradas em memória uma única vez
## e materiais StandardMaterial3D armazenados em cache. Sem reflexos pesados e
## sem depender de arquivos de imagem externos.

const TAMANHO_PEQUENO: int = 64
const TAMANHO_MEDIO: int = 128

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

static var _cache_materiais: Dictionary = {}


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
