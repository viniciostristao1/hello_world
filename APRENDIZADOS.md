# APRENDIZADOS.md — diário técnico (Hello World)

Topo = mais recente. O agente lê só as ~5 do topo; a regra curta de um erro que custou caro vai para o `AGENTS.md` §2. Passou de 15 entradas: as velhas vão para `docs/aprendizados/`.

## 2027-01-01 — v0.39.0 (o Mercado ao vivo)
- **Causa:** o dono pediu o Mercado "impecável", fiel à realidade, e telas que mostrem "a dinâmica de mercado". Medido antes de mexer: os preços já andavam muito (6% em 10 s, 10 fatos por minuto), mas a janela pausava o jogo. Quem abria o Mercado via uma fotografia, sem o porquê de nada.
- **Mudou (regras, `bolsa.dart`):** ameaça antes da queda (`medo`, `_ameacas`), uso de petróleo e minérios (`Ritmo voos`, `usoDe`), `porQueDoPreco`, `variacaoDe`, dividendos a cada 60 s (`aPagar`), negócios das empresas em `Negocio`, `TrocaFechada`. **Telas:** `pregao.dart` novo (letreiro, gráfico com fatos, `Pisca`, `Movimento`, `DinheiroVivo`); `_MercadoDialog` com relógio próprio; `_Vaga` nas Trocas; etiqueta do preço no mapa.
- **Lição:** antes de mudar a regra, medir se ela é o problema. Aqui era a tela: as regras novas não deixaram o preço mais nervoso, e foi a janela andando que mudou tudo.
- **Lição:** com o jogo andando por baixo, o botão promete uma coisa e o toque acontece um instante depois. A mensagem conta o que saiu de verdade (`_negociar`), e a linha que troca de dono trava o Aceitar por 0,6 s.
- **Lição:** lista que se reordena sozinha embaixo do dedo faz aceitar a proposta errada. Cada proposta tem lugar fixo, e quem sai deixa o lugar apagado.
- **Lição:** o `pump` de 100 ms do teste anda só 50 ms de jogo (o quadro tem teto): com o jogo andando, usar passos de 50.
- **Conferido** por 402 testes, simulação e prévia em PNG (834×375 e 640×360), não em aparelho.

## 2027-01-01 — v0.38.2 (campanha com 4 jogadores, 2ª e 3ª missões destravadas)
- **Causa:** o dono quis a 1ª missão com 4 jogadores (o mínimo dele desde a v0.38.0). Simulando antes de mudar, o 3º rival derrubava as vitórias de 92% para 12%. E a 2ª e a 3ª, com 4 países para 4 jogadores, davam 0% sem aliança desde a v0.29.0: todos começam no último país, com 50 de guarda mais 25 aviões, e nenhum ataque de um país só (teto 99) passa dessa conta.
- **Mudou:** `Missao.bonus` (50, 50 e 70 nas três primeiras) e `Missao.avioesDosRivais` (0 nelas: só a guarda, que segue igual em todos os modos, decisão do dono de 18/12); 2ª e 3ª de 6 para 8 min (as 3 estrelas pediam 120 s, e a vitória mais rápida simulada leva uns 140); dica "Ataque logo". Robô comum, sem aliança, 300 partidas de cada: 98%, 87% e 72%.
- **Lição:** regra nova "em todos os modos" tem de ser simulada também na campanha. Os testes dela conferiam as regras, não se dá para vencer. Agora o `campanha_test` joga 40 partidas de cada uma das três primeiras (`test/sim/robo_campanha.dart`) e cobra um mínimo de vitórias.
- **Lição:** só dar mais aviões ao jogador não destrava (com +50, 0%): o rival cresce enquanto os aviões voam. O que resolve é a janela do começo, com ele ainda sem aviões.
- **Conferido** por 384 testes, simulação e prévia em PNG (834×375), não em aparelho.

