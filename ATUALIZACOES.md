# ATUALIZACOES.md — o que mudou para o jogador

Topo = mais recente. Uma linha por versão visível. Passou de 15 entradas: as velhas vão para `docs/atualizacoes/`.

## v0.29.0 — 2026-12-18
- **Guarda do último país (todos os modos, você também):** quem fica com um país só tem nele 50 aviões de guarda, além dos seus. Eles só defendem: caem primeiro quando o país é atacado e se refazem 1 por segundo. Para atacar, só valem os aviões que o país produz. Um escudo ao lado do número mostra a guarda: no seu país e no de aliados, com quantos aviões de guarda há; no dos rivais, o número já vem somado. Substitui a capital ×3.
- **As IAs começam pelos países sem dono:** enquanto têm menos de 3 países, só atacam países sem dono (ou quem as está atacando ou em guerra com elas). Ao atacar, deixam um quarto dos aviões em casa.
- **As IAs começam a jogar mais cedo:** fácil aos 20 s, normal aos 15 s e difícil aos 8 s (eram 30, 25 e 20).
- **Mapa do Economia com fronteiras de verdade:** as divisas de Rússia, EUA, Canadá, Brasil, Austrália e China seguem os limites reais dos estados (na China, as serras do oeste), e as retas compridas viraram linhas irregulares. A divisa da Rússia com dois cortes foi corrigida. Algumas partes mudaram de tamanho: o Brasil Norte e a Sibéria cresceram, o EUA Oeste diminuiu.

## v0.28.0 — 2026-12-16
- **Mercado vivo:** cada coisa tem um preço de mercado, na linha do alto da janela do Mercado: o avião (começa em $2) e os níveis de Fábrica e de Infraestrutura (começam em 85% do custo de construir). O preço sobe quando muitos procuram e desce quando sobra oferta, um pouco a cada troca, e volta ao normal com o tempo; a seta mostra para onde andou.
- **Nível pelo destino:** um nível comprado custa o do nível que ele vira no seu país, a preço de mercado. Se vira o seu 2º nível de Fábrica, custa 85% de $288 ($245), não mais os $166 de antes: comprar sai uns 15% mais barato que construir, sem o desconto de empilhar.
- **As IAs negociam entre si** e põem até 2 propostas cada uma na mesa, para quem aceitar: a atacada compra aviões, a que tem aviões sobrando vende, a que tem dinheiro compra nível e a apertada pela dívida vende nível.
- **A sua proposta:** o preço já vem no de mercado e fica travado; o selo diz quanto ela está melhor ou pior que o mercado para você. Se o mercado andar, o botão de ajustar (as setas em círculo) põe o preço de agora, com o mesmo prazo. O dinheiro dela fica reservado (o cadeado no alto): não se gasta em evolução nem em outra proposta. Ela sai sozinha, com aviso, se o mercado andar 30% ou mais contra você ou se a dívida levar o dinheiro reservado.
- **Nível construído ou comprado há menos de 60 s não se vende.**

## v0.27.0 — 2026-12-16
- **Economia com 44 países:** só no modo Economia, os países grandes vêm divididos. A Rússia vem em 3 (Rússia Europeia, Sibéria e Extremo Oriente), e EUA, Canadá, Brasil, China e Austrália em 2 cada (Oeste e Leste, Norte e Sul). Há mais países para tomar, e cada parte começa com menos aviões que o país inteiro. O Simples, o Realista, a campanha e o desafio do dia continuam com o mapa de sempre.
- **Partes geladas, de deserto ou de montanha são Remotas** (produzem menos e são duras de tomar): Canadá Norte, Sibéria, Extremo Oriente, China Oeste e Austrália Ocidental. EUA Oeste e Brasil Norte são Comuns; a parte principal fica com o tipo do país.
- **Recordes comparáveis:** no Economia, cada um dos 44 países vale o que os 37 valiam juntos. O jogo salvo antes desta versão continua no mapa antigo.

## v0.26.0 — 2026-12-16
- **Mercado mais honesto:** ao montar a sua proposta, a caixa só fica verde se alguma IA aceita agora e você não sai perdendo. Quando ninguém aceita o preço, a tela diz quanto pede a IA mais barata ("a IA mais barata pede $166") ou até quanto paga a que paga mais.
- **Sua proposta de aviões sai sozinha no ataque:** se um ataque contra você começa, a sua proposta que dava aviões sai do Mercado, com aviso: a defesa vem primeiro. A que você publicar já sob ataque fica.

