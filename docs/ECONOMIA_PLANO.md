# Plano — Modo Economia

**Estado (15/12/2026):** **fases 1, 2 e 3 no jogo**: dinheiro, evoluções, banco e dívida desde a v0.19.0 ("pode
aplicar tudo") e o **Mercado mundial na v0.20.0** ("deixar o jogo 100% completo"); na v0.21.0, nível pelo custo real
no Mercado e o guia "Como jogar o Economia" no jogo. Os números da economia vieram de
simulação (§14; skill `modo-economia`); os do Mercado são pontos de partida (§4.1; skill `mercado-mundial`). Falta só a
fase 4 (empréstimo entre países), que o dono deixou "a decidir".

Como ler: §1 a §8 são as regras; §9 as fases; §10 o impacto no código; §11 os testes; §12 as decisões do dono e os
padrões propostos pelo Claude; **§13 o que ainda está em aberto**; **§14 as simulações de 15/12/2026** (por que o
alcance saiu e de onde vêm os números); **§15 o plano do Mercado vivo** (16/12/2026, não implementado). A divisão de
países grandes, só no Economia, tem plano próprio: [`DIVISAO_PAISES_PLANO.md`](DIVISAO_PAISES_PLANO.md).

## 1. Ideia
Um terceiro modo, **Economia**, ao lado de Simples e Realista. Ele **nasce do Realista**: herda os 3 tipos de
território (Potência, Comum, Remoto), a neblina, o número do mapa já com a defesa e as regras da v0.18.3 (capital ×2, ×3 desde a v0.21.2,
em todos os modos, e guarda de 50 aviões no último país desde a v0.29.0; IAs só jogam depois de 30 s, desde a v0.21.3 por
nível: fácil 30, normal 25, difícil 20; desde a v0.29.0, 20, 15 e 8). **Não herda as melhorias do Realista** (Fortaleza, Porto, Aeroporto, Depósito): no Economia as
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
- A **educação** aumenta o rendimento por pessoa daquele território (+35% por nível) e dá +10% de aviões. Efeito lento
  (chega em 60 s).
- As **fábricas** acrescentam um bônus de dinheiro e, principalmente, produção de aviões.
- O **tipo do território** dá o rendimento base por segundo: Potência 1,5, Comum 1,0, Remoto 0,5 (povo cheio).
- A renda segue **o mesmo multiplicador da produção de aviões**: o nível da IA (fácil 60%, normal 80%, difícil 100%) e
  o botão de produção do jogo (vale para todos). Assim, mexer no botão não muda o peso da economia.
- Primeira versão: o povo pode ser só um multiplicador interno por território, sem número visível (decidir na fase 1).

## 3. Evoluir um território (só no modo Economia)
**Regra do dono: no modo Economia, evoluir não custa aviões.** Tudo que evolui um território só se obtém de duas formas:
**pagando com dinheiro** ou **pelo mercado** (§4). Aviões ficam para atacar, defender e trocar com aliados.

| Evolução | Efeito por nível (3 níveis) | Custo dos níveis | Negociável |
|---|---|---|---|
| **Fábrica** | +25% de aviões e +0,2 de dinheiro por segundo | 144, 288, 576 | sim |
| **Infraestrutura** | aviões que **saem** do país voam +25% mais rápido (§3.1) | 96, 192, 384 | sim |
| **Educação** | renda do país +35% e +10% de aviões, chegando em 60 s | 120, 240, 480 | **nunca** |

- Custos: o dobro do rascunho. Pelo preço do rascunho a IA comprava quase tudo e escolher não pesava (§14).
  **+20% na v0.25.0** (pedido do dono: "tornar as coisas um pouco mais caras de compras, uns 20%"; eram 120/240/480,
  80/160/320 e 100/200/400). Os exemplos de §4.1 com $80, $120, $138 e afins são das versões citadas neles. Como
  mudar preço de novo: skill `modo-economia` §6.
- **Conquistado, o território perde todas as evoluções e 60% do povo** (decisão do dono: é a revolta do povo; os 60%
  vêm da simulação). O povo volta aos poucos (cheio de novo em ~1,5 min).
- A produção para no limite do país (99 aviões; sem Depósito no Economia, o limite não sobe): num país cheio, a Fábrica
  só rende o dinheiro.

### 3.1 Sem alcance; a Infraestrutura acelera os aviões
- **Não há alcance** (decisão do dono, 15/12/2026, depois das simulações; substitui o alcance mínimo de 255). Com
  alcance, a partida travava e investir deixava de pesar (§14.1).
- Cada nível de Infraestrutura deixa os aviões que **saem** daquele país +25% mais rápidos (3 níveis: até +75%). Vale
  para ataque, reforço e defesa; quem decola de outro país voa na velocidade dele.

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
- Aviões trocados **viajam de verdade**: saem do território do doador mais perto do receptor, como o reforço a aliado.
- **Aviões de troca ainda no ar quando a aliança acaba atacam o destino, como qualquer avião hoje** (decisão do dono).
  O que já passou (dinheiro, níveis, aviões que pousaram) fica. É o risco de trocar: a IA sai da aliança (4% por rodada)
  e trai aliado mais fraco (regra herdada do Realista).
- **Se o país de destino cai no caminho** (com a aliança de pé), os aviões comprados seguem para outro país de quem
  comprou, o que mais precisa; se ele não tem mais país, voltam para quem vendeu (v0.21.0; o dono perguntou "e se este
  for conquistado durante o voo?" e, antes, os aviões atacavam quem tomou o país e, se ganhassem, o país ficava com o
  vendedor).
- Dinheiro e níveis passam na hora. O doador perde um nível num país dele e o receptor ganha um nível num país seu; os
  dois países são escolhidos sozinhos pelo jogo (regra exata na fase 3), para não abrir o mapa dentro do mercado.
- Neutro não é amigo: hoje uma IA neutra também ataca você (a guerra declarada só a faz preferir você como alvo).
  Vender a um neutro pode fortalecer quem vai atacar.
- Imposto de importação/exportação: **fora** da primeira versão (ideia da fase 5).

### 4.1 Como ficou no jogo (v0.20.0; custo real na v0.21.0; custo de reposição na v0.21.2; Mercado vivo na v0.28.0; números em `ParametrosEconomia`, regras em `mercado.dart`)
- **Mercado vivo (v0.28.0, §15; onde os itens abaixo contradizem, vale este):**
  - **Preço de mercado por item** (`EstadoEconomia.indice`): avião = $2 × índice (base 1,00; de 0,60 a 1,80); nível =
    custo do nível de destino (o que o país de quem recebe vira, `paisQueGanha`) × índice (base 0,85; de 0,75 a 1,00),
    decisão 6 (`precoNivelPara`). Acabou a "vantagem da troca": o 1º nível de uma IA que vira o seu 2º custa
    $288 × 0,85 = $245 (era $166).
  - **O preço anda** (`_moverIndice`): cada troca sobe o que o autor da proposta quis e desce o que ele deu, em
    4% × min(1, valor ÷ $100); proposta que vence sem negócio mexe a metade; a cada passo o índice volta à base com
    meia-vida de 120 s (`_mercadoAvancar`).
  - **A IA aceita pelo valor dela** (`valorRecebido`, `valorDado`, `iaAceita`): avião = preço de mercado, +50% sob
    ataque; nível que recebe, no máximo o preço de mercado e o custo de construir ÷ (1 + margem); nível que dá, pelo
    menos o custo do nível que perde × (1 + margem) e o preço de mercado de quem compra.
  - **A IA propõe sem escolher para quem** (`_propostasDaIA`, `_alguemPode`): até 2 por IA, a mesa busca 3
    (`propostasPorIA`, `mesaIA`). Sob ataque, compra aviões pelo meio entre o mercado e o máximo dela; com sobra,
    vende aviões pelo valor × (1 + margem); com dinheiro, compra um nível pelo mercado se índice × (1 + margem) ≤ 1 (a
    difícil não compra a 0,85); com a dívida apertando, vende um nível "a preço de mercado" de quem aceitar
    (`Proposta.aMercado`, `querPara`). A que só um aliado aceita entra se o jogador puder se aliar. **As IAs negociam
    entre si** (decisão 2): aceitam as propostas umas das outras pelo valor delas.
  - **Você:** o preço se põe no de mercado (arredondado a favor do outro lado: quem paga, para cima; quem recebe, para
    baixo); no nível que você vende, o da IA que mais paga. Preço travado; selo "$X melhor que o mercado", "$X pior que
    o mercado" ou "preço de mercado" (menos de $1); botão ajustar (`ajustarProposta`: preço de agora, mesmo prazo).
    Linha de preços no alto da janela, com seta de para onde andou.
  - **Reserva:** o dinheiro das suas propostas fica preso (`reservadoDinheiro`, `dinheiroLivre`): não se gasta em
    evolução nem em outra proposta. Aviões não ficam presos, mas os prometidos não passam do que você pode dar
    (`avioesPrometidos`). Vale também para as IAs.
  - **A sua sai sozinha, com aviso:** o ataque começa e ela dá aviões (v0.26.0); o mercado anda 30% ou mais contra
    você (`retiradaMercado`, `Proposta.ganho0`); a dívida leva o dinheiro reservado (sai a mais nova).
  - **Espera de 60 s para revender nível** (`esperaRevenda`, `nivelEm`): nível construído ou comprado há menos de 60 s
    não se vende. Saída combinada com o dono (§15.2, item 2), ligada depois da simulação M-c (§15.10).
  - **Jogo salvo:** `idx` (índices), `nivEm` (quando cada país ganhou o último nível) e, na proposta, `aMercado` e
    `ganho0`. Salvo antigo abre com os índices na base e todos os níveis antigos.
- **Valor justo:** avião = $2. A IA aceita se recebe ≥ dá × (1 + margem): fácil 5%, normal 15%, difícil 30%. Com
  margem dos dois lados, comprar e revender à mesma IA sempre perde.
- **Custo de reposição para os dois lados** (v0.21.2, pedido do dono: "Infraestrutura custa $80, não faz sentido a IA
  me oferecer $69"; "as propostas têm que fazer sentido para as IAs, elas devem ver vantagem"). Cada lado vale o que
  custaria repor **para quem troca**: dinheiro 1 por 1; avião $2, ou $3 para quem está sob ataque (`urgenciaAviao`
  0,5; sob ataque = avião inimigo a caminho de um país seu, `sobAtaque`); nível, para quem recebe, o preço do próximo
  nível no país onde ele cai (`valorRecebido(f, …)`: 1º, 2º ou 3º) e, para quem dá, o do nível que perde
  (`valorDado`). A IA aceita se recebe ≥ dá × (1 + margem). **A IA só propõe o que serve aos dois** (`_propostasDaIA`):
  lucro dela pela margem, ganho do jogador (`ganhoDe`) e o jogador tem o que ela pede; o preço **divide o ganho ao
  meio** entre o mínimo dela e o máximo do jogador (na própria proposta, o jogador pode pedir até o mínimo dela). Ex.:
  sua Infraestrutura de 1º nível (repor: $80) para uma IA cuja Infraestrutura vira o 2º ($160; paga até $139): $110.
  Sem Infraestrutura, a dela viraria o 1º ($80; pagaria até $69, e você perde $80): não propõe. Construir para vender
  a quem já tem o nível dá lucro, mas o dinheiro sai da IA (que tem pouco: $12 a $60 aos 50 s) e ela fica mais forte;
  é comércio, não dinheiro do nada. Entre IAs não há troca; quem fica **sem território** sai do Mercado (a proposta
  dele sai da mesa), mesmo com aviões no ar.
- **Nível pelo custo real** (v0.21.0, decisão do dono: "pode corrigir"; o lado de quem recebe mudou na v0.21.2, acima). Na v0.20.0 o nível tinha preço fixo
  (Fábrica $180, Infraestrutura $120), e isso abria uma bomba de dinheiro: construir uma Fábrica de 1º nível por $120 e
  vender a uma IA normal por $156 dava +$36, repetível a cada 30 s com cada IA, até neutra. Agora:
  - o nível que a IA **recebe** vale o preço do 1º nível (Fábrica $120, Infraestrutura $80), o jeito mais barato de ter
    +1 nível (`valorRecebido`). Ela paga no máximo $120 ÷ (1 + margem) ($104 no normal): construir para vender sempre
    perde;
  - o nível que a IA **dá** vale o que custaria reconstruir o que ela perde, do 1º ao 3º nível (`valorDado`). Ela
    cobra esse custo mais a margem ($138 por um 1º nível no normal).
  - **A vantagem da troca** (pergunta do dono: trocar com aliado "deveria ser mais vantagem", como no mundo real): o 1º
    nível da IA cai como o 2º ou 3º do jogador, que custariam $240 ou $480 para construir. Os dois lados ganham: a IA
    recebe mais do que gastou, e o jogador paga menos do que construiria. Comprar e revender um nível também perde
    (compra por ≥ $120 × (1 + m), vende por ≤ $120 ÷ (1 + m)).
- **Mesa:** a proposta fica 90 s; o jogador deixa até 3 abertas, a IA 1. Nível vai de um em um. Ao publicar, confere
  só se quem propõe tem o que dá e lugar para o nível que quer; a relação se confere na hora de aceitar.
- **Espera de 30 s entre duas trocas da mesma dupla**, em qualquer troca (o dono pediu para avião por dinheiro; vale
  para tudo para a IA não virar loja).
- **IA vendendo aviões:** só o que sobra, como no reforço (países sem ataque a caminho, até a fração `reforcoAliado`
  do nível) e no máximo 40 por proposta. Os aviões voam para o país do receptor que mais precisa (o do reforço), saindo
  dos países do doador mais perto dele.
- **Troca de nível:** o doador perde o nível no país dele de nível mais baixo; o receptor ganha no país onde a IA
  compraria (Fábrica no que mais produz e não está cheio; Infraestrutura na maior base). Sem país com lugar, não troca.
- **IA na mesa:** na jogada (desde que a IA começa a jogar: `Dificuldade.graca`, fácil 20 s, normal 15, difícil 8 desde a v0.29.0), aceita a primeira proposta que lhe dá lucro. A partir de
  `inicioPropostasIA` (35 s de jogo), sem proposta aberta, põe uma: com certeza se a mesa não tem proposta de IA
  (conferido a cada 1 s, sem esperar a vez da IA, v0.21.2), senão às vezes (20%). Sob ataque, compra aviões; segura e
  com aviões sobrando, vende a você quando você está sob ataque; com dinheiro, compra um nível que vira o 2º ou 3º
  dela; com a dívida apertando, vende um nível. Escolhe a que mais vale para você (sem sortear) e prefere a que você
  pode aceitar já; a de aviões com um neutro fica na mesa com "só aliado" e dá a vez a uma aceitável quando surge. Aviso na tela só da proposta aceitável e, uma vez, da
  abertura. **As IAs não fazem propostas umas para as outras** (`_propostasDaIA` só monta trocas que servem ao
  jogador), **mas aceitam as propostas umas das outras quando dão lucro**: medido em 16/12/2026 (§15.1), 2,5 a 13
  trocas entre IAs por partida de 15 min com a diplomacia ligada, todas de uma IA atacada comprando aviões de uma
  aliada (o avião vale $3 para a atacada e $2 para a segura, e os dois lucram). Até a v0.25.0 o texto dizia que elas
  não negociavam entre si.
- **Quando abre** (v0.21.1, pedido do dono: "1:30 de jogo no ritmo x0,50"). Antes a 1ª proposta de IA saía entre 64 e
  123 s de jogo (2 a 4 min no relógio a 0,5×), porque só havia os 20% por jogada e quase nenhuma IA tinha o que
  oferecer. Agora sai entre 35 e 38 s (1:10 a 1:16 a 0,5×; 12 sementes com 4 e com 6 adversários), com 8 a 18
  propostas nos 5 primeiros minutos. As primeiras são quase todas de aviões (pedem aliança); um jogador parado, sem
  aliado e sem nível, só tem uma que pode aceitar a partir de ~138 s.
  **Na v0.21.2**, com só as propostas que servem aos dois, no começo (ninguém tem nível; IAs com $12 a $60) só existe
  a da IA atacada comprando aviões, e o 1º ataque a uma IA sai entre 36 e 45 s. Com a mesa conferida a cada 1 s, a
  1ª proposta sai entre 36 e 49 s (mediana 39 s: 1:18 no relógio a 0,5×; 21 de 24 sementes até 45 s), todas de
  aviões (pedem aliança). Mais cedo, só com propostas que não fazem sentido ou com as IAs atacando antes dos 30 s.
- **De onde saem os aviões de quem dá** (v0.21.1, pergunta do dono; regra da v0.21.4, pedido do dono: "aviões
  vendidos não pode esvaziar país. Sugiro tirar 50% dos 2 países com mais aviões"): dos 2 países com mais aviões e
  sem ataque a caminho, metade da troca de cada, nunca mais que a metade dos aviões de um país (o outro completa);
  vale para o jogador e para as IAs (`origensDosAvioes`, `avioesParaTroca`, `_mandarAvioes`), e só quando a troca
  acontece. A IA atacada pede no máximo o que o jogador pode dar. Até a v0.21.3 saíam dos mais perto do destino, e
  o mais perto podia ficar vazio.
- **Tela (v0.21.4, layout A escolhido pelo dono entre 3 desenhos: "menos escrito e mais figuras"):** mesa à
  esquerda, uma linha por proposta (símbolo de quem propõe com visto azul se aliado, ícone e quantidade do que dá ⇄
  do que quer, selo do ganho do jogador "+$30", anel do prazo, Aceitar ou cadeado "Aliança"; embaixo, de onde saem
  os aviões do jogador); à direita, Dou e Quero em 4 botões de ícone com − e +, o selo do ganho com uma linha curta
  ("vira o 2º nível de Fábrica em Brasil · saem de Brasil 20") e cada IA pelo símbolo (acesa com anel verde se
  aceita; apagada com o quanto pediria, `previaProposta.porIA`). O texto das regras foi para o botão ?. Substitui
  as frases "Para você: dá ≈ …" da v0.21.2.
- **Preço da sua proposta (v0.25.0, pedido do dono com prints):** "dou 20 aviões ganho $60, dou 40 e ganho $20? Tem
  até valor negativo" e "10 aviões por $100!? Ajuste". O pedido ficava em $100 fosse quanto fosse o outro lado; o
  selo "+$60" (lucro sobre o valor justo) foi lido como o dinheiro recebido; uma proposta de IA ficava na mesa com
  prejuízo para o jogador depois que ele passava a estar sob ataque; e nada segurava um pedido que nenhuma IA paga.
  Agora (`precoDaProposta`, `precoNoQuero`):
  - **o preço se põe sozinho**: o lado do preço (o dinheiro; ou os aviões contra um nível) vai para o melhor para você
    entre o **preço justo** (o que o outro lado vale para você, pelo custo de reposição) e o que alguma IA aceita
    agora, sempre que muda o item ou a quantidade do outro lado. Ex.: 20 aviões → $40, 40 aviões → $80;
  - **teto do pedido**: acima do que uma IA chegaria a pagar nunca (avião a $3 menos a margem da fácil, nível pelo
    último nível): 10 aviões vão no máximo a $28, 40 a $114. O − e o + andam de 10 em 10 e param no teto;
  - **selo com palavras**: "lucro $34", "prejuízo $10" ou "justo", e a linha diz o preço justo;
  - **proposta de IA que deixa de valer para os dois sai da mesa** (conferido a cada 1 s de jogo, `_valeParaOsDois`);
  - **o − e o + na mesma linha dos ícones**; em tela estreita os ícones encolhem.
- **Tela:** botão da loja ao lado do dinheiro, com o número de propostas que você pode aceitar; avisos de proposta
  aceita e de proposta nova para você. A proposta nova começa em dinheiro por 1 nível de Fábrica, com o preço posto
  sozinho (até a v0.24.0, "$160"). Desde a v0.21.1: a quantidade de aviões diz "N aviões" (era só o número, e o
  dono leu como preço), o + para no que você tem, e uma linha verde ou laranja confere a proposta antes de pôr na mesa
  (`previaProposta`): quem aceitaria agora ou, se ninguém, quanto pede a IA mais barata. Ex.: 1 Infraestrutura por 1
  Fábrica nunca passa (a IA dá $80 à Infraestrutura e pede ≥ $126 pela Fábrica).

## 5. Dívida e juros
Regra do dono (15/12/2026): **o limite da dívida é não ter como pagar.** Não há calote.

- **Empréstimo:** do "banco" do jogo, de **até 1 minuto da renda** do momento, **um por vez** (só se pega outro depois
  de quitar). Desde a v0.25.0, com ele aberto, dá para pegar um 2º, menor e mais caro (§5.1). O botão mostra quanto dá para pegar e quanto se vai dever.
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

### 5.1 O 2º empréstimo (v0.25.0, pedido do dono)
"Quero poder tomar um segundo empréstimo. Mais caro, lógico, mas calcule para que também não seja tão vantagem a
pessoa ir pegando empréstimo e ir melhorando as coisas e enriquecendo facilmente."

- **Regra:** com o 1º aberto, dá para pegar um 2º, de **até 30 s da renda**, a **40%**, prazo de 2 min. Renovar soma os
  mesmos 20 pontos (60%, depois 80%), e a 3ª falta de qualquer um dos dois termina o jogo. No máximo 2 abertos;
  pagando o 1º, o próximo volta a ser o 1º (barato). A IA não pega o 2º. Números: `minutosDeRendaSegundo`,
  `jurosSegundo`.
- **A conta:** o empréstimo compra antes, e o que se ganha é o que a evolução rende no prazo. A que mais rende em
  dinheiro é a Educação de 1º nível numa Potência: +0,525/s, chegando em 60 s, ~47 em 2 min sobre um preço de 120
  (~39%). A Fábrica rende 0,2/s (17% em 2 min sobre 144); a Infraestrutura não rende dinheiro. O 1º empréstimo (20%)
  vale para quem investe bem; o 2º (40%) **não se paga em dinheiro com nenhuma evolução**: serve para a pressa
  (segurar um ataque, não perder uma chance), não para enriquecer.
- **Metade do valor:** as duas dívidas juntas (1,2 + 0,7 = 1,9 min de renda) cabem nos 2 min de renda do prazo, sem
  sobra: quem pega os dois passa os 2 min pagando. Com o 2º do mesmo tamanho do 1º, a soma (2,6 min) não caberia e
  levaria quase sempre a uma falta.
- **Tela:** com o 1º aberto, o banco mostra "PEGAR MAIS $X · juros de 40% (2º empréstimo)"; com os dois, uma linha
  curta para cada (quanto deve, prazo, corações, Pagar e Renovar) e o botão de pegar apagado, que explica. O cartão
  e o topo mostram o total; o topo, o vencimento mais perto.

## 6. Vitória e derrota
- Vitória: **conquistar o mundo** (não resta inimigo vivo), igual ao jogo livre. Derrota: ficar sem território ou a
  3ª falta da dívida.
- A economia só decide **quem chega lá**. As regras da v0.18.3 continuam valendo no Economia: o último país defende mais (capital ×2, ×3 na
  v0.21.2; guarda de 50 aviões desde a v0.29.0, seção 15.11) e as IAs só jogam depois da trava do nível (fácil 20 s,
  normal 15, difícil 8 desde a v0.29.0): ela bloqueia a jogada inteira,
  compras incluídas; com dinheiro inicial 0 não pesa (§14).
- **Só partida sem limite de tempo** (decisão do dono): no Economia, o passo 4 do NOVO JOGO deixa 10 min e
  Relâmpago apagados (v0.23.0; antes nem apareciam). Campanha e Desafio do dia ficam fora; **nos Recordes entra desde a v0.20.0**, com o ×1,25 do Realista.

## 7. Interface
- **Dinheiro e Mercado na linha do topo**, ao lado do voltar, quando a tela tem ≥ 720 de largura útil
  (`kLarguraEconomiaNoTopo`; v0.21.1, pedido do dono); num celular pequeno deitado (640) vão para a 2ª linha, embaixo
  do voltar. Mostra **dinheiro (+ por segundo)**, sem o ícone de banco (v0.21.1), e, se houver, **a dívida** (quanto
  deve e a contagem até vencer; pisca antes da 3ª falta). Tocar no dinheiro abre o **banco** (empréstimo, pagar,
  renovar). Ao lado, o botão da loja abre o **Mercado** (mostra quantas propostas você pode aceitar).
- **Cartões de evolução (v0.21.2, pedido do dono):** o nível que o país já tem num círculo à direita do nome (era
  "nível 1/3", que parecia o nível à venda), o preço com "pelo Nº nível", cartão apagado sem dinheiro (o toque diz
  quanto falta) e confirmação no próprio cartão por 2 s ("Confirmado: 2º nível").
- **Evoluções:** o botão ⬆ fica **sempre no topo** (pedido do dono, v0.20.0: sumir e aparecer confundia): apagado sem
  país marcado (tocado, dá a dica), amarelo com um país seu marcado, e abre Fábrica, Infraestrutura e Educação com
  preços em dinheiro. O toque no país continua marcando e mandando aviões (no modo automático, distribuindo).
- No começo da partida, uma dica de 9 s diz onde ficam banco, Mercado e ⬆.
- **Guia "Como jogar o Economia"** (v0.21.0, pedido do dono: "assim eu também vou aprendendo"): abre pelo botão ?
  (no canto de baixo à esquerda desde a v0.21.1, longe dos botões de jogo; antes ficava na 2ª linha; pausa o jogo) e
  pelo menu, com o Economia marcado. Tem o básico, as 3 evoluções, quanto tempo cada uma leva
  para se pagar, comprar aviões ou investir, Mercado, banco e um roteiro. Os números vêm de `ParametrosEconomia`
  (`como_jogar_economia.dart`, `minutosParaSePagar`); os conselhos são texto fixo, a acertar se o equilíbrio mudar.
- Abrir o painel de evoluções pausa o jogo, como o painel de melhorias do Realista hoje. O Mercado pausava também; desde a v0.39.0 ele abre com o jogo andando (capítulo 20).
- Avisos curtos: dívida paga, renovada, última chance (regra dos avisos da v0.18.2: no máximo 2 de uma vez).
- Menu NOVO JOGO (ordem da v0.23.0): no passo 1, três cartazes: Simples / Realista / Economia; no passo 4, a neblina
  como no Realista e só "Sem limite" aceso.

## 8. IAs
- Investem na jogada, com a chance de melhorar do nível (fácil 25%, normal 50%, difícil 90%), na proporção de 1
  Fábrica, 1 Educação e 2 Infraestruturas (a Infraestrutura é a que mais pesa sozinha e encurta a partida: §14).
  Fábrica no país que mais produz e não está cheio; Educação no que mais rende e não está sob ataque; Infraestrutura
  na maior base.
- No mercado: aceitam propostas justas, publicam as suas e só vendem aviões que sobram, e só a aliados (§4).
- Tomam empréstimo só para investir, com prudência: com 3 países ou mais e sem ataque a caminho; guardam o devido
  antes do vencimento (fácil nos últimos 75 s, normal 90 s, difícil desde que pega).
- A renda delas segue o nível (§2.1).

## 9. Fases de entrega (cada uma testável sozinha, só com aprovação do dono)
1. **Base:** `Modo.economia` no menu (só sem limite); dinheiro; renda; Fábrica, Infraestrutura (aviões mais rápidos) e
   Educação; IA investindo; salvo. **No jogo (v0.19.0).**
2. **Dívida e juros:** empréstimo (1 min de renda, um por vez), 2 min a 20%, renovações a 40% e 60%, fim de jogo na
   3ª falta. **No jogo (v0.19.0)**, junto com a fase 1.
3. **Mercado mundial:** tabela de propostas do jogador e das IAs, com as regras de aliado, neutro e guerra. **No jogo
   (v0.20.0)**; como ficou no §4.1.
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
- **Infraestrutura:** multiplica a velocidade do esquadrão em `_decolar` (o mesmo lugar do Aeroporto do Realista).
- **Código do ramo:** `economia.dart` (parte de `partida.dart`, `extension RegrasEconomia`); no `partida.dart` só os
  ganchos (renda no `avancar`, revolta na `_chegada`, derrota pela dívida no `_recontar`, Fábrica e Educação no
  `_producaoEm`, investimento na `_jogadaIA`, velocidade no `_decolar`).
- Níveis, povo, conta e dívida ficam em `EstadoEconomia` (não no `EstadoTerritorio`), zerados na conquista.
- **Fim de jogo:** a derrota pela 3ª falta entra em `_recontar` (ou ao lado), com motivo próprio para a tela final.
- **Jogo salvo:** o `deJson` lê o modo como "realista, senão Simples"; sem mudar isso, um jogo do Economia volta como
  Simples, sem erro. Campos novos (conta, dívida, faltas, níveis, povo, propostas do mercado) com padrão seguro.
- **Sorteios:** todo `_rng` novo só dentro do ramo do Economia. Um sorteio a mais em código comum muda a sequência da
  IA do Realista e invalida os duelos já medidos.
- **Recordes:** o `_registrarRecorde` da `JogoScreen` roda em toda partida fora de missão, Economia incluído desde a
  v0.20.0; o ×1,25 da pontuação vale para o Realista e o Economia.
- **Menu:** a neblina vale no Realista e no Economia (`_modo != Modo.classico`, `menu_screen.dart`); no Economia, o passo 4 só com "Sem limite" aceso.
- **Skills (criadas em 15/12/2026, no ramo):** `modo-economia` (renda, evoluções, dívida, simulação) e
  `mercado-mundial` (propostas, valor justo, aliado, neutro e guerra), na tabela do `AGENTS.md` §0.

## 11. Testes e qualidade
- Regras puras em `lib/game/` (sem tela), testes headless em `economia_test.dart`: renda, evolução, Infraestrutura,
  perda na conquista, dívida (falta o salvo).
- **Dívida:** 100 → 120 → 168 → 268,80 → fim de jogo; teto de 1 min de renda; um empréstimo por vez; pagar antes;
  renovar por vontade conta como falta; IA na 3ª falta sai e deixa os países neutros.
- **Mercado:** neutro não negocia aviões; em guerra não negocia; educação nunca; limite de 30 s e reserva da IA; aviões
  de troca no ar atacam se a aliança acaba e seguem para outro país do comprador se o destino cai; construir um nível
  para vender sempre perde; o 1º nível da IA vira o 2º do jogador.
- Simulação IA×IA para acertar números (duelos e medição da duração da partida, como na v0.18.2).
- **O Realista roda sem mudar:** a suíte atual inteira verde e o mesmo resultado nos duelos com a mesma semente.
- O Economia reaproveita os testes do Realista no que herda (tipos, defesa, neblina, capital). Os de melhorias, da
  partida com limite e do Desafio do dia não se aplicam a ele.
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
6. **Empréstimo de até 1 min de renda, um por vez** (15/12/2026). O 2º empréstimo, menor e mais caro, veio na decisão 18.
7. **Mercado mundial** (15/12/2026): propostas abertas a quem não está em guerra; com aliado, troca direta de recursos;
   com neutro, só por dinheiro e **sem aviões**.
8. **Avião por dinheiro entre aliados: pode, com limite** (a IA só vende o que sobra; 30 s entre trocas) (15/12/2026).
9. **Aviões de troca no ar quando a aliança acaba atacam**, como qualquer avião hoje (15/12/2026).
10. **Sem alcance; a Infraestrutura acelera os aviões** (+25% por nível) (15/12/2026, depois das simulações; substitui
    o alcance mínimo de 255).
11. **Só partida sem limite de tempo**; Campanha e Desafio do dia fora do Economia (os Recordes entraram na decisão 15).
12. **Educação também dá +10% de aviões** por nível, além da renda (15/12/2026, depois das simulações).
13. **Velocidade do jogo escolhida no NOVO JOGO**, para todos os modos, lembrando a última; o botão do topo continua
    (15/12/2026; no jogo desde a v0.18.4).
14. **"Pode aplicar tudo"** (15/12/2026): fases 1 e 2 no jogo juntas; os aviões bônus do menu continuam aviões no
    Economia (dinheiro inicial não mudou nada na simulação); o povo não vira número no mapa, só aparece em % no painel
    de evoluções do país.
15. **"Deixar o jogo 100% completo"** (15/12/2026, depois de jogar a v0.19.1): Mercado no jogo (fase 3); o ⬆ **sempre
    à vista**, apagado sem país marcado ("ele não some e aparece"). Escolhas do Claude dentro do pedido: os números do
    §4.1, IAs sem negócio entre si, o Economia nos Recordes (×1,25) e o Mercado e o dinheiro numa 2ª linha do topo.
16. **"Pode corrigir e escrever o como jogar economia"** (15/12/2026, v0.21.0): nível no Mercado pelo custo real (fim
    da bomba de dinheiro do preço fixo; §4.1) e o guia no jogo (§7). Escolhas do Claude dentro do pedido: aviões
    comprados seguem para outro país do comprador se o destino cai no caminho (§4); avião continua a $2 (o dono achou
    que trocar com aliado "deveria ser mais vantagem"; a vantagem real ficou no nível que cai como 2º ou 3º, e o
    avião de aliado vale pela pressa, não pelo preço; se, jogando, parecer caro, é um número: `valorAviao`).

17. **"Leia o mercado e confira os valores e propostas… elas têm que fazer sentido para as IAs"** (15/12/2026, v0.21.2,
    com 7 prints): custo de reposição para os dois lados e IA propondo só o que serve aos dois (§4.1); cartões de
    evolução com o nível num círculo e confirmação de 2 s (§7); jogador sem território apagado no painel; capital ×3
    (era ×2; "para eu conquistar quero que apareça 150", e o dono da capital continua com os aviões reais). Escolhas
    do Claude dentro do pedido: avião a $3 sob ataque, preço no meio do ganho, conferir a mesa a cada 1 s; a 1ª
    proposta ficou em ~39 s de jogo (até 49 s), e não em até 45 s sempre, porque mais cedo nenhuma troca serve aos dois.

18. **Mercado corrigido, preços +20% e 2º empréstimo** (16/12/2026, v0.25.0, com 5 prints): "corrija o mercado"
    (preço que acompanha o que se dá, teto do pedido, selo com palavras, proposta de IA ruim sai da mesa; §4.1);
    "uns 20% mais caras" as compras (§3); − e + na mesma linha dos ícones; "quero poder tomar um segundo empréstimo,
    mais caro... calcule" (§5.1). Escolhas do Claude dentro do pedido, a confirmar: os 20% só nas evoluções (avião a
    $2 e juros como estavam; as melhorias do Realista, pagas com aviões, não mudaram); o 2º empréstimo de 30 s a 40%
    e a IA sem ele; o preço sugerido nunca te faz perder; teto pela fácil.

19. **Mercado vivo** (16/12/2026; plano no §15, **não implementado**; implementar só com "pode implementar"):
    (1) preço de mercado por item (avião, Fábrica, Infraestrutura) que sobe com a procura e cai com a oferta, cada
    troca mexendo um pouco; (2) as IAs negociam entre si; (3) a mesa mostra quanto de aviões e de dinheiro cada
    proposta reserva; (4) prazo curto (os 90 s) limita a exposição; a proposta do jogador tem preço travado e o selo é
    vivo (abaixo ou acima do mercado); (5) botão "ajustar ao mercado"; (6) **preço do nível = custo do nível de
    destino (o que o país que recebe vai virar) × preço de mercado** da Fábrica ou da Infraestrutura, para empilhar
    não compensar; continua "1 nível", e a tela mostra "vira o 2º nível em X, $Y" (escolher o país fica para depois);
    (7) mercado "o mais real possível" e com "várias propostas". Em aberto, com a recomendação do Claude: §15.5.

20. **Países grandes divididos só no Economia** (16/12/2026, "concordo com tudo", sem Cazaquistão nem Índia/Paquistão):
    44 territórios desde a v0.27.0; meta de duração = metade das partidas de IAs em até 20 min com 6 jogadores no
    normal (cumprida); plano e medição em [`DIVISAO_PAISES_PLANO.md`](DIVISAO_PAISES_PLANO.md). As 7 decisões do Mercado
    vivo (decisão 19) e as recomendações do §15.5 também foram aceitas: M0 na v0.26.0; M1 a M4 a seguir.

21. **Bolsa de recursos, notícias e investimentos** (31/12/2026, "Pode executar tudo"): capítulo 16.

22. **Risco de verdade** (31/12/2026): "cuidar para a pessoa não apenas ganhar dinheiro investindo, mas também correr o
    risco de comprar e depois o preço cair" (capítulo 16).

23. **O Mercado é "o diferencial do jogo, mas não o determinante"** (31/12/2026): quem investe leva uma pequena vantagem
    sobre quem só joga aviões, nunca a vitória. Medição, correções e metas no capítulo 17.

24. **No máximo 3 aviões lado a lado** na fila de cada país (31/12/2026: primeiro 5, "senão fica muito poluído"; no
    mesmo dia, 4, depois de ver em vídeo, e 3 à noite; ele aceita que isso mude a velocidade de pouso):
    `kColunasAviao`, `kPassoAviaoMin` e `kFilaMax`.

25. **Preços na linha do Mercado, mensagens embaixo** (31/12/2026): os preços ficam no botão do Mercado, na linha do
    alto, e o voltar encosta no canto; mensagem nenhuma em cima do mapa: uma linha só, ao lado do disquete, e a que não
    cabe corre (`_BotaoMercado`, `recados.dart`; seção 17.8).

26. **O Mercado o mais realista possível e com menos texto** (31/12/2026): "Quero que seja o mais realista"; os produtos
    eram "rapidamente adquiridos"; no lugar de títulos (no máximo 5), "poderiam ser títulos de empresas apenas"; "há
    muita informação escrita [...] Muitas coisas que ocupam duas linhas poderiam ocupar apenas uma". Investimento não
    traz recurso para casa. Capítulo 18.

27. **Ninguém concentra, e investir é "levemente recompensador"** (31/12/2026, com duas telas da v0.37.0): "a bolsa está
    muito concentrada, oligarca. Eu compro 10 de minérios e já fico com 1/5 dos minérios? Ou temos que tornar mais
    difícil ou temos que aumentar a oferta. Na realidade é descoberto outras coisas e a quantidade aumenta um pouco.
    Senão um país pode concentrar tudo"; "que o investimento seja levemente recompensador". No mapa, o símbolo do que o
    país produz no lugar da bola branca do centro ("não faz sentido os dois"); botões das duas barras com a mesma
    altura; de 4 a 18 jogadores. Capítulo 19.

28. **O Mercado "impecável", fiel à realidade e com dinamismo** (01/01/2027): "representar perfeitamente a realidade",
    com trocas, investimentos e economia, e telas que "devem representar a dinâmica de mercado". Capítulo 20.

**Padrões propostos pelo Claude em 15/12/2026 (valem salvo objeção do dono):**
- no vencimento, quem tem dinheiro paga sozinho; "Renovar" por vontade antes do vencimento conta como falta; sem
  dinheiro, renova sozinho; pode pagar antes;
- IA na 3ª falta sai do jogo e os países dela ficam neutros com os aviões que têm;
- derrota pela dívida com texto próprio; a dívida pisca e avisa antes do último vencimento;
- com neutro, compra e venda de níveis, sempre por dinheiro;
- Infraestrutura negociável (estava na opção escolhida pelo dono para os neutros);
- propostas das IAs ficam na tabela do Mercado (o botão mostra quantas há), sem cartão; abrir o Mercado pausava o jogo (até a v0.38.2; hoje ele segue, capítulo 20);
- renda com o mesmo multiplicador da produção (nível da IA e botão de produção);
- países da troca de nível escolhidos sozinhos pelo jogo;
- evoluções pelo botão ⬆ com o país marcado (o toque continua mandando aviões);
- números acertados por simulação (§14): custos das evoluções em dobro do rascunho; na conquista o povo cai para 40%;
  dinheiro inicial 0; IA investe 1 Fábrica : 1 Educação : 2 Infraestruturas; renda por tipo 1,5 / 1,0 / 0,5.

## 13. Em aberto
1. **Empréstimo entre países** (fase 4): continua, muda ou sai? (O dono deixou "a decidir".)
2. **Contra humano:** a simulação é só de IAs. Jogar dirá se a economia e o Mercado pesam para quem escolhe de propósito,
   e se o valor justo do §4.1 (avião a $2, margens 5/15/30%, nível pelo custo real) está caro ou barato. Na v0.21.0,
   comprar nível de IA ficou bem mais barato que construir o 2º e o 3º: falta ver, jogando, se isso esvazia as IAs.
3. **Mercado quase sem simulação:** nas simulações (diplomacia desligada) as IAs não trocam, porque troca de aviões
   pede aliança; com a diplomacia ligada, só as aliadas trocam aviões (§15.1). Os números do §4.1 só se acertam
   jogando, e os do Mercado vivo pela simulação do §15.8.
4. **Proposta velha num mercado que anda** (Mercado vivo): com o preço travado, a proposta do jogador pode ficar
   abaixo do mercado e uma IA aceita na jogada dela (1,3 a 9 s), antes de o jogador ver o selo. Contenção: prazo de
   90 s, passo de no máximo 4% por troca, volta ao normal em ~2 min e a retirada automática do §15.5a.
5. **Preço do nível pelo destino:** tira o desconto de quem empilha, mas o lucro da diferença de degrau passa para
   quem vende (construir um 1º nível e vender como o 2º ou o 3º de outro). Medir (§15.8, M-c) antes de travar.
6. **Reserva × defesa:** travar aviões de verdade prenderia defesa no meio de um ataque; por isso só o dinheiro trava
   (§15.5b). Aviões em voo nunca contam como reserva.
7. **IAs entre si:** mais trocas mexem o preço mais vezes (espiral) e mandam aviões às atacadas (partidas mais
   longas?). Medir trocas por minuto, índice e duração (§15.8, M-a) antes de soltar.
8. **Jogo salvo e textos:** o Mercado vivo muda o `eco` (índices) e o guia (a "vantagem da troca" deixa de existir).
   Jogo salvo antigo abre com os índices na base (§15.9).

Resolvidos pela simulação (§14): custos, Educação, povo na conquista, IA nos 30 s iniciais (com dinheiro inicial 0,
ninguém junta o preço da evolução mais barata antes) e balanceamento geral. Resolvidos pelo dono (§12, decisões 14 e
15): aviões bônus, povo visível, Mercado (valor justo e interface no §4.1).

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

### 14.2 Regras finais (as do §3 e do §12; 24 sementes; o Realista de hoje para comparar)
| Jogadores | Nível | Economia: mediana | Acabam ≤ 15 min | ≤ 30 min | Realista de hoje: mediana |
|---|---|---|---|---|---|
| 4 | normal | **13,0 min** | 13 | 18 | 22,6 min |
| 6 | normal | **14,7 min** | 13 | 21 | 20,1 min |
| 15 | normal | 22,9 min | 2 | 16 | > 30 min |
| 6 | fácil | > 30 min | 0 | 0 | — |
| 15 | fácil | > 30 min | 0 | 0 | — |
| 6 | difícil | 7,5 min | 23 | 24 | — |
| 15 | difícil | 11,8 min | 17 | 24 | — |

- **A meta de 15 min fica para 4 a 6 jogadores normais.** Com 15 jogadores, 23 min de jogo a 1,5× de velocidade são
  ~15 min de relógio. O fácil sozinho não termina: é IA fraca, e quem fecha a partida é o jogador.
**Cada evolução (duelos de 48 partidas, 2 IAs, 15 min; "mundo" = parte do mundo dos dois que A tem no fim):**

| Duelo (A × B) | Normal: A vence | Mundo de A | Difícil: A vence | Mundo de A |
|---|---|---|---|---|
| só Infraestrutura × não investe | **33/48 (69%)** | **63%** | 27/48 (56%) | 56% |
| equilibrada (1-1-2) × não investe | 26/48 (54%) | 52% | 30/48 (63%) | 63% |
| só Educação × não investe | 26/48 (54%) | 51% | 27/48 (56%) | 56% |
| só Fábrica × não investe | 25/48 (52%) | 51% | 29/48 (60%) | 60% |
| Fábrica × Educação | 30/48 (63%) | 57% | — | — |
| Fábrica × Infraestrutura | 25/48 (52%) | 52% | — | — |
| Educação × Infraestrutura | 20/48 (42%) | 48% | — | — |
| equilibrada × Fábrica / Educação / Infraestrutura | 25 / 24 / 24 de 48 | 54 / 49 / 50% | — | — |

- Ruído: com 48 partidas, ±7 vitórias é acaso. **Só a Infraestrutura contra quem não investe está claramente acima do
  acaso.** Avião mais rápido chega antes de a defesa reagir e nunca se perde; aviões a mais da Fábrica e da Educação
  param no limite de 99 ou somem na revolta.
- **Nenhuma estratégia domina a outra:** o mais desigual é Fábrica × Educação (63%). Escolher é escolha de verdade.
- **Investir dá vantagem pequena entre IAs** (52% a 69%). Efeitos mais fortes (Fábrica +40%, Infraestrutura +35%,
  Educação +15%), preço do rascunho e **Fábrica subindo o limite de 99** (+25 ou +50 por nível: 22 a 24 de 48, e a
  partida de 6 jogadores ficou mais longa) **não** aumentaram a vantagem: entre IAs, o começo da partida pesa mais que
  a economia. No difícil, que decide rápido (todas as partidas acabam em eliminação), investir pesa um pouco mais.
- **Educação +10% de aviões** (decisão 12): sozinha × não investir 13 a 14 de 24 com 0%, 10%, 15% ou 20%. Não muda a
  vantagem medida entre IAs, mas deixa a Educação igual às outras nos duelos diretos.

### 14.3 Povo, dívida, começo, pesos da IA
- **Povo que fica na conquista** (48 sementes): 30% e 40% dão a mesma duração (~14,5 min com 4 jogadores; 26 de 48
  acabam em até 15 min); 50% sobe para ~20 min (19 de 48). Com 40% a economia pesa um pouco mais que com 30%. Ficou 40%.
- **Empréstimo é neutro a levemente ruim para a IA:** equilibrada com × sem: 9 a 15 (fácil), 9 a 15 (normal), 14 a 10
  (difícil). É ferramenta, não obrigação.
- **A regra da dívida é dura para quem perde país depois de pegar:** pagar pede guardar 72 s da renda em 2 min. Uma IA
  que só guardava nos últimos 30 s caía na 3ª falta (9 de 14 IAs saíram pela dívida com 15 jogadores). Com a IA
  prudente, quase nenhuma sai (0 a 0,08 por partida). Para o jogador: aviso forte antes do último vencimento (§7).
- **Começo:** dinheiro inicial 120 não mudou a vantagem nem a duração de forma clara; ficou 0.
- **Pesos da IA equilibrada** (Fábrica-Educação-Infraestrutura): 2-1-1, 1-1-1, 1-1-2 e 1-0,5-3 empatam nos duelos;
  mais Infraestrutura encurta a partida de 6 jogadores (20 → 13 a 18 min). Ficou 1-1-2.

### 14.4 Velocidade (decisão 13)
O botão de hoje (0,25× a 3×) acelera tudo, economia inclusive: renda, juros e prazos contam tempo de jogo. A escolha
no NOVO JOGO vale para todos os modos e lembra a última.

### 14.5 Preços +20% (v0.25.0, decisão 18; grupo `E9 preços`, 48 sementes, IAs normais)
| Jogadores | Preços | Mediana | Acabam ≤ 15 min | ≤ 30 min | Gasto por IA |
|---|---|---|---|---|---|
| 4 | de antes (120/80/100) | 15,9 min | 23/48 | 44/48 | 4470 |
| 4 | **+20%** (144/96/120) | 18,9 min | 22/48 | 41/48 | 5411 |
| 6 | de antes | 16,4 min | 21/48 | 43/48 | 2902 |
| 6 | **+20%** | 20,5 min | 19/48 | 37/48 | 3614 |

- Quantas partidas acabam cedo quase não muda (−1 e −2 de 48, dentro do ruído); as que se arrastam ficam mais
  longas. As IAs compram as mesmas evoluções (Fábrica 7,7, Infraestrutura 14,2, Educação 7,3 com 4 jogadores) e
  gastam 20% a mais. Com 24 sementes a mediana de 6 jogadores pulou de 15,6 para 20,5 min e a de 4 nem mexeu:
  mediana de partida curta ou arrastada pede 48 sementes.
- As medianas "de antes" (~16 min) já são mais altas que as do §14.2 (13 a 15 min): as regras mudaram depois
  (capital ×3, Mercado). A meta de 15 min do dono segue de pé para metade das partidas; a velocidade do jogo encurta o
  relógio.

## 15. Mercado vivo (plano de 16/12/2026; aceito pelo dono; M0 na v0.26.0; M1 a M4 na v0.28.0)
Pedido do dono: mercado "o mais real possível", com "várias propostas", preço que anda com a procura e a oferta e IAs
negociando entre si (decisão 19). Este capítulo confere o Mercado de hoje, aponta onde o desenho novo se contradiz e
propõe as fórmulas, as fases e os testes. **FATO** = visto no código ou medido; **HIPÓTESE** = número de partida a
acertar por simulação; **DECISÃO DO DONO** = só ele muda.

### 15.1 O Mercado de hoje (v0.25.0), conferido no código
- **FATO:** preços pelo custo de reposição de quem avalia. Avião $2, ou $3 para quem está sob ataque, **dando ou
  recebendo** (`valorAviaoPara`, `urgenciaAviao` 0,5). Nível recebido = custo do próximo nível no país onde cai
  (`valorRecebido`); nível dado = custo do nível mais baixo que se perde (`valorDado`). Margem da IA 5/15/30%; prazo
  90 s; jogador até 3 propostas, IA 1; 30 s entre trocas da mesma dupla; IAs propõem a partir de 35 s.
- **FATO:** o preço sugerido cresce com os aviões (10 → $20, 40 → $80, 110 → $220, sem ninguém sob ataque). Com
  você sob ataque, o justo vira $3 por avião; com uma aliada atacada e com dinheiro, o sugerido pode subir até o que
  ela paga.
- **FATO (problema 1):** a sua proposta fica na mesa depois de virar prejuízo. `_mercadoAvancar` só limpa as das
  IAs, e `_mercadoIA` só olha o lado da IA: na jogada dela (1,3 a 9 s), ela aceita.
- **FATO (problema 2):** ao comprar, o sugerido fica no justo quando nenhuma IA vende por ele (comprar Fábrica: justo
  $144; a difícil pede $188). O selo é cinza "justo", mas **a caixa fica verde** (`g >= -0,5`), e só as IAs apagadas
  com o preço dizem que ninguém aceita.
- **FATO (problema 3, "empilhar"):** é a regra escrita da v0.21.0, a "vantagem da troca" (§4.1; teste `a vantagem
  da troca` em `mercado_test.dart`; o guia a ensina em "Onde está a vantagem" e no roteiro). A IA vende o 1º nível
  pelo custo dele mais a margem ($152 a $188), e na sua mão ele vira o 2º ($288) ou o 3º ($576).
- **NÃO CONFIRMADO (problema 4):** não achei erro de ±$1. Dinheiro, avião ($2 ou $3) e níveis dão valores inteiros;
  o `round` do preço no meio (`meio`) só pode deixar de publicar uma troca no limite, porque o filtro
  `_valeParaOsDois` barra. Existe a janela de até 1 s de jogo em que uma proposta de IA que ficou ruim ainda pode
  ser aceita; com o jogo pausado (Mercado aberto) nada muda.
- **FATO (problema 5):** comprar aviões de aliado sem estar sob ataque sempre sai "prejuízo": a IA pede $2,10 a
  $2,60, e o avião vale $2 para você. O sugerido fica em $2, que nenhuma IA aceita (mesma raiz do problema 2).
- **FATO (medido, grupos T1 e T2, 24 sementes, 15 min, diplomacia ligada, 4 e 6 jogadores):** **as IAs já trocam
  entre si**, 2,5 a 13 vezes por partida (fácil 13,1 e normal 4,8 com 6 jogadores), **todas** de "IA atacada compra
  aviões de aliada": o avião a $3 para a atacada e $2 para a segura dá lucro aos dois. O §4.1, o AGENTS §2, a skill
  `mercado-mundial` e o comentário de `_propostasDaIA` diziam que não.
- **FATO:** o teste `comprar e revender aviões à mesma IA sempre perde` só confere uma conta (`v × (1+m) > v ÷
  (1+m)`), sem passar por `aceitarProposta`. O teste "construir um nível para vender sempre perde", que a skill
  `mercado-mundial` §0 manda manter verde, não existe; o que existe é `a IA paga pelo nível o que custaria
  construí-lo onde ele cai`.

### 15.2 Contradições e brechas do desenho novo (e a saída proposta)
1. **Decisão 6 × "vantagem da troca" (v0.21.0):** a regra nova acaba com ela, e é esse o objetivo. Mudam juntos o
   §4.1, o guia ("Onde está a vantagem" e o item 4 do roteiro, "comprar de uma IA pode sair mais barato") e o teste
   `a vantagem da troca`.
2. **A decisão 6 tira o desconto de quem compra, mas não a diferença de degrau:** o nível sai do país mais barato de
   quem vende (o 1º, $144) e chega como o 2º ou o 3º de quem compra ($288 ou $576 × índice). Esse lucro vai para
   quem vende. Construir um 1º nível só para vender continua dando lucro, como hoje (a IA já paga até o custo de
   destino ÷ (1 + margem)). Limites naturais: o dinheiro das IAs e a espera de 30 s. Saída: medir (§15.8, M-c); se o
   jogador enriquecer fácil, "nível construído ou comprado há menos de 60 s não se vende" (**DECISÃO DO DONO**).
3. **Decisão 6 × preço travado (decisão 4):** no nível que **você vende**, o destino depende de quem aceita (vira o
   2º de uma IA e o 1º de outra), então não há um preço de mercado único. Saída: você trava o preço; a tela mostra o
   preço de mercado de cada IA ("Azul: vira o 2º, $245"), e "ajustar" usa o da IA que mais paga.
4. **Índice dos níveis × "a IA só faz negócio com lucro":** com o nível a 100% do custo de construir, nenhuma IA
   compra (construir sai igual, e ela quer margem). Ela compra com índice até 1 ÷ (1 + margem): 0,95 (fácil), 0,87
   (normal), 0,77 (difícil). Saída: índice dos níveis começa em 0,85, com teto 1,00 (acima disso, construir é
   melhor) e piso 0,75 (comprar nunca sai mais que 25% abaixo de construir: empilhar continua sem compensar).
5. **"Várias propostas" (7) × regra de hoje:** cada IA tem 1 proposta, e a próxima só sai com a mesa sem proposta de
   IA; a mesa fica com ~1. Saída: IA com até 2 (uma de compra, uma de venda) e a mesa buscando ter 3, quando houver
   troca que faça sentido.
6. **Preço que anda × "comprar e revender sempre perde":** com o preço andando, comprar barato e vender caro depois
   pode pagar (é mercado de verdade). Trava: um negócio mexe no máximo 4% (menos que os 5% da margem da fácil: mexer o
   preço com uma troca nunca paga a própria margem), o preço volta ao normal em ~2 min, tem limites e cada dupla
   espera 30 s. Teste "manipular não paga" (§15.7).
7. **Reserva (3) × aviões em voo e defesa:** os aviões não ficam separados; saem dos 2 países com mais aviões na hora
   da troca. Travar aviões prenderia defesa num ataque. Saída: §15.5b.
8. **Selo vivo (4) × selo de hoje:** hoje o selo é o seu lucro pelo seu custo de reposição (que muda quando você
   está sob ataque); o novo é contra o mercado. São duas medidas, e mostrar as duas confunde. Saída: o selo passa a
   ser "acima do mercado $X", "abaixo do mercado $X" ou "no preço"; o caso "sob ataque" vira a retirada
   automática (§15.5a).
9. **Urgência ($3) × preço de mercado:** a urgência continua como valor da IA atacada (é o que move as trocas entre
   IAs de hoje) e não entra no preço de mercado; as compras dela empurram o índice do avião para cima.
10. **IAs entre si (2) × regras de relação:** valem as mesmas do jogador: aliado troca tudo; neutro, só nível por
    dinheiro; em guerra, nada; Educação nunca.

### 15.3 Fórmulas e números de partida (HIPÓTESE: acertar por simulação, §15.8)
- **Três índices** (`indiceMercado`): avião, Fábrica, Infraestrutura. Base: **1,00 / 0,85 / 0,85**. Dinheiro não
  tem índice.
- **Preço de mercado:** avião = $2 × índice do avião; nível = **custo do nível de destino × índice** (decisão 6).
  Destino = o país que recebe (`paisQueGanha`) e o nível que ele vira.
- **Cada troca** mexe o índice: × (1 + 0,04 × min(1, V ÷ 100)) para o que o autor da proposta **quis** (procura) e
  × (1 − 0,04 × min(1, V ÷ 100)) para o que ele **deu** (oferta). V = valor da troca a preço de mercado. Troca
  pequena mexe pouco: 10 aviões ($20) mexem 0,8%.
- **Proposta que vence sem negócio** mexe metade, no mesmo sentido: procura sem vendedor sobe o preço; oferta sem
  comprador desce. É o que acha o preço quando ninguém negocia.
- **Memória:** a cada segundo, o índice volta para a base, com meia-vida de 120 s.
- **Limites:** avião 0,60 a 1,80 ($1,20 a $3,60); níveis 0,75 a 1,00.
- **A IA aceita** quando ganha pelo valor dela:
  - avião: recebe ≥ dá × (1 + margem), valendo o avião o preço de mercado × 1,5 se ela está sob ataque;
  - vendendo nível: preço ≥ custo do nível que perde × (1 + margem) **e** ≥ preço de mercado para quem compra;
  - comprando nível: preço ≤ preço de mercado **e** ≤ custo de construir ÷ (1 + margem).
- **A IA propõe**, sem escolher para quem (qualquer um que possa trocar com ela aceita):
  - sob ataque: compra aviões pelo meio entre o mercado e o máximo dela;
  - segura e com sobra: vende aviões pelo mercado × (1 + margem);
  - com dinheiro: compra um nível pelo preço de mercado, se o índice está abaixo de 1 ÷ (1 + margem);
  - com a dívida apertando: vende um nível "a preço de mercado", calculado na hora para quem aceita.
- **Você:** preço travado no que pôs; "ajustar" põe o preço de mercado (no nível que você vende, o da IA que mais
  paga) e **não renova o prazo** (a exposição continua limitada aos 90 s).

### 15.4 Exemplo (com os números de partida)
- Fábrica: seu país que mais produz tem 1 nível. O próximo vira o 2º: mercado = $288 × 0,85 = **$245**. Construir
  custaria $288: comprar sai 15% mais barato, não 42% como hoje ($166). Hoje a IA normal vende por $166.
- Quem vende perde um 1º nível ($144) e recebe $245: lucro de $101. A IA difícil não compra a 0,85 (precisa de até
  0,77); a normal e a fácil compram.
- Aviões: 40 aviões a $2 × 1,00 = $80. Três compras seguidas de 40 aviões por IAs atacadas (≈ $90 cada) sobem o
  índice para ~1,12; sem novas compras, ele volta para ~1,06 em 2 min e para ~1,03 em 4 min.

### 15.5 Em aberto: recomendação do Claude (cada item é DECISÃO DO DONO)
- **a) Retirar sozinha a sua proposta em caso grave:** recomendo **sim**, com aviso, em dois casos: (i) você passou a
  estar sob ataque: saem as suas propostas que **dão aviões** (as de dinheiro e nível ficam); (ii) o mercado andou
  30% ou mais contra você. Entre 0 e 30%, o selo avisa (laranja) e o "ajustar" resolve com um toque.
- **b) Reserva:** recomendo **dinheiro travado de verdade** e **aviões só mostrados**. O dinheiro reservado não se
  gasta em evolução nem em outra proposta; a dívida que vence tem prioridade e, se precisar dele, a proposta sai com
  aviso. Os aviões nunca ficam presos (a defesa vem primeiro): a mesa mostra a soma, publicar não deixa prometer mais
  do que você pode dar agora, e na troca eles saem dos 2 países com mais aviões, como hoje; se não houver, a proposta
  sai com aviso. Aviões em voo não contam.
