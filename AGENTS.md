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
| [`diplomacia-aliancas`](.claude/skills/diplomacia-aliancas/SKILL.md) | A diplomacia mistura pedidos do dono, números por nível e decisões minhas; mexer sem mapa quebra testes estatísticos | pedido de regra, número ou texto de aliança, guerra ou convite; bug nelas | ler as regras ([dono] × [minha]) → escrever o teste → mudar `Partida` → suíte inteira → docs | §2 (Diplomacia) e `ARQUITETURA.md` |

## 1. Regras de ouro
- **Só esta pasta** (`/root/conquista_mundo/`): o trading mexe com dinheiro real, e os outros apps têm repositório e regras próprios.
- **Fidelidade ao State.io é o alvo.** Arrastar de um país seu até outro manda todas as tropas em aviões, com a seta indicando o destino antes de soltar. Mudança que afasta disso é decisão do dono, não minha. O que o jogo tem de diferente de propósito: o mapa é o mundo inteiro.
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
- Pacotes: o SDK do Flutter e `shared_preferences` (jogo salvo do botão Retomar).

**Armadilhas que valem hoje:**
- **`Mundo.carregar` sem cache do `rootBundle`** (v0.4.0): com cache, um 2º teste do mesmo arquivo herdava um Future de outra zona de tempo falso que nunca completava. E botão que depende do mapa lê o `Mundo?` já carregado no estado, não um `FutureBuilder` novo (nasce desabilitado por um quadro quando o salvo carrega depois).
- **Origem do arrasto = onde o dedo encostou:** o `onScaleStart` só chega depois de o dedo andar alguns pixels e traz a posição já deslocada; a decisão "começou em país meu?" usa o `Listener.onPointerDown` (`_toqueInicial`). Em teste de gesto, `moveTo` pula longe e expõe isso (v0.3.1).
- **Prévia do painel de jogadores:** o diálogo vive no `Overlay`, fora do `RepaintBoundary` da tela; para fotografar, envolver o `MaterialApp` inteiro (v0.3.0).
- **Testes de regra com IA desligada:** em `partida_test.dart`, `nova()` desliga `iaAtiva` e `diplomaciaAtiva`; quem precisa delas liga de propósito. Com voo lento, esquadrões de IA mantêm `esquadroes` não vazio e atrasam o "pouso" que `ateChegar` espera (v0.3.0).
- **`rootBundle` guarda o carregamento em cache:** num 2º `testWidgets` do mesmo arquivo, o `Mundo.carregar()` herda um Future de outra zona de tempo falso e nunca completa. Um teste só por arquivo que carrega o mapa pela tela, ou carregar do arquivo (`test/ajuda.dart`) (v0.2.0).
- **Voo lento + IA:** com os aviões a 65 unidades/s, uma IA pode atacar o alvo no meio do voo de um teste; use `partida.iaAtiva = false` quando o teste precisa de um alvo parado (v0.2.0).
- **Stack da `JogoScreen`:** tem de ser `StackFit.expand`, e a barra do topo vai em `Positioned`. Sem isso o mapa encolhe para a faixa do HUD quando o aviso de início some. Teste de gesto tem de começar a partida pelo toque, não por `partida.iniciar` (v0.1.1).
- **Toque sob o HUD:** os botões do topo cobrem o mapa. Em teste de gesto, comece o arrasto longe do canto superior (v0.1.0).
- **Animação sem fim:** o `Ticker` da partida nunca termina, então `pumpAndSettle` trava. Nos testes, `pump` com duração fixa (v0.1.0).
- **Texto no teste headless vira quadrado preto** (sem fonte). A prévia em PNG serve para forma, cor e posição, não para ler números.
- **Fim do arrasto:** `onScaleEnd` dispara também quando entra um segundo dedo; só se envia com `pointerCount == 0` (v0.1.0).

