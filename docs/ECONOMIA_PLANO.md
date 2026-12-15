# Plano — Modo Economia

**Estado:** rascunho aprovado pelo dono em 15/12/2026; revisão de coerência no mesmo dia (contas, contradições e
código conferidos; decisões 8 a 11 do dono no §12); **nada implementado**. Os números são **pontos de partida**:
serão acertados por simulação (duelos headless, como em `niveis-ia`) antes de qualquer versão.

Como ler: §1 a §8 são as regras; §9 as fases; §10 o impacto no código; §11 os testes; §12 as decisões do dono e os
padrões propostos pelo Claude; **§13 o que ainda está em aberto** (ponto de partida de uma auditoria).

## 1. Ideia
Um terceiro modo, **Economia**, ao lado de Simples e Realista. Ele **nasce do Realista**: herda os 3 tipos de
território (Potência, Comum, Remoto), as melhorias (Fortaleza, Porto, Aeroporto, Depósito), a neblina e o número do
mapa já com a defesa. **O Simples e o Realista não mudam em nada** (no Realista as melhorias continuam custando aviões).

A economia é o **motor da guerra**: a ação continua sendo o principal e **vence quem conquista o mundo**. Quem cuida mal
da economia perde força. Regra para não virar planilha: **poucos números, cada decisão é um toque, o efeito aparece logo
no mapa.**

## 2. Recursos
| Recurso | O que é | De onde vem | Para que serve |
|---|---|---|---|
| **Aviões** | como hoje, por território | produção de cada território (Fábrica e Porto aumentam) | atacar, defender e moeda de troca com aliados (§4) |
| **Dinheiro** | uma conta por facção | renda dos territórios (§2.1) | comprar evoluções; pagar dívidas |
| **Povo** | capacidade de renda de cada território | cresce sozinho se o território vai bem | multiplica a renda |

- Dinheiro **não compra avião direto** (senão só se empilharia dinheiro e a produção perderia o sentido). A única via
  é a troca com um aliado, e ela tem limite (§4).
- A conta de dinheiro (e as dívidas) é **da facção**, não do território. Território conquistado muda de dono, a conta não.
- Facção eliminada: a conta e as dívidas somem junto.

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
**pagando com dinheiro** ou **recebendo de um aliado numa troca** (§4). Aviões ficam para atacar, defender e como moeda de troca.

| Evolução | Efeito | Origem |
|---|---|---|
| **Fábrica** (níveis) | mais produção de aviões e um pouco mais de dinheiro | nova |
| **Infraestrutura** (níveis) | mais **alcance** dos aviões, acima do mínimo (§3.1) | nova |
| **Educação** (níveis) | mais rendimento do povo | nova; **não negociável** |
| Fortaleza, Porto, Aeroporto, Depósito | como no Realista (defesa ×1,5; produção ×1,5; velocidade ×1,5; limite 150) | herdadas; no Economia custam dinheiro |

- Cada evolução tem custo em dinheiro crescente. Conquistado, o território **perde** as evoluções (como as melhorias do
  Realista hoje); se perde tudo ou só parte: §13. A infraestrutura perdida volta ao alcance mínimo, nunca abaixo.
- A produção para no limite do país (99 aviões, ou 150 com Depósito): num país cheio, Fábrica e Porto não rendem avião (§13.1).

### 3.1 Alcance dos aviões (só no Economia)
- O avião só voa até uma distância máxima, em unidades de mapa, entre o centro (`ancora`) do país de origem e o do
  destino. O mapa não tem lista de vizinhos: medir em "saltos" exigiria dado novo no `gerar_mapa.py`, e não há
  fronteira por terra entre a América e a África.
- **Alcance mínimo de 255** (decisão do dono, 15/12/2026). É a menor distância que deixa o mundo inteiro ligado: as
  Américas só se ligam ao resto por Brasil–Mali (254,6), a Oceania por Indonésia–Mianmar (244,5) e a Groenlândia pela
  Suécia (217,9). Abaixo disso o mundo se parte, e uma IA que ninguém alcança impede a vitória (que exige não sobrar
  inimigo vivo); com 100, seis países não alcançariam ninguém. Com 255, cada país alcança em média ~10 dos outros 36
  (hoje alcança todos), o que já obriga a avançar por etapas.
