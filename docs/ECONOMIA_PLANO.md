# Plano — Modo Economia

**Estado:** rascunho aprovado pelo dono em 15/12/2026; revisão de coerência e decisões do dono no mesmo dia (§12);
**nada implementado**. Os números são **pontos de partida**, salvo os que o dono fixou (dívida, alcance mínimo): serão
acertados por simulação (duelos headless, como em `niveis-ia`) antes de qualquer versão.

Como ler: §1 a §8 são as regras; §9 as fases; §10 o impacto no código; §11 os testes; §12 as decisões do dono e os
padrões propostos pelo Claude; **§13 o que ainda está em aberto**; **§14 as simulações de 15/12/2026 e as
recomendações** (o alcance e a Educação estão em revisão por causa delas).

## 1. Ideia
Um terceiro modo, **Economia**, ao lado de Simples e Realista. Ele **nasce do Realista**: herda os 3 tipos de
território (Potência, Comum, Remoto), a neblina, o número do mapa já com a defesa e as regras da v0.18.3 (capital ×2,
IAs só jogam após 30 s). **Não herda as melhorias do Realista** (Fortaleza, Porto, Aeroporto, Depósito): no Economia as
evoluções são só Fábrica, Infraestrutura e Educação. **O Simples e o Realista não mudam em nada.**

A economia é o **motor da guerra**: a ação continua sendo o principal e **vence quem conquista o mundo**. Quem cuida mal
da economia perde força. Regra para não virar planilha: **poucos números, cada decisão é um toque, o efeito aparece logo
no mapa.**

## 2. Recursos
| Recurso | O que é | De onde vem | Para que serve |
|---|---|---|---|
| **Aviões** | como hoje, por território | produção de cada território (a Fábrica aumenta) | atacar, defender e troca com aliados (§4) |
| **Dinheiro** | uma conta por facção | renda dos territórios (§2.1) e empréstimo (§5) | comprar evoluções, comprar no mercado, pagar a dívida |
| **Povo** | capacidade de renda de cada território | cresce sozinho se o território vai bem | multiplica a renda |

- Dinheiro **não compra avião direto** (senão só se empilharia dinheiro e a produção perderia o sentido). A única via
  é o mercado com um aliado, e ela tem limite (§4).
- A conta de dinheiro (e a dívida) é **da facção**, não do território. Território conquistado muda de dono, a conta não.
- Facção eliminada: a conta e a dívida somem junto.

### 2.1 Renda
`renda por segundo = soma, nos territórios da facção, de povo × rendimento por pessoa + bônus de fábricas`
- A **educação** aumenta o rendimento por pessoa daquele território. Efeito lento.
- As **fábricas** acrescentam um bônus de dinheiro e, principalmente, produção de aviões.
- O **tipo do território** (Potência, Comum, Remoto) dá o povo e o rendimento base (valores a definir).
- A renda segue **o mesmo multiplicador da produção de aviões**: o nível da IA (fácil 60%, normal 80%, difícil 100%) e
  o botão de produção do jogo (vale para todos). Assim, mexer no botão não muda o peso da economia.
- Primeira versão: o povo pode ser só um multiplicador interno por território, sem número visível (decidir na fase 1).

## 3. Evoluir um território (só no modo Economia)
**Regra do dono: no modo Economia, evoluir não custa aviões.** Tudo que evolui um território só se obtém de duas formas:
**pagando com dinheiro** ou **pelo mercado** (§4). Aviões ficam para atacar, defender e trocar com aliados.

| Evolução | Efeito | Negociável |
|---|---|---|
| **Fábrica** (níveis) | mais produção de aviões e um pouco mais de dinheiro | sim |
| **Infraestrutura** (níveis) | mais **alcance** dos aviões, acima do mínimo (§3.1) | sim |
| **Educação** (níveis) | mais rendimento do povo | **nunca** |

- Cada nível custa mais dinheiro que o anterior.
- **Conquistado, o território perde todas as evoluções** (decisão do dono: é a revolta do povo). O alcance dele volta
  ao mínimo.
- A produção para no limite do país (99 aviões; sem Depósito no Economia, o limite não sobe): num país cheio, a Fábrica
  só rende o dinheiro.

### 3.1 Alcance dos aviões (só no Economia) — em revisão: as simulações (§14) recomendam tirar
- O avião só voa até uma distância máxima, em unidades de mapa, entre o centro (`ancora`) do país de origem e o do
  destino. O mapa não tem lista de vizinhos: medir em "saltos" exigiria dado novo no `gerar_mapa.py`, e não há
  fronteira por terra entre a América e a África.
