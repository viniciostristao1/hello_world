---
name: modo-economia
description: Conduz o modo Economia do Hello World (dinheiro, renda, Fábrica, Infraestrutura, Educação, empréstimo e dívida) e as simulações que acertam os números dele. Usar ao mexer nas regras ou nos números do Economia, ao simular duração da partida ou estratégia, ou ao levar uma fase do plano para o jogo. Não usar para o mercado entre facções (mercado-mundial), para o Realista (modo-realista) nem para os níveis da IA fora do Economia (niveis-ia).
---

# Modo Economia — Hello World

Fonte da verdade: o plano [`docs/ECONOMIA_PLANO.md`](../../../docs/ECONOMIA_PLANO.md) (regras, decisões do dono no §12, resultados das simulações no §14) e o código `app/lib/game/economia.dart` (parte de `partida.dart`). Estado em 15/12/2026: **fases 1 e 2 no jogo desde a v0.19.0** (dinheiro, evoluções, banco e dívida); guia "Como jogar o Economia" na v0.21.0; o Mercado (fase 3, v0.20.0) é da skill `mercado-mundial`; falta a fase 4 (empréstimo entre países, "a decidir" do dono).

## 0. Portão
- **O Simples e o Realista não mudam** (decisão do dono). Todo ramo novo passa por `economia` (`config.modo == Modo.economia`); tipos, neblina e número com defesa por `_herdaTipos`. Nunca fazer `realista` valer no Economia: `melhorar` e `_melhorarIA` cobrariam aviões.
- **Sorteio só dentro do ramo do Economia.** Um `_rng` a mais em código comum muda a sequência da IA do Realista e invalida os duelos medidos (skill `niveis-ia`).
- Os números com "decisão do dono" no plano (§12) só mudam com OK dele, com o valor atual, o novo e a simulação que justifica. Os demais são pontos de partida: mudar, simular e registrar no §14 do plano.
- Fase nova (empréstimo entre países) só vai para o jogo com aprovação do dono (plano §9). VPS: `PROTOCOLO_VPS.md` (um `flutter` por vez).