**Lógica central:**
- **Aviões bônus** (v0.6.0): o menu oferece +10, +20, +30 ou +50 (padrão +10) aviões a mais no país inicial do jogador (`Config.bonusAvioes`, somado em `Partida.iniciar`); as IAs começam com 25. Fica no jogo salvo (`bon`).
- **Continentes** (v0.5.0): botão no topo abre a `ContinentesBar` (6 botões quadrados, cada um com o mapa recortado do continente). Tocar num continente fecha a barra e anima a câmera (0,7 s, `_AnimacaoCamera` no ticker) até enquadrar a janela dele na tela inteira abaixo dos botões do topo; um arrasto do dedo cancela a animação. As janelas (`Mundo.vistas`) vêm de `VISTAS` em `gerar_mapa.py` (caixas de lon/lat projetadas): janela, e não a caixa dos territórios, porque a Rússia é Europa no Natural Earth mas vai até o Pacífico. América do Norte inclui a Central e o Caribe. Mexer numa janela é mexer no script e regerar (os territórios saem idênticos, então os jogos salvos continuam valendo).
- **Retomar** (v0.4.0, no estilo do Mateflow): o jogo em andamento vai para `shared_preferences` (`JogoSalvo`, chave `jogo_salvo_v1`) a cada 5 s de jogo, ao sair da tela e quando o app vai para segundo plano; jogo acabado apaga o salvo. O conteúdo é `Partida.toJson()` mais `jogado` (segundos de jogo de verdade: sem pausa, sem painel aberto e sem contar a velocidade escolhida), `dom` (fração do mundo em área, `Partida.dominio`) e `vel`. O menu mostra o cartão verde RETOMAR com "N min jogados · P% do mundo" quando há salvo; JOGAR com salvo pergunta antes, porque apaga. `Partida.deJson` devolve nulo se o mapa mudou (`assinaturaDe`), a versão é outra ou o dado está quebrado; nesse caso o menu descarta o salvo. O gerador aleatório não é salvo (a IA retomada segue outra sequência).
- **Dois jeitos de atacar** (`JogoScreenState`, v0.3.1): arrastar (seta) ou tocar. No toque, tocar em país seu o marca/desmarca (`selecao`, anel branco), tocar em qualquer outro país manda para lá todos os aviões dos marcados (`Partida.enviar`) e limpa a seleção, e tocar no oceano limpa. O destino pode ser inimigo, neutro ou aliado (aliado reforça). Começar um arrasto descarta a seleção. Território conquistado sai da seleção. Reforçar território *seu* é só pelo arrasto (tocar nele marca de novo).
- **Diplomacia** (`Partida`; detalhes e receitas na skill `diplomacia-aliancas`): relações neutra, aliada ou em guerra. `aliancas` guarda conjuntos de 2 a 3 facções (`kMaxAlianca`); `declararGuerra` é simétrica e, entre aliados, tira só quem declarou. `propor(de, para)`: cada membro da aliança do alvo decide; se o proponente (força da aliança dele, `forcaGrupo`: aviões parados mais voando) é mais forte, aceita; se não é, recusa com a chance `exigeAvioes` do nível (fácil 40%, normal 60%, difícil 80%) e aceita nas demais. Recusado, o jogador espera 20 s para insistir com o mesmo. Aliança desfaz a guerra entre os novos aliados. A IA nunca ataca aliado (`alvoDaIA`), prioriza quem está em guerra com ela (−20) e, menos, aliados dos inimigos (−8); a guerra não aumenta a frequência. Tropas a território de aliado reforçam. As IAs se aliam entre si (o proponente precisa ter a aliança mais forte) e convidam o jogador (`pedido`, 25 s; ele decide sem a regra dos aviões); uma dupla pode convidar o terceiro (o cartão diz "Azuis e Verdes convidam você para a aliança deles"), e ninguém convida em nome de aliança com alguém em guerra com o jogador. O nível manda no convite: fácil convida a partir de 8 s, normal 25 s, difícil 60 s, com rodadas e chances decrescentes (`Dificuldade`). Vitória segue sendo eliminar todos os rivais, aliados inclusive.
- `Partida.enviar` manda `floor(tropas)` de cada origem e deixa a fração; chegada em território alheio só conquista com mais aviões que a defesa.
- A produção do `avancar` roda antes das chegadas do mesmo quadro: por isso, nos testes, os números no instante do pouso são exatos.
- `Mundo.ondeToca`: o menor país que contém o ponto vence (Lesoto dentro da África do Sul); sem acerto, vale a âncora mais próxima dentro da tolerância (dedo em país pequeno).
- **Países pequenos são juntados** em `gerar_mapa.py`: menor que o Paraguai (`PAIS_REFERENCIA`) vira parte do vizinho de maior fronteira comum, e as arestas comuns somem (`unir`) para não aparecer linha por dentro do território; enclave (Lesoto) é descartado. Ilhotas sem vizinho com maior anel abaixo de `MIN_AREA` (14 unidades²) ficam só no desenho (`jogavel: false`).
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
- **CI:** `.github/workflows/build-apk.yml` compila o APK universal a cada push em `app/**` e publica no release rolling `ci-latest`. Push só de docs, skills e scripts não dispara a CI.
- **Release:** `scripts/release.sh vX.Y.Z "nota"` corta a versão nomeada, com o asset de nome fixo `hello-world.apk` (link perene em `releases/latest/download/`). A skill `publicar-conquista` tem a ordem.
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