## 2027-01-01 — v0.38.1 (a trilha anda, abas da mesma altura)
- **Causa:** o dono mandou duas telas: o "Confirmado" verde cobria a linha inteira da evolução, quando os ✓ da trilha já contavam tudo; e a aba Alianças vazia encolhia a janela (de 365 para 128 de altura).
- **Mudou:** `_Trilha` (um `TweenAnimationBuilder` sem começo: abre já no nível e só anda na compra; a chave leva o país, para as setas não a fazerem andar) no lugar da faixa; `_negada` acende só o botão. No painel, o placar continua montado e invisível na aba Alianças (`Visibility` com `maintainSize`) e dá a altura; a lista vai por cima, em `Positioned.fill`.
- **Lição:** faixa que confirma o que a tela já mostra atrapalha. Antes de cobrir algo com um aviso, ver se o próprio estado (nível, botão, número) já conta.
- **Lição:** tirar uma camada mostra o que estava embaixo: sem o verde, o brilho cinza padrão do toque cobria a trilha andando. Só apareceu olhando os quadros da animação um a um (fotos a cada 160 ms).
- **Lição:** o tamanho da tela do dono estava errado: é 834×375 (densidade 3,25), não 857×385. Mede-se numa foto dele por uma janela de largura conhecida (a Evoluir tem 760). As linhas baixas da Evoluir valem agora até 400 de altura: entre 380 e 399, o rodapé saía cortado.
- **Lição:** `dart format` no `economia_tela_test.dart` refaz o arquivo inteiro, como no `partida_test.dart`, e no `jogo_screen.dart` mexe na aba Trocas: conferir o diff depois.
- **Conferido** por 381 testes e prévia em PNG (834×375 e 640×360), não em aparelho.

## 2026-12-31 — v0.38.0 (ninguém concentra, descobertas, 3 aviões lado a lado, 4 a 18 jogadores)
- **Causa:** o dono comprou 10 de minérios, viu "10/50" (a capacidade do armazém dele) e leu "já fico com 1/5 dos minérios?". Pediu mais oferta ou mais dificuldade, com descobertas, e que investir seja só "levemente recompensador". Pediu também 3 aviões lado a lado, o símbolo do produto no lugar da bola branca do mapa, botões da mesma altura e de 4 a 18 jogadores.
- **Mudou:** `bolsa.dart`: uma conta só de preço, (normal ÷ à venda)^6, com mil à venda; `mundoNormal`, `busca`, `jazidas`, `_ondeDescobrir` e `_descobrir`; `maximoPorPais`, `maiorDono`; IAs olham o preço da ação, não o lucro. Jogo salvo da v0.37.0 abre com o mesmo preço. `mapa_painter.dart`: símbolo do produto no centro e emblema ao lado do número; `colunaDoAviao` fixa em 3. `PilulaBarra` em todas as pílulas das barras. 18 identidades em `cores.dart`. Regras: plano, 16.1; medidas: capítulo 19.
- **Lição (a que mais custou):** a tela mentia sem ter erro nenhum: "10/50" é verdade do armazém, mas ao lado de "à venda no mundo" vira parte do mundo. Fração na tela pede que se saiba do que ela é parte; na dúvida, só o número.
- **Lição:** a queixa vinha de um número mal lido, e a causa existia mesmo assim: medido, um país chegava a ter 76% de um recurso. Conferir antes de responder "você leu errado".
- **Lição:** a 1ª regra das descobertas ("o mais longe da guerra") premiava quem estava ganhando, que é quem tem fronteira calma. Regra que distribui precisa olhar quem já tem.
- **Lição:** `FittedBox` em volta de uma fila de botões encolhe a altura deles junto com a largura; pôr o encolhimento dentro de cada um.
- **Lição:** o `flutter test` ficou lento demais para simular (a VPS dividida com outra sessão). As regras não usam o Flutter: copiadas com um `dart:ui` de mentira e compiladas, cada partida leva 0,15 s de CPU (`scripts/sim_rapida/roda.sh`).
- **Conferido** por 379 testes, simulação (240 partidas por jeito com 4 e com 6 jogadores, 100 com 18) e prévia em PNG (857×385 com a câmera e 640×360), não em aparelho.

