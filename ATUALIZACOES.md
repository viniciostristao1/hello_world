# ATUALIZACOES.md — o que mudou para o jogador

Topo = mais recente. Uma linha por versão visível. Passou de 15 entradas: as velhas vão para `docs/atualizacoes/`.

## v0.21.0 — 2026-12-15
- **Guia "Como jogar o Economia":** toque no **?** ao lado do Mercado (o jogo pausa) ou, no menu, em "Como jogar o Economia" com o modo Economia marcado. Explica o básico, as 3 evoluções, quanto tempo cada uma leva para se pagar, quando comprar aviões e quando investir, o Mercado, o banco e um roteiro para começar.
- **Mercado, nível pelo custo real:** a IA paga por um nível o preço do 1º nível (Fábrica $120, Infraestrutura $80, menos o lucro dela) e cobra o custo do nível que ela perde (mais o lucro). Construir para vender não dá mais lucro; comprar da IA um nível que vira o seu 2º ou 3º ficou barato (ex.: $138 por um nível que custaria $240 construir).
- **Aviões comprados não se perdem:** se o seu país de destino cair durante o voo, eles seguem para outro país seu (antes atacavam quem tomou o país, e o país conquistado ficava com o aliado).

## v0.20.0 — 2026-12-15
- **Mercado mundial no modo Economia:** o botão da loja, ao lado do seu dinheiro (embaixo da seta de voltar), abre a mesa de propostas. Ponha a sua ("você dá… você quer…") ou aceite a de uma IA; o número no botão diz quantas você pode aceitar.
  - Com **aliado** troca tudo: aviões, dinheiro e níveis de Fábrica e Infraestrutura. Com **neutro**, só nível por dinheiro. Com quem está **em guerra**, nada. Educação não se negocia.
  - A IA aceita se ganhar com a troca (a janela mostra o valor justo de cada lado). Aviões trocados voam de verdade: se a aliança acabar no caminho, eles atacam.
- **Botão ⬆ sempre no topo** (Realista e Economia): apagado sem país marcado (tocado assim, ele explica) e amarelo com um país seu marcado. Não some nem aparece mais.
- **Economia:** dinheiro e Mercado numa 2ª linha embaixo do voltar, dica no começo da partida e partidas nos **Recordes** (com o mesmo bônus de pontos do Realista).

## v0.19.1 — 2026-12-15
- **Enviar metade ficou mais fácil (todos os modos):** toque no seu país e **toque nele de novo** (rápido, como um duplo clique, ou devagar): passa a mandar só **50%** dos aviões; depois toque no destino. Um 3º toque desmarca. Não precisa mais segurar o dedo e escolher num menu; segurar agora só marca o país (útil com o modo automático).

## v0.19.0 — 2026-12-15
- **Modo Economia (novo):** no passo 3 do NOVO JOGO, ao lado de Simples e Realista. É o Realista (tipos de país, neblina, número com defesa) com **dinheiro**: cada país rende por segundo, e o dinheiro aparece no topo.
  - **Evoluções**, pagas com dinheiro (não com aviões): marque um país seu e toque no ⬆. **Fábrica** (+25% de aviões), **Infraestrutura** (aviões que saem dali voam 25% mais rápido) e **Educação** (+35% de dinheiro e +10% de aviões, chega em 1 min), 3 níveis cada.
  - **Revolta:** conquistado, o país perde as evoluções e 60% do povo (rende menos até se recuperar).
  - **Banco** (toque no dinheiro): empréstimo de até 1 minuto da sua renda, a 20%, para pagar em 2 min. Sem dinheiro no vencimento, a dívida renova a 40% e depois a 60%; **a 3ª falta termina o jogo**. Dá para pagar antes ou renovar de propósito.
  - Partida sem limite de tempo; fora dos recordes nesta versão (entrou na v0.20.0). O painel Jogadores mostra o dinheiro de cada um (com neblina, só o seu e o dos aliados).

## v0.18.4 — 2026-12-15
- **Velocidade do jogo no NOVO JOGO:** no último passo, escolha 0,25×, 0,5×, 1×, 1,5×, 2× ou 3× antes de começar (vale para todos os modos, a campanha e o desafio do dia). O jogo lembra a última velocidade usada, inclusive a que você mudou no botão do topo durante a partida.
- **Menu:** as três durações (Sem limite, 10 min, Relâmpago) ficam numa linha só, para caber a velocidade.

## v0.18.3 — 2026-12-14
- **Partidas mais longas (sem mexer na velocidade nem na produção):** o último país de cada facção (a "capital") defende em dobro, então ninguém cai num ataque só; e as IAs só começam a atacar depois de 30 s de jogo.
- **Aviões bônus:** agora 0, +25, +50 ou +100 (padrão +25).
- **Menu:** CAMPANHA, DESAFIO DO DIA e RECORDES com o mesmo tamanho e a mesma fonte; a caixa do menu ficou mais larga (até 420).

