# APRENDIZADOS.md — diário técnico (Hello World)

Topo = mais recente. O agente lê só as ~5 do topo; a regra curta de um erro que custou caro vai para o `AGENTS.md` §2. Passou de 15 entradas: as velhas vão para `docs/aprendizados/`.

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

## 2026-12-14 — v0.14.1 (custo das melhorias dividido entre todos os países)
- **Causa:** o dono preferiu "império": o custo se divide por igual entre todos os países, em vez de sair do país escolhido (minha decisão da v0.14.0).
- **Mudou:** `Partida.melhorar` (divisão por igual, redivide quando um país não cobre a parte, sobra aos mais cheios); aviso no menu; testes.
- **Lição:** decisão que invento para contornar uma regra impossível (custo 100 > limite 99) volta ao dono; ele escolheu algo mais claro.

## 2026-12-14 — v0.14.0 (melhorias, vitória sem inimigos vivos, sinal de aliado)
- **Causa:** o dono aprovou as melhorias (3 + depósito, custos 30/60/100 e 150) no botão do topo; viu na captura que só os aliados restavam e o jogo não acabava; pediu sinal de aliado e sem P/R.
- **Mudou:** `Melhoria`, `EstadoTerritorio.melhorias`, `Partida.melhorar/custoMelhoria/defesaDe/tetoDe`, `Esquadrao.velocidade`, `_melhorarIA`; `_recontar` (vitória = nenhum inimigo vivo); `_MelhoriasDialog`; `_sinalAliado`.
- **Lição:** custo 100 e 150 não cabem num país com limite 99; o pagamento passou a vir também dos outros países. Antes de aceitar um número do dono, conferir se a regra o torna impossível.
- **Dívida:** IA que melhora não foi medida em duelo; sem prévia em aparelho do botão, do menu e do sinal de aliado.

## 2026-12-14 — v0.13.0 (realista com 3 tipos, sem tratado)
- **Causa:** o dono achou tratado de paz complexo demais e pediu só 3 tipos de território, com países de exemplo; perguntou como saber se conquista com defesa escondida.
- **Mudou:** `tipos.dart` (Potência/Comum/Remoto, listas `kPotencias`/`kRemotos`); `Partida` sem tratados, `desconfiam` e salvo `trat`/`traid`; `Efeitos.numero(defesa:)` e `MapaPainter._defesaVista` mostram `tropas × defesa` em alvo hostil/neutro.
- **Lição:** regra que muda a conta deve mudar o que a tela mostra; número escondido por baixo não se joga.
- **Decisões minhas (a confirmar):** quais países em cada lista (só os 38 jogáveis existem); a IA ainda declara guerra rara a aliado fraco no realista.

## 2026-12-14 — v0.12.0 (modo Realista, tratados e traição, pontuação, recordes, Relâmpago, desafio do dia)
- **Causa:** o dono escolheu 4 das 10 sugestões: ordens pausado, tipos de território, tratados e traição (juntos, num modo realista separado do simples) e pontuação/partidas rápidas; pediu skills bem estruturadas.
- **Mudou:** `tipos.dart` (Modo, TipoTerritorio, `tipoPorId`), `pontuacao.dart`, `services/recordes.dart`; `Partida`: `tipo(i)`, `_producaoEm`, defesa em `_chegada`, tratados (`proporTratado`, `quebrarTratado`, expiração), traição (`declararGuerra`, `_traicaoDaIA`), `desconfiam`, limite de tempo em `_recontar`; menu em 4 passos, Desafio do dia, Recordes; relógio e pontuação na tela. Skills novas `modo-realista` e `pontuacao-recordes`.
- **Bug achado:** `_Faixa` (aviso "Jogo pausado") absorvia o toque sobre o mapa; agora `IgnorePointer`. Sem isso, "dar ordens pausado" falhava onde a faixa cobria o mapa.
- **Decisões minhas (a confirmar):** tipos por hash do código do país (sem dado real); números da tabela de tipos; tratado 180 s e desconfiança 240 s; IA não propõe tratado ao jogador; fórmula de pontos; desafio do dia fixo em 6 jogadores/normal/10 min/simples.
- **Dívida:** sem prévia em aparelho dos passos do menu, dos selos e do relógio; IA no realista não foi medida em duelo; recordes antigos não existem (tabela nasce vazia).
