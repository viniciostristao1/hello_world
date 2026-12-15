# AGENTS.md — Hello World

Entrada única do projeto: regras, estado atual e referência. O `CLAUDE.md` só aponta para cá.

**Nome: Hello World; apelido Hello** (é o que aparece embaixo do ícone no celular, `android:label`; decisão do dono, 13/12/2026). A pasta e o pacote Dart seguem `conquista_mundo` por ora (renomear o pacote não rende nada).

Jogo **Flutter** de guerra por territórios, **igual ao State.io, mas com o mapa-múndi inteiro** (cada país é um território). Mapa: §0 ordem de leitura · §1 regras de ouro · §2 código, armadilhas e lógica central · §3 verificação · §4 versão e publicação · §5 pronto · §6 canal externo (não se aplica) · **§7 estado atual** · **§8 o jogo**.

## 0. Ordem de leitura
1. **Este `AGENTS.md` inteiro** (§0–§8).
2. **Ao abrir a sessão:** `git log -5` e o §7. É a memória entre sessões.
3. **A skill do pedido** (tabela abaixo), antes de agir.
4. [`APRENDIZADOS.md`](APRENDIZADOS.md): só as ~5 entradas do topo.
5. [`ARQUITETURA.md`](ARQUITETURA.md): como o jogo é montado e as regras de jogo.
6. [`IDEIAS.md`](IDEIAS.md): o que vem. Se existir `IMPOSSIVEL.md`, consultar antes de propor algo novo.
7. [`PROTOCOLO_VPS.md`](PROTOCOLO_VPS.md): antes de rodar `analyze` ou `test`.
8. O código da parte que vai tocar (`app/lib/game/` para regra, `app/lib/features/jogo/` para tela).

**Papéis dos docs:** `AGENTS` regras, estado e referência · `ARQUITETURA` estrutura e regras de jogo · `APRENDIZADOS` diário técnico (topo = mais recente) · `ATUALIZACOES` o que mudou para o jogador · `IDEIAS` futuro · `PROTOCOLO_VPS` como rodar na VPS · `scripts/guarda_docs.py` confere os docs (§3).

**Skills** (`.claude/skills/`; skill fora desta tabela é skill esquecida):

| Skill | Por que existe | Quando usar | Como operar | Fonte da verdade |
|---|---|---|---|---|
| [`publicar-conquista`](.claude/skills/publicar-conquista/SKILL.md) | Publicar tem ordem fixa (versão, CI, release) | terminou uma mudança do app e vai entregar o APK | verificar → versão → push → CI verde → `release.sh` → conferir o APK → link | §4 e `PROTOCOLO_VPS.md` |
| [`niveis-ia`](.claude/skills/niveis-ia/SKILL.md) | Mudar um nível de IA sem medir já deixou o fácil igual ao normal e o difícil perdendo do normal | dono acha um nível fácil ou difícil demais; comportamento novo de IA; número do enum `Dificuldade` | ler `IMPOSSIVEL.md` → duelo antes → mudar um recurso por vez → duelo depois → docs | §2 (Níveis), `IMPOSSIVEL.md` e `Dificuldade` |
| [`campanha`](.claude/skills/campanha/SKILL.md) | Missão só vale com todos os alvos do jogador (aliado não conta) | missões, estrelas, progresso, aviso de guerra | ler a skill → mudar → `campanha_test.dart` → docs | §2 (Campanha) |
| [`modo-realista`](.claude/skills/modo-realista/SKILL.md) | Realista só vale se o simples não muda: todo recurso passa por `realista`/`tipo(i)` | tipos de território, lista de países, número com defesa | ler a skill → mudar um recurso → testes do realista → duelo se mexeu na IA → docs | §2 (Modo realista) e `tipos.dart` |
| [`pontuacao-recordes`](.claude/skills/pontuacao-recordes/SKILL.md) | Mudar a fórmula sem avisar mistura recordes de duas fórmulas | pontos, recordes, desafio do dia, Relâmpago, relógio | ler a skill → mudar → testes de pontuação e recordes → avisar se há recordes antigos → docs | §2 (Pontuação) e `pontuacao.dart` |
| [`modo-economia`](.claude/skills/modo-economia/SKILL.md) | O Economia tem regras do dono, números que só a simulação acerta e não pode vazar para o Simples nem o Realista | regra ou número do Economia (renda, evoluções, alcance, dívida); simular duração ou estratégia; levar uma fase ao jogo | ler o plano → mudar atrás de `economia` → `economia_test.dart` → simular (`test/sim/economia_sim.dart`) → suíte inteira → resultados no plano | `docs/ECONOMIA_PLANO.md` e `economia.dart` |
| [`mercado-mundial`](.claude/skills/mercado-mundial/SKILL.md) | O mercado mistura diplomacia, aviões que voam e valor justo; troca errada vira loja de aviões ou exploração da IA | implementar ou mudar o mercado (fase 3 do Economia) ou uma regra de troca | ler as regras do dono → teste → implementar → simular com e sem mercado → resultados no plano | `docs/ECONOMIA_PLANO.md` (mercado e decisões do dono) |
| [`diplomacia-aliancas`](.claude/skills/diplomacia-aliancas/SKILL.md) | A diplomacia mistura pedidos do dono, números por nível e decisões minhas; mexer sem mapa quebra testes estatísticos | pedido de regra, número ou texto de aliança, guerra ou convite; bug nelas | ler as regras ([dono] × [minha]) → escrever o teste → mudar `Partida` → suíte inteira → docs | §2 (Diplomacia) e `ARQUITETURA.md` |