## 7. Estado atual (2026-12-13)
- A versão `0.6.0+8` foi enviada ao GitHub e **publicada em 2026-12-13** a pedido do dono ("pode pushar tudo quando pronto"): release `v0.6.0`, APK baixado e aberto como zip (mapa e arte do menu dentro, 3 ABIs) (`viniciostristao1/hello_world`, público); **v0.3.1 publicada em 2026-12-13** (APK baixado e aberto como zip; a v0.1.0 tinha o mapa preso numa faixa do topo; APK universal de 42,6 MB, arm64-v8a + armeabi-v7a + x86_64, com o `mundo.json` dentro). Link fixo: `https://github.com/viniciostristao1/hello_world/releases/latest/download/hello-world.apk`. A 1ª CI precisou de `workflow_dispatch` (o push inicial não casou o filtro `app/**`).
- **Testes:** 79 verdes (`mundo`, `partida`, `jogo_screen`, `menu`, `jogo_salvo`, `versao`), `analyze` limpo. Guarda de docs: "ok".
- **Jogável (conferido por teste e prévia em PNG, não em aparelho):** escolher o país inicial, arrastar de país próprio até outro (seta + aviões) ou tocar no país próprio e depois no destino (ataque por toque, vários países marcados juntam), reforço a aliado pelos dois jeitos (seta verde no arrasto), arrastar de vários países seus no mesmo ataque, mover e dar zoom no mapa, 1 a 6 rivais em 3 níveis, velocidade do jogo 0,25× a 3×, aviões a 1/8 da velocidade original, mar azul médio, menu com a arte do dono, até 12 jogadores, painel de jogadores com diplomacia (aliar-se, declarar guerra, pedidos de aliança das IAs, aliança de até 3), logo do dono como ícone, sem a barra superior, barra de domínio, pausa, tela de vitória e derrota.
- **Não conferido:** o jogo num aparelho real (sensação do arrasto, desempenho com 73 territórios jogáveis, tamanho dos toques); o APK foi baixado e aberto como zip, mas não instalado.
- **Decisões minhas na v0.6.0, a confirmar com o dono:**
  - o bônus de aviões vale só para o jogador, no país inicial, e o padrão é +10 (o menor dos quatro que ele listou; antes não havia bônus);
  - fácil 40% e normal 60% de exigência de aviões (o dono só fixou o difícil em 80%); fácil convida a partir de 8 s e normal de 25 s;
  - "mais aviões" conta a aliança inteira do proponente; espera de 20 s depois de uma recusa;
  - recusa de uma IA a um proponente mais fraco é sorteada (no difícil, 20% das vezes ela aceita mesmo assim).