## 2026-12-31 — v0.37.0 (quantidade à venda, ações de empresas, uma linha por coisa)
- **Causa:** o dono quer o Mercado "o mais realista" possível: enchia o armazém depressa demais, não via os rivais negociando, achou irreais os títulos de países com limite de 5 e o texto demais ("muitas coisas que ocupam duas linhas poderiam ocupar apenas uma").
- **Mudou:** `bolsa.dart`: `folga` (quanto há à venda contra o normal) no lugar do empurrão de 0,5%, `Negocio` (últimos negócios de todos), `Empresa` com `lucroDa`, `precoDaAcao` e `dividendoDa`, `Ritmo` (guerra e obras), IAs comprando o que falta e investindo; títulos fora, com o dinheiro devolvido ao abrir um jogo salvo. `bolsa_tela.dart` e a aba Trocas refeitas em linhas únicas; `_seloGanho` com polegar e porcentagem; guia e ? mais curtos. Regras: plano, capítulo 16.1; medidas: capítulo 18.
- **Lição (a que mais custou):** responder "os rivais também negociam?" pediu medir. Eles faziam 6 negócios por minuto, e nem o jogador nem eu sabíamos: o que não aparece na tela não existe para quem joga.
- **Lição:** preço que depende só de quanto há à venda (e não do caminho) fecha sozinho a porta de comprar e revender: perde as duas taxas, em qualquer quantidade. Some a conta de "a taxa tem de passar do empurrão".
- **Lição:** média que segue dinheiro sobe a partida toda, porque todos enriquecem; dividir pela renda do mundo (`_obra`).
- **Lição:** antes de encurtar um texto, ler por que ele é comprido: o selo dizia "$60 melhor que o mercado" porque o dono tinha lido "+$60" como o que ia receber. Virou polegar e porcentagem, não dinheiro.
- **Lição:** `Material` novo no meio da tela troca a cor do texto de dentro (escuro sobre escuro na prévia): passar `textStyle`.
- **Conferido** por 374 testes, simulação (180 partidas por jeito) e prévia em PNG (857×385 com a câmera e 640×360), não em aparelho.

## 2026-12-31 — v0.36.0 (preços na linha do alto, mensagens numa linha embaixo, 4 aviões lado a lado)
- **Causa:** jogando a v0.35.0, o dono mandou 4 telas e um vídeo: a faixa de preços ficava numa linha abaixo do Mercado com espaço sobrando à esquerda do voltar, as mensagens grandes cobriam o mapa, e 5 aviões lado a lado ainda era muito. Perguntou também para que servem os títulos e o petróleo: a tela não dizia.
- **Mudou:** `recados.dart` (`Recado`, `Vez`, `FilaDeRecados`, `LinhaDeRecados` com letreiro) no lugar de cinco avisos soltos (`_PedidoEAvisos`, `_MissaoAvisos`, `_FaixaBolsa` e duas `_Faixa`); `_BotaoMercado` com preços e armazém; `margemDaCamera`; `Camera.ajustar` com a faixa livre; `CantoSessao.aoLado`; `noticiaNaLinha`; painel de começar na altura das mensagens; `kPassoAviao` 0,15, `kPassoAviaoMin` 0,125, `colunasDaFileira` até 4.
- **Lição (a que mais custou):** juntar todos os avisos num lugar só não basta, é preciso medir a fila: com todos os fatos a linha ficava ocupada 73% do tempo e, a 2×, 1 em 4 avisos de dívida se perdia. Com filtro e ordem de importância, 53%, e os urgentes aparecem todos.
- **Lição:** instrução que aparece a cada toque esconde o resto de quem joga depressa: passa na frente só nas primeiras 6 marcas da partida e quando muda algo que o mapa não mostra (50%).
- **Lição:** a margem do `SafeArea` vale para a lateral inteira, mas o furo da câmera ocupa só um pedaço: `MediaQueryData.displayFeatures` diz onde ele está, e o canto fica livre. Medir no vídeo do dono: a tela dele tem 857×385, com 42 de margem à esquerda; as prévias em 905×405 não mostravam o problema.
- **Lição:** mover o mapa para baixo pôs a Argentina atrás do painel de começar; foi um teste antigo de toque que avisou.
- **Conferido** por teste (367), simulação do Mercado com a fila nova (100 partidas por jeito: investidor completo +11, casual +6, só aviões −9 contra quem só evolui, dentro da meta) e prévia em PNG (857×385 com a câmera e 640×360), não em aparelho.

