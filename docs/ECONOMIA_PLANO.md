# Plano — Modo Economia

**Estado (15/12/2026):** **fases 1, 2 e 3 no jogo**: dinheiro, evoluções, banco e dívida desde a v0.19.0 ("pode
aplicar tudo") e o **Mercado mundial na v0.20.0** ("deixar o jogo 100% completo"); na v0.21.0, nível pelo custo real
no Mercado e o guia "Como jogar o Economia" no jogo. Os números da economia vieram de
simulação (§14; skill `modo-economia`); os do Mercado são pontos de partida (§4.1; skill `mercado-mundial`). Falta só a
fase 4 (empréstimo entre países), que o dono deixou "a decidir".

Como ler: §1 a §8 são as regras; §9 as fases; §10 o impacto no código; §11 os testes; §12 as decisões do dono e os
padrões propostos pelo Claude; **§13 o que ainda está em aberto**; **§14 as simulações de 15/12/2026** (por que o
alcance saiu e de onde vêm os números).

## 1. Ideia
Um terceiro modo, **Economia**, ao lado de Simples e Realista. Ele **nasce do Realista**: herda os 3 tipos de
território (Potência, Comum, Remoto), a neblina, o número do mapa já com a defesa e as regras da v0.18.3 (capital ×2, ×3 desde a v0.21.2,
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

### 4.1 Como ficou no jogo (v0.20.0; custo real na v0.21.0; custo de reposição para os dois lados na v0.21.2; números em `ParametrosEconomia`, regras em `mercado.dart`)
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
- **IA na mesa:** na jogada (desde que a IA começa a jogar: `Dificuldade.graca`, fácil 30 s, normal 25, difícil 20; v0.21.3), aceita a primeira proposta que lhe dá lucro. A partir de
  `inicioPropostasIA` (35 s de jogo), sem proposta aberta, põe uma: com certeza se a mesa não tem proposta de IA
  (conferido a cada 1 s, sem esperar a vez da IA, v0.21.2), senão às vezes (20%). Sob ataque, compra aviões; segura e
  com aviões sobrando, vende a você quando você está sob ataque; com dinheiro, compra um nível que vira o 2º ou 3º
  dela; com a dívida apertando, vende um nível. Escolhe a que mais vale para você (sem sortear) e prefere a que você
  pode aceitar já; a de aviões com um neutro fica na mesa com "só aliado" e dá a vez a uma aceitável quando surge. Aviso na tela só da proposta aceitável e, uma vez, da
  abertura. **As IAs não negociam entre si** (cada uma quer lucro, então uma nunca aceita a proposta da outra); o
  Mercado é entre o jogador e as IAs.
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
- A economia só decide **quem chega lá**. As regras da v0.18.3 continuam valendo no Economia: capital defende ×3 (era ×2; v0.21.2) e as
  IAs só jogam após 30 s (a trava bloqueia a jogada inteira, compras incluídas; com dinheiro inicial 0 não pesa: §14).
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
- Abrir o painel de evoluções ou o Mercado pausa o jogo, como o painel de melhorias do Realista hoje.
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
- evoluções pelo botão ⬆ com o país marcado (o toque continua mandando aviões);
- números acertados por simulação (§14): custos das evoluções em dobro do rascunho; na conquista o povo cai para 40%;
  dinheiro inicial 0; IA investe 1 Fábrica : 1 Educação : 2 Infraestruturas; renda por tipo 1,5 / 1,0 / 0,5.

## 13. Em aberto
1. **Empréstimo entre países** (fase 4): continua, muda ou sai? (O dono deixou "a decidir".)
2. **Contra humano:** a simulação é só de IAs. Jogar dirá se a economia e o Mercado pesam para quem escolhe de propósito,
   e se o valor justo do §4.1 (avião a $2, margens 5/15/30%, nível pelo custo real) está caro ou barato. Na v0.21.0,
   comprar nível de IA ficou bem mais barato que construir o 2º e o 3º: falta ver, jogando, se isso esvazia as IAs.
3. **Mercado sem simulação:** como as IAs não negociam entre si, uma partida só de IAs não usa o Mercado; os números
   do §4.1 só se acertam jogando.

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

### 14.4 Velocidade (decisão 13)
O botão de hoje (0,25× a 3×) acelera tudo, economia inclusive: renda, juros e prazos contam tempo de jogo. A escolha
no NOVO JOGO vale para todos os modos e lembra a última.