- **Decisões minhas nos Continentes (v0.5.0), a confirmar com o dono:**
  - a barra de baixo se fecha ao escolher o continente (com ela aberta sobrava pouca altura e o zoom ficava de 1,2×; fechada é ~1,8× sobre o mapa inteiro); para ir a outro continente, toca-se no botão de novo;
  - a Rússia conta como Ásia no zoom; a Europa vai até o meridiano 45 e a latitude 72;
  - as miniaturas são estáticas (terra cinza, sem donos).
- **Decisões minhas no Retomar (v0.4.0), a confirmar com o dono:**
  - "percentual do mundo" = fatia da **área** dos territórios jogáveis (não a contagem de territórios: com países juntados, a contagem seria enganosa); trocar é uma linha em `Partida.dominio`;
  - "minutos jogados" = tempo de jogo de verdade, sem pausa nem painel aberto e sem multiplicar pela velocidade;
  - o cartão só aparece com jogo em andamento: ao ganhar ou perder, o salvo some (não há "último jogo" arquivado);
  - JOGAR com salvo pede confirmação e apaga o salvo.
- **Decisões minhas na diplomacia (v0.3.0), a confirmar com o dono:**
  - "mais aviões" = total de aviões (parados mais voando), não só os do território;
  - a guerra só dá prioridade de alvo, não ataca mais vezes;
  - o painel pausa o jogo enquanto está aberto;
  - IA que pede aliança ao jogador não depende de aviões (a decisão é dele); IA com IA segue a regra dos aviões;
  - para vencer ainda é preciso eliminar todos, aliados inclusive (declarar guerra antes).
- **Decisões minhas anteriores que o dono ainda não viu** (mudar se não gostar):
  - jogo deitado (paisagem) e em tela cheia;
  - vitória = eliminar todos os rivais, como no State.io (não precisa tomar os neutros);
  - dos 135 territórios do mapa, 73 são jogáveis; ilhotas (Maldivas, Tuvalu...) ficam só no desenho;
  - emblemas das facções são formas simples (escudo, asas, coração, estrela...), não os leões e águias do State.io.
- **Pendências (precisam do dono):** ícone do app (hoje é o padrão do Flutter) e jogar a primeira versão para dizer o que ajustar.
- **Próximos passos prováveis** (em `IDEIAS.md`): ajustes de fidelidade ao State.io depois que o dono jogar a primeira versão.

## 8. O jogo (referência)
**O que é:** guerra por territórios no mapa-múndi. Cada país é um território que produz tropas; você arrasta de um país seu até outro e as tropas voam em aviõezinhos; passando da defesa, o país é seu. As regras estão no `ARQUITETURA.md`.

**Público:** o dono (jogador casual de celular); sem login, sem internet, sem anúncios.

**Técnico:** Flutter (Dart `^3.12.2`), Android, offline; `CustomPainter` desenha o mapa e os aviões; mapa de países do Natural Earth 50m em `app/assets/mundo.json` (~841 KB).

**Estrutura** (conferida com `ls` em 2026-12-13):
```
AGENTS.md CLAUDE.md README.md ARQUITETURA.md PROTOCOLO_VPS.md APRENDIZADOS.md ATUALIZACOES.md IDEIAS.md
.claude/skills/publicar-conquista/   .github/workflows/build-apk.yml
scripts/   gerar_mapa.py  guarda_docs.py  release.sh
app/       pubspec.yaml  assets/{mundo.json,fundo_menu.jpg}  android/ (ícone: res/mipmap-*, drawable-xxxhdpi, mipmap-anydpi-v26)  lib/  test/
app/lib/   main.dart  game/  models/  services/  theme/  util/  features/{jogo,menu}/   (jogo/continentes_bar.dart = barra de continentes)   (jogo/jogadores_panel.dart = painel de diplomacia)
docs/      logo_hello_world.png (arte do logo/ícone, enviada pelo dono em 2026-12-13)
app/test/  ajuda.dart  mundo_test.dart  partida_test.dart  jogo_screen_test.dart  menu_test.dart  jogo_salvo_test.dart  versao_test.dart
```

**Ambiente:** Flutter em `/root/flutter` (rodar como root avisa, mas funciona); CI com Flutter 3.44.7 e Java 17.