## 2026-12-31 — v0.35.0 (o Mercado passa a valer a pena; 5 aviões lado a lado)
- **Causa:** o dono pediu simulações e uma análise honesta do Mercado ("o diferencial do jogo, mas não o determinante"), depois a revisão de "bolsas, investimentos, trocas, preços", e no máximo 5 aviões lado a lado por fila. Na v0.34.0, quem usava tudo não tinha vantagem que se medisse.
- **Mudou:** encomendas das IAs, nove grandes produtores, uso por tamanho do império com 90 s de espera, alimentos dando dinheiro, minérios a 3, acordo pago que só acaba com ataque que decola (`_ataqueContra`), IA apertada vendendo nível até 20% mais barato, `fecharAgora`, vários lotes por toque, Trocas no estilo escuro abrindo no melhor negócio, valor do armazém na faixa, setas e minérios no painel de evoluir; `colunasDaFileira` até 5, `kPassoAviaoMin` 0,10 e `kFilaMax` 12. Regras: plano, capítulo 16; medidas: capítulo 17.
- **Lição (a que mais custou):** medir o conjunto esconde a parte ruim. O investidor completo ganhava +9 pontos e eu ia publicar; sem os acordos, ele ganhava zero, porque usar minérios em evolução barata perdia dinheiro. Medir cada parte sozinha **e** o conjunto sem a parte mais forte.
- **Lição:** recurso que vira avião decide a partida (+15% de produção = +41 pontos); dinheiro, não (+25% de renda = +6). Efeito novo começa pelo dinheiro.
- **Lição:** o próprio robô engana: dar um acordo a ele muda quem ele ataca, e ~7 dos 9 pontos vinham disso. Comparar com o mesmo robô sem o benefício do jogo (`evitaParceiro` 0).
- **Lição:** alvo que muda de dono com aviões no ar parece ataque; o fato que conta é a decolagem.
- **Lição (VPS):** o vigia que procura "flutter" no texto dos processos se acha a si mesmo e espera para sempre; olhar o programa (`/proc/*/exe`).
- **Conferido** por teste, simulação (320 partidas por jeito) e prévia em PNG (905×405 e 640×360), não em aparelho.

## 2026-12-31 — v0.34.0 (Bolsa: a guerra mexe nos preços)
- **Causa:** o dono quer que se procure o Economia e o Mercado ("um mercado que reflita a realidade dos fatos"). O Mercado estava quase parado (IA normal ≤ 1 troca a cada 3 min) e o preço ignorava a guerra. Aprovou o plano de 3 etapas com "Pode executar tudo".
- **Mudou:** `game/bolsa.dart` (`Recurso`, `NumerosBolsa`, `EstadoBolsa`, `RegrasBolsa`) e `features/jogo/bolsa_tela.dart`. Preço = base × (procura ÷ oferta)²: a oferta sai do povo, das evoluções e dos ataques nos países produtores; a procura, do mundo inteiro; sem sorteio. O diálogo antigo virou a aba Trocas (`_Trocas`).
- **Medido (6 jogadores, normal, só IAs, mapa de 44, 16 sementes):** com e sem a Bolsa a partida mal muda (acabam até 30 min: 7 de 16 nos dois). Comprar às cegas e vender 60 s depois dá prejuízo em 66% das vezes (média −4%); só na baixa, em 45% (média +4%).
- **Lição:** a 1ª versão dava ~200 notícias por partida e batia no teto de preço; com o expoente 2 e uma notícia por recurso a cada 25 s ficaram ~50. Contar os avisos na simulação antes de olhar a tela.
- **Lição:** só com a oferta o preço quase nunca caía abaixo do normal, e comprar era lucro quase certo (o dono pediu risco). A procura do mundo no numerador faz cada conquista subir um recurso e baixar os outros. Medir o prejuízo de quem compra sem pensar, não só o lucro de quem joga bem.
- **Lição:** a taxa (3% em cada ponta) tem de ser maior que o empurrão de um lote (0,5%), senão comprar e vender em seguida vira bomba de dinheiro.
- **Conferido** por teste e prévia em PNG (905×405 e 640×360), não em aparelho.

