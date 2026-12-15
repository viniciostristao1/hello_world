---
name: mercado-mundial
description: Conduz o Mercado mundial do modo Economia do Hello World (fase 3 do plano): tabela de propostas entre facções, troca direta com aliado, compra e venda por dinheiro com neutro, nada com quem está em guerra, valor justo e limites da IA. Usar ao implementar, mudar ou simular o mercado ou uma regra de troca. Não usar para renda, evoluções, alcance e dívida (modo-economia) nem para aliança e guerra em si (diplomacia-aliancas).
---

# Mercado mundial — Hello World (modo Economia, fase 3)

Fonte da verdade: [`docs/ECONOMIA_PLANO.md`](../../../docs/ECONOMIA_PLANO.md) §4 (regras) e §12 (decisões do dono). Estado em 15/12/2026: **só plano; nada implementado.** O motor do Economia (fases 1 e 2) está no ramo `economia-sim` (skill `modo-economia`).

## 0. Portão
- Regras com "decisão do dono" não mudam sem OK dele: quem negocia com quem, o que se negocia, avião só entre aliados, aviões de troca no ar atacam se a aliança acaba.
- Tudo atrás de `economia`; o Simples e o Realista não mudam. Sorteio novo só nesse ramo.
- Antes de ir para o jogo: testes de regra, simulação com e sem mercado e aprovação do dono.

## 1. Regras (decisões do dono, 15/12/2026)
| Com quem | O que se negocia |
|---|---|
| Aliado | troca direta: aviões, dinheiro, níveis de Fábrica e de Infraestrutura (item por item diferente) |
| Neutro (`Relacao.neutra`: facção sem aliança e sem guerra com você, não o território sem dono) | só por dinheiro, comprando ou vendendo níveis; **nunca aviões** |
| Em guerra | nada |

- **Educação nunca se negocia.**
- **Avião por dinheiro só entre aliados e com limite:** a IA só vende aviões que sobram (países sem ataque a caminho, guardando reserva, como `_fontesDeReforco`) e espera 30 s entre trocas com o mesmo aliado (`kEsperaReforco`).
- **Aviões de troca voam de verdade** (`_decolar`), de um país do doador que alcance um do receptor (`alcanca`). Se a aliança acaba no voo, **atacam** ao chegar, como qualquer avião (`_chegada`): é a regra de hoje e a decisão do dono. O que já passou (dinheiro, níveis, aviões que pousaram) fica.
- Dinheiro e níveis passam na hora: o doador perde um nível num país dele e o receptor ganha num país seu; o jogo escolhe os dois países (não abre o mapa no meio do mercado).
- Neutro não é amigo: a IA neutra também ataca (a guerra só a faz preferir o alvo).

## 2. Como montar (proposta para a fase 3)
- `Proposta` em `economia.dart`: quem publica, o que dá, o que quer, quando expira; lista `propostas` em `EstadoEconomia`; vai no jogo salvo.
- `Partida.publicar(...)`, `aceitar(proposta, f)` (confere relação na hora de aceitar, não só ao publicar), `retirar`. Recusa com motivo (enum, como `RespostaMelhoria`).
- **Valor justo:** tabela única de equivalência (avião ≈ dinheiro ≈ nível pelo custo do nível) em `ParametrosEconomia`; a IA aceita se ganha pelo menos a margem do nível dela. A relação não entra na conta (entre aliados é sempre "aliada").
- IA publica propostas na rodada de diplomacia (`_diplomaciaIA`) ou na jogada, com chance por nível; o jogador vê na tela do Mercado (o botão mostra quantas há); abrir o Mercado pausa o jogo, como o painel de melhorias.

## 3. O que testar (em `economia_test.dart`)
- Neutro não negocia aviões; em guerra não negocia; educação nunca; guerra declarada depois de publicada derruba a proposta.
- Limite de 30 s e reserva da IA na venda de aviões.
- Aviões de troca no ar atacam se a aliança acaba antes de chegar.
- Troca de nível: o doador perde e o receptor ganha; país sem nível ou já no máximo não entra.
- Exploração: o jogador não consegue ganhar dinheiro comprando e revendendo à mesma IA (margem dos dois lados).

## 4. Simular
No `test/sim/economia_sim.dart` (skill `modo-economia` §3): grupo novo com IAs que usam o mercado contra IAs que não usam (duelo e partida). Medir se o mercado muda quem vence, a duração e quantos aviões trocam de mão. Registrar no §14 do plano.
