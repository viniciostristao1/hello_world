# APRENDIZADOS.md — diário técnico (Hello World)

Topo = mais recente. O agente lê só as ~5 do topo; a regra curta de um erro que custou caro vai para o `AGENTS.md` §2. Passou de 15 entradas: as velhas vão para `docs/aprendizados/`.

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

## 2026-12-16 — v0.26.0 (M0 do Mercado)
- **Causa:** o plano do Mercado vivo (`docs/ECONOMIA_PLANO.md` §15), conferido no código: a caixa da conferência ficava verde no "justo" que nenhuma IA aceitava, e a proposta do jogador que dava aviões ficava na mesa quando ele passava a estar sob ataque. O dono: "concordo com tudo".
- **Mudou:** `TipoEventoMercado.retirada` e `EstadoEconomia.jogadorSobAtaque` (não vai para o salvo) em `_mercadoAvancar`; `_conferencia` e `_quantoPedem` na tela; textos do guia, das regras do Mercado, do AGENTS §2 e da skill `mercado-mundial` (as IAs aceitam propostas umas das outras).
- **Lição:** "retirar quando passou a estar sob ataque" pede o estado de antes, não só o de agora. Sem isso, a proposta publicada já sob ataque sumiria no segundo seguinte.
- **Lição:** a simulação com diplomacia ligada mostrou trocas entre IAs (2,5 a 13 por partida) que todos os textos negavam. Frase do tipo "isso nunca acontece" no doc pede uma medição que a sustente.

## 2026-12-16 — v0.25.0 (Mercado com preço, +20%, 2º empréstimo)
- **Causa:** o dono mandou 5 prints: "dou 20 aviões ganho $60, dou 40 e ganho $20? Tem até valor negativo", "10 aviões por $100!?", o − e o + numa linha abaixo dos ícones; e pediu +20% nas compras e um 2º empréstimo "mais caro, mas calcule para não enriquecer fácil".
- **Mudou:** `precoNoQuero`, `precoDaProposta` e `_valeParaOsDois` em `mercado.dart`; `segunda`, `proximoEhSegundo`, `jurosDoProximo` e `devidoTotal` em `economia.dart` (salvo com `div2`); na tela, `_ajustarPreco`, `_lado` numa linha só, selo com palavras e `_pegar`/`_divida` no banco; `BotaoJogo(justo:)`; o guia; a simulação `E9 preços`.
- **Lição:** número sem unidade engana. O "+$60" era lucro sobre o valor justo, e o dono leu como o dinheiro que recebia. Selo de valor relativo leva a palavra ("lucro", "prejuízo") e a referência ("preço justo $40").
- **Lição:** proposta de IA justa ao nascer pode deixar de ser, porque o `sobAtaque` muda o valor do avião a cada segundo. A mesa precisa ser reconferida enquanto a proposta vive, não só na hora de publicar.
- **Lição:** o `FilledButton` do M3 reserva 48 px de altura (tapTargetSize padded) mesmo com `minimumSize` 32. Em linha apertada, `shrinkWrap` (`BotaoJogo(justo: true)`): só assim as duas dívidas couberam no banco na tela deitada.
- **Lição (simulação):** +20% nos preços quase não muda quantas partidas de IAs acabam em 15 min (22 contra 23 de 48, com 4 jogadores), mas alonga as que se arrastam (mediana de 15,9 para 18,9 min). Com 24 sementes a mediana de 6 jogadores pulou 5 min; só com 48 a leitura ficou estável.