## 1. Regras de ouro
- **Só esta pasta** (`/root/conquista_mundo/`): o trading mexe com dinheiro real, e os outros apps têm repositório e regras próprios.
- **Fiel ao State.io na mecânica** (o dono esclareceu em 14/12/2026): mapa de territórios e arrastar de um país seu até outro, que manda todas as tropas em aviões, com a seta indicando o destino antes de soltar. Por cima disso vêm as melhorias próprias do jogo: o mapa é o mundo inteiro, e tocar no seu país o marca e tocar no destino manda (mais fácil que arrastar no celular). Nome, visual e fases são nossos. Mudar a mecânica básica é decisão do dono, não minha.
- **Dados do mapa:** Natural Earth (domínio público). O `mundo.json` é gerado por `scripts/gerar_mapa.py`; mudar o mapa é mudar o script e regerar, nunca editar o JSON à mão.
- **Sem build de APK na VPS:** ela é fraca e dividida com o robô do trading; o APK sai só pela CI. Verificação local pelo `PROTOCOLO_VPS.md` (§3).
- **Assinatura estável:** `app/android/app/debug.keystore` é versionada de propósito (credencial padrão de debug, não é segredo). Apagar ou regenerar faz o Android recusar a atualização por cima da versão instalada.
- **Sem segredo no repositório.** O jogo é offline e não precisa de chave.
- **Pode reorganizar o código** quando ajudar (juntar o que se repete, extrair, renomear), com a suíte inteira verde antes e depois. Apagar teste ou asset: dizer o motivo no commit e ao dono.
- **A regra do jogo mora em `game/`**, sem import de widget, para continuar testável sem tela.

## 2. Código: convenções, armadilhas e lógica central
**Convenções** (conferidas em 2026-12-13):
- Texto de UI em português (pt-BR); código e comentários em português.
- Cores só em `Cores` (`app/lib/theme/cores.dart`).
- Estado de tela com `StatefulWidget`; a partida é um objeto de Dart puro (`Partida`), repintado por `ValueNotifier` (sem `setState` por quadro).
- Pacotes: o SDK do Flutter, `shared_preferences` (jogo salvo, recordes, estrelas da campanha, interruptor do som) e `audioplayers` (sons gerados em código, sem arquivos).

