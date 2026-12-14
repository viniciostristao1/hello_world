---
name: modo-realista
description: Conduz mudanças no modo Realista do Hello World: os 3 tipos de território (Potência, Comum, Remoto: produção e defesa, lista fixa de países) e o número que o mapa mostra já com a defesa. Usar ao mexer em tipos, na lista de países, na defesa ou na legenda. Não usar para aliança comum e guerra (diplomacia-aliancas), nível da IA (niveis-ia) nem pontuação (pontuacao-recordes).
---

# Modo Realista — Hello World

Fonte da verdade: `AGENTS.md` §2 e `app/lib/game/tipos.dart` (tipos) e `app/lib/game/partida.dart` (defesa). O dono pediu (14/12/2026) dois modos escolhidos **antes** de começar (passo 3 do NOVO JOGO): **Simples** (`Modo.classico`: territórios iguais, o jogo de sempre) e **Realista** (`Modo.realista`). Nada do realista pode vazar para o simples: todo recurso passa por `realista` ou por `tipo(i)`, que devolve Comum no simples.

## 0. Portão
- Os números abaixo são decisão do dono (ele pediu "com muito cuidado"). Mudar um pede o OK dele, com o valor atual e o novo.
- Um recurso por vez; depois de cada um, testes e, se mexeu na IA, duelo (skill `niveis-ia`).
- VPS: `PROTOCOLO_VPS.md` (um `flutter` por vez, `--concurrency=1`).

## 1. Tipos de território (3 tipos, decisão do dono em 14/12/2026)
| Tipo | Selo | Produção | Defesa | Países (lista fixa em `tipos.dart`) |
|---|---|---|---|---|
| Potência | P | ×1,3 | ×1,0 | EUA, China, Alemanha, França, Índia, Canadá, Austrália |
| Comum | (sem selo) | ×1,0 | ×1,0 | todo o resto (Brasil, México, Argentina…) |
| Remoto | R | ×0,6 | ×1,4 | Groenlândia, Mongólia, Bolívia, Afeganistão, Chade, Níger, Mali, Mauritânia, Líbia, Cazaquistão |

- O tipo vem de `tipoPorId(id)`: lista fixa (`kPotencias`, `kRemotos`), igual em toda partida. Só os 38 países jogáveis do mapa contam (Japão e Reino Unido, por exemplo, não existem como território).
- Produção: `_producaoEm(i)` = produção do dono × `tipo(i).producao` (a IA usa ao prever defesa).
- Defesa em `_chegada`: cada atacante derruba `1/defesa` defensor. Com defesa 1 é a conta de sempre (30 contra 20 sobra 10; teste trava).
- **O número no mapa é o que basta superar para conquistar:** `Efeitos.numero(..., defesa:)` mostra `tropas × defesa` em território neutro ou de quem não é aliado (`MapaPainter._defesaVista`); no seu e nos de aliados mostra a tropa real. O jogador nunca vê a conta por baixo.
- Mandar aviões a um aliado reforça igual ao Simples (soma tropas inteiras, sem multiplicador).
- A IA pontua alvo por `tropas × defesa` menos `(produção − 1) × 8`.
- Selo no mapa: `MapaPainter._selo`; legenda no painel Jogadores (`legenda_tipos`).

## 2. Diplomacia no realista
- **Não há tratado de paz nem punição por traição** (o dono tirou, 14/12/2026, para não complicar). Relações: aliado, neutro, inimigo; guerra declarada faz a IA atacar esse inimigo de preferência (`diplomacia-aliancas`).
- Declarar guerra a um aliado só tira você da aliança; pode se aliar a outro na hora.
- Única regra extra do realista: a IA mais forte às vezes declara guerra a um aliado bem mais fraco (`_traicaoDaIA`, `chanceTraicao` 1/2,5/5% por rodada, só realista).

## 4. Testes que travam o modo
`test/realista_test.dart` (tipos, lista, defesa, produção, guerra a aliado, reforço, salvo) e `efeitos_test.dart` (número com defesa) e os de painel em `jogo_screen_test.dart`. Mudou número da tabela: ajuste a tabela daqui, a legenda e o teste no mesmo commit.
