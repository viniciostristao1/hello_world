---
name: mercado-mundial
description: Conduz o Mercado mundial do modo Economia do Hello World (fase 3 do plano): tabela de propostas entre facções, troca direta com aliado, compra e venda por dinheiro com neutro, nada com quem está em guerra, valor justo e limites da IA. Usar ao implementar, mudar ou simular o mercado ou uma regra de troca. Não usar para renda, evoluções e dívida (modo-economia) nem para aliança e guerra em si (diplomacia-aliancas).
---

# Mercado mundial — Hello World (modo Economia, fase 3)

Fonte da verdade: [`docs/ECONOMIA_PLANO.md`](../../../docs/ECONOMIA_PLANO.md) §4 (regras) e §12 (decisões do dono). Estado em 15/12/2026: **no jogo desde a v0.20.0** (pedido do dono: "deixar o jogo 100% completo"). Como ficou: plano §4.1. Código: `app/lib/game/mercado.dart` (parte de `partida.dart`, `extension RegrasMercado`); números em `ParametrosEconomia` (`economia.dart`); tela `_MercadoDialog` em `jogo_screen.dart`. Testes: `mercado_test.dart` (regras) e `economia_tela_test.dart` (tela).

## 0. Portão
- Regras com "decisão do dono" não mudam sem OK dele: quem negocia com quem, o que se negocia, avião só entre aliados, aviões de troca no ar atacam se a aliança acaba.
- Tudo atrás de `economia`; o Simples e o Realista não mudam. Sorteio novo só nesse ramo.
- Mudança de número do §4.1 (valor justo, margens, prazos): pontos de partida do Claude, livres para acertar, mas sempre com o teste "comprar e revender perde" verde. As IAs não negociam entre si; se isso mudar, simular (com valor por necessidade, senão nenhuma aceita a da outra).

## 1. Regras (decisões do dono, 15/12/2026)
| Com quem | O que se negocia |
|---|---|
| Aliado | troca direta: aviões, dinheiro, níveis de Fábrica e de Infraestrutura (item por item diferente) |
| Neutro (`Relacao.neutra`: facção sem aliança e sem guerra com você, não o território sem dono) | só por dinheiro, comprando ou vendendo níveis; **nunca aviões** |
| Em guerra | nada |

- **Educação nunca se negocia.**
- **Avião por dinheiro só entre aliados e com limite:** a IA só vende aviões que sobram (países sem ataque a caminho, guardando reserva, como `_fontesDeReforco`) e espera 30 s entre trocas com o mesmo aliado (`kEsperaReforco`).
- **Aviões de troca voam de verdade** (`_decolar`), do país do doador mais perto do receptor (não há alcance). Se a aliança acaba no voo, **atacam** ao chegar, como qualquer avião (`_chegada`): é a regra de hoje e a decisão do dono. O que já passou (dinheiro, níveis, aviões que pousaram) fica.
- Dinheiro e níveis passam na hora: o doador perde um nível num país dele e o receptor ganha num país seu; o jogo escolhe os dois países (não abre o mapa no meio do mercado).
- Neutro não é amigo: a IA neutra também ataca (a guerra só a faz preferir o alvo).

## 2. Onde está cada peça
| Peça | Código |
|---|---|
| Quem troca o quê (guerra nada; neutro só nível por dinheiro; aliado tudo; item diferente) | `podeTrocar` |
| Valor justo e margem por nível | `valorDe`, `margemMercado`; `valorAviao`, `valorFabrica`, `valorInfra`, `margemMercado` |
| O que cada um pode dar (IA: aviões que sobram, dinheiro sem a reserva da dívida) | `avioesParaTroca`, `dinheiroParaTroca` |
| País que perde e que ganha o nível | `_paisQuePerde`, `paisQueGanha` |
| Mesa: publicar, retirar, aceitar (confere tudo na hora; quem não cumpre sai da mesa), vencimento | `publicarProposta`, `retirarProposta`, `podeAceitar`, `aceitarProposta`, `_mercadoAvancar` |
| Aviões voando (destino = `destinoDeReforco`; fontes mais perto) | `_mandarAvioes` |
| IA: aceita com lucro, põe proposta que o jogador pode aceitar | `_mercadoIA`, `_propostasDaIA` (na `_jogadaIA`, só no Economia) |
| Jogo salvo (`prop`, `pid`, `merc`) e avisos (`EventoMercado`) | `EstadoEconomia.toJson`/`carregar` |
| Tela: botão da loja com número, `_MercadoDialog` (mesa à esquerda, proposta nova à direita, "Pôr na mesa" no rodapé fixo), avisos | `jogo_screen.dart` |

## 3. O que está testado (em `mercado_test.dart`)
- Neutro não negocia aviões; em guerra não negocia; educação nunca; guerra declarada depois de publicada derruba a proposta.
- Limite de 30 s e reserva da IA na venda de aviões.
- Aviões de troca no ar atacam se a aliança acaba antes de chegar.
- Troca de nível: o doador perde e o receptor ganha; país sem nível ou já no máximo não entra.
- Exploração: o jogador não consegue ganhar dinheiro comprando e revendendo à mesma IA (margem dos dois lados).

## 4. Simular
No `test/sim/economia_sim.dart` (skill `modo-economia` §3): grupo novo com IAs que usam o mercado contra IAs que não usam (duelo e partida). Medir se o mercado muda quem vence, a duração e quantos aviões trocam de mão. Registrar no §14 do plano.