## 2026-12-15 — v0.24.0 (janelas escuras do jogo e cronômetro)
- **Causa:** o dono escolheu V-A, B-B e J-B na galeria das janelas do jogo e pediu o cronômetro da sessão (coração com eletrocardiograma), com tempo de jogo programado, hora de Brasília e aviso sem encerrar.
- **Mudou:** `estilo_jogo.dart` (peças das janelas escuras), `_PainelRitmo` e topo escuro em `jogo_screen.dart`, `_BancoDialog` reescrito, `jogadores_panel.dart` em placar, `services/tempo_sessao.dart` e `relogio_sessao.dart`. Testes do painel e da velocidade seguiram o layout novo; +11 testes.
- **Lição:** `AppLifecycleListener` dá assert em salto de estado (paused → resumed sem inactive) e, guardado num serviço estático, derrubou um teste antigo que simula o salto. Para ouvir o ciclo do app fora de um widget, um `WidgetsBindingObserver` simples.
- **Lição:** o `IconButton` do Material 3 tem tamanho mínimo de 40 a 48 px mesmo com `constraints`; botão redondo de 34 px pede `fixedSize`, `minimumSize` e `tapTargetSize: shrinkWrap` no `styleFrom` (a linha do placar estourou 24 px).
- **Lição:** `elevation` num `Material` vira anel preto grosso no PNG headless (de novo, como o botão verde do menu); nas janelas escuras, elevação 0. E no `Stack` o que vem depois fica por cima: o aviso do canto tem de vir depois das faixas do meio de baixo.

## 2026-12-15 — v0.23.0 (menu no layout B)
- **Causa:** o dono escolheu o B da galeria pelo print ("quero esse estilo") e perguntou se as demais opções ficariam no mesmo estilo.
- **Mudou:** `menu_screen.dart` reescrito. Saíram `_Painel`, `_Pequeno`, `_BotaoRetomar` e o "1/4". Entraram:
  - `_ItemMenu` com `_Selo` e `_Estrelas`;
  - `_Etapas`/`_Etapa`, `_CartazModo`, `_Circulo`, `_Grupo`, `_CartaoNivel`, `_LinhaAjuste` e `_BotaoVerde`;
  - `_Escala`, `_temaJanela` e `_perguntar`, e um `PopScope` para o voltar do Android.
  - Os passos foram reordenados (modo primeiro). Neblina e duração ficam apagadas, sem sumir.
  - Os testes do menu seguiram a ordem nova, mais um de estrelas, recorde e voltar do Android.
- **Lição:**
  - `ButtonStyle.textStyle` não herda a fonte do tema: na prévia o rótulo do botão saiu em quadradinhos. Pôr a `fontFamily` do tema junto.
  - Para encolher em tela pequena sem faixas vazias, a área desenhada tem o formato da tela (largura/escala × altura/escala), não um mínimo fixo nas duas direções.
  - Na fonte de teste, cada letra ocupa 1 em: uma lista numa janela de 360 de altura rola, e o teste tem de `ensureVisible` antes de tocar.
  - A arte do menu na prévia entrou com `precacheImage` dentro de `runAsync` sobre a própria tela.

## 2026-12-15 — v0.22.0 (salvar jogo e JOGOS SALVOS; 3 layouts do menu em PNG)
- **Causa:** o dono pediu um disquete ao lado do ? para salvar o jogo e, no início, um lugar para buscar um jogo salvo numa lista; e 3 layouts novos para os botões do menu e as perguntas do NOVO JOGO.
- **Mudou:** `services/jogos_salvos.dart` (`JogosSalvos`, `JogoGuardado`, até 20, `tipo` e `quando` para a lista); `JogoScreenState._paraSalvar` (o mesmo mapa do Retomar) e `salvarJogo`; o disquete no canto de baixo com o ? numa `Row`; faixas e convite afastados do canto; progresso da missão à direita do disquete; no menu, `_Pequeno` JOGOS SALVOS, `_jogosSalvos` e `_JogosSalvosDialog`. Os 3 layouts estão só na galeria (§7), sem código.
- **Lição:** antes de pôr um botão num canto, procurar tudo que já mora nele (`bottomLeft`, `left:`): o progresso da missão ficaria embaixo do disquete, e um teste de `overlaps` agora trava isso. Nas prévias, a arte do menu entra decodificada com `ui.instantiateImageCodec` dentro de `tester.runAsync` e desenhada com `RawImage` (o `Image.asset` não carrega no tempo falso do teste); e o `SharedPreferences` sem mock faz o salvar falhar, o que serviu para ver a mensagem de erro.

