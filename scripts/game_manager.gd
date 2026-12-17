extends Node
## Economia simples do jogo: guarda o saldo e avisa quando ele muda.

signal dinheiro_alterado(novo_valor: float)

var dinheiro: float = 100.0


func _ready() -> void:
	add_to_group("game_manager")


func adicionar_dinheiro(valor: float) -> void:
	dinheiro += valor
	dinheiro_alterado.emit(dinheiro)
