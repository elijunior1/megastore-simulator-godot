# Megastore Clone

Simulador de gestão de mercado feito em **Godot 4** (GDScript). O jogador repõe prateleiras e geladeiras, atende clientes no caixa, compra fardos pelo computador de gestão, ajusta preços, contrata funcionários e administra o ciclo de dias da loja.

## Estrutura de pastas

```text
res://
├── scenes/                  # Cenas principais (main.tscn)
├── scripts/                 # Lógica de gameplay e sistemas do jogo
│   ├── player.gd
│   ├── cliente.gd
│   ├── repositor.gd
│   ├── prateleira.gd
│   ├── caixa_entrega.gd
│   ├── caixa_registradora.gd
│   ├── caminhao_entrega.gd
│   ├── computador.gd
│   ├── porta_automatica.gd
│   ├── suporte_cestinhas.gd
│   ├── game_manager.gd
│   └── mundo_teste.gd
├── ui/                      # Interfaces extraídas dos scripts de interação
│   ├── computador_ui.gd     # Tela "Megastore OS" (abas Compras, Preços, Móveis & Equipe)
│   └── caixa_ui.gd          # Tela do caixa (cartão, dinheiro e gaveta de troco)
├── data/                    # Dados centralizados
│   └── catalogo_produtos.gd # Catálogo único de produtos, preços, custos, unidades, cores e elasticidade
├── materials/               # Texturas e materiais procedurais
│   └── texturas_procedurais.gd
├── assets/                  # Recursos externos (modelos, texturas, fontes etc.)
├── audio/                   # Sons e músicas
├── project.godot
└── README.md
```

### Catálogo de produtos

`data/catalogo_produtos.gd` é a fonte única de verdade para os produtos do jogo (nome, marca, categoria, unidades por fardo, custo, preço de venda, preço de mercado, cores e regras de elasticidade). Computador, cliente, caixa, prateleira, caminhão, texturas procedurais e o sistema de salvamento consultam esse catálogo.

## Como executar

1. Abra o projeto no **Godot 4.8** (ou versão 4.x compatível).
2. Pressione **F5** ou execute a cena principal `scenes/main.tscn`.

Para validar apenas por linha de comando (sem abrir a janela):

```powershell
godot --headless --path . --check-only --script scripts/player.gd
godot --headless --path . --quit-after 60
```

## Controles

| Ação | Controle |
| --- | --- |
| Mover o jogador | **W, A, S, D** |
| Correr | **Shift** |
| Olhar ao redor | **Mouse** (com o mouse capturado) |
| Interagir / pegar caixa / abastecer / usar computador / cobrar no caixa | **E** |
| Soltar a caixa segurada | **G** |
| Iniciar movimento de um móvel (prateleira, geladeira ou caixa registradora) | **M** |
| Girar o móvel em movimento | **R** ou **clique direito** |
| Confirmar posição do móvel | **E**, **M** ou **clique esquerdo** |
| Encerrar o dia (disponível após as 22:00) | **N** |
| Reiniciar o salvamento | **F9** |
| Liberar o mouse / fechar a interface aberta | **ESC** |

### Interface do computador

- **Compras**: filtre por categoria, ajuste a quantidade de caixas (1 a 10), adicione ao carrinho e finalize a compra ou limpe o carrinho.
- **Gestão de Preços**: aumente ou diminua o preço de venda em passos de R$ 0,25 e acompanhe custo unitário, preço de mercado, lucro e impacto nas vendas.
- **Móveis & Equipe**: compre novas estantes e geladeiras e contrate Repositor e Operador de Caixa quando estiverem disponíveis.
- **Encerrar Dia**: use o botão no rodapé da interface ou a tecla **N** após o horário de fechamento.

### Interface do caixa

- Pressione **E** diante de um cliente no balcão para abrir o atendimento.
- **Cartão**: digite o valor exato pelo teclado numérico (ou pelo teclado físico, usando vírgula para centavos) e confirme.
- **Dinheiro**: clique nas cédulas e moedas para somar o troco; clique com o botão direito para subtrair; use **Zerar Troco** se necessário e confirme o pagamento.
- **ESC** ou **Sair do Caixa** fecha o atendimento sem finalizar o cliente.