**Armadilhas que valem hoje:**
- **`Mundo.carregar` sem cache do `rootBundle`** (v0.2.0 e v0.4.0): com cache, um 2º `testWidgets` do mesmo arquivo herda um Future de outra zona de tempo falso que nunca completa. Nos testes, carregar do arquivo (`test/ajuda.dart`). E botão que depende do mapa lê o `Mundo?` já carregado no estado, não um `FutureBuilder` novo (nasce desabilitado por um quadro quando o salvo carrega depois).
- **O `build` da `JogoScreen` só roda com `setState`** (o quadro repinta só o mapa e quem ouve `_quadro`). O que muda sozinho durante o jogo e aparece fora do mapa precisa de `ListenableBuilder` em `_quadro` ou de `setState` no quadro em que mudou: seleção que some porque o país foi conquistado ficava com a faixa "toque no destino" na tela (v0.17.1).
- **Estado da tela é por partida:** tudo o que a `JogoScreenState` guarda de uma partida (relógio do alerta, contagem anterior dos sons, tempo jogado, seleção, `Efeitos`) volta ao começo em `_reiniciar`. O "Jogar de novo" herdava o relógio da partida velha e o alerta ficava mudo por minutos (v0.17.1).
- **Som por diferença de contagem:** `_sons()` compara com o quadro anterior, que começa nulo; o 1º quadro de uma partida nova ou retomada não toca conquista (v0.17.1).
- **Origem do arrasto = onde o dedo encostou:** o `onScaleStart` só chega depois de o dedo andar alguns pixels e traz a posição já deslocada; a decisão "começou em país meu?" usa o `Listener.onPointerDown` (`_toqueInicial`). Em teste de gesto, `moveTo` pula longe e expõe isso (v0.3.1).
- **Prévia do painel de jogadores:** o diálogo vive no `Overlay`, fora do `RepaintBoundary` da tela; para fotografar, envolver o `MaterialApp` inteiro (v0.3.0).
- **Testes de regra com IA desligada:** em `partida_test.dart`, `nova()` desliga `iaAtiva` e `diplomaciaAtiva`; quem precisa delas liga de propósito. Com voo lento, esquadrões de IA mantêm `esquadroes` não vazio e atrasam o "pouso" que `ateChegar` espera (v0.3.0).
- **Voo lento + IA:** com os aviões a 16,25 unidades/s (`kVelocidadeAviao`), uma IA pode atacar o alvo no meio do voo de um teste; use `partida.iaAtiva = false` quando o teste precisa de um alvo parado (v0.2.0).
- **Stack da `JogoScreen`:** tem de ser `StackFit.expand`, e a barra do topo vai em `Positioned`. Sem isso o mapa encolhe para a faixa do HUD quando o aviso de início some. Teste de gesto tem de começar a partida pelo toque, não por `partida.iniciar` (v0.1.1).
- **Toque sob o HUD:** os botões do topo cobrem o mapa. Em teste de gesto, comece o arrasto longe do canto superior (v0.1.0).
- **Animação sem fim:** o `Ticker` da partida nunca termina, então `pumpAndSettle` trava. Nos testes, `pump` com duração fixa (v0.1.0).
- **Texto no teste headless vira quadrado preto** (sem fonte). A prévia em PNG serve para forma, cor e posição, não para ler números.
- **Fim do arrasto:** `onScaleEnd` dispara também quando entra um segundo dedo; só se envia com `pointerCount == 0` (v0.1.0).