## 2026-12-31 — v0.33.0 (cada avião vale 1 e pousa sozinho)
- **Causa:** o dono mandou um vídeo da v0.29.0 (18 aviões entrando no México com o número parado em 16, que no fim pula para 6) e pediu a solução de um jogo profissional. A v0.30.0 já descia aos poucos, mas em lotes: só 18 aviões desenhados para até 150 de verdade, tudo espremido em ~1,6 s.
- **Mudou:** `Esquadrao` tem `total` (fixo) e `fora` (quantos da frente já pousaram ou caíram); `quantidade` virou conta. `passo` = 8 s ÷ total, entre 0,05 e 0,12 s; `duracao` = chegada do primeiro, `fim` = chegada do último, `restante` = até o próximo pouso (alerta e defesa da IA). `_cruzamentos` anula par a par, e quem não decolou é pego na origem (vale a regra "só o saldo ataca"). Compra do Mercado também pousa um a um; se o destino cai, `_desviaEntrega` leva o que ainda voa. Jogo salvo: `total` no fim da lista do esquadrão (salvo antigo abre). Desenho: um avião por unidade, um `Path` por grupo, colunas e tamanho pelo zoom (`colunasDaFileira`). `Efeitos.passo` segue a pelo menos 30 por segundo, senão o número atrasava em relação aos pousos.
- **Lição:** desenho com teto (18) e regra com o total nunca batem; a posição do avião tem de sair da mesma conta (`progressoDe`) que o pouso.
- **Lição:** teste que "avança até chegar" usa `fim`, não `duracao`; num passo único e grande o país produz tudo antes do primeiro pouso (desligar `producaoVivo` e `iaAtiva`).
- **Medido (só IAs, Simples, 6 IAs, 12 sementes, sem diplomacia, antes = v0.32.0):** mediana da partida no normal de ~17 para ~18 min e no difícil de ~9 para ~11 min; neutros aos 5 min de ~7 para ~10 (normal). O ataque termina mais tarde, então a expansão é um pouco mais lenta. Amostra pequena.
- **Conferido** por teste e prévia em PNG (904×407, 35 e 99 aviões), não em aparelho.

## 2026-12-19 — v0.32.0 (tela Evoluir em trilha de níveis)
- **Causa:** o dono achou a janela de evoluções sem graça e escolheu o layout B (trilha) entre 3 mockups em imagem (A cartões, B trilha, C painel do país).
- **Mudou:** `_EvolucoesDialog` agora usa `JanelaJogo` (escura) com `_linha`, `_trilha` e `_botaoEvoluir`; o ganho de cada nível vem dos parâmetros (`producaoPorFabrica`, `velocidadePorInfra`, `rendaPorEducacao`, acumulado por nível). Chaves de teste mantidas (`evolucao_*`, `nivel_*`, `preco_*`, `confirmado_*`, `evolucao_topo`, `evolucao_msg`); nova `evolucao_povo`.
- **Lição:** no mockup eu pus ganhos de exemplo errados (+8/+16/+25%); no jogo cada nível soma o mesmo (+25% na Fábrica e na Infra, +35% de dinheiro na Educação). Conferir o número no código antes de desenhar.
- **Conferido por teste** (incluindo tela de 640×340), sem prévia em PNG nem aparelho.

## 2026-12-19 — v0.31.0 (aviso de fim do tempo no meio, com +1 min)
- **Causa:** o dono pediu o "Terminou seu tempo" no meio da tela com um botão "+1min", que some na segunda vez.
- **Mudou:** `TempoSessao.prorrogar()` e `podeProrrogar` (uma vez por tempo programado; `programar` libera de novo); o aviso saiu do `CantoSessao` e virou `AvisoTempoTerminou` (centro da tela, `Positioned.fill` no Stack do `jogo_screen`, chave `mais_1_min`); `_cartaoAviso` virou função do arquivo.
- **Lição:** o canto (`CantoSessao`) tem o próprio relógio de 1 s; depois do toque no +1 min o "Falta 1 minuto" aparece até 1 s depois (no teste, `pump` de 1 s).