## 2026-12-15 — v0.21.4 (Mercado no layout A, aviões dos 2 maiores países)
- **Causa:** o dono achou o Mercado escrito demais e pediu sugestões em figura; escolheu pelo print o layout A (não sabia a letra). E pediu que avião vendido não esvaziasse país: "tirar 50% dos 2 países com mais aviões".
- **Mudou:** `_MercadoDialog` reescrito (`_Ficha`, `_EmblemaMercado`, `_seloGanho`, `_linha` com anel e origem, `_lado` com botões de ícone, `_conferencia`/`_quem` com `previaProposta.porIA`, regras no ?); `origensDosAvioes` e `_fontesDaTroca` (2 maiores sem ataque, metade da troca de cada, teto de 50% por país) usados por `avioesParaTroca` e `_mandarAvioes`; a IA atacada pede no máximo o que o jogador pode dar.
- **Lição:** as sugestões de layout saíram dos próprios widgets do jogo renderizados em PNG (fonte Roboto e ícones carregados com `FontLoader` no teste), e a tela real depois ficou igual ao desenho aprovado; o mesmo arquivo de prévia virou a conferência em 640×360 e 900×405. Mudar a regra de quantos aviões o jogador pode dar mexe na proposta da IA (ela pedia 30 e o jogador só tinha 25: nenhuma proposta), por isso a IA passou a pedir o que cabe.

## 2026-12-15 — v0.21.3 (graça das IAs por nível)
- **Causa:** o dono achou 30 s sem ataque das IAs vantagem demais para ele e pediu fácil 30 s, normal 25 s, difícil 20 s.
- **Mudou:** `kGracaIA` saiu; `Dificuldade.graca` (30/25/20) e a jogada da IA confere `nivel(f).graca`; guia do Economia ("Primeiros 20 a 30 s") e teste da graça nos 3 níveis.
- **Lição:** constante global que é regra de nível vira campo do enum `Dificuldade`: a campanha e o desafio herdam sem código a mais, e o texto do guia lê do enum em vez de repetir o número.

## 2026-12-15 — v0.21.2 (Mercado pelo custo de reposição, cartões de evolução, sem território, capital ×3)
- **Causa:** o dono mandou 7 prints: "nível 1/3" parecia o nível à venda; aliados sem país apareciam como se jogassem; a IA oferecia $69 por uma Infraestrutura de $80 ("leia o mercado… elas têm que fazer sentido para as IAs"); e pediu a capital ×3.
- **Mudou:** `valorRecebido(f, o)` pelo próximo nível onde cai e avião a $3 sob ataque (`sobAtaque`, `valorAviaoPara`, `urgenciaAviao`); `ganhoDe`; `_propostasDaIA` só com ganho dos dois e preço no meio; `_proporIA` escolhe a melhor para o jogador sem sortear; `_mercadoAvancar(dt)` confere a mesa vazia a cada 1 s; `_noMercado` (sem território, fora); `previaProposta` com `maisPerto`/`precisa`; "Para você" e "+$X" na tela; cartões com círculo e `Timer` de 2 s; `_fora` no painel; `kDefesaCapital` 3 e `_defesaVista` também no Simples.
- **Lição:** "valor justo" de um lado só não basta: a proposta tem de ser vista pelos dois custos de reposição, senão a IA "lucra" com algo que ninguém aceita. E exigir que sirva aos dois atrasa a 1ª proposta (no começo ninguém tem nível nem dinheiro): medi (24 sementes) em vez de forçar, e a IA passou a reagir ao 1º ataque em 1 s em vez de esperar a vez dela (~5 s). Comando com heredoc e `rm` juntos cai na trava de segurança e trava a sessão pedindo OK no computador: escrever o arquivo com Write e apagar com `rm -f` simples.

