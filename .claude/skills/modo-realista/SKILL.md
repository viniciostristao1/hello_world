---
name: modo-realista
description: Conduz mudanças no modo Realista do Hello World: tipos de território (produção e defesa), tratados de paz com prazo e traição (aliado que trai, quebra de tratado, desconfiança). Usar ao mexer em tipos, tratados, traição, no botão Paz ou na legenda. Não usar para aliança comum e guerra (diplomacia-aliancas), nível da IA (niveis-ia) nem pontuação (pontuacao-recordes).
---

# Modo Realista — Hello World

Fonte da verdade: `AGENTS.md` §2 e `app/lib/game/tipos.dart` (tipos) e `app/lib/game/partida.dart` (tratados e traição). O dono pediu (14/12/2026) dois modos escolhidos **antes** de começar (passo 3 do NOVO JOGO): **Simples** (`Modo.classico`: territórios iguais, sem tratados nem traição, o jogo de sempre) e **Realista** (`Modo.realista`). Nada do realista pode vazar para o simples: todo recurso passa por `realista` ou por `tipo(i)`, que devolve planície no simples.

## 0. Portão
- Os números abaixo são decisão do dono (ele pediu "com muito cuidado"). Mudar um pede o OK dele, com o valor atual e o novo.
- Um recurso por vez; depois de cada um, testes e, se mexeu na IA, duelo (skill `niveis-ia`).
- VPS: `PROTOCOLO_VPS.md` (um `flutter` por vez, `--concurrency=1`).

## 1. Tipos de território
| Tipo | Selo | Produção | Defesa | Proporção |
|---|---|---|---|---|
| Metrópole | M | ×1,8 | ×1,0 | 12% |
| Industrial | I | ×1,4 | ×1,0 | 20% |
| Planície | (sem selo) | ×1,0 | ×1,0 | 30% |
| Fortaleza | F | ×0,7 | ×1,5 | 20% |
| Deserto | D | ×0,4 | ×0,9 | 18% |

- O tipo vem de `tipoPorId(id)` (hash do código do país): **fixo**, igual em toda partida e sem dado real de economia. É regra do jogo, não geografia; não prometer realismo geográfico.
- Produção: `_producaoEm(i)` = produção do dono × `tipo(i).producao` (e é ela que a IA usa ao prever defesa).
- Defesa em `_chegada`: cada atacante derruba `1/defesa` defensor. Vence quem passa: o conquistador fica com `ataque − defesa×tropas`; se não vence, o defensor fica com `(defesa×tropas − ataque)/defesa`. Com defesa 1 é a conta de sempre (30 contra 20 sobra 10; teste trava).
- A IA pontua alvo por `tropas × defesa` menos `(produção − 1) × 8`: prefere metrópole e industrial, evita fortaleza e deserto.
- Selo no mapa: `MapaPainter._selo`; legenda no rodapé do painel Jogadores (`legenda_tipos`).

## 2. Tratados de paz
- `proporTratado(de, para)`: pede a **cada membro vivo** da aliança de `para`. Chance de aceitar = (85% se ele é mais fraco que o grupo de `de`, 40% se mais forte) × (1,2 − `exigeAvioes` do nível dele).
- Dura `kDuracaoTratado` = 180 s de jogo; depois avisa "terminou". Recusa dá 20 s de espera (como a aliança). Botão **Paz** (`paz_<rep>`) no painel, só no realista.
- Durante o tratado a IA não escolhe o parceiro como alvo (`alvoDaIA`). A IA propõe tratado a outras IAs (30% das rodadas de diplomacia). Ela **não** propõe ao jogador.
- Quem ataca o parceiro (`enviar`) ou declara guerra a ele rompe o tratado (`quebrarTratado`) e vira **traidor**.

## 3. Traição e desconfiança
- Traição = declarar guerra a quem é aliado (jogador ou IA) no realista. Aviso "traição", e o traidor fica `kDuracaoDesconfianca` = 240 s sem conseguir aliança nem tratado (`desconfiam`, respostas dedicadas).
- A IA aliada trai sozinha só no realista: `chanceTraicao` por rodada (fácil 1%, normal 2,5%, difícil 5%), só contra aliado mais de 20% mais fraco. Rara de propósito (o dono quer que as IAs mudem de lado pouco).
- Tratados e traidores vão no jogo salvo (`trat`, `traid`).

## 4. Testes que travam o modo
`test/realista_test.dart` (tipos, defesa, produção, tratados, traição, salvo) e os de painel em `jogo_screen_test.dart`. Mudou número da tabela: ajuste a tabela daqui, a legenda e o teste no mesmo commit.
