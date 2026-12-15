# APRENDIZADOS.md — diário técnico (Hello World)

Topo = mais recente. O agente lê só as ~5 do topo; a regra curta de um erro que custou caro vai para o `AGENTS.md` §2. Passou de 15 entradas: as velhas vão para `docs/aprendizados/`.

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

## 2026-12-15 — v0.19.0 (modo Economia, fases 1 e 2)
- **Causa:** plano `docs/ECONOMIA_PLANO.md` aprovado pelo dono ("pode aplicar tudo") depois das simulações; regras no `economia.dart` (parte de `partida.dart`), tela na `jogo_screen.dart`.
- **Mudou:** `_Caixa` (dinheiro e dívida no topo, pisca na última chance; toque abre `_BancoDialog`), `_EvolucoesDialog` pelo ⬆, avisos de `EventoEconomia` (paga/renovada) junto dos da diplomacia e alerta sonoro na renovação, fim "Dívida impagável", recordes fora; `EstadoEconomia.toJson/carregar` no jogo salvo (`eco`); menu com Economia (neblina sim, só "Sem limite"); painel com dinheiro e legenda; número com defesa no mapa.
- **Lição:** na tela deitada do celular (~360 de altura) diálogo com lista em pé esconde o fim: botões vão para `actions` e opções lado a lado (pego por teste de toque que "não acertava o widget" e confirmado na prévia em PNG).

## 2026-12-15 — v0.18.4 (velocidade no NOVO JOGO)
- **Causa:** pedido do dono ("quero poder selecionar a velocidade do jogo de uma maneira geral"), junto com a meta de partida de 15 min do modo Economia (simulações: 22 min de jogo a 1,5× são ~15 de relógio).
- **Mudou:** `services/velocidade_salva.dart` (`velocidade_v1` no `shared_preferences`, só aceita valor de `kVelocidades`); o menu passa `velocidadeInicial` a todo jogo novo (NOVO JOGO, campanha, desafio) e relê ao voltar do jogo; o botão do topo grava a escolha; passo 4 com durações em linha e 6 velocidades; `_Opcao` com `fonte` e `FittedBox`.
- **Lição:** a velocidade já escalava tudo (produção, voo, IA e, no Economia, renda e prazos), então escolher no menu não mexe em regra nem em pontuação: é só o valor inicial do mesmo botão.

## 2026-12-14 — v0.18.3 (partidas mais longas)
- **Causa:** cada facção começa com 1 país; um ataque certo elimina (metade some em 1 a 4 min).
- **Mudou:** `kDefesaCapital` (×2 no último país, em `defesaDe`/`_ehCapital` via `contagem`), `kGracaIA` 30 s (IAs não jogam antes), bônus 0/25/50/100, menu mais largo e `_Pequeno` com fonte 11 igual.
- **Lição:** teste que monta cenário com o jogador de 1 país só precisa de `p.contagem[kJogador] = 2`, senão a capital dobra a defesa.

## 2026-12-14 — v0.18.2 (convite visível, avisos curtos)
- **Causa:** o contorno amarelo do convite sumia sobre país amarelo, e 3 avisos de 8 s de jogo cobriam o mapa (a 0,5× eram 16 s).
- **Mudou:** `MapaPainter._contornoDuplo` (branco com borda escura, para o grupo de quem convida); `_PedidoEAvisos(velocidade:)` com 5 s (jogador) / 3 s (IAs), máx. 2.
- **Medido (headless, jogador parado com 9999 aviões):** metade das facções some em 1 a 4 min (15 jogadores, normal/difícil) e no fácil quase tudo em 2 min: cada facção começa com 1 país, então um ataque certo a elimina. Base para o debate de duração da partida (não implementado).
- **Lição:** tempo de tela de aviso é em segundos reais (`partida.tempo / velocidade`), nunca em segundos de jogo.

## 2026-12-14 — v0.18.1 (cruzamento de aviões, rótulo da velocidade, menu em uma linha)
- **Causa:** dois países mandando tudo um contra o outro chegavam cada um ao país vazio do outro e trocavam de dono sem fim.
- **Mudou:** `Partida._cruzamentos` (esquadrões inimigos no mesmo par de países em sentidos contrários, com `progresso` somando 1 ou mais, anulam o menor; `Esquadrao.quantidade` virou mutável); botão `velocidade` com `Icons.speed` e itens "Velocidade do jogo: X"; `_Pequeno` com `FittedBox`.
- **Lição:** em teste de menu da velocidade, o texto agora tem prefixo; `FittedBox(scaleDown)` + `softWrap:false` evita quebrar botão de uma linha. Não visto em aparelho.

## 2026-12-14 — v0.18.0 (modo automático)
- **Causa:** o dono pediu um botão no topo que, ligado, faz o toque num país seu dividir os aviões dele entre os 2 seus com menos ("ajuda em momentos com muitos territórios e alguns com aviões demais").
- **Mudou:** `Partida.distribuir` (e `_decolar`, que o `enviar` também usa); `JogoScreenState.automatico`, botão `automatico`, faixa de 4 s; teste do topo em 640×360 com todos os botões.
- **Decisões minhas:** "menos aviões" conta os seus já a caminho (senão tocar de novo enche os mesmos dois); o ímpar vai ao mais fraco; com o automático ligado, segurar continua marcando (é a porta para o ⬆ de melhorias).
- **Tropeço:** a faixa contava o `dt` do jogo, limitado a 0,05 s por quadro, e no teste (um `pump` de 5 s) não sumia; tempo de tela se mede com o tempo real do quadro.

