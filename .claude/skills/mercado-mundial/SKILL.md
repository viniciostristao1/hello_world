---
name: mercado-mundial
description: Conduz o Mercado mundial do modo Economia do Hello World (fase 3 do plano): tabela de propostas entre facções, troca direta com aliado, compra e venda por dinheiro com neutro, nada com quem está em guerra, valor justo e limites da IA. Usar ao implementar, mudar ou simular o mercado ou uma regra de troca. Não usar para renda, evoluções e dívida (modo-economia) nem para aliança e guerra em si (diplomacia-aliancas).
---

# Mercado mundial — Hello World (modo Economia, fase 3)

Fonte da verdade: [`docs/ECONOMIA_PLANO.md`](../../../docs/ECONOMIA_PLANO.md) §4 (regras) e §12 (decisões do dono). Estado em 15/12/2026: **no jogo desde a v0.20.0** (pedido do dono: "deixar o jogo 100% completo"); **nível pelo custo real e entrega desviada na v0.21.0**. Como ficou: plano §4.1. Código: `app/lib/game/mercado.dart` (parte de `partida.dart`, `extension RegrasMercado`); números em `ParametrosEconomia` (`economia.dart`); tela `_MercadoDialog` em `jogo_screen.dart`. Testes: `mercado_test.dart` (regras) e `economia_tela_test.dart` (tela).

## 0. Portão
- Regras com "decisão do dono" não mudam sem OK dele: quem negocia com quem, o que se negocia, avião só entre aliados, aviões de troca no ar atacam se a aliança acaba.
- Tudo atrás de `economia`; o Simples e o Realista não mudam. Sorteio novo só nesse ramo.
- Mudança de número do §4.1 (valor justo, margens, prazos): pontos de partida do Claude, livres para acertar, mas sempre com os testes "comprar e revender aviões à mesma IA sempre perde" e "a IA paga pelo nível o que custaria construí-lo onde ele cai" verdes.
- **Nível nunca com preço fixo** (decisão do dono, "pode corrigir", v0.21.0): com preço fixo, construir para vender vira bomba de dinheiro (a v0.20.0 pagava 156 por uma Fábrica que custava 120).
- **Custo de reposição para quem troca, e a IA só propõe o que serve aos dois** (pedido do dono, v0.21.2: "a IA me oferecer $ 69 por uma Infraestrutura de $ 80 não faz sentido"). `valorRecebido(f, o)`: nível = preço do próximo nível no país onde cai (`paisQueGanha`); avião = `valorAviaoPara(f)` ($ 2, ou $ 3 com `sobAtaque`); `valorDado(f, o)`: nível = o que perde. `_propostasDaIA` exige lucro da IA, `ganhoDe(kJogador, …) > 0` e que o jogador tenha o que ela pede, com preço no meio do ganho. As IAs não propõem umas às outras, mas aceitam propostas umas das outras quando dão lucro (medido em 16/12/2026: a IA atacada compra aviões da aliada; plano §15.1); mudar isso pede simulação.

- **O preço da proposta do jogador se põe sozinho** (pedido do dono, v0.25.0, prints: "dou 20 aviões ganho $ 60, dou 40 e ganho $ 20?" e "10 aviões por $ 100!?"). `precoNoQuero` diz o lado do preço (o dinheiro; senão os aviões contra um nível); `precoDaProposta` dá o justo (o outro lado pelo custo de reposição do jogador), o sugerido (o melhor para ele entre o justo e o que uma IA aceita agora: nunca prejuízo) e o teto (o máximo que uma IA pagaria um dia: avião a $ 3 e nível pelo último nível, menos a margem da fácil). Selo com palavras ("lucro $X", "prejuízo $X", "justo"). Proposta de IA que deixa de valer para os dois sai da mesa (`_valeParaOsDois`, conferido 1 vez por segundo de jogo).

## 1. Regras (decisões do dono, 15/12/2026)
| Com quem | O que se negocia |
|---|---|
| Aliado | troca direta: aviões, dinheiro, níveis de Fábrica e de Infraestrutura (item por item diferente) |
| Neutro (`Relacao.neutra`: facção sem aliança e sem guerra com você, não o território sem dono) | só por dinheiro, comprando ou vendendo níveis; **nunca aviões** |
| Em guerra | nada |

