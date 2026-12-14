# ATUALIZACOES.md — o que mudou para o jogador

Topo = mais recente. Uma linha por versão visível. Passou de 15 entradas: as velhas vão para `docs/atualizacoes/`.

## v0.14.0 — 2026-12-14
- **Melhorias (modo Realista):** toque num país seu e depois no botão ⬆ amarelo do topo. Quatro melhorias, uma de cada por país: **Fortaleza** (defende ×1,5), **Porto** (produz ×1,5), **Aeroporto** (aviões voam ×1,5 mais rápido) e **Depósito** (limite de 99 para 150 aviões). Fortaleza, Porto e Aeroporto custam 30, 60 e 100 aviões, na ordem em que você comprar no mesmo país; o Depósito custa 150. Se o país não tem aviões para o custo, o resto sai dos seus outros países. Perder o país perde as melhorias. As IAs também compram.
- **Fim do jogo:** acaba com vitória quando só você e seus aliados restam vivos, mesmo com países neutros livres.
- **Sinal de aliado** no mapa (bolinha azul com visto) nos países de aliados. Os selos P e R dos tipos saíram; a legenda dos tipos, no painel Jogadores, lista os países de cada tipo.

## v0.13.0 — 2026-12-14
- **Modo Realista simplificado:** só **3 tipos de território**, por lista fixa de países: **Potência** (P: produz ×1,3; EUA, China, Alemanha, França, Índia, Canadá, Austrália), **Comum** (o resto, igual ao Simples) e **Remoto** (R: produz ×0,6 e é mais difícil de conquistar; Groenlândia, Mongólia, Bolívia, Afeganistão, Chade, Níger, Mali, Mauritânia, Líbia, Cazaquistão).
- **O número no mapa é o que basta superar:** num país neutro ou inimigo, o número já inclui a defesa. No seu e nos de aliados aparece a tropa real. Mandar aviões a um aliado reforça como no Simples.
- **Sem tratado de paz e sem punição de traição:** só aliado, neutro e inimigo. Sair de uma aliança ou declarar guerra a um aliado não trava novas alianças.

## v0.12.0 — 2026-12-14
- **Modo Realista** (escolhido antes de começar, ao lado do modo **Simples**, que continua como era): territórios com **tipos** (Metrópole produz ×1,8, Industrial ×1,4, Fortaleza produz menos mas defende ×1,5, Deserto produz ×0,4; o resto é Planície), com selo no mapa e legenda no painel Jogadores; **tratados de paz** de 3 minutos (botão **Paz**; atacar o parceiro rompe o tratado); **traição** (declarar guerra a um aliado, ou a IA trair, raramente; o traidor fica 4 minutos sem conseguir aliança nem tratado).
- **Pontuação e recordes:** toda partida dá pontos (mundo dominado, vitória, rapidez, nível, rivais, modo); os 10 melhores ficam na tabela **RECORDES** do menu (só neste aparelho).
- **Partidas rápidas:** duração no passo 4 do NOVO JOGO (sem limite, 10 min ou **Relâmpago** de 5 min; no fim vence quem tem mais mundo) com relógio na tela, e o **Desafio do dia** (mesma semente para todo mundo, 10 min).
- **Ordens com o jogo pausado:** funciona (os aviões saem ao continuar). Corrigido: o aviso "Jogo pausado" engolia o toque no mapa por baixo.
- O menu NOVO JOGO agora tem 4 passos.

## v0.11.1 — 2026-12-14
- **Convite de aliança pausa o jogo** até você responder; ao responder o jogo volta (se você já tinha pausado, continua pausado).
- **Convite menor, no canto de baixo à esquerda**, e os territórios de quem convida **pulsam em amarelo** no mapa para você ver quem é.
- **Painel de Jogadores:** saíram as frases "Sua aliança…" e "Aliar-se: em X% das vezes…".

## v0.11.0 — 2026-12-14
- **NOVO JOGO em passos** (como no Mateflow), duas escolhas por vez: 1) jogadores e nível; 2) **cor e ícone do seu território** (15 opções) e aviões bônus; 3) **velocidade dos aviões novos** (0,25x, 0,5x, 1x, 1,5x, 2,5x) e JOGAR.
- **Até 15 jogadores.**
- **Alianças que mudam:** quem é eliminado sai da aliança e libera a vaga (uma aliança com dois pode aceitar ou convidar um terceiro). As IAs raramente saem de uma aliança e depois podem se aliar a outro. O painel mostra os eliminados só embaixo.

## v0.10.0 — 2026-12-14
- **Território circulado:** em vez da bolinha, o país inteiro (todas as ilhas) ganha contorno branco quando você o marca, e o país de destino ganha contorno vermelho (ataque) ou verde (reforço) enquanto você arrasta e pisca por um instante depois que os aviões saem, no arrasto e no toque.
- **Contagem animada:** quando os aviões chegam, o número do país desce (ou sobe) de um em um: 10, 9, 8, 7… Se o país muda de dono, conta até zero antes de mostrar o saldo.
- **Combate conferido:** 30 atacando 20 deixa 10 para o conquistador (os aviões se anulam; nunca soma 50). Dois testes travam isso.
- **Aviões na metade da velocidade** em todas as velocidades do jogo.
- **Painel de Jogadores:** aliado eliminado fica apagado na mesma linha da aliança, não no rodapé "Eliminados".

## v0.9.0 — 2026-12-14
- **Fim do jogo:** você **vence** quando você e seus aliados têm todos os territórios do mapa (os neutros também), e **perde** quando fica sem nenhum território. A tela final diz se foi vitória sua ou com os aliados.