- **c) Fórmula e limites:** os de §15.3 (passo de 4% por troca, meia-vida de 120 s, limites 0,60 a 1,80 e 0,75 a
  1,00).
- **d) Espiral com IAs entre si:** as IAs decidem pelo valor delas (custo de reposição e urgência), nunca pela
  tendência do preço; o passo é pequeno, o preço volta ao normal e tem limites. A simulação M-a é o portão: índice
  preso num limite mais de 20% do tempo, ou mais de 1 troca entre IAs a cada 10 s, reprova.
- **e) Como as IAs decidem sem lucro irreal:** cada uma só aceita e só propõe com lucro pelo valor dela (§15.3). Entre
  IAs com o mesmo valor não há troca; troca só onde os valores diferem de verdade (urgência, degrau do nível, sobra de
  aviões num país parado em 99).
- **f) "Construir para vender"** (§15.2, item 2): recomendo deixar e medir; se o jogador enriquecer fácil, a espera
  de 60 s para revender nível.

### 15.6 Fases (cada uma pequena e testável; só com "pode implementar")
- **M0. Consertos do Mercado de hoje** (sem índice): caixa da conferência verde só se alguma IA aceita agora; ao
  comprar, se nenhuma IA vende pelo justo, a tela diz "a mais barata pede $188" (e o "ajustar" usa esse preço);
  retirada automática do §15.5a(i), se aprovada; os textos que dizem "as IAs não negociam entre si" (AGENTS §2, skill,
  comentário de `_propostasDaIA`) corrigidos.