**Lógica central:**
- **Menu em passos e escolhas (v0.11.0, pedido do dono):** NOVO JOGO abre 4 passos: (1) jogadores 2/3/4/6/9/12/15 e nível, (2) cor/ícone (15 identidades; a do jogador troca de lugar com a de quem a teria, `Cores.escolher`) e aviões bônus, (3) modo Simples ou Realista e, no Realista, a neblina, (4) duração e JOGAR. A velocidade dos aviões novos (`Config.producao`, vale para todos) saiu do menu na v0.15.0 e é o botão `producao` no topo do jogo. A confirmação de apagar o salvo vem no JOGAR (e ao abrir uma missão ou o desafio do dia). Até 15 jogadores (`kMaxAdversarios` 14).
- **Modo Economia (em simulação, ramo `economia-sim`; skills `modo-economia` e `mercado-mundial`):** terceiro modo, nasce do Realista (tipos, neblina, número com defesa) com dinheiro, Fábrica/Infraestrutura/Educação e dívida, sem alcance (`economia.dart`, parte de `partida.dart`, tudo atrás de `economia`). Sem tela e fora do menu: nada vai para o jogo antes da aprovação do dono por fase. Plano e resultados das simulações em `docs/ECONOMIA_PLANO.md`.
- **Modo Realista (v0.14.0, pedido do dono; skill `modo-realista`):** escolhido no passo 3 do NOVO JOGO ao lado do modo Simples (o de sempre, territórios iguais). 3 tipos de território (`tipos.dart`): Potência ×1,3 produção, Comum ×1, Remoto ×0,6 produção e ×1,4 defesa, por lista fixa de países; o número no mapa já inclui a defesa (basta superá-lo). **Sem tratado de paz e sem punição de traição** (tirados em 14/12/2026): só aliado, neutro e inimigo; a IA declara guerra rara a aliado fraco. **Melhorias (v0.14.0):** com um país seu marcado, o botão ⬆ do topo abre Fortaleza (defesa ×1,5), Porto (produção ×1,5), Aeroporto (aviões ×1,5 mais rápidos) e Depósito (limite 99→150); as três primeiras custam 30, 60 e 100 na ordem de compra no mesmo país, o Depósito 150 fixo; o custo é dividido por igual entre todos os países do jogador (v0.14.1); conquistar o país apaga as melhorias; a IA compra (fácil 25%, normal 50%, difícil 90% das jogadas, guardando 30 aviões); com as compras a ordem dos níveis continua (duelo de 14/12/2026, 16 sementes, 420 s: difícil × normal 16 a 0, normal × fácil 16 a 0), e o difícil termina com ~38 melhorias por partida, o que ainda não foi sentido contra um humano. **Sinal de aliado** no mapa (bolinha azul com visto); sem selos P/R. **Sons e vibração (v0.17.0):** `Som` (`services/som.dart`), interruptor no menu. **Campanha (v0.16.0, skill `campanha`):** botão CAMPANHA, 7 missões por região, vitória só do jogador, estrelas por tempo, Jogadores pulsa quando só falta guerra a aliado; IAs e jogador ficam só na região (`Partida.naRegiao`: país de fora não recebe aviões e, na tela, conta como mar) e o mapa mostra só a região: a tela abre enquadrada nela (`Mundo.caixaDaRegiao`, `Camera.enquadrar`), o resto do mundo nem é desenhado (`Partida.aparece`) e o botão Continentes some (pedido do dono, v0.17.2). A missão do mundo todo continua com o mapa inteiro. **v0.15.0:** neblina de guerra opcional (escolhida no menu, só Realista; skill `modo-realista` §1c).
- **Controles do jogo (v0.15.0, pedido do dono):** segurar o dedo **0,9 s** (`kTempoSegurar`; mais que o padrão para não confundir com arrasto) num país seu abre "100% / 50%" dos aviões e depois toca-se no destino (o arrasto continua mandando tudo); alerta de ataque = só o contorno vermelho piscando nos países seus com aviões inimigos a caminho e, **bem pequenos no canto de baixo do mapa**, os segundos até chegar (`Partida.ataquesA`; sem faixa nem texto); a velocidade dos aviões novos (produção) é um botão ao lado da velocidade, no topo; fim da partida com gráfico de territórios por facção. **Modo automático (v0.18.0, pedido do dono):** botão do topo (`Key('automatico')`, escuro = ligado). Ligado, tocar num país seu chama `Partida.distribuir`: os aviões dele vão em duas metades para os 2 países seus com menos aviões (contando os seus já a caminho deles, para tocar de novo espalhar); o ímpar vai para o mais fraco e, com um só outro país, vai tudo para ele. Arrastar e segurar continuam iguais (segurar marca o país, e é assim que se usa o ⬆ de melhorias com o automático ligado). Ao ligar, uma faixa explica o modo por 4 s de relógio. O modo continua ligado no Jogar de novo e não vai no jogo salvo. Motivo do dono: ajuda quando há muitos países e alguns com aviões demais.
- **Pontuação, recordes e partidas rápidas (v0.12.0; skill `pontuacao-recordes`):** `calcularPontos`; 10 melhores em `recordes_v1`; duração no passo 4 (sem limite, 10 min, Relâmpago 5 min; no fim vence quem tem mais mundo); Desafio do dia (`Config.doDia`).
- **Convite de IA (v0.11.1, pedido do dono):** pausa o jogo até responder (volta a correr só se foi o convite que pausou); cartão pequeno no canto de baixo e territórios do convidante pulsando em amarelo. O painel Jogadores não tem mais as frases de aliança e de chance.
- **Alianças dinâmicas (v0.11.0, pedido do dono):** eliminado sai da aliança na hora (`_recontar`), a vaga fica livre e o painel o lista só no rodapé "Eliminados"; a IA aliada sai da aliança raramente (`kChanceSairAlianca` 4% por rodada de diplomacia, aviso "saiu da aliança") e pode aliar-se de novo. Convite pendente de IA cai se a aliança dela passa a ter inimigo do jogador.
- **Fim do jogo** (v0.9.0, pedido do dono; `Partida._recontar`): **vitória** quando **não resta nenhum inimigo vivo**: só o jogador e os aliados têm território (ou aviões em voo), mesmo com territórios neutros livres e mesmo que o jogador só tenha parte (regra mudada em 14/12/2026, v0.14.0; antes exigia todos os territórios, neutros inclusive); **derrota** quando o jogador fica sem território (aviões dele em voo não o salvam). A vitória é checada antes: se os aliados têm tudo, vale mesmo sem território do jogador. Um rival não aliado vivo impede a vitória. A tela final diz "Você conquistou o mundo!" (sem aliado vivo, mesmo com neutros sobrando), "Você e seus aliados conquistaram o mundo!" (com aliado vivo) ou "Você perdeu todos os seus territórios"; o jogo salvo é apagado. Antes (até a v0.8.0) a vitória era eliminar todos os rivais, aliados inclusive.
- **Painel Jogadores** (v0.8.0, `jogadores_panel.dart`): abrir o painel **pausa o jogo, e ele continua pausado ao fechar** até tocar em continuar (aviso "Jogo pausado"). Uma linha por jogador sozinho ou por aliança, com os membros **em colunas lado a lado** (ícone, nome, territórios, aviões). À direita, o estado (**Aliado**, **Em guerra**, **Inimigo** = jogador que está numa aliança de outros, **Neutro**) e os botões: aliados têm **Reforços** e **Guerra** (que rompe a aliança); os demais têm **Aliar-se** e **Guerra** (a guerra vale para a aliança inteira da linha). Não há mais diálogo ao tocar no jogador.
- **Reforços de aliados** (v0.8.0, `Partida.pedirReforcos`): cada aliado vivo manda, de uma vez, parte dos aviões parados (fácil 50%, normal 40%, difícil 30%, de `Dificuldade.reforcoAliado`; só territórios dele com 6+ aviões e sem ataque a caminho; abaixo de 8 aviões não manda) para o território do jogador que mais precisa: o de maior falta contra ataque a caminho, ou, sem ameaça, o de menos aviões. O mesmo aliado só atende de novo depois de 30 s de jogo (`kEsperaReforco`). Respostas: enviou, aguarde, sem aviões, sem destino, sem aliados.
- **Níveis das IAs** (skill `niveis-ia`; enum `Dificuldade`): fácil decide a cada ~9 s, hesita em 40% das jogadas, produz 60%, ataca só com a maior base e sem margem; normal (suavizado na v0.8.0: o dono achou o de antes tão duro quanto o difícil) decide a cada ~5 s, hesita em 20%, produz 80%, junta origens, margem 3; difícil decide a cada ~1,3 s, quase sem ruído, margem 2, produz 100% e **defende** (reforça a tempo o território que vai ser atacado, não usa como origem território ameaçado e prefere como alvo quem a ataca). O difícil não ganha aviões de graça: produz o mesmo que o jogador. Medido por duelos entre níveis (v0.7.0, com o normal antigo: difícil × normal 23 a 1; normal × fácil 24 a 0; 24 sementes, 420 s; com o normal da v0.8.0: 15 a 1 e 16 a 0, 16 sementes) e pelo crescimento sozinho aos 120 s (fácil ~7 territórios, normal ~14, difícil ~27) e coberto por `inteligência por nível` em `partida_test.dart`. O que não funcionou (prever a produção do alvo, remanejar o interior, evacuar) está em `IMPOSSIVEL.md`.
- **Começar a partida** (v0.7.0): tocar num país antes de começar só o marca (anel e "Começar em X?" com Começar e Cancelar); quem inicia é o botão Começar. Antes, qualquer toque no mapa iniciava o jogo, e toques perdidos depois de escolher um continente começavam o jogo sem o jogador.
- **Pausa automática** (v0.7.0): o jogo retomado pelo botão Retomar abre pausado; ao sair do app (`AppLifecycleState` diferente de `resumed`) o jogo pausa e continua pausado ao voltar, até tocar em continuar.
- **Remanejar tropas** (v0.7.0): o destino de um arrasto ou de um toque pode ser um país seu. Arrastar de A e soltar em B (seu) manda as tropas de A para B (seta verde); arrastar por A, B e soltar em C (de fora) ataca C com A e B. Por toque: tocar num país seu o marca e tocar em qualquer outro país (inclusive seu) manda os aviões; vários origens só pelo arrasto.
- **Aviões bônus** (v0.6.0): o menu oferece 0, +25, +50 ou +100 (padrão +25; v0.18.3) aviões a mais no país inicial do jogador (`Config.bonusAvioes`, somado em `Partida.iniciar`); as IAs começam com 25. Fica no jogo salvo (`bon`).
- **Continentes** (v0.5.0): botão no topo abre a `ContinentesBar` (6 botões quadrados, cada um com o mapa recortado do continente). Tocar num continente fecha a barra e anima a câmera (0,7 s, `_AnimacaoCamera` no ticker) até enquadrar a janela dele na tela inteira abaixo dos botões do topo; um arrasto do dedo cancela a animação. As janelas (`Mundo.vistas`) vêm de `VISTAS` em `gerar_mapa.py` (caixas de lon/lat projetadas): janela, e não a caixa dos territórios, porque a Rússia é Europa no Natural Earth mas vai até o Pacífico. América do Norte inclui a Central e o Caribe. Mexer numa janela é mexer no script e regerar (os territórios saem idênticos, então os jogos salvos continuam valendo).
- **Retomar** (v0.4.0, no estilo do Mateflow): o jogo em andamento vai para `shared_preferences` (`JogoSalvo`, chave `jogo_salvo_v1`) a cada 5 s de jogo, ao sair da tela e quando o app vai para segundo plano; jogo acabado apaga o salvo. O conteúdo é `Partida.toJson()` mais `jogado` (segundos de jogo de verdade: sem pausa, sem painel aberto e sem contar a velocidade escolhida), `dom` (fração do mundo em área, `Partida.dominio`) e `vel`. O menu mostra o cartão verde RETOMAR com "N min jogados · P% do mundo" quando há salvo; NOVO JOGO com salvo pergunta antes, porque apaga. `Partida.deJson` devolve nulo se o mapa mudou (`assinaturaDe`), a versão é outra ou o dado está quebrado; nesse caso o menu descarta o salvo. O gerador aleatório não é salvo (a IA retomada segue outra sequência).
- **Dois jeitos de atacar** (`JogoScreenState`, v0.3.1): arrastar (seta) ou tocar. No toque (melhoria nossa sobre o State.io), tocar em país seu o marca (`selecao`, anel branco), tocar de novo nele desmarca, tocar em qualquer outro país (inimigo, neutro, aliado ou outro seu) manda para lá os aviões do marcado (`Partida.enviar`) e limpa a seleção, e tocar no oceano limpa. Aliado e país seu recebem reforço. Começar um arrasto descarta a seleção. País marcado que é conquistado sai da seleção (e a faixa some).
- **Diplomacia** (`Partida`; detalhes e receitas na skill `diplomacia-aliancas`): relações neutra, aliada ou em guerra. `aliancas` guarda conjuntos de 2 a 3 facções (`kMaxAlianca`); `declararGuerra` é simétrica e, entre aliados, tira só quem declarou. `propor(de, para)`: cada membro da aliança do alvo decide; se o proponente (força da aliança dele, `forcaGrupo`: aviões parados mais voando) é mais forte, aceita; se não é, recusa com a chance `exigeAvioes` do nível (fácil 40%, normal 60%, difícil 80%) e aceita nas demais. Recusado, o jogador espera 20 s para insistir com o mesmo. Aliança desfaz a guerra entre os novos aliados. A IA nunca ataca aliado (`alvoDaIA`), prioriza quem está em guerra com ela (−20) e, menos, aliados dos inimigos (−8); a guerra não aumenta a frequência. Tropas a território de aliado reforçam. As IAs se aliam entre si (o proponente precisa ter a aliança mais forte) e convidam o jogador (`pedido`, 25 s; ele decide sem a regra dos aviões); uma dupla pode convidar o terceiro (o cartão diz "Azuis e Verdes convidam você para a aliança deles"), e ninguém convida em nome de aliança com alguém em guerra com o jogador. O nível manda no convite: fácil convida a partir de 8 s, normal 25 s, difícil 60 s, com rodadas e chances decrescentes (`Dificuldade`). O fim do jogo está no bullet "Fim do jogo", acima.
- `Partida.enviar` manda `floor(tropas)` de cada origem e deixa a fração; chegada em território alheio só conquista com mais aviões que a defesa.
- A produção do `avancar` roda antes das chegadas do mesmo quadro: por isso, nos testes, os números no instante do pouso são exatos.
- `Mundo.ondeToca`: o menor país que contém o ponto vence (Lesoto dentro da África do Sul); sem acerto, vale a âncora mais próxima dentro da tolerância (dedo em país pequeno).
- **Países pequenos são juntados** em `gerar_mapa.py`: menor que a **Bolívia** (`PAIS_REFERENCIA`; o dono trocou o Paraguai pela Bolívia em 2026-12-14, "países do tamanho da Bolívia pra mais") vira parte do vizinho de maior fronteira comum, e as arestas comuns somem (`unir`) para não aparecer linha por dentro do território; enclave (Lesoto) é descartado. Ilha sem vizinho só é jogável se o grupo tiver 1/4 da área da Bolívia e o maior anel passar de `MIN_AREA` (as Kerguelen ficam só no desenho). Resultado: 100 territórios, 37 jogáveis. Mudar a régua muda índices e a assinatura do mapa: o menu descarta o jogo salvo de outro mapa.
- `Mundo.indiceDe(id)` aceita o id de qualquer país: devolve o território que o contém (nos testes, `LSO` e `ZAF` dão o mesmo índice).