- A Infraestrutura soma alcance acima do mínimo. Nada (conquista, calote) baixa o alcance de um país abaixo de 255.
- Vale para tudo que voa: o jogador (arrasto, toque, segurar), as IAs (ataque e a defesa do difícil), o modo
  automático, o reforço de aliados e os aviões de troca.
- O alcance **aparece no mapa**: com um país marcado ou durante o arrasto, o que está fora do alcance fica apagado (ou a
  seta fica vermelha). Sem isso, o arrasto parece não fazer nada.
- O Porto não mexe no alcance: continua como no Realista (produção).

## 4. Comércio entre aliados (troca de conteúdos)
"Livre comércio" aqui = **aliados trocando coisas diferentes, sem taxa**. Itens negociáveis:
**aviões, dinheiro, níveis de fábrica e as melhorias herdadas** (Fortaleza, Porto, Aeroporto, Depósito).
**Educação nunca se negocia.** (Infraestrutura: ver §13.)

Trocas possíveis: qualquer item por outro item diferente (ex.: aviões por dinheiro, fábrica por aviões, melhoria por dinheiro).
- O jogador faz uma **oferta** ("dou X, quero Y") a um aliado; a IA aceita se o valor for justo para ela (tabela de
  equivalência, com margem que depende do nível da IA). Entre aliados a relação é sempre "aliada" (o código só tem
  neutra, aliada e guerra), então ela não entra na conta.
- A IA também faz ofertas ao jogador: **cartão pequeno com Aceitar e Recusar, que não pausa o jogo** (o convite de
  aliança pausa; a oferta, que pode ser frequente, não) e some sozinho se ninguém responde (~15 s). Um cartão por vez;
  o convite de aliança tem prioridade.
- **Avião por dinheiro pode, com limite** (decisão do dono, 15/12/2026): a IA só vende aviões que sobram (de países
  sem ataque a caminho, guardando uma reserva, como no reforço) e espera 30 s entre duas trocas com o mesmo aliado
  (como `kEsperaReforco`). Sem o limite, o aliado vira loja de aviões, o que o §2 proíbe.
- Aviões trocados **viajam de verdade**: saem de um território do doador que alcance (§3.1) um território do
  receptor, como o reforço a aliado. Se nenhum alcança, a troca de aviões não é oferecida.
- **Aviões de troca ainda no ar quando a aliança acaba atacam o destino, como qualquer avião hoje** (decisão do dono,
  15/12/2026). O que já passou (dinheiro, níveis, aviões que pousaram) fica. É o risco de trocar: a IA sai da aliança
  (4% por rodada) e trai aliado mais fraco (regra herdada do Realista).
- Dinheiro e níveis passam na hora. **Fábrica:** o doador perde um nível num país dele e o receptor ganha um nível num
  país seu. **Melhoria herdada** (liga/desliga, não tem nível): sai de um país do doador que a tem e entra num país do
  receptor que não a tem; se o receptor não tem país sem ela, a troca não é oferecida. Nos dois casos os países são
  escolhidos sozinhos pelo jogo (regra exata na fase 3), para não abrir o mapa dentro do diálogo.
- Só entre aliados (aliança de até 3, a diplomacia que já existe).
- Imposto de importação/exportação: **fora** da primeira versão (ideia da fase 5).

## 5. Dívida, juros e inflação
- **Empréstimo:** botão que entra dinheiro agora, vindo de um "banco" do jogo (o empréstimo entre países só vem na
  fase 4). Antes de aceitar, mostra a **taxa** e o **vencimento**.
- **Taxa total por empréstimo** (ex.: pega 100, devolve 120 em 5 min). Não existe "ano de jogo": com "1 ano ≈ 30 s",
  os prazos de 2, 5 e 10 min viravam 4, 10 e 20 anos, e a 10% ao ano composto o longo devolveria 6,7 vezes o que se pegou.
- **Inflação = juros** (decisão do dono): a taxa oferecida sobe quanto maior é a dívida em relação à renda. A taxa de
  cada empréstimo **fica fixa** desde a contratação (é a que o jogo mostrou antes de aceitar); a inflação pesa nos
  empréstimos novos e na rolagem.