## v0.8.0 — 2026-12-14
- **Nível normal mais leve:** decide mais devagar, hesita às vezes e produz menos aviões. O difícil continua o mesmo (e vence o normal).
- **Painel de Jogadores novo:** aliados lado a lado, em colunas (ícone, nome, territórios e aviões); ao lado de "Aliado" o botão **Reforços** (seus aliados mandam aviões para o seu território mais ameaçado ou mais fraco; cada um só atende de novo depois de 30 s); ao lado de "Neutro" e "Inimigo" os botões **Aliar-se** e **Guerra** (Guerra vale para a aliança inteira da linha). A tela que abria ao tocar no jogador saiu.
- **Abrir o painel pausa o jogo**, e ele continua pausado ao fechar até você tocar em continuar.

## v0.7.0 — 2026-12-14
- **Começar o jogo com confirmação:** tocar num país só o marca, e o jogo começa no botão Começar. (Corrigido o bug em que um toque perdido no mapa começava o jogo sem você.)
- **Mapa com menos territórios:** países menores que a Bolívia foram juntados ao vizinho (agora são 37 territórios para conquistar). O jogo salvo de antes dessa mudança não pode ser retomado.
- **Remanejar tropas:** dá para mandar aviões para um país seu, arrastando ou tocando (a seta fica verde). Arrastar por vários países seus e soltar num de fora ataca com todos.
- **Pausa automática:** o jogo retomado abre pausado, e o jogo pausa quando você sai do app.
- **Níveis de verdade:** o fácil ficou bem mais fraco (lento, hesitante, produz menos), o normal é o de antes e o difícil defende e retalia, vencendo o normal.
- O botão JOGAR do menu virou **NOVO JOGO**.

## v0.6.0 — 2026-12-13 (reúne Retomar, Continentes e as novidades abaixo)
- **Aviões bônus:** no menu, escolha +10, +20, +30 ou +50 aviões a mais no seu país inicial.
- **Convites de aliança mais espertos:** uma dupla de aliados pode convidar você para a aliança deles ("Azuis e Verdes convidam você..."). No nível fácil os convites chegam mais cedo e mais vezes; no difícil, tarde e raramente.
- **Aliar-se depende do nível:** no difícil, em 80% das vezes a IA só aceita se a sua aliança tiver mais aviões que ela (no normal 60%, no fácil 40%). Se ela recusar, espere 20 s para insistir.
- Botão **Continentes** no topo: abre uma barra embaixo com um quadradinho do mapa de cada continente (América do Sul, América do Norte com a Central, África, Europa, Oceania e Ásia). Toque em um e a tela dá zoom nele, animado. Arrastar o mapa cancela o zoom.
- Botão **RETOMAR** no menu, como no Mateflow: continua o jogo de onde você parou, e mostra quantos minutos você jogou e quanto do mundo (em área) você já conquistou. O jogo se salva sozinho; ao ganhar ou perder, o salvo some. Começar um jogo novo com um salvo pede confirmação.

## v0.3.1 — 2026-12-13
- Segunda maneira de atacar: toque no seu país (ele ganha um anel branco) e depois no país de destino. Toque em vários países seus antes para atacar juntos. Tocar de novo desmarca, tocar no mar cancela.
- Mandar aviões a um aliado, por toque ou arrastando: eles reforçam o território dele. A seta fica verde quando o destino é seu ou de um aliado.
- Arrastar a partir de país pequeno ficou mais confiável: o jogo agora olha onde o dedo encostou.

## v0.3.0 — 2026-12-13
- Novo ícone do app: o logo com a bandeira e a coroa.
- Diplomacia: botão Jogadores no topo. Toque num jogador para se aliar (ele só aceita se você tiver mais aviões) ou declarar guerra (ele passa a atacar você primeiro). Aliança de no máximo 3 jogadores; aliados não se atacam. As IAs se aliam entre si e podem pedir aliança a você.
- Até 12 jogadores (você + 11).
- Aviões ainda mais lentos (metade da v0.2.0), mar azul mais escuro e a barra cinza do topo saiu.

## v0.2.0 — 2026-12-13
- Aviões 4 vezes mais lentos (dá para acompanhar o voo e planejar o ataque).
- Velocidade do jogo à escolha no topo: 0,25×, 0,5×, 1×, 1,5×, 2× e 3×.
- Mapa reformado: países menores que o Paraguai foram juntados ao vizinho. Agora são 73 territórios para conquistar, e cada um é maior.
- O mar é azul-claro.
- Menu novo: sua arte de fundo, título com contorno, botões redondos para rivais e nível, e um botão JOGAR grande.

## v0.1.1 — 2026-12-13
- Corrigido: as quantidades de aviões de cada país não apareciam e o arrasto só funcionava numa faixa do topo. Agora todo o mapa responde ao toque e cada país mostra o seu número.
- Novo: botão de velocidade no topo (1×, 2×, 0,5×) para a produção de 1 avião por segundo e o voo andarem mais rápido ou mais devagar.

## v0.1.0 — 2026-12-13
- O jogo se chama **Hello World**; embaixo do ícone aparece **Hello**.
- Primeira versão jogável: mapa-múndi com 169 países (na v0.2.0 viraram 73 territórios). Toque no país onde quer começar, arraste de um país seu até qualquer outro e todos os aviões decolam. Zoom com dois dedos, mover o mapa arrastando no vazio. Contra 1 a 6 rivais controlados pelo celular, em 3 níveis.