## 2026-12-19 — v0.30.0 (chegada ao vivo dos aviões, aba Alianças)
- **Causa:** o dono viu vários aviões "entrarem" no país com o número parado e, no fim, a subtração de uma vez (o esquadrão resolvia a batalha inteira num instante, em `_chegada`). Pediu a descida 1 a 1, ao vivo, e uma aba Alianças com a soma de cada aliança no painel Jogadores (sem a legenda).
- **Mudou:** `Esquadrao` ganhou a "janela" de chegada em fila (`janela`, `pousoPendente`, `pousados`, `pousando`, `visiveis`, `chegadaDaLinha`): de `duracao - janela` até `duracao` os aviões pousam em proporção ao tempo (janela = 0,3 s + 0,07 s por avião visível, até 18, no máximo 40% do voo); `avancar` chama `_chegada(s, n)` com o lote que pousou no quadro (a conta é a mesma, por lote: quem passa da defesa conquista e o resto vira guarnição; lotes seguintes somam). Esquadrão pousando não cruza com outro (`_cruzamentos`). Compra do Mercado (`entrega`) continua chegando de uma vez. `mapa_painter._avioes`: cada fila de 3 aviões sai um pouco depois da anterior e chega no instante da sua vez (sem pixels), some ao chegar. Painel: abas `aba_jogadores`/`aba_aliancas`, `_aliancas()` e `_linhaAlianca` (só alianças com 2+ vivos; com neblina o total de rival aparece como `?`).
- **Lição:** o país continua produzindo durante a janela, então o resultado final difere do da chegada instantânea por ~1 s de produção (testes com tolerância: `o que sobra do ataque` 1,6, reforço de aliado 1). Teste que "avança até o instante da chegada" precisa passar da janela (em passos curtos até o país cair).
- **Conferido por teste** (`test/chegada_alianca_test.dart`), não em aparelho nem em prévia PNG.

## 2026-12-18 — v0.29.0 (guarda do último país, IAs pelos neutros, fronteiras reais)
- **Causa:** o dono viu países sem dono a partida inteira e pediu (18/12/2026): IAs com menos de 3 países só em neutros (defesa e retaliação por cima), reserva em casa, "regra do 1 território" com 50 aviões que só defendem no lugar da capital ×3 (para todos, todos os modos), IAs começando aos 20/15/8 s e as divisas do Economia com cara de fronteira (a da Rússia tinha dois cortes).
- **Mudou:** `kGuardaMax`/`kGuardaPorSeg`, `guarda` por facção (refaz em `avancar`, cai primeiro em `_chegada`, zera na conquista, no jogo salvo), `guardaEm`, `guardaMaxima` (`capitalNoComeco` a multiplica), `forcaDefesa`; `defesaDe` sem a capital; `alvoDaIA` com `kExpansaoIA`, `_agrideDe` e `emGuerra`; `planoDaIA` e `enviar(reserva:)` com `kReservaIA` (`_paraAtacar`); `_defender` soma a guarda; `graca` 20/15/8; painel: `numero(guarda:)` e `_escudo`; guia do Economia. Gerador: `--estados` (admin-1), `fronteira`, `turva`, `regiao`, `recorta`, novo `dividir`.
- **Lição:** a causa dos neutros parados era a regra do "manda tudo": a IA que ataca esvazia a origem, então o país de outra IA (2 ou 3 aviões) era sempre mais barato que um neutro de 20; a guarda e a reserva tiram essa isca.
- **Lição:** `dart format` no `partida_test.dart` inteiro de novo (480 linhas de ruído); voltei com `git checkout` e reapliquei só os trechos. Formatar só arquivos pequenos ou o trecho novo à parte.
- **Medido (plano do Economia, seção 15.11; grupo `G1`, só IAs, 24 sementes, antes = cópia da v0.28.0):** neutros aos 10 min de 11–23 para 0–8; IAs vivas aos 5 min com 15 jogadores de 6–11 para 13–14; duração muda pouco (−5 a +3 min), encurta onde se arrastava (Simples 15 jog. difícil 25,6 → 14,9 min). A bateria passou de 1:45 para 8:50 na VPS (mais IAs vivas por mais tempo = mais jogadas por passo).