## v0.25.0 — 2026-12-16
- **Mercado corrigido:** ao montar a sua proposta, o preço se põe sozinho e acompanha o que você dá: 20 aviões pedem $40, 40 aviões pedem $80 (o preço justo, $2 por avião; se algum aliado paga mais, já vem o preço dele). O + do pedido para no máximo que uma IA pagaria: 10 aviões vão no máximo a $28, então "10 aviões por $100" não dá mais. O selo diz com palavras: "lucro $34", "prejuízo $10" ou "justo", e a linha mostra o preço justo. Proposta de IA que fica ruim para você (por exemplo, quando você passa a estar sob ataque e cada avião seu vale $3) sai da mesa. O − e o + ficam na mesma linha dos ícones.
- **Evoluções 20% mais caras:** Fábrica $144, $288 e $576; Infraestrutura $96, $192 e $384; Educação $120, $240 e $480.
- **2º empréstimo:** com o 1º aberto, o banco oferece mais (até 30 s da sua renda) a 40%, com prazo de 2 min. É caro de propósito: nenhuma evolução devolve 40% do preço em 2 min, então ele serve para a pressa, não para enriquecer. Com os dois abertos, cada um tem a sua linha com Pagar e Renovar, e o topo mostra o total.

## v0.24.0 — 2026-12-15
- **Janelas do jogo no estilo novo (as que você escolheu):** o topo do jogo ficou escuro. A velocidade do jogo e a dos aviões novos viraram um botão só, que abre o painel Ritmo com as duas em pílulas (V-A). O Banco tem o cartão dourado, a linha do prazo e corações para as chances (B-B). Os Jogadores viraram placar: você na lista, barra de territórios, aliança marcada na borda e botões redondos de aliar (ou reforços) e guerra (J-B).
- **Coração no canto de baixo à direita:** mostra há quanto tempo você está jogando desde que abriu o jogo (pausas contam; abrir de novo zera). Tocando nele, você escolhe quanto quer jogar (5 a 60 min) e vê a hora de Brasília em que acaba. No último minuto aparece "Falta 1 minuto" com a contagem grande; no fim, só o aviso "Terminou seu tempo. Bom descanso!" (o jogo não para).

## v0.23.0 — 2026-12-15
- **Menu novo (o layout B que você escolheu):** no início, uma lista à esquerda, como menu de videogame, e o título grande sobre o mapa. Cada item já diz o que importa: o Retomar com os minutos e quanto do mundo é seu, quantos jogos salvos há, as estrelas da campanha (9/21), as regras do desafio de hoje e o seu melhor recorde. O som virou um botão redondo no canto.
- **NOVO JOGO em 4 passos com figuras:** (1) o modo em três cartazes, (2) quantos jogadores e o nível, com quando os rivais começam, (3) a sua cor e os aviões bônus, (4) neblina, duração e velocidade, e JOGAR. A coluna da esquerda mostra o que você já escolheu; tocar num passo volta até ele. O voltar do celular volta um passo em vez de fechar o jogo. O que não vale no modo escolhido fica apagado, com o motivo: a neblina no Simples, 10 min e Relâmpago no Economia.
- **Janelas do menu no mesmo estilo:** Campanha, Recordes, Jogos salvos e as perguntas agora são azul-escuras, com o ícone colorido no título.

## v0.22.0 — 2026-12-15
- **Salvar o jogo:** no mapa, ao lado do ? (canto de baixo, à esquerda), o botão de disquete guarda o jogo daquele momento. Cada toque é uma cópia nova; cabem 20, e passou disso o mais antigo sai. O desafio do dia não se salva (vale uma tentativa).
- **JOGOS SALVOS no menu:** abaixo de Campanha, Desafio do dia e Recordes, com o número de jogos guardados. A lista mostra o tipo de jogo, quando foi salvo, os minutos jogados e quanto do mundo era seu. Tocar abre o jogo pausado; a lixeira apaga (pede um 2º toque). O RETOMAR continua igual, com o jogo em andamento.