- **Prazos:** curto, médio e longo (pontos de partida: 2, 5 e 10 min de jogo); o longo tem juros um pouco maiores. A
  simulação acerta os prazos para que vençam dentro de uma partida típica: dívida que vence depois do fim sai de graça
  (na medição da v0.18.2, metade das facções sumia em 1 a 4 min).
- **Vencimento automático** (no meio do combate o jogador não vai ver o aviso): o jogo paga sozinho principal + juros
  se há dinheiro; se não há, **rola** sozinho (vira dívida nova com juros maiores) enquanto couber no limite; se não
  cabe, é **calote**. Aviso curto em cada caso.
- **Limite de dívida:** conferido só ao pegar e ao rolar, não a todo instante. Assim, perder um país (a renda cai) não
  dispara calote sozinho; evita a espiral em que quem já perde território apanha também da economia.
- **Calote:** efeito (decisão do dono): **produção, rendimento do povo e infraestrutura caem** (o alcance nunca abaixo
  do mínimo). Não se perde território por isso. Duração e o destino da dívida: §13.
- **Dívida entre países** (fase 4): empréstimo de um aliado; o calote contra outro país pode ser **negociado** (prazo maior, perdão parcial em troca de algo, como aviões).

## 6. Vitória e derrota
- Vitória: **conquistar o mundo** (não resta inimigo vivo), igual ao jogo livre. Derrota: ficar sem território.
- A economia só decide **quem chega lá**. As regras da v0.18.3 continuam valendo no Economia: capital defende ×2 e as
  IAs só jogam após 30 s (a trava bloqueia a jogada inteira, compras incluídas: §13).
- **Só partida sem limite de tempo** (decisão do dono, 15/12/2026): no Economia, o passo 4 do NOVO JOGO não oferece
  10 min nem Relâmpago. Campanha, Desafio do dia e Recordes também ficam fora por enquanto (§12).

## 7. Interface
- Barra no topo: **dinheiro (+ por segundo)**, **dívida** e a **taxa** que um empréstimo novo teria agora.
- **Evoluções:** com um país seu marcado, o botão ⬆ do topo abre o painel (o mesmo das melhorias do Realista), com
  preços em dinheiro. O toque no país continua marcando e mandando aviões (no modo automático, distribuindo).
- **Alcance** visível no mapa (§3.1).
- Botão **Empréstimo** (3 prazos, mostra a taxa) e **Dívidas** (lista com vencimento e contagem regressiva); botão **Trocas** (oferta a aliado).
- Oferta da IA: cartão sem pausa (§4).
- Avisos curtos: dívida paga, rolada ou em calote (regra dos avisos da v0.18.2: no máximo 2 de uma vez).
- Menu NOVO JOGO: no passo 3, três opções: Simples / Realista / Economia; no Economia, a neblina como no Realista; no
  passo 4, só "Sem limite".

## 8. IAs
- Investem em dinheiro quando sobra (a ordem de prioridade depende do nível: fácil lento, difícil decide rápido).
- Aceitam trocas justas e fazem ofertas a aliados; só vendem aviões que sobram (§4).
- Tomam empréstimo só quando há uso (investimento ou guerra), respeitam o limite; o difícil evita calote.
- Respeitam o alcance: escolhem alvo e origens entre os que alcançam (ataque, defesa do difícil e reforço).
- A renda delas segue o nível (§2.1).

## 9. Fases de entrega (cada uma testável sozinha, só com aprovação do dono)
1. **Base:** `Modo.economia` no menu (só sem limite); dinheiro; renda; fábrica, infraestrutura (alcance com mínimo de
   255, visível no mapa) e educação; melhorias do Realista pagas em dinheiro; IA investindo; salvo. **Sem dívida nem troca.**
2. **Dívida e juros:** empréstimo do banco, prazos, vencimento automático, rolagem, calote e efeitos.
3. **Trocas entre aliados:** ofertas do jogador e da IA (aviões, dinheiro, fábrica, melhorias).
4. **Dívida entre países** e negociação do calote.
5. **Extras (só se o dono quiser):** imposto de importação, eventos (crise/boom), povo visível, pontuação própria nos Recordes.

