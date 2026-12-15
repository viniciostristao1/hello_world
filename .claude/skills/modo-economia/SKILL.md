---
name: modo-economia
description: Conduz o modo Economia do Hello World (dinheiro, renda, Fábrica, Infraestrutura, Educação, alcance, empréstimo e dívida) e as simulações que acertam os números dele. Usar ao mexer nas regras ou nos números do Economia, ao simular duração da partida ou estratégia, ou ao levar uma fase do plano para o jogo. Não usar para o mercado entre facções (mercado-mundial), para o Realista (modo-realista) nem para os níveis da IA fora do Economia (niveis-ia).
---

# Modo Economia — Hello World

Fonte da verdade: o plano [`docs/ECONOMIA_PLANO.md`](../../../docs/ECONOMIA_PLANO.md) (regras, decisões do dono no §12, resultados das simulações no §14) e o código `app/lib/game/economia.dart` (parte de `partida.dart`). Estado em 15/12/2026: **regras no motor, sem tela, só no ramo `economia-sim`**; nada foi para o jogo.

## 0. Portão
- **O Simples e o Realista não mudam** (decisão do dono). Todo ramo novo passa por `economia` (`config.modo == Modo.economia`); tipos, neblina e número com defesa por `_herdaTipos`. Nunca fazer `realista` valer no Economia: `melhorar` e `_melhorarIA` cobrariam aviões.
- **Sorteio só dentro do ramo do Economia.** Um `_rng` a mais em código comum muda a sequência da IA do Realista e invalida os duelos medidos (skill `niveis-ia`).
- Os números com "decisão do dono" no plano (§12) só mudam com OK dele, com o valor atual, o novo e a simulação que justifica. Os demais são pontos de partida: mudar, simular e registrar no §14 do plano.
- Cada fase só vai para o jogo com aprovação do dono (plano §9). VPS: `PROTOCOLO_VPS.md` (um `flutter` por vez).

## 1. Onde está cada regra
| Regra | Código | Teste |
|---|---|---|
| Números (`ParametrosEconomia`) | `economia.dart` | — |
| Renda = tipo × povo × (1 + educação chegando) + fábrica, × multiplicador da produção | `rendaEm`, `_economiaAvancar` | `economia_test.dart` "renda" |
| Fábrica: produção (`_fatorFabrica` em `_producaoEm`) e, opcional, limite (`tetoPorFabrica` em `tetoDe`) | `economia.dart`, `partida.dart` | "Fábrica" |
| Infraestrutura: alcance (`alcanceDe`) ou velocidade do voo (`velocidadePorInfra`, `_fatorVoo` em `_decolar`) | idem | "alcance", "acelerar o voo" |
| Alcance por origem ou de fronteira (`alcanca`, `_naFronteira`) | `economia.dart`; filtros em `enviar`, `distribuir`, `_fontesDeReforco`, `_defender`, `alvoDaIA`, `_planoEco` | "alcance" |
| Conquista = revolta: zera evoluções e corta o povo | `EstadoEconomia.revolta` em `_chegada` | "revolta" |
| Empréstimo (1 min de renda, um por vez, 20%), vencimento automático, renovação 40% e 60%, 3ª falta = fim | `pegarEmprestimo`, `_economiaAvancar`, `_falir`; derrota em `_recontar` | grupo "dívida" |
| IA: investe na jogada (chance `chanceMelhorar`), estratégia (`EstrategiaIA`), prudência no empréstimo, reserva para a dívida | `_investirIA`, `_escolhaIA`, `_reservaDivida`, `_planoEco` | simulação |

## 2. Armadilhas já vistas (15/12/2026)
- **Alcance travado:** com alcance por origem de 255 e sem Infraestrutura, **nenhuma** partida de IAs acaba em 30 min (E1, E8): a IA não junta aviões de longe para derrubar país cheio. Não é só a IA: com ela tentando os 4 melhores alvos (`_planoEco`), continua travado.
- **Filtro de alcance antes de escolher, não só no `enviar`:** `_defender` e `pedirReforcos` contam o envio sem conferir se saiu; o `distribuir` usa `_decolar` direto.
- **A IA insiste no melhor alvo:** sem tentar os seguintes, falhava mais de 100 vezes por partida (`faltouAlcance`).
- **Dívida da IA:** pagar pede 1,2 min de renda em 2 min. A IA que só guarda nos últimos 30 s cai na 3ª falta (9 de 14 IAs falidas em 15 jogadores). Hoje: guarda o devido nos últimos 75 s (fácil), 90 s (normal) ou sempre (difícil), e só pega empréstimo com 3 países ou mais e sem ataque a caminho.
- **Limite de 99:** país cheio não produz; a Fábrica só rende onde há luta. A IA compra Fábrica só em país abaixo do limite.
- **Educação** sozinha não ganha duelo (só dá dinheiro, chega devagar e some na conquista).
- **Trava de 30 s** (`kGracaIA`): bloqueia a jogada inteira, compras incluídas. Com dinheiro inicial 0 não importa: em 30 s ninguém junta o preço da evolução mais barata.
- **Jogo salvo:** o Economia ainda não salva conta, dívida nem níveis (`toJson`); o `deJson` já lê o modo pelo nome.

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
No §14 do plano. Em uma linha: o alcance trava a partida e anula a economia. Sem alcance, com a Infraestrutura acelerando o voo (+25% por nível) e evoluções pelo dobro do preço, a partida de IAs normais dura ~14 a 23 min, investir vence não investir em 71% dos duelos e o empréstimo é neutro.

## 5. Conferência e entrega
1. `flutter analyze lib/ test/`; `flutter test --concurrency=1` (a suíte inteira: o Realista e o Simples têm de seguir verdes).
2. Mudou número: rodar o grupo que o mede e escrever o resultado no §14 do plano.
3. `python3 scripts/guarda_docs.py` "ok"; `git add` por caminho; no ramo `economia-sim` até a fase ser aprovada.
4. Ao levar para o jogo: tela (barra de dinheiro, ⬆ com Fábrica/Infraestrutura/Educação, Empréstimo), jogo salvo, menu (passo 3 com Economia, passo 4 só "Sem limite"), recordes de fora, prévia em PNG, versão e `publicar-conquista`.