- **Educação nunca se negocia.**
- **Avião por dinheiro só entre aliados e com limite:** a IA só vende aviões que sobram (países sem ataque a caminho, guardando reserva, como `_fontesDeReforco`) e espera 30 s entre trocas com o mesmo aliado (`kEsperaReforco`).
- **Aviões de troca voam de verdade** (`_decolar`), do país do doador mais perto do receptor (não há alcance). Se a aliança acaba no voo, **atacam** ao chegar, como qualquer avião (`_chegada`): é a regra de hoje e a decisão do dono. O que já passou (dinheiro, níveis, aviões que pousaram) fica. Se o país de destino cai no voo (aliança de pé), seguem para outro país do comprador (`Esquadrao.entrega`, salvo no jogo; sem país, voltam ao vendedor).
- Dinheiro e níveis passam na hora: o doador perde um nível num país dele e o receptor ganha num país seu; o jogo escolhe os dois países (não abre o mapa no meio do mercado).
- Neutro não é amigo: a IA neutra também ataca (a guerra só a faz preferir o alvo).

## 2. Onde está cada peça
| Peça | Código |
|---|---|
| Quem troca o quê (guerra nada; neutro só nível por dinheiro; aliado tudo; item diferente) | `podeTrocar` |
| Valor de cada lado pelo custo de reposição de quem troca (avião $ 2, $ 3 sob ataque; nível: quem recebe, o próximo nível onde cai; quem dá, o que perde), ganho e margem por nível | `valorRecebido(f, …)`, `valorDado`, `ganhoDe`, `sobAtaque`, `valorAviaoPara`, `margemMercado`; `valorAviao`, `urgenciaAviao`, `custos` |
| O que cada um pode dar (IA: aviões que sobram, dinheiro sem a reserva da dívida; jogador: aviões de país sem ataque a caminho) | `avioesParaTroca`, `dinheiroParaTroca`, `temParaTrocar` |
| País que perde e que ganha o nível | `_paisQuePerde`, `paisQueGanha` |
| Mesa: publicar, retirar, aceitar (confere tudo na hora; quem não cumpre sai da mesa), vencimento | `publicarProposta`, `retirarProposta`, `podeAceitar`, `aceitarProposta`, `_mercadoAvancar` |
| Aviões voando (destino = `destinoDeReforco`; fontes = os 2 países com mais aviões, metade de cada, no máximo 50% de um país, v0.21.4; marca `entrega` para o desvio) | `origensDosAvioes`, `avioesParaTroca`, `_mandarAvioes`; desvio em `_chegada` (`partida.dart`) |
| IA: aceita com lucro (desde que a IA começa a jogar: `Dificuldade.graca`, fácil 30 s, normal 25, difícil 20); põe proposta a partir de `inicioPropostasIA` (35 s; com certeza se a mesa não tem proposta de IA, conferido a cada 1 s em `_mercadoAvancar`; senão `chanceProporIA`); só o que serve aos dois, a que mais vale para o jogador (sem sortear), prefere a que ele aceita já e troca a "só aliado" por ela; sem território, fora do Mercado (`_noMercado`) | `_mercadoIA`, `_proporIA`, `_propostasDaIA` (na `_jogadaIA` e no relógio da mesa, só no Economia) |
| Conferência ao montar a proposta (cada IA que pode trocar: aceita ou quanto pediria, `porIA`; aviões no máximo do aliado) e selo do ganho do jogador (também em cada proposta da mesa) | `previaProposta`; tela em `_conferencia`, `_quem`, `_detalhe`, `_seloGanho` (`jogo_screen.dart`) |
| Preço da proposta do jogador (lado, justo, sugerido, teto) e limpeza da mesa | `precoNoQuero`, `precoDaProposta`, `_valeParaOsDois` em `_mercadoAvancar`; tela em `_ajustarPreco` e `_lado` (um só `Row`; − e + com `minimo`/`maximo`) |
| Jogo salvo (`prop`, `pid`, `merc`) e avisos (`EventoMercado`) | `EstadoEconomia.toJson`/`carregar` |
| Tela (layout A do dono, v0.21.4: menos texto, IAs só pelo símbolo): botão da loja com número (linha do topo com ≥ 720 de largura, `kLarguraEconomiaNoTopo`; senão 2ª linha), `_MercadoDialog` (topo com dinheiro e aviões que você pode dar; mesa à esquerda em linhas `_linha` com `_Ficha`, `_EmblemaMercado`, selo `ganho_N`, anel `prazo_N`, origem dos aviões em `linha2_N`; à direita `_lado` com botões de ícone `da_*`/`quer_*` e − e +, `_conferencia`; regras no ? `regras_mercado`; "Pôr na mesa" no rodapé fixo; abaixo de 560 de largura, uma coluna), avisos | `jogo_screen.dart` |