## 1. Onde está cada regra
| Regra | Código | Teste |
|---|---|---|
| Números (`ParametrosEconomia`) | `economia.dart` | — |
| Mapa dividido (v0.27.0, só no Economia: Rússia em 3; EUA, Canadá, Brasil, Austrália e China em 2; 44 jogáveis): `assets/mundo_economia.json` de `gerar_mapa.py --dividir`, `kMapaEconomia`; aviões neutros pela régua do mapa de hoje (`Mundo.areaRef`, chave `ar`); o menu escolhe o mapa pelo modo e o jogo salvo pela assinatura (`mapaDoJogo`). Guarda maior no começo (`capitalNoComeco` multiplica `kGuardaMax` até `comecoAte`; padrão 1 = desligada; era a capital até a v0.28.0) | `mundo.dart`, `menu_screen.dart`, `partida.dart` | `mundo_test.dart`, `economia_test.dart` "mapa dividido", `menu_test.dart` |
| Renda = tipo × povo × (1 + educação chegando) + fábrica, × multiplicador da produção | `rendaEm`, `_economiaAvancar` | `economia_test.dart` "renda" |
| Fábrica (+25% aviões, +0,2 $/s) e Educação (+35% renda, +10% aviões, chega em 60 s): `_fatorProducao` em `_producaoEm` | `economia.dart`, `partida.dart` | "Fábrica", "Educação" |
| Infraestrutura: aviões que saem do país +25% por nível (`velocidadePorInfra`, `_fatorVoo` em `_decolar`). **Sem alcance** (dono, 15/12/2026) | idem | "Infraestrutura" |
| Conquista = revolta: zera evoluções e corta o povo | `EstadoEconomia.revolta` em `_chegada` | "revolta" |
| Empréstimo (1 min de renda, 20%), vencimento automático, renovação 40% e 60%, 3ª falta = fim; **2º empréstimo** (v0.25.0, só com o 1º aberto: 30 s de renda a 40%, renova 60% e 80%; `segunda`, salvo em `div2`; a IA não pega) | `pegarEmprestimo`, `proximoEhSegundo`, `jurosDoProximo`, `devidoTotal`, `_economiaAvancar`, `_falir`; derrota em `_recontar` | grupo "dívida" |
| Tela: dinheiro e dívida na linha do topo com ≥ 800 de largura (`kLarguraEconomiaNoTopo`), senão numa 2ª linha embaixo do voltar (`_Caixa` sem ícone de banco desde a v0.21.1, pisca na última chance; toque abre o banco; ao lado, o botão `mercado` com os preços e o armazém, v0.36.0), banco (`_BancoDialog`, cartão dourado desde a v0.24.0: pegar, pagar, renovar; com 2 dívidas, uma linha curta para cada, `_divida`, e o `_pegar` apagado que explica), ⬆ **sempre no topo** (apagado sem país marcado: dá a dica; marcado: `_EvolucoesDialog`, 3 cartões lado a lado com o nível num círculo à direita do nome, preço "pelo Nº nível" e confirmação de 2 s no cartão (`confirmado_*`)), dica do começo (`_dica`), avisos (`EventoEconomia`) na linha de mensagens, embaixo (`recados.dart`), fim "Dívida impagável", recordes com ×1,25 | `jogo_screen.dart`; dinheiro dos rivais e legenda em `jogadores_panel.dart`; número com defesa em `mapa_painter.dart`; menu (Economia, neblina, só "Sem limite") em `menu_screen.dart` | `economia_tela_test.dart`, `menu_test.dart` |
| Guia "Como jogar o Economia" (v0.21.0): botão `como_jogar` (?) no canto de baixo à esquerda (v0.21.1), que pausa, e link no menu com o Economia marcado. Números de `ParametrosEconomia` (`minutosParaSePagar` faz a tabela de quanto tempo cada evolução leva para se pagar); conselhos em texto fixo: **número ou regra nova do Economia muda também o guia** | `features/jogo/como_jogar_economia.dart` | `economia_tela_test.dart` "guia", "tabela do guia" |
| Jogo salvo (`EstadoEconomia.toJson`/`carregar`, chave `eco`) | `economia.dart`, `partida.dart` | "jogo salvo e avisos" |
| IA: investe na jogada (chance `chanceMelhorar`), estratégia (`EstrategiaIA`, equilibrada em `pesosIA` 1-1-2), prudência no empréstimo, reserva para a dívida; ataca como no Realista (`planoDaIA`) | `_investirIA`, `_escolhaIA`, `_reservaDivida` | simulação |

## 2. Armadilhas já vistas (15/12/2026)
- **Alcance trava a partida (não re-propor sem simular):** com 255 por origem, nenhuma partida de IAs acabava em 30 min e investir empatava com não investir; 350, 450 e "de fronteira" também alongavam (plano §14.1). O dono tirou o alcance. Se voltar, o filtro tem de vir antes de escolher (`alvoDaIA`, `planoDaIA`, `_defender`, `pedirReforcos`, `distribuir`), não só no `enviar`.
- **Dívida da IA:** pagar pede 1,2 min de renda em 2 min. A IA que só guarda nos últimos 30 s cai na 3ª falta (9 de 14 IAs falidas em 15 jogadores). Hoje: guarda o devido nos últimos 75 s (fácil), 90 s (normal) ou sempre (difícil), e só pega empréstimo com 3 países ou mais e sem ataque a caminho.
- **Limite de 99:** país cheio não produz; a IA compra Fábrica só em país abaixo do limite. Fábrica subindo o limite foi testada e não ajudou (plano §14.2).
- **Entre IAs, investir pesa pouco** (52% a 69% contra quem não investe; só a Infraestrutura fica acima do acaso): mais força ou preço menor não mudou. Não "corrigir" isso só pelo duelo; o teste que falta é contra humano.
- **Trava do começo** (`Dificuldade.graca`: fácil 20 s, normal 15, difícil 8 desde a v0.29.0; 30/25/20 antes; 30 para todos até a v0.21.2): bloqueia a jogada inteira, compras incluídas. Com dinheiro inicial 0 não importa: nesse tempo ninguém junta o preço da evolução mais barata.
- **Guarda e IAs pelos neutros (v0.29.0, todos os modos):** 50 aviões de guarda no último país de cada um (`kGuardaMax`, no lugar da capital ×3), IAs com menos de 3 países só atacam neutros (ou quem as ataca) e deixam 25% em casa. Medido no grupo `G1` da simulação (plano, seção 15.11).
- **Tela deitada (~360 de altura):** diálogo com lista em pé esconde o fim; botões em `actions` e opções lado a lado. Conferir com prévia em PNG a 800×360.
- **Jogo salvo:** campo novo do Economia entra em `toJson` e `carregar`, com padrão seguro para salvo antigo (sem `eco` abre zerado).
- **Reserva do Mercado (v0.28.0):** evoluir e pagar no Mercado usam `dinheiroLivre` (o dinheiro das propostas na mesa fica preso); a dívida pode levar o reservado, e então a proposta sai com aviso. Gasto novo de dinheiro do Economia também passa por `dinheiroLivre`.

