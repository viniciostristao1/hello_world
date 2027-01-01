---
name: campanha
description: Conduz mudanças na campanha do Hello World (v0.16.0): as 7 missões por região, vitória só do jogador, estrelas por tempo, desbloqueio, aviso de guerra a aliado. Usar ao mexer em missões, estrelas, progresso ou na tela da campanha. Não usar para o modo livre (diplomacia-aliancas, modo-realista) nem para publicar (publicar-conquista).
---

# Campanha (v0.16.0, pedido do dono)

## 1. Regras (decididas pelo dono em 14/12/2026)
- 7 missões em `lib/game/campanha.dart` (`kMissoes`): América do Sul, América do Norte, Europa, África, Ásia, Duas Américas, O mundo em 15 minutos (Realista). O mapa tem **37 países jogáveis**; a Oceania (só Austrália) não é missão sozinha.
- **Só o jogador conta:** vence quem tem **sozinho** todos os alvos (`Partida.missaoCompleta`). Aliados não contam, então no fim é preciso declarar guerra a um aliado. A vitória "nenhum inimigo vivo" do jogo livre **não vale** na missão.
- Quando o jogador e os aliados já têm todos os alvos e só falta tirar dos aliados (`missaoPedeGuerra`), o botão **Jogadores** pulsa (`_Pulsar`) e a linha de mensagens diz "Só falta tirar dos aliados…". Só nesse momento.
- Tempo esgotado ou sem território = derrota. Estrelas (`estrelasDaVitoria`): 1 ao vencer, 2 em até 2/3 do tempo, 3 em até 1/3.
- O jogador escolhe o país inicial, mas **só dentro da região da missão** (o toque fora dela é ignorado). Os países da missão que não são dele ficam com contorno amarelo suave.
- A missão seguinte só abre depois de vencer a anterior (`ProgressoCampanha.aberta`); estrelas em `shared_preferences` (`campanha_v1`).
- **Só na região (v0.17.0):** as IAs nascem dentro dos alvos e só escolhem alvos neles (`Partida._palco`); fora da região tudo fica neutro. **O jogador também (v0.17.2, pedido do dono):** só países da região recebem aviões (`Partida.naRegiao`, checado em `enviar`); na tela, `_ondeToca` trata país de fora como mar (o toque limpa a seleção, a seta não aponta para ele). Motivo: fora da região nenhuma IA ataca, e ali o jogador produziria em paz e não perderia por território.
- **O mapa mostra só a região (v0.17.2, pedido do dono):** `Partida.regiao` (nulo na missão do mundo todo) e `aparece(i)`; o `MapaPainter` pula o que não aparece; a tela abre com `Camera.enquadrar` na `Mundo.caixaDaRegiao` (maior anel de cada país mais as ilhas a até 150 unidades: Fiji, Chukotka e Aleutas cruzam a linha de data e, com elas, a janela viraria o mapa inteiro), `limitar` prende a câmera nessa janela e o botão Continentes some. Missão nova: o teste "a janela de cada região..." confere que a janela cobre os países e tem menos da metade da largura do mapa.
- **Pelo menos 4 jogadores em toda missão** (pedido do dono, 01/01/2027, v0.38.2; a 1ª tinha 3).
- **As três primeiras têm quase um país por jogador** (5 para 4; a 2ª e a 3ª, 4 para 4, sem neutro): todos começam no último país, com a guarda de 50. Com os 25 aviões de sempre ninguém ataca ninguém: a 2ª e a 3ª travaram da v0.29.0 à v0.38.1 (0% de vitórias sem aliança). Por isso nelas os rivais começam só com a guarda (`avioesDosRivais: 0`), o jogador com `bonus` 50, 50 e 70, e a dica "Ataque logo" aparece no começo. A 2ª e a 3ª têm 8 min, para as 3 estrelas serem possíveis (até 160 s; a vitória mais rápida simulada leva uns 140). A guarda em si é igual em todos os modos (decisão do dono, 18/12/2026): não mexer nela por aqui.
- `iniciar` precisa de um país livre por IA; missão nova com mais IAs que países quebra a partida (o teste "as IAs nascem dentro da região" pega).
- Semente fixa por missão (`7000 + i`). Missão não entra na tabela de Recordes.

## 2. Onde mexer
`Config.missao` (índice); `Partida.alvos`, `alvosMeus`, `missaoCompleta`, `missaoPedeGuerra`, ramo da missão no começo de `_recontar`; salvo `mis`. Tela: `_ProgressoDaMissao`, `_Pulsar`, `_FimDeJogo(missao, estrelas)`; menu: botão `campanha` e `_campanha`.

## 3. Testes
`test/campanha_test.dart` (regras, estrelas, salvo, progresso, menu, começo restrito, pulso e fim). Ele também **joga** 40 partidas de cada uma das três primeiras missões com um robô comum, sem aliança (`test/sim/robo_campanha.dart`), e cobra um mínimo de vitórias: mexeu em combate, guarda, produção ou IA, é ele que avisa se a campanha travou.