- **Alcance mínimo de 255** (decisão do dono, 15/12/2026). É a menor distância que deixa o mundo inteiro ligado: as
  Américas só se ligam ao resto por Brasil–Mali (254,6), a Oceania por Indonésia–Mianmar (244,5) e a Groenlândia pela
  Suécia (217,9). Abaixo disso o mundo se parte, e uma IA que ninguém alcança impede a vitória (que exige não sobrar
  inimigo vivo); com 100, seis países não alcançariam ninguém. Com 255, cada país alcança em média ~10 dos outros 36
  (hoje alcança todos), o que já obriga a avançar por etapas.
- A Infraestrutura soma alcance acima do mínimo. Nada baixa o alcance de um país abaixo de 255.
- Vale para tudo que voa: o jogador (arrasto, toque, segurar), as IAs (ataque e a defesa do difícil), o modo
  automático, o reforço de aliados e os aviões do mercado.
- O alcance **aparece no mapa**: com um país marcado ou durante o arrasto, o que está fora do alcance fica apagado (ou a
  seta fica vermelha). Sem isso, o arrasto parece não fazer nada.

## 4. Mercado mundial
Uma **tabela de propostas** ("dou X, quero Y"), aberta a todas as facções vivas **que não estão em guerra** com quem
propõe. "Neutro" aqui é a facção sem aliança e sem guerra com você (`Relacao.neutra`), não o território sem dono.

| Com quem | O que se negocia |
|---|---|
| **Aliado** | troca direta de recursos: aviões, dinheiro, níveis de Fábrica e de Infraestrutura (qualquer item por outro diferente) |
| **Neutro** | só por dinheiro: níveis de Fábrica e de Infraestrutura. **Neutro não vende nem compra aviões** (decisão do dono) |
| **Em guerra** | nada |

- **Educação nunca se negocia.**
- O jogador publica uma proposta na tabela ou aceita uma que está lá. A IA aceita a do jogador se o valor for justo para
  ela (tabela de equivalência, com margem que depende do nível da IA) e publica as suas.
- **Avião por dinheiro, só entre aliados e com limite** (decisão do dono): a IA só vende aviões que sobram (de países
  sem ataque a caminho, guardando uma reserva, como no reforço) e espera 30 s entre duas trocas com o mesmo aliado
  (como `kEsperaReforco`). Sem o limite, o aliado vira loja de aviões, o que o §2 proíbe.
- Aviões trocados **viajam de verdade**: saem de um território do doador que alcance (§3.1) um território do
  receptor, como o reforço a aliado. Se nenhum alcança, a troca de aviões não é oferecida.
- **Aviões de troca ainda no ar quando a aliança acaba atacam o destino, como qualquer avião hoje** (decisão do dono).
  O que já passou (dinheiro, níveis, aviões que pousaram) fica. É o risco de trocar: a IA sai da aliança (4% por rodada)
  e trai aliado mais fraco (regra herdada do Realista).
- Dinheiro e níveis passam na hora. O doador perde um nível num país dele e o receptor ganha um nível num país seu; os
  dois países são escolhidos sozinhos pelo jogo (regra exata na fase 3), para não abrir o mapa dentro do mercado.
- Neutro não é amigo: hoje uma IA neutra também ataca você (a guerra declarada só a faz preferir você como alvo).
  Vender a um neutro pode fortalecer quem vai atacar.
- Imposto de importação/exportação: **fora** da primeira versão (ideia da fase 5).

## 5. Dívida e juros
Regra do dono (15/12/2026): **o limite da dívida é não ter como pagar.** Não há calote.

- **Empréstimo:** do "banco" do jogo, de **até 1 minuto da renda** do momento, **um por vez** (só se pega outro depois
  de quitar). O botão mostra quanto dá para pegar e quanto se vai dever.
- **Prazo de 2 min** (de jogo), **juros de 20%**: pega 100, deve 120.
- **Inflação = juros que sobem a cada renovação** (+20 pontos): quem não paga no vencimento renova, com os juros sobre
  o que deve.

| Situação | Juros | Deve | Vence em |
|---|---|---|---|
| Empréstimo de 100 | 20% | 120 | 2 min |
| 1ª falta: renova | +40% de 120 | 168 | 4 min |
| 2ª falta: renova | +60% de 168 | 268,80 | 6 min |
| **3ª falta** | — | — | **fim de jogo** |