## 3. Verificação local
Pelo `PROTOCOLO_VPS.md` (um `flutter` por vez, em segundo plano com log), em `app/`:
```bash
/root/flutter/bin/flutter analyze lib/ test/
/root/flutter/bin/flutter test --concurrency=1
python3 scripts/guarda_docs.py        # na raiz; tem de imprimir "ok"
```
**Prévia em PNG** (sem emulador): teste temporário `test/_previa_test.dart` que desenha o `MapaPainter` num `PictureRecorder`, converte com `toByteData(rawRgba)` dentro de `tester.runAsync`, monta o PNG em Dart puro, imprime em base64 (linhas `PNGB64:`) e o Python decodifica no scratchpad; abrir com o Read e apagar o teste. Funcionou em 2026-12-13 (uma captura por processo). Para ver de perto, mudar `Camera.zoomEm`.

## 4. Versão e publicação
- **Versão nos dois lugares:** `app/pubspec.yaml` (`X.Y.Z+N`, o `+N` sempre cresce) e `app/lib/util/versao.dart` (`kVersao`). O `versao_test` e o guarda de docs travam a igualdade.
- **CI:** `.github/workflows/build-apk.yml` compila o APK universal a cada push em `app/**` (ou no próprio workflow) e publica no release rolling `ci-latest`. Guarda cache do Gradle e do Flutter e tenta o build até 3 vezes, porque a rede do Gradle (erro 429 do Maven) já derrubou dois builds. Push só de docs, skills e scripts não dispara a CI.
- **Release:** `scripts/release.sh vX.Y.Z "nota"` corta a versão nomeada, com o asset de nome fixo `hello-world.apk` (link perene em `releases/latest/download/`). O script recusa publicar, sem criar nada, se a versão não é a do `pubspec.yaml`, se o último commit do app não está no `origin/main`, se a CI dele não terminou com sucesso ou se o APK de `ci-latest` é idêntico ao do último release: é o que impede o APK velho com nome novo. A skill `publicar-conquista` tem a ordem.
- **Autorização:** com o repositório remoto criado, fechar o ciclo (commit, push, release, link) sem pedir, como nos outros apps. Remoto: `viniciostristao1/hello_world` (público, criado em 2026-12-13).
- Commit sempre com `git add` pelos caminhos, nunca `-A`.