## 10. Impacto no código (onde mexer, para o Opus conferir)
- `Modo` (enum) ganha `economia`. **Não** fazer `realista` valer também no Economia: os usos perigosos estão dentro
  do `partida.dart` (`melhorar` e `_melhorarIA` cobram aviões; `_traicaoDaIA`, `tipo`, `neblina`). Proposta: um
  getter novo para o que o Economia herda (tipos, neblina, número com defesa, legenda dos tipos) e `economia` para o
  dinheiro; `realista` fica como está. Fora do `partida.dart` são 13 linhas de código (menu, jogo, painter, painel,
  campanha, pontuação), a conferir uma a uma.
- `Partida.melhorar` (custo hoje em aviões, dividido entre todos os territórios do dono): ramo em dinheiro no
  Economia. `_melhorarIA` precisa de lógica nova (hoje guarda 30 aviões).
- **Alcance:** filtrar **antes** de escolher origem e alvo, não só dentro do `enviar`:
  - `alvoDaIA` e `planoDaIA`: só alvos e origens que alcançam;
  - `_defender` (difícil): hoje marca que agiu sem conferir se saiu avião; com o filtro só no `enviar`, o difícil perderia a jogada;
  - `pedirReforcos`: conta os aviões e trava o aliado por 30 s sem conferir; diria "enviou N" sem ter enviado;
  - `distribuir` (modo automático): usa `_decolar` direto, não passa pelo `enviar`.
  - Nome no código diferente de "alcance": já existe `kAlcanceVisao` (neblina, 330).
- `EstadoTerritorio` (guarda `melhorias` em bits): níveis de fábrica, infraestrutura e educação (e o povo) em campos novos.
- **Jogo salvo:** o `deJson` lê o modo como "realista, senão Simples"; sem mudar isso, um jogo do Economia volta como
  Simples, sem erro. Campos novos (conta, dívidas, níveis, povo) com padrão seguro para saves antigos.
- **Sorteios:** todo `_rng` novo só dentro do ramo do Economia. Um sorteio a mais em código comum muda a sequência da
  IA do Realista e invalida os duelos já medidos.
- **Recordes:** o `_registrarRecorde` da `JogoScreen` roda em toda partida fora de missão; pular o Economia. O ×1,25 da
  pontuação é só do Realista.
- **Menu:** a neblina só liga quando `_modo == Modo.realista` (`menu_screen.dart`); no Economia, o passo 4 só com "Sem limite".
- Skills e docs: nova skill `economia`; `AGENTS.md` §0; `modo-realista` ganha aviso de que o Economia herda dele.

## 11. Testes e qualidade
- Regras puras em `lib/game/` (sem tela), testes headless: renda, investimento, alcance, juros, vencimento, rolagem,
  calote, troca justa, salvo.
- **Alcance mínimo:** teste que confirma que, com 255, todos os países jogáveis ficam ligados. Brasil–Mali está a
  254,6: se o mapa for regerado e uma ligação passar de 255, o teste falha.
- Simulação IA×IA para acertar números (duelos e medição da duração da partida, como na v0.18.2), também para que os
  prazos das dívidas vençam dentro da partida.
- **O Realista roda sem mudar:** a suíte atual inteira verde e o mesmo resultado nos duelos com a mesma semente.
- O Economia reaproveita os testes do Realista no que herda (tipos, defesa, neblina, capital), não nos que ele muda ou
  não tem: pelo menos 7 dos 27 do `realista_test.dart` (4 cobram melhoria em aviões; ×1,25 da pontuação, partida com
  limite e Desafio do dia).
- Prévia em PNG das telas novas antes de publicar.
- Nada vai para o jogo antes da aprovação do dono, fase por fase.