- **M1. Índices:** estado em `EstadoEconomia`, passo por troca e por vencimento, memória, limites, jogo salvo, e o
  preço de mercado na tela. Ainda sem mudar quem aceita.
- **M2. Preço pelo mercado:** avião pelo índice; nível = destino × índice (decisão 6); a IA que vende pede o preço de
  mercado de quem compra; acaba a "vantagem da troca"; guia; skill `mercado-mundial` (§0 "custo de reposição", §3
  "a vantagem da troca") e §4.1 deste plano reescritos junto.
- **M3. Mesa:** reserva (§15.5b), selo vivo contra o mercado, "ajustar ao mercado", retirada automática (ii).
- **M4. IAs entre si de propósito:** propostas sem alvo, até 2 por IA, mesa buscando 3; simulação M-a como portão.

### 15.7 Testes a criar (em `mercado_test.dart`, salvo dito)
- índice sobe com a compra e desce com a venda, proporcional ao valor e no máximo 4%; proposta vencida mexe metade;
  volta à base com meia-vida de 120 s; não passa dos limites;
- nível pelo destino: com o seu país que mais produz no 1º nível, a Fábrica custa $288 × índice; a IA que vende
  recusa $166 (substitui `a vantagem da troca`);
- a IA difícil não compra nível com índice 0,85; a normal compra;
- **manipular não paga:** comprar N vezes e vender N vezes à mesma IA, com o índice andando, termina com menos
  dinheiro (passando por `aceitarProposta`, não só pela conta);