## 5. Pronto (Definition of Done)
- [ ] `flutter analyze lib/ test/` sem avisos e a suíte inteira verde (um comando por vez).
- [ ] Mudou tela ou desenho: prévia em PNG conferida.
- [ ] Mudou regra: teste novo em `test/partida_test.dart` (primeiro o que falha, depois o conserto).
- [ ] Versão nos dois lugares, `ATUALIZACOES.md` e `APRENDIZADOS.md` (topo) em dia.
- [ ] §7 deste arquivo atualizado e `python3 scripts/guarda_docs.py` imprimindo "ok".
- [ ] Erro que custou caro: lição de uma linha no §2, no mesmo commit da correção.
- [ ] Correção que o dono teve de pedir: entrada no `APRENDIZADOS.md` (o diário também mede a qualidade).

## 6. Canal externo
Não se aplica. Pergunta ao dono vai na conversa e, se ficar em aberto, no §7.

## 7. Estado atual (2026-12-15)
- A versão `0.18.4+29` está **publicada** (2026-12-15, release `v0.18.4`) em `viniciostristao1/hello_world` (público); a `0.8.0+10` não teve release próprio.
- **Testes:** 198 verdes em 11 arquivos de `app/test/` (`flutter test --concurrency=1`, ~55 s), `analyze` limpo, guarda de docs "ok" (conferidos em 2026-12-15).
- **Auditoria de 2026-12-14** (`docs/auditoria/AUDITORIA_2026-12-14.md`): 7 bugs corrigidos com teste, travas no `release.sh`, cache e novas tentativas na CI, docs e skills acertados com o código.
- **Jogável (conferido por teste e prévia em PNG, não em aparelho):** começar com confirmação, arrastar e tocar para mandar aviões (ataque, reforço a aliado, remanejar para país seu), segurar 0,9 s para 100%/50%, zoom e arrasto do mapa, Continentes, Retomar com pausa automática, 2 a 15 jogadores em 3 níveis, aviões bônus, diplomacia, velocidade 0,25× a 3× (no passo 4 do NOVO JOGO e no topo, lembrando a última), modo Realista (tipos, melhorias, neblina), pontuação e recordes, Relâmpago e desafio do dia, campanha de 7 missões, sons e vibração, modo automático, fim do jogo com gráfico.
- **Não conferido:** nada foi visto em aparelho real (sons, vibração, segurar 0,9 s, modo automático, pulso do botão Jogadores, neblina, gráfico do fim, botão de melhorias, sensação do arrasto, desempenho), o salvamento quando o Android mata o app, e a dificuldade contra um humano (níveis medidos só IA × IA, inclusive no Realista com melhorias); as missões 2 e 3 começam sem país neutro (4 países, você e 3 IAs) e ninguém jogou para ver se são vencíveis.
- **Missão limitada à região (v0.17.2, "pode limitar a missão à região" e "o mapa poderia ter um zoom naquela região e o demais nem aparecer", 14/12/2026):** o jogador só manda aviões para países da região, como as IAs, e o mapa abre enquadrado nela, sem o resto do mundo. Conferido por teste e prévia em PNG, não em aparelho. Um jogo salvo de antes em que ele já tinha país de fora continua, mas esse país não aparece mais.
- **Decisões minhas na v0.9.0, a confirmar com o dono:**
  - derrota é imediata ao ficar sem território, mesmo com aviões do jogador em voo (o dono escreveu "meus territórios");
  - as IAs não sabem da regra de vitória: não "correm" para fechar o mapa nem tentam impedir a vitória de uma aliança.
