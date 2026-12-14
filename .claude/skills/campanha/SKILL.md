---
name: campanha
description: Conduz mudanças na campanha do Hello World (v0.16.0): as 7 missões por região, vitória só do jogador, estrelas por tempo, desbloqueio, aviso de guerra a aliado. Usar ao mexer em missões, estrelas, progresso ou na tela da campanha. Não usar para o modo livre (diplomacia-aliancas, modo-realista) nem para publicar (publicar-conquista).
---

# Campanha (v0.16.0, pedido do dono)

## 1. Regras (decididas pelo dono em 14/12/2026)
- 7 missões em `lib/game/campanha.dart` (`kMissoes`): América do Sul, América do Norte, Europa, África, Ásia, Duas Américas, O mundo em 15 minutos (Realista). O mapa tem **37 países jogáveis**; a Oceania (só Austrália) não é missão sozinha.
- **Só o jogador conta:** vence quem tem **sozinho** todos os alvos (`Partida.missaoCompleta`). Aliados não contam, então no fim é preciso declarar guerra a um aliado. A vitória "nenhum inimigo vivo" do jogo livre **não vale** na missão.
- Quando o jogador e os aliados já têm todos os alvos e só falta tirar dos aliados (`missaoPedeGuerra`), o botão **Jogadores** pulsa (`_Pulsar`) e aparece a faixa "Só falta tirar dos aliados…". Só nesse momento.
- Tempo esgotado ou sem território = derrota. Estrelas (`estrelasDaVitoria`): 1 ao vencer, 2 em até 2/3 do tempo, 3 em até 1/3.
- O jogador escolhe o país inicial, mas **só dentro da região da missão** (o toque fora dela é ignorado). Os países da missão que não são dele ficam com contorno amarelo suave.
- A missão seguinte só abre depois de vencer a anterior (`ProgressoCampanha.aberta`); estrelas em `shared_preferences` (`campanha_v1`).
- **Só na região (v0.17.0):** as IAs nascem dentro dos alvos e só escolhem alvos neles (`Partida._palco`); fora da região tudo fica neutro. O jogador ainda pode mandar aviões para fora da região, onde nenhuma IA ataca: pergunta em aberto ao dono (AGENTS §7).
- As missões 2 e 3 têm 4 países para 4 jogadores (você e 3 IAs): começam sem país neutro. `iniciar` precisa de um país livre por IA; missão nova com mais IAs que países quebra a partida (o teste "as IAs nascem dentro da região" pega).
- Semente fixa por missão (`7000 + i`). Missão não entra na tabela de Recordes.

## 2. Onde mexer
`Config.missao` (índice); `Partida.alvos`, `alvosMeus`, `missaoCompleta`, `missaoPedeGuerra`, ramo da missão no começo de `_recontar`; salvo `mis`. Tela: `_MissaoAvisos`, `_Pulsar`, `_FimDeJogo(missao, estrelas)`; menu: botão `campanha` e `_campanha`.

## 3. Testes
`test/campanha_test.dart` (regras, estrelas, salvo, progresso, menu, começo restrito, pulso e fim).