- reserva: com $200 e uma proposta que dá $150, não dá para gastar mais que $50 em evolução nem pôr outra de $100; a
  dívida que vence tira a proposta descoberta, com aviso; aviões prometidos nunca passam do que você pode dar;
- retirada automática: sob ataque, sai a proposta que dá aviões e fica a de dinheiro; mercado 30% contra, sai;
- "ajustar" muda o preço e mantém o prazo;
- IAs entre si: com 2 IAs aliadas, uma atacada, a troca acontece e o índice do avião sobe; em guerra, não;
- jogo salvo: os índices voltam; salvo sem índices abre na base; proposta "a preço de mercado" volta como era;
- tela (`economia_tela_test.dart`): selo "abaixo do mercado $X", reserva na linha, botão `ajustar_N`, aviso de
  retirada.

### 15.8 Simulação (grupos novos em `test/sim/economia_sim.dart`, 48 sementes, diplomacia ligada)
- **M-a (portão do M4):** 4, 6 e 15 jogadores, normal e difícil: índice de cada item ao longo da partida (mínimo,
  máximo, tempo fora de 0,8 a 1,25, tempo preso num limite), trocas entre IAs por minuto, propostas na mesa,
  dinheiro médio das IAs, duração (comparar com o §14.5).
- **M-b (manipulação):** jogador roteirizado compra e revende o mesmo item, de 1 a 10 vezes: dinheiro final < inicial.
- **M-c (construir para vender):** jogador roteirizado que só constrói 1º nível e vende, por 5 min: lucro por minuto,
  comparado com a renda de 1 Educação numa Potência. Se passar, entra a espera de 60 s (§15.2, item 2).