- **Decisões minhas na v0.8.0, a confirmar com o dono:**
  - o normal ficou entre o fácil e o antigo normal (14 territórios aos 2 min, contra 26 antes e 7 do fácil); se ainda parecer duro, é só `Dificuldade.normal`;
  - o painel de jogadores fica pausado depois de fechar (não retoma sozinho), como o retomar e a saída do app;
  - **Reforços:** só o jogador pede; os aliados mandam 30% a 50% dos aviões parados (conforme o nível) para o território mais ameaçado ou mais fraco, e só atendem de novo depois de 30 s; vale para todos os aliados de uma vez;
  - "Inimigo" = jogador numa aliança de outros (a leitura que fiz do "inimigo é quando já houver aliança com outros jogadores"); "Em guerra" = guerra declarada;
  - mantive **Aliar-se** como botão da linha (sem o diálogo antigo não haveria como propor aliança) e dei **Guerra** também aos aliados (rompe a aliança), para poder romper uma aliança.
- **Decisões minhas na v0.7.0, a confirmar com o dono:**
  - o fácil ficou bem mais lento que o antigo (decide a cada ~9 s, hesita em 40%, produz 60%): sozinho chega a ~7 territórios em 2 min contra ~14 do normal; se achar fraco demais, é só `Dificuldade.facil`;
  - o difícil não ganha aviões de graça, só inteligência (defesa e retaliação);
  - tocar num país seu depois de marcar outro é o destino (remanejar); vários origens só pelo arrasto.