- **No vencimento:** quem tem dinheiro paga sozinho; quem prefere guardar o dinheiro toca em **Renovar** antes do
  vencimento (conta como falta); sem dinheiro, renova sozinho. Dá para pagar antes do vencimento a qualquer hora.
- **3ª falta termina o jogo:** derrota do jogador, com texto próprio ("dívida impagável"). Uma IA na 3ª falta sai do
  jogo, e os países dela ficam neutros com os aviões que têm.
- O empréstimo é de até 1 min da renda **no momento em que se pega**: quem pega e depois perde países pode não ter como
  pagar. É o risco que a regra quer.

## 6. Vitória e derrota
- Vitória: **conquistar o mundo** (não resta inimigo vivo), igual ao jogo livre. Derrota: ficar sem território ou a
  3ª falta da dívida.
- A economia só decide **quem chega lá**. As regras da v0.18.3 continuam valendo no Economia: capital defende ×2 e as
  IAs só jogam após 30 s (a trava bloqueia a jogada inteira, compras incluídas: §13).
- **Só partida sem limite de tempo** (decisão do dono): no Economia, o passo 4 do NOVO JOGO não oferece 10 min nem
  Relâmpago. Campanha, Desafio do dia e Recordes também ficam fora por enquanto (§12).

## 7. Interface
- Barra no topo: **dinheiro (+ por segundo)** e, se houver, **a dívida** (quanto deve e a contagem até vencer). Antes
  do último vencimento (o da 3ª falta), a dívida pisca e um aviso diz que não pagar termina o jogo.
- **Evoluções:** com um país seu marcado, o botão ⬆ do topo abre o painel de Fábrica, Infraestrutura e Educação, com
  preços em dinheiro. O toque no país continua marcando e mandando aviões (no modo automático, distribuindo).
- **Alcance** visível no mapa (§3.1).
- Botão **Empréstimo** (mostra quanto dá para pegar e quanto se vai dever; apagado com dívida aberta) e botão
  **Mercado** (a tabela de propostas; mostra quantas propostas novas há).
- Abrir o painel de evoluções ou o Mercado pausa o jogo, como o painel de melhorias do Realista hoje.
- Avisos curtos: dívida paga, renovada, última chance (regra dos avisos da v0.18.2: no máximo 2 de uma vez).
- Menu NOVO JOGO: no passo 3, três opções: Simples / Realista / Economia; no Economia, a neblina como no Realista; no
  passo 4, só "Sem limite".

## 8. IAs
- Investem em dinheiro quando sobra (a ordem de prioridade depende do nível: fácil lento, difícil decide rápido).
- No mercado: aceitam propostas justas, publicam as suas e só vendem aviões que sobram, e só a aliados (§4).
- Tomam empréstimo só quando há uso (investimento ou guerra); o difícil nunca chega à 3ª falta; o fácil pode chegar.
- Respeitam o alcance: escolhem alvo e origens entre os que alcançam (ataque, defesa do difícil e reforço).
- A renda delas segue o nível (§2.1).

## 9. Fases de entrega (cada uma testável sozinha, só com aprovação do dono)
1. **Base:** `Modo.economia` no menu (só sem limite); dinheiro; renda; Fábrica, Infraestrutura (alcance com mínimo de
   255, visível no mapa) e Educação; IA investindo; salvo. **Sem dívida nem mercado.**
2. **Dívida e juros:** empréstimo (1 min de renda, um por vez), 2 min a 20%, renovações a 40% e 60%, fim de jogo na 3ª falta.
3. **Mercado mundial:** tabela de propostas do jogador e das IAs, com as regras de aliado, neutro e guerra.
4. **Empréstimo entre países:** a decidir depois (sem calote, a "negociação do calote" do rascunho deixou de existir).
5. **Extras (só se o dono quiser):** imposto de importação, eventos (crise/boom), povo visível, pontuação própria nos Recordes.

## 10. Impacto no código (onde mexer, para o Opus conferir)
- `Modo` (enum) ganha `economia`. **Não** fazer `realista` valer também no Economia: os usos perigosos estão dentro
  do `partida.dart` (`melhorar` e `_melhorarIA` compram melhorias com aviões; `_traicaoDaIA`, `tipo`, `neblina`).
  Proposta: um getter novo para o que o Economia herda (tipos, neblina, número com defesa, legenda dos tipos) e
  `economia` para o resto; `realista` fica como está. Fora do `partida.dart` são 13 linhas de código (menu, jogo,
  painter, painel, campanha, pontuação), a conferir uma a uma.