### 15.9 Jogo salvo e textos
- `eco` ganha `idx` (os 3 índices); proposta "a preço de mercado" ganha uma marca. Salvo antigo sem `idx` abre com os
  índices na base; as propostas antigas continuam com o preço travado.
- Guia "Como jogar o Economia", seção Mercado: preço de mercado e o que o move, selo contra o mercado, reserva,
  "ajustar", IAs negociando entre si; sai "Onde está a vantagem" e muda o item 4 do roteiro (comprar nível sai ~15%
  mais barato que construir, não mais). Texto das regras do Mercado (botão ?) idem.

### 15.10 Resultados (v0.28.0, 16/12/2026)
**FATO** = medido em `test/sim/economia_sim.dart` (só IAs; o jogador parado na Groenlândia, como no §14).

**M-a (portão do M4): passou.** 24 sementes por linha, diplomacia ligada, "sem Mercado" = `propostasPorIA: 0`
(as IAs ainda aceitam, mas ninguém propõe; é a v0.27.0 sem as propostas das IAs).

| Jogadores, nível | Mediana sem → com | Acabam ≤ 20 min | Trocas IA-IA/min | Mesa | Avião (mín–máx) | Fábrica | Preso num limite |
|---|---|---|---|---|---|---|---|
| 4, normal | > 30 → > 30 | 2 → 2 | 0,17 | 3,3 | 0,92–1,05 | 0,78–0,90 | 0% |
| 4, difícil | 14,8 → 14,2 | 14 → 18 | 0 | 2,9 | 0,92–1,06 | 0,77–0,85 | 0% |
| 6, normal | > 30 → > 30 | 2 → 2 | 0,27 | 3,2 | 0,90–1,07 | 0,79–0,91 | 0% |
| 6, difícil | 17,6 → 14,2 | 16 → 15 | 0 | 3,5 | 0,92–1,09 | 0,76–0,85 | 0% |
| 15, normal | > 30 → > 30 | 3 → 2 | 0,33 | 3,5 | 0,88–1,13 | 0,78–0,90 | 0% |
| 15, difícil | 19,9 → 27,7 | 14 → 5 | 0 | 4,6 | 0,92–1,10 | 0,76–0,85 | 0% |