- **Decisões minhas anteriores, ainda a confirmar:** diplomacia (fácil 40% e normal 60% de exigência de aviões, convites a partir de 8 s e 25 s, espera de 20 s depois de recusa, "mais aviões" = aliança inteira); Continentes (a barra se fecha ao escolher, a Rússia conta como Ásia no zoom, miniaturas estáticas); Retomar (percentual = área, minutos = tempo de jogo de verdade, só jogo em andamento, NOVO JOGO apaga o salvo); neblina com alcance de 330 unidades de mapa; jogo deitado, vitória = emblemas simples.
- **Modo Economia (15/12/2026):** plano em `docs/ECONOMIA_PLANO.md`; regras das fases 1 e 2 no motor, sem tela, no ramo `economia-sim` (12 testes em `economia_test.dart`, suíte do ramo verde, Simples e Realista sem mudança). O dono tirou o alcance (a Infraestrutura acelera os aviões) e deu +10% de aviões à Educação; com as regras de hoje, ~13 a 15 min de partida com 4 a 6 IAs normais. Falta a tela da fase 1.
- **Pendências do dono:** jogar a versão e dizer o que ajustar.

## 8. O jogo (referência)
**O que é:** guerra por territórios no mapa-múndi. Cada país é um território que produz tropas; você arrasta de um país seu até outro e as tropas voam em aviõezinhos; passando da defesa, o país é seu. As regras estão no `ARQUITETURA.md`.

**Público:** o dono (jogador casual de celular); sem login, sem internet, sem anúncios.

**Técnico:** Flutter (Dart `^3.12.2`), Android, offline; `CustomPainter` desenha o mapa e os aviões; mapa de países do Natural Earth 50m em `app/assets/mundo.json` (~841 KB).

**Estrutura** (conferida com `ls` em 2026-12-14):
```
AGENTS.md CLAUDE.md README.md ARQUITETURA.md PROTOCOLO_VPS.md APRENDIZADOS.md ATUALIZACOES.md IDEIAS.md IMPOSSIVEL.md
.claude/skills/  publicar-conquista  campanha  diplomacia-aliancas  modo-realista  niveis-ia  pontuacao-recordes  modo-economia  mercado-mundial
.github/workflows/build-apk.yml
scripts/   gerar_mapa.py  guarda_docs.py  release.sh
app/       pubspec.yaml  assets/{mundo.json,fundo_menu.jpg}  android/ (ícone: res/mipmap-*, drawable-xxxhdpi, mipmap-anydpi-v26)  lib/  test/
app/lib/   main.dart  game/{partida,economia,tipos,campanha,pontuacao}.dart  models/{mundo,continente}.dart  services/{jogo_salvo,recordes,progresso_campanha,som}.dart  theme/  util/
app/lib/features/jogo/  jogo_screen  mapa_painter  jogadores_panel  continentes_bar  camera  desenho      features/menu/menu_screen
docs/      logo_hello_world.png (arte do logo, do dono, 2026-12-13)  auditoria/  aprendizados/  atualizacoes/
app/test/  ajuda  mundo  partida  realista  economia  campanha  efeitos  jogo_screen  menu  jogo_salvo  recordes  versao  (_test.dart); sim/economia_sim.dart (simulação, fora da suíte)
```

**Ambiente:** Flutter em `/root/flutter` (rodar como root avisa, mas funciona); CI com Flutter 3.44.7 e Java 17.