## 2026-12-14 — v0.17.2 (missão limitada à região)
- **Causa:** a auditoria achou que, na missão, o jogador conquistava neutros de fora da região, onde nenhuma IA ataca, e produzia ali em paz; o dono aprovou limitar ("pode limitar a missão à região") e acrescentou que o mapa poderia abrir com zoom na região e o resto nem aparecer.
- **Mudou:** `Partida.naRegiao` (jogável e, na missão, da região) checado em `enviar`; `destinoDeReforco` olha só o `_palco`; `_ondeToca` da tela trata país de fora como mar; `Partida.regiao`/`aparece`, `Mundo.caixaDaRegiao`, `Camera.enquadrar` e `limitar(Rect)`; o painter pula o que não aparece; sem botão Continentes na missão de região.
- **Lição:** a regra fica em `Partida`, não só na tela: assim vale para toque, arrasto, segurar e reforço, e o teste de regra a trava sem tela. A caixa de um grupo de países não pode juntar todos os anéis: Fiji, Chukotka e Aleutas cruzam a linha de data e fazem a Europa e a Ásia enquadrarem o mapa inteiro.

## 2026-12-14 — v0.17.1 (auditoria geral: código, regras, docs e skills)
- **Causa:** o dono pediu para auditar e corrigir o que estivesse errado em código, lógica, regras e skills. Relatório: `docs/auditoria/AUDITORIA_2026-12-14.md`.
- **Mudou:** `JogoScreenState` (`_sons` com contagem anterior nula, `_reiniciar` zera todo o estado da tela, `sozinho` = sem aliado vivo, `setState` quando a seleção perde um país), texto da neblina no menu, `Som.tocar` (erro do player descartado tratado, um player por som a cada 150 ms), `Recordes.apagar`; `release.sh` com travas; CI com cache e 3 tentativas; AGENTS, ARQUITETURA, CLAUDE e 5 skills acertados com o código.
- **Lição:** os bugs estavam na tela, não na regra: estado guardado na `JogoScreenState` que não voltava ao começo e `build` que não roda por quadro. Os testes antigos esconderam o som da largada porque limpavam o `Som.historico` depois de começar. Teste de som tem de olhar desde o primeiro quadro.
- **Medido:** duelos no Simples e no Realista com melhorias (16 sementes, 420 s): 16 a 0 em todos os pares; o difícil acaba com ~38 melhorias por partida.

## 2026-12-14 — v0.17.0 (sons e vibração; missão só na região)
- **Causa:** o dono pediu os sons aprovados e que as missões não tenham adversários fora da região.
- **Mudou:** `services/som.dart` (`Som`, `Efeito`, WAV gerado em código, `audioplayers` + `HapticFeedback`), `_sons()` na tela do jogo, botão `som` no menu; `Partida._palco` (as IAs nascem e escolhem alvo só nos `alvos` da missão).
- **Lição:** serviço de áudio só liga no `main` (`Som.ativo`); nos testes só registra em `Som.historico`, senão o plugin quebra o teste. Vibração é `HapticFeedback`: depende do toque com vibração ligado no aparelho. Nada disso foi ouvido em aparelho real.

## 2026-12-14 — v0.16.0 (campanha por regiões)
- **Causa:** o dono aprovou a lista de 7 missões: ele escolhe o país inicial e só ele conta na vitória, então no fim declara guerra a um aliado.
- **Mudou:** `campanha.dart` (`kMissoes`, `configDaMissao`, `estrelasDaVitoria`), `Config.missao`, `Partida.alvos/missaoCompleta/missaoPedeGuerra`, `ProgressoCampanha`, `_MissaoAvisos`, `_Pulsar`, botão CAMPANHA; skill `campanha`.
- **Lição:** o `Stack` do jogo não reconstrói a cada quadro (só `setState`); aviso que depende do estado da partida precisa de `ListenableBuilder` em `_quadro`, como `_AlertaAtaque`. O mapa só tem 37 países jogáveis (a lista aprovada dizia 38 por engano).

## 2026-12-14 — v0.15.1 (alerta discreto, segurar 0,9 s, neblina sem "?")
- **Causa:** o dono achou a faixa do alerta grande demais, o segurar curto se confundia com arrasto e não quis "?" na neblina.
- **Mudou:** `_AlertaAtaque` (só segundos, tamanho 10, canto de baixo), `RawGestureDetector` com `LongPressGestureRecognizer(duration: kTempoSegurar)`, painter e painel sem valor sob neblina.
- **Lição:** `GestureDetector` não deixa mudar a duração do long press; `RawGestureDetector` deixa. No teste, `startGesture` + pausas, não `longPressAt` (que usa 0,5 s).

## 2026-12-14 — v0.15.0 (envio parcial, alerta, resumo, neblina, produção no topo)
- **Causa:** o dono escolheu 6 das 10 ideias: resumo do fim, enviar metade (segurando), alerta de ataque, neblina de guerra (no menu) e a produção no topo; campanha e sons ficaram para a v0.16.0.
- **Mudou:** `Partida` (`enviar(fracao:)`, `ataquesA`, `historico`, `producaoVivo`, `numeroVisivel`, `Config.neblina`); `_segurar` (showMenu), `_AlertaAtaque`, botão `producao`, `GraficoHistorico`; menu passo 3.
- **Lição de teste:** menu popup precisa de duas pausas de 300 ms antes do toque; e a mesma pausa depois, senão o item antigo ainda está na árvore.
- **Decisões minhas:** alcance da neblina 330; neblina esconde só o número; a IA ignora a neblina; menu de segurar tem 100% e 50% (sem 25%).