- Nenhum índice preso num limite nem fora de 0,8 a 1,25 (avião); no máximo 0,33 troca entre IAs por minuto (o
  portão era 6). Sem espiral: os índices ficam perto da base, porque a IA decide pelo valor dela (§15.5d).
- **A difícil não troca com a difícil** (0 trocas): ela só compra nível abaixo de 0,85 e a margem dos dois lados não
  fecha. Só a normal negocia entre si. Ficou assim (é o que a regra diz); se o dono quiser IAs difíceis no Mercado,
  a margem da difícil é o número a mexer.
- **15 jogadores no difícil alonga a partida.** Conferido com 48 sementes (grupo `M-a2`): sem Mercado 21,2 min (22 de
  48 em ≤ 20 min); com o Mercado vivo 24,4 min (15 de 48); com 1 proposta por IA 22,3 min (20 de 48). A diferença de
  3 min está perto do ruído (a distribuição é dupla, §14), e com 4 e 6 jogadores no difícil a partida até encurtou.
  Ficou com 2 por IA (decisão do dono); se as partidas grandes ficarem longas jogando, `propostasPorIA: 1` é a alavanca.
- As partidas de IAs normais que se arrastam (> 30 min) já se arrastavam sem o Mercado (§14.5); o Mercado não muda isso.

**M-b (manipulação): passou** (teste "manipular não paga" na suíte, de 1 a 10 rodadas de compra e revenda, aviões e
nível, sem a espera de 60 s: o dinheiro final fica sempre abaixo do inicial).

**M-c (construir para vender):** jogador roteirizado num só país (Potência) que constrói o 1º nível de Fábrica e o
põe à venda a preço de mercado, repetindo; lucro por minuto, mediana de 24 sementes. Uma Educação numa Potência rende
~$ 31/min.

| Versão | Nível das IAs | Min 0–5 | Min 5–10 | Min 10–15 |
|---|---|---|---|---|
| v0.27.0 | fácil | 0 | 48 | 107 |
| v0.27.0 | normal | 0 | 16 | 92 |
| v0.28.0 sem espera | fácil | 0 | 89 | 123 |
| v0.28.0 sem espera | normal | −5 | 72 | 135 |
| **v0.28.0 com 60 s** | fácil | 0 | 29 | 49 |
| **v0.28.0 com 60 s** | normal | −4 | 33 | 95 |

- O lucro vem de o nível sair do 1º de quem vende e chegar como o 2º ou o 3º de quem compra (decisão 6: preço pelo
  destino). Já existia na v0.27.0 (de 3 a 3,5 vezes a Educação depois do minuto 10).
- Sem trava, o Mercado vivo dobrava o lucro entre os minutos 5 e 10. Com a **espera de 60 s** (§15.2, item 2, saída
  já aceita pelo dono), fica perto da Educação até o minuto 10 e de 1,5 a 3 vezes depois: igual ou abaixo da v0.27.0.
- **Travar mais é decisão do dono.** Opções: (a) espera de 120 s (corta mais, não zera); (b) a IA paga no máximo o
  custo do nível que o vendedor perde, mais a margem (acaba o lucro, mas volta a regra de antes da decisão 6: o preço
  depende de quem vende).

### 15.11 Guarda do último país e IAs pelos neutros (v0.29.0, 18/12/2026)
Pedido do dono (18/12/2026), em todos os modos: guarda de 50 aviões no último país (no lugar da capital ×3), IAs com
menos de 3 países só em neutros (com retaliação e guerra por cima), reserva de 25% em casa e IAs começando aos 20/15/8 s.
O mapa do Economia ganhou as fronteiras reais na mesma versão (`docs/DIVISAO_PAISES_PLANO.md`, seção 3).

Grupo `G1` do `test/sim/economia_sim.dart`: só IAs (o jogador parado na Groenlândia), diplomacia desligada, 24 sementes,
até 30 min; a mesma bateria rodou numa cópia da v0.28.0 (antes → depois). No Economia, o "antes" é também o mapa de
antes das fronteiras novas.

| Modo | Jog. | Nível | Mediana (min) | Acabam ≤20 min | Neutros aos 2/5/10 min |
|---|---|---|---|---|---|
| Simples | 4 | normal | 18.3 → 21.0 | 14 → 12 de 24 | 27.1/20.4/12.3 → 23.3/13.3/0.9 (de 33) |
| Simples | 6 | normal | 23.6 → 25.2 | 9 → 7 de 24 | 26.1/21.2/12.5 → 19.2/9.2/0.1 (de 31) |
| Simples | 15 | normal | 25.0 → 26.4 | 6 → 8 de 24 | 20.0/19.0/13.0 → 2.0/0.0/0.0 (de 22) |
| Simples | 4 | difícil | 5.6 → 7.4 | 24 → 24 de 24 | 27.8/16.9/11.0 → 24.8/16.1/2.7 (de 33) |
| Simples | 6 | difícil | 9.5 → 11.0 | 24 → 24 de 24 | 26.0/23.1/14.2 → 20.3/14.5/2.6 (de 31) |
| Simples | 15 | difícil | 25.6 → 14.9 | 8 → 15 de 24 | 20.0/18.6/17.6 → 2.7/0.0/0.0 (de 22) |
| Realista | 4 | normal | 18.5 → 18.6 | 13 → 15 de 24 | 27.0/22.2/14.6 → 24.2/17.0/3.9 (de 33) |
| Realista | 6 | normal | 20.9 → 15.7 | 12 → 16 de 24 | 26.1/22.4/13.8 → 19.8/12.0/1.2 (de 31) |
| Realista | 15 | normal | 28.4 → 23.9 | 11 → 5 de 24 | 19.7/19.0/15.5 → 5.0/0.0/0.0 (de 22) |
| Realista | 4 | difícil | 8.9 → 12.0 | 23 → 23 de 24 | 28.7/22.7/11.7 → 25.9/21.0/7.8 (de 33) |
| Realista | 6 | difícil | 16.6 → 15.5 | 19 → 20 de 24 | 26.9/24.1/19.0 → 20.5/15.8/7.6 (de 31) |
| Realista | 15 | difícil | >30 → 27.0 | 3 → 6 de 24 | 19.5/18.4/17.2 → 5.5/0.0/0.0 (de 22) |
| Economia | 4 | normal | 27.5 → 27.2 | 9 → 8 de 24 | 32.5/26.0/17.4 → 30.3/18.4/4.1 (de 40) |
| Economia | 6 | normal | 24.0 → 24.4 | 8 → 11 de 24 | 32.3/26.3/15.9 → 26.7/15.9/2.3 (de 38) |
| Economia | 15 | normal | >30 → >30 | 4 → 1 de 24 | 26.0/24.6/18.8 → 9.3/0.3/0.0 (de 29) |
| Economia | 4 | difícil | 5.7 → 7.7 | 24 → 24 de 24 | 33.8/22.8/16.6 → 31.5/25.0/7.7 (de 40) |
| Economia | 6 | difícil | 9.5 → 10.2 | 23 → 24 de 24 | 32.5/27.3/16.9 → 27.0/20.4/5.0 (de 38) |
| Economia | 15 | difícil | 16.6 → 13.2 | 17 → 22 de 24 | 26.2/24.7/23.4 → 9.9/0.1/0.0 (de 29) |

- **Os neutros eram o problema que o dono viu e acabaram:** aos 10 min, antes sobravam 11 a 23 países sem dono; agora
  sobram 0 a 8. Com 15 jogadores, quase nenhum aos 5 min (antes, 18 a 25).
- **Mais IAs vivas no começo** (a guarda): aos 5 min, com 15 jogadores, 6 a 11 vivas antes e 13 a 14 agora.
- **Duração:** muda pouco na maioria dos casos (de −5 a +3 min). Encurta onde as partidas se arrastavam (15 jogadores
  no difícil: Simples 25,6 → 14,9 min, Economia 16,6 → 13,2; Realista com 6 no normal, 20,9 → 15,7) e alonga um pouco
  as de 4 e 6 jogadores no Simples e no difícil (+0,7 a +3,1 min). O Economia normal com 15 jogadores segue acima de
  30 min, como antes; com 6, 11 de 24 acabam em até 20 min (antes 8).
- **Não medido:** contra humano. Parado na Groenlândia, o jogador não é atacado; no jogo de verdade a guarda dele também
  pesa, e as IAs que começam pelos neutros demoram mais a chegar até ele.

## 16. Bolsa de recursos, notícias e investimentos (v0.34.0, 31/12/2026; regras de hoje, v0.39.0)
**Decisão 21 do dono (31/12/2026):** aprovou o plano em três etapas com "Pode executar tudo": bolsa movida pela guerra com notícias; Economia em destaque e primeira compra guiada; títulos e acordos comerciais. **Decisão 22 (mesmo dia):** "cuidar para a pessoa não apenas ganhar dinheiro investindo, mas também correr o risco de comprar e depois o preço cair"; daí a procura na conta do preço. Os números abaixo são do Claude, livres para acertar por simulação. Código: `game/bolsa.dart` (`NumerosBolsa`) e `features/jogo/bolsa_tela.dart`.