- **Melhorias do Realista:** o Economia não as usa. Os bits de `melhorias` ficam em zero (`defesaDe`, `tetoDe` e o voo
  continuam certos sem mudar); o botão ⬆ abre outro painel no Economia.
- **Alcance:** filtrar **antes** de escolher origem e alvo, não só dentro do `enviar`:
  - `alvoDaIA` e `planoDaIA`: só alvos e origens que alcançam;
  - `_defender` (difícil): hoje marca que agiu sem conferir se saiu avião; com o filtro só no `enviar`, o difícil perderia a jogada;
  - `pedirReforcos`: conta os aviões e trava o aliado por 30 s sem conferir; diria "enviou N" sem ter enviado;
  - `distribuir` (modo automático): usa `_decolar` direto, não passa pelo `enviar`.
  - Nome no código diferente de "alcance": já existe `kAlcanceVisao` (neblina, 330).
- `EstadoTerritorio`: níveis de Fábrica, Infraestrutura e Educação (e o povo) em campos novos, zerados na conquista.
- **Fim de jogo:** a derrota pela 3ª falta entra em `_recontar` (ou ao lado), com motivo próprio para a tela final.
- **Jogo salvo:** o `deJson` lê o modo como "realista, senão Simples"; sem mudar isso, um jogo do Economia volta como
  Simples, sem erro. Campos novos (conta, dívida, faltas, níveis, povo, propostas do mercado) com padrão seguro.
- **Sorteios:** todo `_rng` novo só dentro do ramo do Economia. Um sorteio a mais em código comum muda a sequência da
  IA do Realista e invalida os duelos já medidos.
- **Recordes:** o `_registrarRecorde` da `JogoScreen` roda em toda partida fora de missão; pular o Economia. O ×1,25 da
  pontuação é só do Realista.
- **Menu:** a neblina só liga quando `_modo == Modo.realista` (`menu_screen.dart`); no Economia, o passo 4 só com "Sem limite".
- **Skills:** `economia` (renda, evoluções, alcance, dívida; criada com a fase 1) e `mercado` (propostas, valor justo,
  regras de aliado, neutro e guerra; criada com a fase 3), cada uma na tabela do `AGENTS.md` §0; `modo-realista` ganha
  aviso de que o Economia herda dele.

## 11. Testes e qualidade
- Regras puras em `lib/game/` (sem tela), testes headless: renda, evolução, perda na conquista, alcance, salvo.
- **Dívida:** 100 → 120 → 168 → 268,80 → fim de jogo; teto de 1 min de renda; um empréstimo por vez; pagar antes;
  renovar por vontade conta como falta; IA na 3ª falta sai e deixa os países neutros.
- **Mercado:** neutro não negocia aviões; em guerra não negocia; educação nunca; limite de 30 s e reserva da IA; aviões
  de troca no ar atacam se a aliança acaba.
- **Alcance mínimo:** teste que confirma que, com 255, todos os países jogáveis ficam ligados. Brasil–Mali está a
  254,6: se o mapa for regerado e uma ligação passar de 255, o teste falha.
- Simulação IA×IA para acertar números (duelos e medição da duração da partida, como na v0.18.2).
- **O Realista roda sem mudar:** a suíte atual inteira verde e o mesmo resultado nos duelos com a mesma semente.
- O Economia reaproveita os testes do Realista no que herda (tipos, defesa, neblina, capital). Os de melhorias, da
  pontuação ×1,25, de partida com limite e do Desafio do dia não se aplicam a ele.
- Prévia em PNG das telas novas antes de publicar.
- Nada vai para o jogo antes da aprovação do dono, fase por fase.

## 12. Decisões do dono
1. O Economia é um modo **separado**, que **nasce do Realista** (tipos, neblina, número com defesa). O Realista e o
   Simples não mudam.
2. **Vitória por conquista** do mundo; a economia só ajuda.
3. No Economia, **evoluir não custa aviões**: só dinheiro ou mercado. As evoluções são **Fábrica, Infraestrutura e
   Educação**; sem Porto e sem as outras melhorias do Realista (15/12/2026). Educação não se negocia.
4. **Conquistar apaga todas as evoluções** do país: é a revolta do povo (15/12/2026).
5. **Dívida** (15/12/2026; substitui o calote do rascunho): o limite é não ter como pagar. Prazo de 2 min a 20%;
   renovar soma juros (40%, depois 60%); a **3ª falta termina o jogo**. **Sem calote.** A inflação são esses juros que sobem.
