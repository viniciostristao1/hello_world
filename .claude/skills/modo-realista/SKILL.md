---
name: modo-realista
description: Conduz mudanças no modo Realista do Hello World: os 3 tipos de território (Potência, Comum, Remoto: lista fixa de países), o número que o mapa mostra já com a defesa e as melhorias compradas com aviões (Fortaleza, Porto, Aeroporto, Depósito). Usar ao mexer em tipos, melhorias, defesa, na legenda ou na IA que melhora. Não usar para aliança comum e guerra (diplomacia-aliancas), nível da IA (niveis-ia) nem pontuação (pontuacao-recordes).
---

# Modo Realista — Hello World

Fonte da verdade: `AGENTS.md` §2 e `app/lib/game/tipos.dart` (tipos) e `app/lib/game/partida.dart` (defesa). O dono pediu (14/12/2026) dois modos escolhidos **antes** de começar (passo 1 do NOVO JOGO desde a v0.23.0): **Simples** (`Modo.classico`: territórios iguais, o jogo de sempre) e **Realista** (`Modo.realista`). Nada do realista pode vazar para o simples: todo recurso passa por `realista` ou por `tipo(i)`, que devolve Comum no simples.

## 0. Portão
- Os números abaixo são decisão do dono (ele pediu "com muito cuidado"). Mudar um pede o OK dele, com o valor atual e o novo.
- Um recurso por vez; depois de cada um, testes e, se mexeu na IA, duelo (skill `niveis-ia`).
- VPS: `PROTOCOLO_VPS.md` (um `flutter` por vez, `--concurrency=1`).
- O Economia (skill `modo-economia`) herda os tipos, a neblina e o número com defesa (`_herdaTipos`): mudar isso aqui muda lá também; as melhorias não (lá são evoluções pagas com dinheiro).

## 1. Tipos de território (3 tipos, decisão do dono em 14/12/2026)
| Tipo | Selo no mapa: nenhum | Produção | Defesa | Países (lista fixa em `tipos.dart`) |
|---|---|---|---|---|
| Potência | - | ×1,3 | ×1,0 | EUA, China, Alemanha, França, Índia, Canadá, Austrália |
| Comum | - | ×1,0 | ×1,0 | todo o resto (Brasil, México, Argentina…) |
| Remoto | - | ×0,6 | ×1,4 | Groenlândia, Mongólia, Bolívia, Afeganistão, Chade, Níger, Mali, Mauritânia, Líbia, Cazaquistão |

- O tipo vem de `tipoPorId(id)`: lista fixa (`kPotencias`, `kRemotos`), igual em toda partida. Só os 37 países jogáveis do mapa contam (Japão e Reino Unido, por exemplo, não existem como território). O mapa dividido do Economia (v0.27.0, `mundo_economia.json`) tem 7 partes a mais: `CAN_N`, `RUS_SIB`, `RUS_ORI`, `CHN_O` e `AUS_O` estão em `kRemotos`; `USA_O` e `BRA_N` são Comuns; a parte que fica com o id do país mantém o tipo dele. Esses ids não existem no mapa de hoje, então o Realista não muda.
- Produção: `_producaoEm(i)` = produção do dono × `tipo(i).producao` (a IA usa ao prever defesa).
- Defesa em `_chegada`: cada atacante derruba `1/defesa` defensor. Com defesa 1 é a conta de sempre (30 contra 20 sobra 10; teste trava).
- **O número no mapa é o que basta superar para conquistar:** `Efeitos.numero(..., defesa:)` mostra `tropas × defesa` em território neutro ou de quem não é aliado (`MapaPainter._defesaVista`); no seu e nos de aliados mostra a tropa real. O jogador nunca vê a conta por baixo.
- Mandar aviões a um aliado reforça igual ao Simples (soma tropas inteiras, sem multiplicador).
- A IA pontua alvo por `tropas × defesa` menos `(produção − 1) × 8`.
- **Sem selos P/R no mapa** (o dono não quis, 14/12/2026): o tipo aparece só na legenda do painel Jogadores (`legenda_tipos`, com os países de cada tipo). O mapa mostra o **sinal de aliado** (bolinha azul com visto) nos países de aliados, nos dois modos (`MapaPainter._sinalAliado`).