### 16.1 Regras (como estão na v0.39.0; por que mudaram: capítulos 17 a 20)
- **Recurso de cada país:** listas `kProduzPetroleo` e `kProduzMinerios`; os demais dão alimentos. Inspirado no mundo real. **Nove grandes produtores** (`kGrandesProdutores`, símbolo maior com anel dourado), mais os países onde se acha uma jazida, pesam 3 vezes mais no preço e no armazém do dono: Arábia Saudita, Sibéria e EUA Oeste (petróleo); EUA Leste, Brasil Sul e Índia (alimentos); China Leste, Austrália Ocidental e África do Sul (minérios).
- **Preço:** base ($6 petróleo, $4 alimentos, $8 minérios) × (quantidade normal ÷ à venda)^6, entre 0,4 e 3 vezes: **uma conta só**, venha a falta da guerra ou de quem compra. A guerra leva o preço para (procura ÷ oferta)^2,5. Procura = a força do mundo inteiro (a mesma conta, com todos os países): a guerra num produtor sobe o recurso dele e **derruba os outros dois**. Oferta = soma dos produtores (peso do tipo × 3 se grande × povo × (1 + 10% por Fábrica + 5% por Educação); atingido por aviões inimigos, 60% por 10 s) ÷ a soma com tudo normal. O preço segue a oferta em ~1,5 s; na conquista, na hora.
- **O preço se antecipa (v0.39.0):** com aviões inimigos a caminho, a oferta do produtor já conta até 25% menor (na proporção do ataque contra a defesa). Se o país cai, o preço salta; se o ataque não chega, volta. A notícia conta a alta inteira, desde antes do ataque.
- **O uso mexe na procura (v0.39.0):** petróleo × (aviões no ar agora ÷ o de sempre)^0,15, e minérios × (evoluções agora ÷ o de sempre)^0,25, no mundo inteiro. Alimentos, só pelo povo.
- **Nada é sorteado:** toda notícia é um fato (conquista que mexeu 10% ou mais, volta ao normal, procura menor, acordo que acabou e por quê). No máximo uma por recurso a cada 25 s; No mapa só passam as de 15% ou mais e as que são com você (seção 17.8); as outras passam no letreiro do Mercado.
- **Comprar e vender (v0.38.0):** lotes de 10 (10, 50 ou o máximo por toque), imediatos, taxa de 3% em cada ponta. **O mundo tem uns mil de cada recurso à venda** (menos na falta, mais na sobra), os mesmos para você e para os rivais: comprar tira dali, vender põe ali. Um lote é 1% do mundo e mexe 6% no preço; metade do que saiu (ou sobrou) volta ao normal em 90 s. Comprar e vender em seguida perde só as duas taxas, em qualquer quantidade. Armazém: 40 + 10 por país, de cada recurso; o botão do Mercado mostra quanto ele renderia vendido agora.
- **Descobertas (v0.38.0):** cada recurso tem um medidor que enche em 8 min com o preço normal e mais depressa com ele caro (preço²). Cheio, um país acha uma jazida: a quantidade normal do mundo sobe 4% para sempre, outros 4% entram à venda na hora (o preço cai uns 21% e volta aos poucos) e o país vira grande produtor. Qual país: dos que já produzem aquilo e não são grandes, um neutro ou de quem menos produz; empate, o mais longe da guerra. Vira notícia e um anel dourado se abre no mapa.
- **Produção:** 0,04 unidade por segundo num Comum (grande produtor, 3 vezes); armazém cheio, a sobra é vendida sozinha e vai para o monte do mundo.
- **Usar:** petróleo 15 (aviões que saem voam +30% por 45 s) e alimentos 20 (+25% do povo na hora e +30% de dinheiro por 60 s), **outro tanto a cada 5 países**, e de novo só **90 s depois de acabar**; minérios 3 (próxima evolução −30%, também pelo painel de evoluir): no preço normal custam menos do que poupam até na evolução mais barata.
- **Encomendas das IAs:** quem precisa de um recurso agora e não tem (povo abaixo de 70%, sob ataque, ou $240 livres para evoluir) paga 25% acima da Bolsa a quem entregar em 45 s (ao menos um lote de 10); no máximo 2 na mesa, uma por IA a cada 60 s, nunca de quem está em guerra com você. O dinheiro sai da conta dela e volta se ninguém entrega; entregue, ela usa na hora. Paga pela falta no mundo (no máximo 10% acima dela), não pelo preço que alguém encareceu comprando.
- **Ações de empresas (v0.37.0, no lugar dos títulos):** Petroleira, Agrícola, Mineradora, Aviação e Construtora. 1% custa $12 em tempo normal; negocia-se de 5 em 5%, com a taxa de 3%. **O lucro sai de fatos:** nas três primeiras, o preço do recurso (oferta elevada a 2/3); na Aviação, os aviões derrubados nos últimos 30 s contra os últimos 3 min; na Construtora, o dinheiro posto em evoluções no último minuto contra os últimos 4 (em segundos da renda do mundo); entre 0,5 e 2 vezes. Preço = $12 × lucro^0,75 × (1 + 0,6 × parte que já tem dono). Dividendo: 6% dos $12 por minuto, vezes o lucro; junta por segundo e cai na conta de todos a cada 60 s (v0.39.0). **Lei antimonopólio (v0.38.0):** cada país tem no máximo 25% de cada empresa. Potência eliminada larga as dela.
- **Acordos (só entre jogador e IA):** recursos principais diferentes e paz; abrir custa 45 s do que ele rende; cada um ganha 10% da renda do menor dos dois (de $0,2 a $2 por segundo); até 2; a IA evita atacar o parceiro (ele parece 10 aviões mais difícil). Só um ataque que **decola** contra o parceiro, a guerra ou a saída dele do jogo acabam com o acordo; refazer, só depois de 60 s.
- **IAs:** compram na Bolsa o que lhes falta se o preço está até o normal (senão encomendam), vendem o que sobra de 0,98 para cima, compram até 0,92 com $130 sobrando e usam os recursos; com $100 sobrando e nada faltando, compram ações com o preço até 1,1 do normal (até 10% de cada empresa) e vendem de 1,35 para cima ou no aperto. Sem sorteio. Apertada (dívida, ou atacada com menos de $100), vende nível até 20% abaixo do mercado.
- **Neblina:** as notícias e os preços revelam conquistas distantes, de propósito (é o noticiário).

### 16.2 Medido na v0.34.0 (números de então; grupos `B` e `BP` do `economia_sim.dart`; 6 jogadores, normal, só IAs)
| Medida | Sem Bolsa | Com Bolsa |
|---|---|---|
| Acabam até 15 / 30 min (16 sementes) | 1 / 7 | 1 / 7 |
| IAs vivas aos 5/10/15/20 min | 5,0/4,6/4,0/3,6 | 5,0/4,6/4,5/3,4 |
| Gasto em evoluções por IA | $8130 | $7492 |

Em 8 sementes de 15 min: 42 a 59 notícias; preço de 0,61 a 2,37; de 33 a 103 negócios das IAs. Um jogador de um país só que compra abaixo de 1,02 e só vende acima de 1,2 realiza de $73 a $357 (não conta o que ficou encalhado).

**Risco (grupo `BR`, comprar um lote e vender 60 s depois):** às cegas, 66% das compras dão prejuízo (984 compras; média −4%, pior −42%, melhor +82%); só abaixo de 0,90, 45% dão prejuízo (243 compras; média +4%, pior −26%). Portão: às cegas a média tem de ser negativa, e comprar na baixa, positiva com risco.

O resultado mostrado na janela e no fim (`resultadoNoMercado`) conta também o estoque e as ações ainda não vendidos, pelo que dariam agora. (Até a v0.36.0 eram títulos de potências, que valiam zero no fim.) **Não medido:** contra humano, títulos e acordos no longo prazo, outros números de jogadores e níveis.

## 17. O Mercado vale a pena? Revisão completa (v0.35.0, 31/12/2026)
**Pedido do dono:** simular "a quantidade de informações e o ganho ou perda do mercado", dizer com honestidade "se está motivador participar do mercado e fazer as trocas" e "se há pelo menos uma pequena vantagem" em quem investe; "esse deve ser o diferencial do jogo, mas não o determinante"; e, depois, "revise toda a dinâmica do mercado novamente. Bolsas, investimentos, trocas, preços".

### 17.1 Como foi medido
Um robô joga no lugar do dono (`test/sim/robo_mercado.dart`): ataca sempre igual, com o plano de ataque das IAs, um a cada 4 s, e só muda o que faz com o dinheiro. Mesmas sementes e começos para todos os jeitos, 6 jogadores no normal, sem alianças, 320 partidas por jeito (160 onde está dito). **Pontos** = diferença contra quem só evolui, partida a partida (vitória 100, sem fim em 25 min 50, derrota 0), com o erro padrão. Só a diferença vale; a taxa de vitória do robô não é a do dono, que joga melhor (aceitando alianças, até o robô vence 83%).

### 17.2 O que estava errado na v0.34.0
- **O Mercado inteiro não dava vantagem que se medisse** (+3,1 ± 4,2 pontos de mundo aos 10 min).
- **Os acordos acabavam em ~26 s:** aviões que já voavam quando o alvo mudava de dono contavam como ataque.
- **As Trocas abriam em "Ninguém aceita esse preço"** e o selo só comparava com o mercado, sem dizer se valia mais que construir.
- **O dinheiro sobrava no fim** (o dono mostrou $4550 parados): evoluir era abrir país por país.
- **Usar minérios era uma armadilha:** $40 gastos para poupar $29 na evolução mais barata (−2,5 pontos para quem usava sempre).
- **Quem não abre o Mercado deixa o próprio armazém parado**, e nada na tela dizia isso.

### 17.3 O que pesa (réguas, de graça)
| O que o robô ganha | Pontos |
|---|---|
| +25% / +50% de dinheiro, a partida toda | +6,3 ± 3,5 / +8,4 ± 3,6 |
| aviões 30% / 40% mais rápidos sem parar | +25 ± 5 / +32 ± 5 |
| +15% / +25% de aviões sem parar | +41 ± 5 / +54 ± 4 |
| os dois (40% e 25%) sem parar | +56 ± 4 (vence 94%) |

**Dinheiro pesa pouco; avião decide.** Por isso os alimentos passaram a dar dinheiro, e não aviões (pagos e usados sem parar, os dois recursos da 1ª versão davam +31 ± 5: "loja de aviões"), e o petróleo ficou em 30% por 45 s, mais caro para quem tem mais países e com 90 s de espera.

### 17.4 Resultado (v0.35.0)
| Jeito de jogar | Vence | Sai do jogo | Pontos | Lucro | Toques/min |
|---|---|---|---|---|---|
| Só aviões (nem evolui) | 25% | 59% | −6,9 ± 2,8 | – | 0 |
| Só evolui (a base) | 30% | 50% | 0 | – | 0 |
| Compra sem olhar o preço | 32% | 49% | +1,5 ± 2,2 | −$68 (prejuízo em 83% das partidas) | 3,3 |
| **Investidor casual** (abre a cada 45 s, até 3 toques) | 41% | 42% | **+9,1 ± 2,6** | $606 | 3,8 |
| Investidor sem acordos nem especulação | 41% | 41% | +10,2 ± 2,7 | $722 | 11 |
| Investidor completo (faz tudo, sem errar) | 42% | 37% | +13,0 ± 2,9 | $1568 | 23 |

Outras situações (120 partidas cada; vitórias de quem só evolui → completo · sem acordos):

| Situação | Vence | Pontos do completo | Pontos sem acordos |
|---|---|---|---|
| 2 rivais | 83% → 79% · 89% | −0,8 ± 3,3 | +6,7 ± 2,5 |
| Difícil | 8% → 13% · 8% | +6,7 ± 3,9 | +0,8 ± 2,8 |
| Aceitando alianças | 82% → 89% · 84% | +6,7 ± 4,2 | +3,3 ± 4,0 |
| 9 rivais | 17% → 23% · 20% | +7,5 ± 4,0 | +3,3 ± 3,6 |
| Fácil | 99% → 88% · 99% | −5,4 ± 1,5 | 0,0 ± 0,6 |

- **Resposta ao dono:** sim, vale a pena, e pouco: de cada 100 partidas, quem investe vence umas 11 a mais que quem só evolui, e umas 16 a mais que quem só joga aviões. Mais da metade das partidas o investidor ainda perde ou não fecha: o Mercado não decide sozinho. E não pede dedicação: 4 toques por minuto já dão 9 dos 13 pontos.
- **De onde vem a vantagem:** encomendas (+8,1 ± 3,0, 160 partidas), minérios (+3,3 ± 1,8), petróleo sem parar (+5,6 ± 3,3, 160), alimentos sem parar (+3,4 ± 2,9, 160), títulos (+1,3 ± 2,8, 160), vender nível (+2,0 ± 2,2, 160), comprar nível (−2,0 ± 3,3, 160: neutro), comprar na baixa e vender na alta (+3,1 ± 2,8, 160). As de 160 partidas são de antes de os minérios passarem de 5 para 3. Boa parte é vender o que os próprios países produzem em vez de deixar no armazém.
- **Especular demais atrapalha:** com metade do dinheiro em recursos, a mesma estratégia rendeu menos (+3,4) que sem especular (+10,0); com um quarto, quase igual. Evoluir primeiro, aplicar o que sobra (está no guia).
- **O acordo dá paz mais que dinheiro:** dos ~9 pontos do robô com acordos, ~7 aparecem mesmo sem o jogo mudar nada, só porque ele deixa dois vizinhos em paz; o acordo em si (dinheiro e a IA evitar o parceiro) vale 1 a 3. Lucro de $119 por partida, com prejuízo em 21% delas. **Com só 2 rivais, ou no fácil, ele atrasa a vitória:** o robô deixa os parceiros por último e 12% das partidas do fácil passam de 25 min sem fim (nenhuma é perdida).
- **Trocas entre aliados** (com alianças aceitas): comprar aviões sem parar dá +3,1 ± 2,9; não decide.

### 17.5 Quantidade de informação
Por minuto de jogo: 3,3 notícias (4 com acordos) e 2,5 avisos de diplomacia e Mercado. De cada partida, 31 notícias de conquista, 9 de "voltou ao normal" (só na aba Bolsa) e 8 de procura menor. Algum recurso está barato (abaixo de 0,88) em 77% do tempo e caro (acima de 1,12) em 83%; preço entre 0,54 e 2,5 vezes o normal, nunca preso nos limites. Há uma encomenda na mesa em 64% do tempo e uma troca que dá para aceitar em 66% (melhor que o mercado em 5%: por isso a aba já abre no melhor negócio e as encomendas vêm primeiro).

### 17.6 O que mudou
Regras no capítulo 16.1. Tela (o lugar dos preços e das mensagens mudou na v0.36.0, seção 17.8): preços, armazém e encomenda no mapa; 10, 50 ou máximo por toque; botões que dizem o que vai acontecer; Trocas no estilo escuro, "Trocar agora", tocar no símbolo põe o preço da IA, "$43 a menos que construir"; quanto rende cada título e acordo; setas entre os países e minérios no painel de evoluir.

### 17.7 Metas para as próximas mudanças
No `mercado_valor_sim`, 160 partidas por jeito: completo de +5 a +15 pontos, casual positivo, às cegas no zero ou abaixo, só aviões abaixo de zero. Acima de +15, virou determinante. **Não medido:** contra humano; mais de 10 jogadores.

### 17.8 Mensagens numa linha só (v0.36.0)
Pedido do dono (decisão 25): mensagem grande não pode atrapalhar o mapa. Tudo passa por uma linha ao lado do disquete, uma mensagem por vez, e o que não cabe corre. Medido com o robô casual (3 h de jogo, 6 jogadores, normal): pondo todos os fatos na linha, ela ficava ocupada 73% do tempo (93% a 2×), e a 2× um em cada quatro avisos de dívida se perdia. Por isso:
- no mapa só passa a notícia que mexeu 15% ou mais no preço, ou a que é com você (acordo desfeito); das outras, a última aparece no rodapé da aba Bolsa, e "voltou ao normal" já se vê na cor do preço;
- a encomenda é anunciada por 6 s e só continua na linha se você já pode entregar;
- a ordem é pela importância: guerra ou aliança com você, dívida e acordo desfeito primeiro (não vencem e interrompem as outras); depois o que é com você; por fim o que é entre as outras potências. Quem espera mais de 12 s sai.