## v0.21.4 — 2026-12-15
- **Mercado novo, com menos texto e mais figura** (o layout que você escolheu): as propostas ficam em linhas à esquerda, com o símbolo de quem propõe (visto azul = aliado), o que dá ⇄ o que quer em ícones, um selo com quanto você ganha ("+$30"), um anel com o tempo que falta e o botão Aceitar (ou o cadeado "Aliança", se só aliado pode aceitar). À direita você monta a sua: Dou e Quero tocando nos ícones, o selo do seu ganho com uma linha curta ("vira o 2º nível de Fábrica em Brasil") e cada IA pelo símbolo, acesa se aceita agora ou apagada com o quanto pediria. As regras foram para o botão ?.
- **Aviões vendidos não esvaziam país:** saem dos seus 2 países com mais aviões, metade de cada, e nunca mais que a metade dos aviões de um país. A proposta mostra de onde saem ("Brasil 20 · Argentina 10"). Vale também para as IAs, e a IA atacada pede no máximo o que você pode dar.

## v0.21.3 — 2026-12-15
- **As IAs começam a jogar mais cedo nos níveis mais altos:** fácil aos 30 s de jogo (como antes), normal aos 25 s e difícil aos 20 s (no relógio a 0,5×: 1:00, 0:50 e 0:40). Antes eram 30 s em todos, e dava tempo de você pegar vários países sem resposta. Vale para todos os modos, a campanha e o desafio do dia.

## v0.21.2 — 2026-12-15
- **Mercado que faz sentido para os dois lados:** cada coisa vale o que custaria repor para quem troca. Avião vale $2, ou $3 para quem está sob ataque. Um nível vale, para quem recebe, o preço do próximo nível no país onde ele cai (por isso quem já tem Fábrica paga mais pela sua). As IAs só põem na mesa propostas em que elas lucram **e você ganha**, com o preço no meio do caminho; acabou a IA oferecendo $69 por uma Infraestrutura que custa $80. Cada proposta na mesa diz "para você: +$X".
- **Montando a sua proposta:** a linha "Para você" diz quanto você dá e recebe (ex.: "vira o 2º nível de Fábrica, em Brasil") e se ganha ou perde; se ninguém aceita, diz com quanto a IA mais perto aceitaria ("Com $138, Vermelhos aceitaria").
- **Primeiras negociações:** saem quando uma IA é atacada pela 1ª vez, em geral perto de 40 s de jogo (1:18 no relógio a 0,5×; a mais tarde que vimos, 1:38): é a única troca boa para os dois no começo, a IA atacada comprando aviões (só aliado aceita).
- **Evoluções:** o nível que o país já tem aparece num círculo ao lado do nome, o preço diz de qual nível é ("$240 pelo 2º nível"), o cartão fica apagado sem dinheiro e, ao tocar, confirma por 2 s ("Confirmado: 2º nível") ou diz quanto falta.
- **Jogadores:** quem perdeu todos os países aparece apagado ("sem território: só aviões no ar"); os eliminados aparecem apagados no fim da lista. Quem fica sem país sai do Mercado.
- **Último país 3× mais forte** (era 2×), em todos os modos: uma capital com 50 aviões precisa de 150 para cair, e o mapa mostra 150 para você quando é a capital de outro. Quem tem a capital continua com os 50 para jogar.

## v0.21.1 — 2026-12-15
- **Topo do Economia:** num celular comum deitado, o dinheiro e o Mercado sobem para a linha do topo, ao lado da seta de voltar (num celular pequeno continuam embaixo dela). O dinheiro aparece sem o ícone de banco; tocar nele continua abrindo o banco.
- **Botão ?** (como jogar) no canto de baixo à esquerda, longe dos botões do jogo.
- **Mercado mais claro:** o número com + e − diz "70 aviões" (é a quantidade; cada avião vale ~$2), o + para no que você tem, e uma linha verde ou laranja diz antes de pôr na mesa se alguém aceitaria agora ou, se não, quanto a IA mais barata pede. O topo da janela mostra quantos aviões livres você tem.
- **De onde saem os seus aviões numa troca:** dos seus países mais perto de quem aceitar, nunca de país sob ataque, e só quando a troca acontece.
- **Mercado abre mais cedo:** as IAs põem as primeiras propostas aos ~35 s de jogo (1:10 a 1:16 no relógio a 0,5×; antes, 2 a 4 min). Algumas só um aliado pode aceitar.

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