## 1b. Melhorias (v0.14.0, decisão do dono em 14/12/2026)
- Seleção: marcar um país seu (toque, como para atacar) e tocar no botão ⬆ amarelo do topo (`melhorar`); abre o menu (`_MelhoriasDialog`) e pausa o jogo.
- Quatro, uma vez cada por país: **Fortaleza** (defesa ×1,5, `defesaDe`), **Porto** (produção ×1,5, `_producaoEm`), **Aeroporto** (aviões que saem voam ×1,5 mais rápido, `Esquadrao.velocidade`), **Depósito** (limite 99→150, `tetoDe`).
- Custo: as três primeiras 30, 60, 100 **na ordem de compra** no mesmo país (`kCustosMelhoria`); Depósito 150 fixo (`kCustoDeposito`).
- **Pagamento (decisão do dono, v0.14.1):** o custo é **dividido por igual entre todos os países do jogador** (como um império): 30 com 3 países = 10 de cada. Quem não tem a parte paga o que tem e o resto é redividido entre os demais; a sobra do arredondamento fica com os mais cheios. Só compra se o total cobre o custo. Dá para evoluir um país de fronteira sem esvaziá-lo.
- **Fortaleza não converte aviões:** os 20 de um país continuam 20; ×1,5 vale só quando ele é atacado (cada atacante derruba 1/1,5 defensor) e é o que o inimigo vê no número do alvo (30).
- Conquistar o país apaga as melhorias. Vão no jogo salvo (4º item de `estado`; velocidade do esquadrão em `esq`).
- IA (`_melhorarIA`, `MelhoriaPorNivel`): na jogada, antes de atacar, chance fácil 25%, normal 50%, difícil 90%; Fortaleza no país ameaçado, senão Depósito/Porto/Fortaleza no país mais cheio (≥ 40 aviões), sempre sobrando 30 aviões. Só no realista. Medido em 14/12/2026 (16 sementes, 420 s): a ordem dos níveis continua (difícil × normal 16 a 0, normal × fácil 16 a 0), e o difícil termina com ~38 melhorias por partida; contra humano, não medido.
- Testes: `realista_test.dart` (grupo "melhorias") e `jogo_screen_test.dart` (botão e compra).

## 1c. Neblina de guerra (v0.15.0, escolhida antes de começar, só no Realista)
- Passo 3 do NOVO JOGO: aparece "Sem neblina / Com neblina" quando o modo é Realista (`Config.neblina`; no Simples é ignorada).
- Regra (`Partida.numeroVisivel`, alcance `kAlcanceVisao` = 330 unidades de mapa): o número de aviões de um país que não é seu nem de aliado só aparece se algum país seu ou de aliado está ao alcance; senão **não mostra valor nenhum** (sem "?"; decisão do dono, v0.15.1). A cor do dono continua visível; esquadrões em voo continuam visíveis. No painel Jogadores, a linha de aviões dos rivais some.
- Decisão minha: o alcance (330) e o que fica escondido (só o número). A IA não é afetada pela neblina.
- A velocidade dos aviões novos (produção) saiu do menu e fica no painel Ritmo do topo do jogo (botão `ritmo`, pílulas `producao_X×`, `Partida.producaoVivo`, muda a qualquer hora e vai no jogo salvo).

## 2. Diplomacia no realista
- **Não há tratado de paz nem punição por traição** (o dono tirou, 14/12/2026, para não complicar). Relações: aliado, neutro, inimigo; guerra declarada faz a IA atacar esse inimigo de preferência (`diplomacia-aliancas`).
- Declarar guerra a um aliado só tira você da aliança; pode se aliar a outro na hora.
- Única regra extra do realista: a IA mais forte às vezes declara guerra a um aliado bem mais fraco (`_traicaoDaIA`, `chanceTraicao` 1/2,5/5% por rodada, só realista).

## 3. Testes que travam o modo
`test/realista_test.dart` (tipos, lista, defesa, produção, guerra a aliado, reforço, salvo) e `efeitos_test.dart` (número com defesa), neblina em `realista_test.dart` e os de painel em `jogo_screen_test.dart`. Mudou número da tabela: ajuste a tabela daqui, a legenda e o teste no mesmo commit.