Com isso: ocupada 53% do tempo (78% a 2×) e todos os avisos urgentes aparecem, em média 0,2 s depois do fato (no máximo 4 s).

## 18. Quantidade à venda, rivais à vista e ações de empresas (v0.37.0, 31/12/2026)
**Pedido do dono (decisão 26)**, com duas telas da v0.36.0: o mais realista possível; os produtos enchiam o armazém depressa demais; "os outros países também interagem aqui?"; títulos com limite de 5 não são realistas; e texto demais. As regras de hoje estão no capítulo 16.1.

### 18.1 O que as telas não mostravam (medido na v0.36.0)
- **Os rivais já negociavam:** 6,1 compras e vendas por minuto, os 5 juntos. Mas cada lote mexia só 0,5% no preço e nada disso aparecia.
- **Encher o armazém era quase de graça:** com $15 de renda por segundo (a média da partida), 49 s; um toque em "Máx." com 1 minuto de renda comprava 140 unidades, a 0,94 do preço normal.
- **Só a produção dos próprios países** enchia um recurso em 15 de 24 partidas, entre os minutos 6 e 13.

### 18.2 O que foi testado e o que ficou
| À venda no mundo | Volta (metade em) | Encher o armazém | Paga, contra o normal | "Máx." com 1 min de renda |
|---|---|---|---|---|
| v0.36.0: sem limite | — | 49 s | 0,94 | 140 |
| 120 | 60 s | 68 s | 1,38 | 90 |
| 100 | 75 s | 77 s | 1,52 | 70 |
| **80 (ficou; remedido na versão final)** | **90 s** | **161 s** | **1,69** | **50** |
| 60 | 90 s | 270 s | 1,70 | 40 |

- **O preço não guarda o caminho:** depende só de quanto há à venda. Por isso comprar e vender em seguida perde exatamente as duas taxas, e segurar o mercado inteiro não dá lucro.
- **Construtora em dinheiro subia a partida toda,** só porque as potências enriquecem; contada em segundos da renda do mundo, fica perto do normal.
- **IA com pressa não compra ação:** na 1ª versão ela gastava em ações o dinheiro da encomenda (um teste pegou).

### 18.3 Medido
**Quem vence** (180 partidas por jeito, 6 jogadores no normal, `mercado_valor_sim.dart`; pontos contra quem só evolui):

| Jeito de jogar | Vence | Pontos | Dinheiro do Mercado por partida |
|---|---|---|---|
| Investidor completo (~29 toques por minuto) | 46% | +9,2 ± 3,5 | +$1.264 |
| Investidor casual (~4 toques por minuto) | 40% | +7,2 ± 3,7 | +$469 |
| Só evolui | 33% | 0 | — |
| Compra sem olhar o preço | 34% | −3,4 ± 3,0 | −$122 (perde em 97% das partidas) |
| Só ações | 32% | −2,8 ± 2,8 | +$900 |
| Só aviões | 24% | −11,7 ± 3,5 | — |

Dentro do portão (completo de +5 a +15, casual positivo, cego até zero, só aviões negativo). **As ações rendem dinheiro, mas não ajudam a vencer:** servem para o que está parado; tirado da Fábrica, custa países.

**O mercado em movimento** (16 partidas):
- **Rivais:** 6,5 negócios por minuto, os 5 juntos (3,9 compras e 2,6 vendas), cada lote mexendo uns 7% no preço; em 61% do tempo o cartão mostra um de menos de 90 s. Ficam com 5% a 20% de cada empresa.
- **À venda no mundo:** em média 76 a 80 unidades de cada recurso; no aperto, chegou a 18.
- **Preço em 80% do tempo:** petróleo de 0,83 a 1,60 do normal, alimentos de 0,81 a 1,52, minérios de 0,72 a 1,23.
- **Só com a própria produção,** um recurso enche o armazém em 9 de 16 partidas, entre os minutos 7 e 14.
- **Lucro das empresas em 90% do tempo:** Petroleira de 0,79 a 1,49; Agrícola de 0,78 a 1,48; Mineradora de 0,74 a 1,26; Aviação de 0,81 a 1,31; Construtora de 0,86 a 1,36.
- **Risco (decisão 22):** ação comprada sem olhar e vendida 2 min depois dá prejuízo em 28% das vezes (média +8%, pior −45%, melhor +87%); comprada abaixo do normal, em 8% (média +18%).

### 18.4 Tela
Cada coisa numa linha só, com ícone no lugar de palavra; **o toque explica** no rodapé. Bolsa: preço, gráfico (o último ponto é o preço de agora: comprar ou vender mexe na linha na hora), o seu armazém (barra e ganho), o mundo (barra do que há à venda e os 2 últimos negócios dos rivais: carrinho = comprou, etiqueta = vendeu), Vender e Comprar, Usar (esvazia enquanto vale, ampulheta na espera). Investir: uma linha por empresa, com a barra na cor de cada dono, e os acordos num botão por potência. Trocas: uma linha por proposta; o selo virou polegar e porcentagem (em dinheiro, o dono lia como o que ia receber); "31/40" é o que você tem do que pedem; os preços de mercado foram para o rodapé. O guia e o ? encolheram junto.

## 19. Ninguém concentra: mil à venda, descobertas e lei antimonopólio (v0.38.0, 31/12/2026)
**Pedido do dono (decisão 27)**, com duas telas da v0.37.0. As regras de hoje estão no capítulo 16.1.

### 19.1 O que estava errado (medido na v0.37.0)
- **O número enganava:** o "10/50" do cartão era o armazém dele, e ao lado do que há à venda no mundo ele leu 1/5 dos minérios do mundo. O cartão agora mostra só o número do armazém, e a parte de cada um vai na barra do mundo.
- **E a queixa era certa:** com 80 unidades à venda, o maior dono de um recurso tinha 30% dele no meio do tempo, 63% em 1 de cada 10 momentos e 76% nos piores (6 jogadores); com 15 jogadores, 18%, 49% e 67%. Com 15 a 18 jogadores, os rivais chegavam a ter uma empresa inteira.

### 19.2 O que segura a concentração
1. **Preço que sobe depressa:** cada lote custa 6% a mais que o anterior. Com o expoente 8 (8% por lote), quem investia ficou atrás de quem só evolui (−7,5 ± 7,2 pontos, medida curta, de 60 partidas); ficou o 6.
2. **Oferta grande:** mil unidades. O armazém cheio de um país médio é 1/10 do mundo.
3. **Descobertas:** segurar o recurso encarece, e caro o mundo acha mais. A 1ª versão escolhia o país mais longe da guerra e premiava quem estava ganhando; ficou o neutro ou quem menos produz.
4. **Lei antimonopólio** nas empresas (25%), e rivais que olham o preço da ação antes de comprar (até 10%).

### 19.3 Medido (`scripts/sim_rapida`)
**Que parte de um recurso está com quem mais guarda dele** (no meio do tempo · em 1 de cada 10 momentos · nos piores):

| Jogadores | v0.37.0 | v0.38.0 |
|---|---|---|
| 4 | 36% · 65% · 78% | 6% · 17% · 25% |
| 6 | 30% · 63% · 76% | 7% · 18% · 25% |
| 15 na v0.37.0, 18 na v0.38.0 | 18% · 49% · 67% | 4% · 18% · 21% |

Com 6 jogadores, 12 partidas: à venda, de 935 a 1.182 de cada recurso; preço quase sempre entre 0,6 e 1,5 vez o normal; 6 descobertas em 20 min (a 1ª por volta dos 4 min e meio; de 55, 29 em país neutro, 22 de rival e 4 do jogador), e o mundo acaba com uns 1.070 de cada; ações compradas às cegas dão prejuízo em 32% das vezes (média +7%); 9 negócios de rivais e 3,4 notícias por minuto.

**Quem vence** (normal; 240 partidas por jeito com 4 e com 6 jogadores, 100 com 18; pontos contra quem só evolui, ± o erro):

| O que faz com o dinheiro | 4 jogadores | 6 jogadores | 18 jogadores |
|---|---|---|---|
| Só evolui | 54% | 33% | 7% |
| Investe em tudo | 55% (−0,2 ± 3,0) | **46% (+9,2 ± 3,5)** | 7% (−3,0 ± 4,0) |
| Investe de vez em quando | 56% (+0,6 ± 2,5) | **44% (+8,2 ± 2,8)** | 3% (0,0 ± 3,6) |
| Compra sem olhar o preço | 54% (−1,0 ± 2,2) | 28% (−5,2 ± 2,6) | 1% (−2,0 ± 3,5) |
| Só ações | não medido | 28% (−4,4 ± 2,6) | não medido |
| Só aviões | não medido | 24% (−10,8 ± 2,8) | não medido |

- **Com 6 jogadores**, dentro da meta do 17.7: ajuda e não decide. Quem investe em tudo lucra uns $990 por partida; de vez em quando, com 3 ou 4 toques por minuto, uns $460; quem compra sem olhar o preço perde uns $130, e perde em 98% das partidas.
- **Com 4 jogadores, investir dá dinheiro (uns $830) e não muda quem vence.** O porquê não foi medido (hipótese: com poucos vizinhos a guerra decide antes). Dois consertos foram medidos (240 partidas) e recusados: encomendas mais seguidas com poucos rivais (−0,4 ± 3,1) e acordo mais barato de abrir (−6,7 ± 3,3).
- **Com 18**, o lucro existe (uns $1.290), a vitória é rara para todos e a diferença não aparece em 100 partidas.
- **Só ações não basta:** elas rendem ($730), mas o dinheiro posto nelas faz falta nas evoluções. É para o que sobra, como o guia diz.

### 19.4 Aviões, mapa e barras
- **3 aviões lado a lado:** para não engordar a fila, a distância entre os aviões ficou igual e o tempo entre os pousos subiu de 0,15 para 0,2 s (0,17 s nos ataques com mais de 80 aviões): 99 aviões pousam em 16 s (eram 12).
- **Mapa do Economia:** no centro de cada país, só o símbolo do que ele produz (maior e com anel nos grandes produtores); o emblema do dono, pequeno, ao lado do número.
- **Barras:** tudo com 40 de altura (o botão redondo); o toque vale numa faixa de 48.

## 20. O Mercado ao vivo (v0.39.0, 01/01/2027)
**Pedido do dono (decisão 28).** As regras de hoje estão no capítulo 16.1.

### 20.1 O que faltava (medido na v0.38.2, 24 partidas, 6 jogadores)
- **Os preços já eram vivos:** em 97% dos trechos de 5 s algum andava 1% ou mais; em 10 s, uns 6%; em 3 min, a faixa passava de 55%. Acontecia um fato do Mercado a cada 4 s.
- **A tela é que era uma fotografia:** abrir o Mercado parava o jogo. O gráfico não dizia por que o preço andou, a alta aparecia em laranja e a queda em verde, e os dividendos pingavam sem ninguém ver.

### 20.2 O que mudou
- **Regras:** o preço se antecipa ao ataque, o uso mexe na procura e os dividendos caem de minuto em minuto (16.1). O preço não ficou mais nervoso: 5,9% em 10 s, contra 6,5%. A antecipação espalha o salto.
- **Janela:** o jogo segue; ⏸ e o escudo do ataque ficam ao lado do ✕; o convite de aliança aparece por cima; a partida que acaba fecha a janela.
- **Letreiro:** primeiro o que é com você, depois o que mexe no preço, depois os rivais; entre os fatos, as cotações que não estão na aba aberta.
- **Gráfico:** os 3 últimos minutos, com quem tomou produtor, descobertas, suas compras e vendas, o volume no pé, o preço normal e o que você pagou. O toque abre o preço em partes (`porQueDoPreco`).
- **Trocas:** lugar fixo por proposta; quem sai deixa a linha apagada, com quem levou.
- **Mapa:** quanto o preço andou sobe em cima do país tomado, por 3 s.

### 20.3 Medido (6 jogadores, normal; pontos contra quem só evolui, ± o erro)
| O que faz com o dinheiro | v0.38.2 (240 partidas) | v0.39.0 (360 partidas) |
|---|---|---|
| Só evolui | 33% | 35% |
| Investe em tudo | 46% (+9,2 ± 3,5) | **46% (+9,2 ± 2,8)** |
| Investe de vez em quando | 44% (+8,2 ± 2,8) | **40% (+5,4 ± 2,2)** |
| Compra sem olhar o preço | 28% (−5,2 ± 2,6) | 33% (−0,7 ± 2,0) |
| Só aviões | 24% (−10,8 ± 2,8) | 26% (−10,4 ± 2,5) |

- **Dentro da meta do 17.7:** ajuda e não decide. Quem investe em tudo lucra uns $970 por partida; de vez em quando, uns $455; quem compra sem olhar o preço perde uns $140, e perde em 97% das partidas.
- As partidas variam muito: para quem investe em tudo, as 240 primeiras deram +12,1 e as 120 seguintes, +3,4. Julgar só com tudo somado.