6. **Empréstimo de até 1 min de renda, um por vez** (15/12/2026).
7. **Mercado mundial** (15/12/2026): propostas abertas a quem não está em guerra; com aliado, troca direta de recursos;
   com neutro, só por dinheiro e **sem aviões**.
8. **Avião por dinheiro entre aliados: pode, com limite** (a IA só vende o que sobra; 30 s entre trocas) (15/12/2026).
9. **Aviões de troca no ar quando a aliança acaba atacam**, como qualquer avião hoje (15/12/2026).
10. **Alcance mínimo de 255** unidades de mapa, que mantém o mundo ligado (15/12/2026).
11. **Só partida sem limite de tempo**; Campanha, Desafio do dia e Recordes fora do Economia por enquanto.

**Padrões propostos pelo Claude em 15/12/2026 (valem salvo objeção do dono):**
- no vencimento, quem tem dinheiro paga sozinho; "Renovar" por vontade antes do vencimento conta como falta; sem
  dinheiro, renova sozinho; pode pagar antes;
- IA na 3ª falta sai do jogo e os países dela ficam neutros com os aviões que têm;
- derrota pela dívida com texto próprio; a dívida pisca e avisa antes do último vencimento;
- com neutro, compra e venda de níveis, sempre por dinheiro;
- Infraestrutura negociável (estava na opção escolhida pelo dono para os neutros);
- propostas das IAs ficam na tabela do Mercado (o botão mostra quantas há), sem cartão; abrir o Mercado pausa o jogo;
- renda com o mesmo multiplicador da produção (nível da IA e botão de produção);
- países da troca de nível escolhidos sozinhos pelo jogo;
- evoluções pelo botão ⬆ com o país marcado (o toque continua mandando aviões).

## 13. Em aberto (para a auditoria e a simulação)
1. **Valor justo no mercado:** tabela de equivalência (avião ≈ dinheiro ≈ nível), quem põe o preço nas propostas, a
   reserva de aviões que a IA guarda ao vender e o risco de o jogador explorar a IA pela margem de aceite.
2. **Custos das evoluções** e quanto alcance cada nível de Infraestrutura soma.
3. **Dinheiro inicial** e o menu "aviões bônus" (hoje 0/25/50/100): no Economia viram dinheiro inicial, aviões ou ambos?
4. **Povo:** aparece em número ou fica só um multiplicador? Cresce até quê? Cai quando o território é atacado? Na
   conquista (a revolta), o povo fica, cai ou zera?
5. **Educação:** efeito lento e perdida na conquista; risco de nunca valer a pena. A simulação mede.
6. **IA nos primeiros 30 s:** a trava `kGracaIA` bloqueia a jogada inteira, compras incluídas. Se o investimento da IA
   ficar dentro da jogada, só o jogador investe no começo.
7. **Balanceamento geral:** a economia pode deixar a partida lenta demais ou favorecer quem fica parado; a simulação
   mede a duração, a vitória por nível e quantas partidas acabam pela dívida.
8. **Interface:** Empréstimo, Mercado e o painel de evoluções numa tela que já tem muitos botões; avaliar o que vira menu.
9. **Empréstimo entre países** (fase 4): continua, muda ou sai?

## 14. Simulações (15/12/2026)
**Como:** as regras das fases 1 e 2 rodam no motor, sem tela, no ramo `economia-sim` (skill `modo-economia`).
Partida só de IAs: o jogador fica parado na Groenlândia com 9999 aviões (ninguém o toma) e a partida "acaba" quando
sobra uma IA. Duelo: 2 IAs, 900 s, posições trocadas, vence quem tem mais mundo. IAs no normal, salvo dito; 16 a 24
sementes. **Ruído:** ±2 a 3 vitórias em 24, e a mediana pula vários minutos (ou a partida acaba cedo ou arrasta);
os números são direção, não valor exato. Tempo = segundos de jogo a 1×.

### 14.1 Alcance: o que mais pesa (6 jogadores, normal, 16 sementes)
| Regra | Mediana | Acabam ≤ 15 min | ≤ 30 min | Investir × não investir |
|---|---|---|---|---|
| Realista de hoje (referência) | 24,1 min | 5 | 12 | — |
| Sem alcance | 16,6 min | 8 | 13 | 12 a 4 |
| **Alcance 255 por origem** (regra do plano), ninguém investe | **> 30 min** | **0** | **0** | — |
| Alcance 255 por origem, com economia | > 30 min | 0 | 4 | 9 a 7 |
| Alcance 350 | > 30 min | 2 | 6 | 10 a 6 |
| Alcance 450 | 23,1 min | 3 | 12 | 7 a 9 |
| Alcance de fronteira 255 (alvo perto de um país seu; qualquer país seu ajuda) | > 30 min | 1 | 8 | 8 a 8 |