## 2026-12-16 — v0.28.0 (Mercado vivo, M1 a M4)
- **Causa:** pedido do dono ("o mais real possível", várias propostas, preço que anda, IAs entre si); plano no `docs/ECONOMIA_PLANO.md` §15, "concordo com tudo" do dono.
- **Mudou:** `EstadoEconomia.indice` (avião, Fábrica, Infra; base 1 / 0,85 / 0,85) que anda a cada troca (`_moverIndice`, 4% × min(1, V ÷ 100)) e volta com meia-vida de 120 s; nível pelo destino × índice (`precoNivelPara`); a IA decide pelo valor dela (`valorRecebido`, `valorDado(para:)`), propõe sem escolher para quem (até 2 por IA, mesa 3, `_alguemPode`) e aceita as das outras; reserva (`dinheiroLivre`, `avioesPrometidos`, também em `evoluir`); `ajustarProposta`; retirada da sua por mercado 30% contra e por dívida; espera de 60 s para revender nível (`nivelEm`, `esperaRevenda`); jogo salvo com `idx`, `nivEm`, `aMercado` e `ganho0`.
- **Lição:** arredondar a favor do outro lado (quem paga, para cima; quem recebe, para baixo) evita o "sugerido $253 contra a IA pedindo $254"; sem isso a caixa nunca fica verde no preço de mercado. Selo com menos de $1 = "preço de mercado".
- **Lição:** a proposta da IA só aparece se alguém pode fechá-la, e o jogador neutro conta como aliado possível (`_podeComAlianca`); sem isso, numa partida sem alianças, nenhuma proposta de aviões aparecia.
- **Medido (plano §15.10):** M-a passou (índices perto da base, no máximo 0,33 troca entre IAs por minuto); 15 jogadores no difícil alonga ~3 min (48 sementes). Construir para vender ainda dá lucro (vem do preço pelo destino); a espera de 60 s o põe igual ou abaixo da v0.27.0. Travar mais é decisão do dono.

## 2026-12-16 — v0.27.0 (países divididos no Economia)
- **Causa:** pedido do dono (Rússia em 3; EUA, Brasil, Austrália, Canadá e China em 2), "os países você pode dividir apenas no modo economia", e "concordo com tudo" no `docs/DIVISAO_PAISES_PLANO.md`.
- **Mudou:** `gerar_mapa.py --dividir` (`DIVISOES`, `corta`, `densifica`, `dividir`, `costura` separada do `unir`, chave `ar`); `app/assets/mundo_economia.json`; `kMapaEconomia`, `Mundo.areaRef` e `Mundo.carregar(arquivo)`; `mapaDoJogo` e os dois mapas no menu; tipos das partes em `kRemotos`; `kJogaveisReferencia` na pontuação; `capitalNoComeco` (desligado); textos do guia e do menu.
- **Lição:** cortar em lon/lat antes de projetar e de juntar os países pequenos deixa o contorno de fora intacto. O `mundo.json` regerado com o mesmo geojson saiu idêntico byte a byte, e é essa a prova de que o script não mudou o mapa de hoje.
- **Lição:** Sutherland-Hodgman em anel côncavo deixa "pontes" de ida e volta sobre a reta. Quebrar as arestas da reta em todos os cruzamentos e costurar com o cancelamento de arestas opostas do `unir` resolve sem biblioteca.
- **Lição:** a régua dos aviões neutros (`areaMax`) muda com o mapa. Dividir sem fixá-la dava a todos os neutros do mundo +47% de aviões, e as partidas ficavam mais curtas, não mais longas.