## v0.18.2 — 2026-12-14
- **Convite de aliança:** os países de quem convida (e do aliado dele, se a dupla convida o terceiro) pulsam com contorno branco de borda escura, que aparece em qualquer cor de país. Antes era amarelo e sumia sobre países amarelos.
- **Avisos de aliança/guerra menos poluídos:** no máximo 2 de uma vez, fonte menor, e somem em 3 s (entre IAs) ou 5 s (se envolve você), contados em segundos de verdade, não de jogo (antes eram 3 avisos por 8 s de jogo: a 0,5× passavam de 15 s na tela).

## v0.18.1 — 2026-12-14
- **Aviões que se cruzam se anulam:** se dois países inimigos mandam aviões um contra o outro, os grupos se encontram no ar e o menor some; só o saldo do maior segue e ataca. Chega de dois países trocando de dono sem parar. Aliados não se anulam.
- **Botão de velocidade com explicação:** ícone de velocímetro e, no menu, "Velocidade do jogo: 1×" (como "Aviões novos" no botão do avião).
- **Menu inicial:** CAMPANHA, DESAFIO DO DIA e RECORDES ficam numa linha só (o texto encolhe se faltar largura).

## v0.18.0 — 2026-12-14
- **Modo automático:** botão novo no topo da tela do jogo (fica escuro quando ligado). Com ele ligado, toque num país seu e os aviões dele se dividem sozinhos ao meio entre os **2 países seus com menos aviões**. Bom para quando você tem muitos países e alguns com aviões demais. Arrastar continua igual; para usar as melhorias com o automático ligado, segure o dedo no país.

## v0.17.2 — 2026-12-14
- **Missão só na região:** na campanha, o mapa já abre com zoom na região da missão, e o resto do mundo nem aparece; você também só pode mandar aviões para países dela. A missão "O mundo em 15 minutos" continua com o mapa inteiro.

## v0.17.1 — 2026-12-14
- **Correções da revisão geral:** o som de conquista não toca mais sozinho ao começar ou retomar uma partida; o **Jogar de novo** começa do zero (o alerta de ataque ficava mudo por minutos e o tempo jogado vinha da partida anterior); vencer sem aliados, mesmo com países neutros sobrando, mostra "Você conquistou o mundo!"; a faixa "toque no destino" some quando o país marcado é conquistado; o menu não fala mais em "?" na neblina.

## v0.17.0 — 2026-12-14
- **Sons e vibração:** som curto e vibração ao conquistar um país, perder um país, ao vir ataque contra você (no máximo um alerta a cada 3 s) e ao vencer ou perder. Interruptor **Som e vibração** na tela inicial do menu.
- **Campanha só dentro da região:** as IAs nascem dentro da região da missão e só atacam países dela. Nada de adversário pelo mundo.

## v0.16.0 — 2026-12-14
- **Campanha:** botão **CAMPANHA** no início, com 7 missões: América do Sul, América do Norte, Europa, África, Ásia, Duas Américas e O mundo em 15 minutos (Realista). Você escolhe o país inicial, dentro da região, e precisa ter **sozinho** todos os países da missão antes do tempo acabar.
- **Estrelas:** 1 ao vencer, 2 em menos de 2/3 do tempo, 3 em menos de 1/3. A missão seguinte abre ao vencer a anterior; as estrelas ficam salvas no aparelho.
- **Aliados não contam:** quando você e seus aliados já têm tudo, o botão **Jogadores** pisca e uma faixa avisa para declarar guerra a um aliado e tomar os últimos países.

## v0.15.1 — 2026-12-14
- **Alerta de ataque mais discreto:** sem faixa. O país atacado só pisca em vermelho, e os segundos até chegar aparecem como números bem pequenos no canto de baixo do mapa.
- **Enviar metade:** é preciso segurar o dedo 0,9 s (antes 0,5 s) para abrir 100% / 50%, para não confundir com o começo de um arrasto.
- **Neblina de guerra:** o número some de vez (sem "?").

## v0.15.0 — 2026-12-14
- **Enviar metade:** segure o dedo num país seu e escolha **100%** ou **50%** dos aviões; depois toque no destino. Arrastar continua mandando tudo, rápido.
- **Alerta de ataque:** faixa vermelha "Sob ataque!" com o país, os aviões e os segundos até chegar; o contorno do país pisca em vermelho.
- **Resumo no fim da partida:** gráfico com o mundo de cada jogador ao longo do tempo, mais duração e seu maior domínio.
- **Neblina de guerra** (Realista, escolhida no passo 3 do NOVO JOGO): o número de aviões de países longe dos seus e dos aliados aparece como "?".
- **Velocidade dos aviões novos** saiu do menu: agora é um botão ao lado da velocidade, no topo do jogo, e dá para mudar durante a partida.