## 3. O que está testado (em `mercado_test.dart`)
- Neutro não negocia aviões; em guerra não negocia; educação nunca; guerra declarada depois de publicada derruba a proposta.
- Limite de 30 s e reserva da IA na venda de aviões.
- Aviões de troca no ar atacam se a aliança acaba antes de chegar; se o destino cai no caminho, seguem para outro país do comprador.
- Os aviões que o jogador dá nunca saem de país sob ataque e saem dos 2 países com mais aviões, no máximo metade de cada (o 3º país não entra); a prévia diz quem aceitaria e quanto pede a IA mais barata (grupo "conferência da proposta").
- A 1ª proposta das IAs sai depois de 35 s e antes de 50 s de jogo (mediana 39 s: 1:18 a 0,5×; pedido do dono: 1:30) e serve a você; a "só aliado" dá a vez a uma aceitável (grupo "quando o Mercado abre").
- Troca de nível: o doador perde e o receptor ganha; país sem nível ou já no máximo não entra; a IA cobra o custo do nível que perde (o 2º custa o dobro do 1º).
- A vantagem da troca: o 1º nível da IA vira o 2º do jogador.
- Exploração: o jogador não ganha dinheiro comprando e revendendo à mesma IA (margem dos dois lados); a IA nunca paga por um nível mais do que custaria construí-lo onde ele cai (1º dela até $ 104, 2º até $ 208).
- As propostas das IAs servem aos dois (lucro dela, ganho seu, você tem o que ela pede); os $ 69 pela Infraestrutura de $ 80 não aparecem; preço no meio do ganho ($ 69 por 30 aviões de uma IA atacada; $ 110 pela sua Infraestrutura que vira o 2º dela); quem fica sem território sai da mesa.
- Preço da sua proposta (grupo "preço da sua proposta"): 20 aviões → $ 40 e 40 → $ 80 sem aliado; teto de 10 aviões = $ 28; o sugerido é o melhor entre o justo e o que uma IA aceita; a proposta de IA que vira prejuízo para você sai da mesa e a sua fica.
- A sua proposta que dá aviões sai da mesa, com aviso, quando um ataque contra você começa; a publicada já sob ataque fica (v0.26.0, grupo "retirada da sua proposta").
- Tela (`economia_tela_test.dart`): a caixa da conferência só fica verde se alguma IA aceita e você não perde; senão diz quanto pede a IA mais barata (v0.26.0); o preço que se põe sozinho e para no teto, o − e o + na linha dos ícones, selo com palavras ao montar e na mesa, IA apagada com o preço e acesa com "aceita", origem dos aviões na linha da proposta, regras no ?.
- Guia "Como jogar o Economia" (`economia_tela_test.dart`): o texto do Mercado nele sai de `ParametrosEconomia`; regra nova de troca muda também o texto fixo de `como_jogar_economia.dart`.

## 4. Simular
No `test/sim/economia_sim.dart` (skill `modo-economia` §3): grupo novo com IAs que usam o mercado contra IAs que não usam (duelo e partida). Medir se o mercado muda quem vence, a duração e quantos aviões trocam de mão. Registrar no §14 do plano.