## 12. Decisões do dono
1. O Economia é um modo **separado**, que **nasce do Realista**. O Realista e o Simples não mudam (no Realista paga-se com aviões).
2. **Vitória por conquista** do mundo; a economia só ajuda.
3. No Economia, **evoluir não custa aviões**: só dinheiro ou troca com aliado. Educação não se negocia.
4. **Inflação = juros**, que sobem com a dívida; as dívidas têm prazo e vencimento.
5. **Calote:** produção, rendimento do povo e infraestrutura caem; contra outros países pode haver negociação.
6. Trocas entre aliados de conteúdos diferentes (aviões, dinheiro, fábrica, melhorias).
7. Campanha, Desafio do dia e Recordes ficam fora do Economia por enquanto (sugestão aceita).
8. **Só partida sem limite de tempo** no Economia: sem 10 min e sem Relâmpago (15/12/2026).
9. **Avião por dinheiro com aliado: pode, com limite** (a IA só vende o que sobra; 30 s entre trocas) (15/12/2026).
10. **Aviões de troca no ar quando a aliança acaba atacam**, como qualquer avião hoje (15/12/2026).
11. **Alcance mínimo de 255** unidades de mapa, que mantém o mundo ligado (15/12/2026).

**Padrões propostos pelo Claude na revisão de 15/12/2026 (valem salvo objeção do dono):**
- vencimento automático: paga se há dinheiro; senão rola enquanto cabe no limite; senão calote;
- taxa total por empréstimo, fixa desde a contratação; a inflação pesa no empréstimo novo e na rolagem;
- limite de dívida conferido só ao pegar e ao rolar;
- oferta da IA em cartão que não pausa e some sozinho;
- renda com o mesmo multiplicador da produção (nível da IA e botão de produção);
- países da troca de fábrica e de melhoria escolhidos sozinhos pelo jogo;
- evoluções pelo botão ⬆ com o país marcado (o toque continua mandando aviões).

## 13. Em aberto (para a auditoria)
1. **Fábrica × Porto:** os dois aumentam a produção, que para no limite de 99/150. Sugestão: a Fábrica pesa mais na
   renda que na produção. (Infraestrutura × Depósito e Aeroporto está resolvido: a infraestrutura cuida só do alcance.)
2. **Infraestrutura é negociável?** Sugestão: sim, como a fábrica (só a educação fica de fora). A decidir.
3. **Perda ao conquistar:** perde tudo (como o Realista hoje) ou só parte? Perder tudo castiga demais quem investiu
   muito num território. (A infraestrutura nunca cai abaixo do alcance mínimo.)
4. **Melhoria herdada trocada e preço pela ordem de compra:** no Realista, as três primeiras custam 30, 60 e 100 na
   ordem em que são compradas; tirar uma de um país numa troca barateia a próxima compra ali. Sugestão: no Economia,
   preço em dinheiro fixo por melhoria, não pela ordem.
5. **Limite de dívida e fórmula da taxa** (ex.: base + k × dívida/renda) e quantos empréstimos ao mesmo tempo: a
   simulação decide. Cuidar da renda zero (facção sem território, com aviões no ar).
6. **Calote:** o efeito dura um tempo fixo ou até a dívida ser resolvida? A dívida em calote some (o banco perde) ou
   continua? Sugestão: tempo fixo e a dívida some, para não haver espiral.
7. **Valor justo das trocas:** tabela de equivalência (avião ≈ dinheiro ≈ nível), a reserva de aviões que a IA guarda
   ao vender e o risco de o jogador explorar a IA pela margem de aceite.
8. **Dinheiro inicial** e o menu "aviões bônus" (hoje 0/25/50/100): no Economia viram dinheiro inicial, aviões ou ambos?
9. **Povo:** aparece em número ou fica só um multiplicador? Cresce até quê? Cai quando o território é atacado? E no
   país conquistado: vai junto, zera ou cai?
10. **Educação:** efeito lento, perdida na conquista e partidas curtas; risco de nunca valer a pena. A simulação mede.
11. **IA nos primeiros 30 s:** a trava `kGracaIA` bloqueia a jogada inteira, compras incluídas. Se o investimento da IA
    ficar dentro da jogada, só o jogador investe no começo.
12. **Balanceamento geral:** a economia pode deixar a partida lenta demais ou favorecer quem fica parado; a simulação
    deve medir a duração (também para os prazos das dívidas) e a vitória por nível.
13. **Interface:** muitos botões novos (empréstimo, dívidas, trocas, painel de evolução) numa tela que já tem muitos;
    avaliar o que vira menu.