- Com 255 por origem as IAs quase não se eliminam (com 4 jogadores, 2,9 de 3 IAs vivas aos 20 min): não juntam aviões
  de longe para derrubar um país cheio (99, ×2 na capital). Não é só a IA: tentando os 4 melhores alvos, continua travado.
- O alcance também **anula a economia**: com ele, investir empata com não investir. A IA difícil, que compra muita
  Infraestrutura, fecha a partida em ~9 min; a normal, não.

### 14.2 Proposta testada
Sem alcance; **Infraestrutura = aviões mais rápidos (+25% por nível)**; evoluções pelo **dobro** do rascunho (Fábrica
120/240/480, Infraestrutura 80/160/320, Educação 100/200/400). 24 sementes:

| Jogadores | Nível | Mediana | Acabam ≤ 15 min | ≤ 30 min |
|---|---|---|---|---|
| 4 | normal | **14,4 min** | 14 | 20 |
| 6 | normal | 22,8 min | 9 | 18 |
| 15 | normal | 19,5 min | 8 | 18 |
| 6 | fácil | > 30 min | 0 | 1 |
| 6 | difícil | 8,2 min | 23 | 24 |
| 15 | difícil | 12,2 min | 20 | 24 |

- **Investir pesa sem decidir sozinho:** equilibrada × não investe 17 a 7; só Infraestrutura × não investe 14 a 2 (16
  sementes); só Fábrica 9 a 7; **só Educação 12 a 12**, e continua 12 a 12 com efeito de +80% e chegando em 30 s.
- Preço ×1,5 em vez de ×2: 13 a 15 min de mediana com 4 a 6 jogadores, mas investir × não investir cai para 12 a 12.
- Preço do rascunho (×1): a IA compra quase tudo (5 a 10 mil de gasto por IA em 30 min, ~30 Fábricas); a escolha não pesa.

### 14.3 Dívida, povo, começo
- **Empréstimo é neutro:** a IA equilibrada com empréstimo × sem: 10 a 14 (fácil), 12 a 12 (normal), 13 a 11 (difícil).
  É ferramenta, não obrigação.
- **A regra da dívida é dura para quem perde país depois de pegar:** pagar pede guardar 1,2 min de renda em 2 min (72 s
  da renda). Uma IA que só guardava nos últimos 30 s caía na 3ª falta: 9 de 14 IAs saíram pela dívida com 15 jogadores.
  Com a IA prudente (guarda antes; só pega com 3 países ou mais e sem ataque a caminho), quase nenhuma sai.
- **Povo na conquista** (6 jogadores): fica 100% → 22,3 min; 50% → 22,8 min; 20% → 11,2 min. Revolta forte encurta a
  partida (conquistar dá menos dinheiro, e a economia segura menos a defesa).
- **Começo:** com dinheiro inicial 0, em 30 s ninguém junta o preço da evolução mais barata, então a trava das IAs nos
  30 s iniciais não pesa.

### 14.4 Recomendações (o dono decide)
1. **Tirar o alcance** e fazer a **Infraestrutura acelerar os aviões** (+25% por nível). Ela continua útil e acelera em
   vez de travar. Muda a decisão 10 e o §3.1.
2. **Evoluções pelo dobro** do rascunho.
3. **Educação:** sozinha não paga. Opções: aceitar como apoio da renda, como na IA equilibrada; somar +10% de produção
   por nível; ou tirar.
4. **Povo que fica na conquista: 30% a 50%** (20% encurta demais; 50% é o rascunho).
5. **Empréstimo como está**, com a IA prudente e aviso forte antes do último vencimento.
6. **Velocidade:** o botão de hoje (0,25× a 3×) já acelera tudo, a economia inclusive (tudo conta tempo de jogo).
   Sugestão: escolher a velocidade também no NOVO JOGO, para todos os modos, lembrando a última. Com IAs normais a
   partida dura ~14 a 23 min de jogo; a 1,5× são ~10 a 15 min de relógio.
7. O fácil sozinho não termina (> 30 min): é o esperado de IA fraca; quem fecha a partida é o jogador.