## 3. Simular
`app/test/sim/economia_sim.dart` não entra na suíte (não termina em `_test.dart`). Rodar um grupo por vez, em `app/`:
```bash
nice -n 19 /root/flutter/bin/flutter test --concurrency=1 test/sim/economia_sim.dart --plain-name 'E10' > /tmp/sim.log 2>&1; grep 'SIM|' /tmp/sim.log
```
- Custo medido: 20 a 80 s por grupo, ~430 MB. Conferir `free -h` antes.
- **Partida (`bateria`):** só IAs; o jogador fica parado na Groenlândia com 9999 aviões (ninguém o toma) e a partida "acaba" quando sobra uma IA. Mede a mediana do fim, quantas acabam até 15 e 30 min, IAs vivas aos 5/10/15/20 min, compras por tipo, empréstimos, faltas e falidas.
- **Duelo:** 2 IAs, posições trocadas a cada semente, 900 s, vence quem tem mais mundo. Mede se uma estratégia ganha da outra.
- **Ruído:** com 16 a 24 sementes, um duelo varia ±2 a 3 vitórias e a mediana pula vários minutos (a distribuição é dupla: ou acaba cedo ou arrasta). Use 24 sementes para decidir e compare variantes na mesma bateria.
- Variante nova: um `ParametrosEconomia` a mais num grupo `E<n>`; regra nova: parâmetro com valor padrão que não muda nada, teste em `economia_test.dart` e só então a variante.
- Duração alvo do dono: **15 min**. O botão de velocidade acelera tudo (renda e dívida contam tempo de jogo): 22 min de jogo a 1,5× são ~15 min de relógio.

## 4. Resultados de referência
No §14 do plano. Em uma linha: com as regras de hoje (sem alcance, custos em dobro e +20% na v0.25.0, povo 40% na conquista, IA 1-1-2), metade das partidas de IAs normais acaba em 15 min, com mediana de ~19 min com 4 jogadores e ~20 com 6 (`E9 preços`, 48 sementes); nenhuma estratégia domina; só Infraestrutura × não investe 69% (`E8`); empréstimo neutro.

## 6. Mudar preço (o dono pede "mais caro", "mais barato")
1. Os preços moram só em `ParametrosEconomia` (`custoFabrica`, `custoInfra`, `custoEducacao`; avião em `valorAviao`; juros em `jurosIniciais`, `jurosSegundo`). O guia, a mesa do Mercado e o teto do pedido leem dali.
2. Mudar a lista (+20% da v0.25.0: 144/288/576, 96/192/384, 120/240/480) e o comentário com os valores de antes.
3. Testes com preço escrito: `economia_test.dart` (Fábrica, Infraestrutura), `mercado_test.dart` (margens sobre o nível: 1º × 1,15 etc.), `economia_tela_test.dart` ("Faltam $X", a tabela do guia, o Mercado). Refazer cada conta do comentário, não só o número.
4. Simular com os preços de antes e os novos nas mesmas 48 sementes (grupo `E9 preços` do `economia_sim.dart`: trocar o `antes`) e anotar no plano §14 e no §3.
5. O "a confirmar": o que mais o pedido pode querer dizer (avião, juros, melhorias do Realista) fica escrito no AGENTS §7.

## 5. Conferência e entrega
1. `flutter analyze lib/ test/`; `flutter test --concurrency=1` (a suíte inteira: o Realista e o Simples têm de seguir verdes).
2. Mudou número: rodar o grupo que o mede e escrever o resultado no §14 do plano.
3. `python3 scripts/guarda_docs.py` "ok"; `git add` por caminho; no ramo `economia-sim` até a fase ser aprovada.
4. Mexeu na tela: prévia em PNG a 800×360 (topo, evoluções, banco), versão e `publicar-conquista`.