## 2026-12-15 — v0.21.1 (Economia no topo, conferência da proposta, Mercado aos 35 s)
- **Causa:** o dono mandou 3 prints: queria o ? no canto de baixo e o dinheiro (sem o ícone do banco) e o Mercado no topo; leu "70" com + e − como preço por avião; perguntou de onde saem os aviões dados; jogando a 0,5×, viu o Mercado vazio por 2 min e pediu as primeiras negociações em 1:30.
- **Mudou:** `kLarguraEconomiaNoTopo` (720) decide topo ou 2ª linha; ? no canto de baixo e faixas com folga para ele; `_Caixa` sem ícone; "N aviões" e + parado no máximo; `previaProposta` + `_quemAceita` (linha `quem_aceita`); `avioesParaTroca` do jogador e `_mandarAvioes` sem país sob ataque; `inicioPropostasIA` (35 s): com a mesa sem proposta de IA a IA propõe com certeza, prefere o que o jogador aceita já e troca a "só aliado" por uma aceitável; aviso só da aceitável e da abertura; guia, plano e skills.
- **Lição:** medir antes de mexer: a simulação (12 sementes, 4 e 6 IAs) mostrou 1ª proposta entre 64 e 123 s de jogo, porque os 20% por jogada só valiam quando a IA tinha o que oferecer, e quase nada servia a um neutro; com 40 s de início ainda saía até 50 s, e 35 s fecha em ≤ 38. E número sem unidade ao lado de + e − vira preço na cabeça de quem joga: escrever a unidade ("70 aviões").

## 2026-12-15 — v0.21.0 (nível pelo custo real, entrega desviada, guia do Economia)
- **Causa:** explicando a lógica do Economia ao dono, achei uma bomba de dinheiro minha da v0.20.0: com nível a preço fixo ($180), construir uma Fábrica de 1º nível por $120 e vendê-la a uma IA normal dava +$36 a cada 30 s por IA. O dono disse "pode corrigir e escrever o como jogar economia" e perguntou o que acontece com aviões comprados se o país cai no voo.
- **Mudou:** `valorRecebido` (nível = preço do 1º) e `valorDado` (nível = custo do que a IA perde) no lugar de `valorDe`; `valorFabrica` e `valorInfra` saíram; `Esquadrao.entrega` (salvo no jogo) e o desvio em `_chegada`; `como_jogar_economia.dart` (números de `ParametrosEconomia`, `minutosParaSePagar`), botão ? na 2ª linha e link no menu; testes.
- **Lição:** preço fixo para algo cujo custo de construir sobe por nível abre arbitragem: o preço que a IA paga tem de ficar abaixo do jeito mais barato de construir (o 1º nível), e o que ela cobra, acima do que ela perde. Teste "construir para vender sempre perde", além de "comprar e revender perde". E a `ListView` só monta o que está perto da tela: em teste, rolar até o texto antes de procurá-lo.

## 2026-12-15 — v0.20.0 (Mercado mundial, ⬆ fixo, Economia nos recordes)
- **Causa:** o dono jogou a v0.19.1: o ⬆ "some e aparece" e faltava o Mercado; pediu "deixar o jogo 100% completo".
- **Mudou:** `mercado.dart` (`RegrasMercado`: `podeTrocar`, valor justo com margem por nível, mesa com prazo e limite, espera de 30 s por dupla, aviões voando como reforço, troca de nível escolhendo os países, IA aceitando e propondo); `_MercadoDialog` (rodapé fixo com "Pôr na mesa"); 2ª linha do Economia (dinheiro + loja com número); ⬆ sempre à vista; avisos com `IgnorePointer` e mais baixos no Economia; Economia nos recordes (×1,25).
- **Decisões minhas:** as IAs não negociam entre si (cada uma quer lucro: nenhuma aceitaria a da outra); valor avião $2, Fábrica $180, Infra $120, margens 5/15/30%; os números do Mercado não têm simulação (partida só de IAs não usa o Mercado).
- **Lição:** aviso centralizado no alto cobriu um botão novo e engoliu o toque (pego por teste de toque); aviso que só informa tem de deixar o toque passar. Na tela deitada, o botão principal da janela vai num rodapé fixo, não no fim da coluna que rola.

## 2026-12-15 — v0.19.1 (50% com o 2º toque)
- **Causa:** o dono achou difícil segurar o dedo para escolher 50% e pediu duplo clique ou dois toques no mesmo país, em todos os modos.
- **Mudou:** `_toque` (2º toque no marcado põe `_fracao` em 0,5; o 3º desmarca), `_segurar` sem `showMenu` (só marca com 100%), faixa explicando o 2º toque; testes do duplo clique, do toque devagar e do segurar no automático.
- **Decisões minhas:** contar toques em vez de usar `onDoubleTap` (que seguraria todo toque simples por ~0,3 s à espera do segundo); manter o segurar marcando, porque com o automático o toque divide os aviões e o ⬆ precisa de um país marcado.
