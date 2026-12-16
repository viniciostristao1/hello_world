---
name: pontuacao-recordes
description: Conduz mudanças na pontuação, nos recordes, no desafio do dia e nas partidas com limite de tempo (Relâmpago) do Hello World. Usar ao mexer na fórmula de pontos, na tabela de recordes, no desafio do dia, no relógio ou no fim por tempo. Não usar para modo realista (modo-realista), diplomacia (diplomacia-aliancas) nem nível da IA (niveis-ia).
---

# Pontuação, recordes e partidas rápidas — Hello World

Fonte da verdade: `AGENTS.md` §2, `app/lib/game/pontuacao.dart`, `app/lib/services/recordes.dart` e `Config` em `partida.dart`.

## 0. Portão
- A fórmula e os prazos são decisão do dono; mudar pede o OK dele com o valor atual e o novo. A tabela de recordes é só do aparelho (sem servidor): nunca subir dado de jogador.
- Mudar a fórmula **não reescreve** os recordes antigos: avisar o dono (a tabela mistura as duas fórmulas) ou propor limpar.

## 1. Pontos (`calcularPontos`)
`base = 1000 × parte do mundo do jogador (área) + 25 × territórios dele × 37 ÷ jogáveis do mapa` (`kJogaveisReferencia`; no mapa de 37 é igual ao de sempre; no mapa dividido do Economia, v0.27.0, cada um dos 44 vale 25 × 37 ÷ 44, para o recorde continuar comparável). Vitória soma `1000 + 1000 × (1 − tempo/3600)` (rapidez, zero a partir de 1 h de jogo, em segundos **de jogo**, já com a velocidade). Multiplica por nível (fácil 1, normal 1,5, difícil 2) × rivais (`1 + 0,1 × (rivais − 1)`) × modo (Realista e Economia 1,25; o Economia entra nos recordes desde a v0.20.0). Cobre derrota também: perder com muito mundo pontua.

## 2. Recordes
`Recordes.registrar` guarda os **10 melhores** em `shared_preferences` (`recordes_v1`) e devolve a posição (1 = "Novo recorde!"; nulo = fora). A tela do jogo grava uma vez ao acabar (`_registrarRecorde`) e mostra pontos e posição no fim; o botão RECORDES do menu lista. Dado corrompido volta como tabela vazia.

## 3. Partidas com limite (Relâmpago)
`Config.limite` em segundos de jogo (0 = sem; 600 = 10 min; 300 = Relâmpago 5 min, passo 4 do NOVO JOGO). No fim: vitória se o grupo do jogador (ele e aliados) tem mais mundo que **cada** outro grupo; senão derrota (`tempoEsgotado`). O relógio (`relogio`) aparece no topo, vermelho nos últimos 30 s.

## 4. Desafio do dia
`Config.doDia(data)`: 6 jogadores, normal, bônus 10, 10 minutos, `semente` = AAAAMMDD, simples. Mesma semente e regras para todo mundo no dia; o jogador escolhe o país inicial. O recorde guarda a data (`desafio`) e a tabela mostra "Desafio AAAA-MM-DD".

## 5. Testes que travam
`test/realista_test.dart` (grupo "tempo limite e pontuação"), `test/recordes_test.dart`, e em `jogo_screen_test.dart` o do relógio e da pontuação no fim; `menu_test.dart` (passo 4, Desafio do dia, Recordes).

## Resumo no fim da partida (v0.15.0)
- `Partida.historico` guarda os territórios de cada facção a cada 5 s de jogo (`kIntervaloHistorico`; vai no jogo salvo, chaves `hist` e `proxH`). A tela do fim (`_FimDeJogo`) desenha o gráfico de linhas (`GraficoHistorico`, a linha do jogador mais grossa) e mostra duração e maior domínio do jogador. Teste: `jogo_screen_test.dart` ("resumo do fim da partida").
