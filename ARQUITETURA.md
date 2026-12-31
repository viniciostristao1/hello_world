# ARQUITETURA.md — como o jogo é montado

Padrão: regras separadas da tela. O que decide o jogo (`game/`) não importa nada de widget e roda em teste sem Flutter de tela. Os números e as regras detalhadas ficam no `AGENTS.md` §2 e nas skills; aqui fica o mapa.

```
scripts/gerar_mapa.py        Natural Earth 50m → app/assets/mundo.json; junta os países pequenos (rodar só se o mapa mudar)
app/assets/mundo.json        territórios: id ISO, nome pt, continente, jogável, membros, âncora, anéis (décimos de unidade)
app/assets/fundo_menu.jpg    arte de fundo do menu (enviada pelo dono em 13/12/2026)
app/lib/models/mundo.dart    Territorio (geometria, `contem`) e Mundo (carrega, `ondeToca`, `indiceDe`, `vistas`)
app/lib/game/partida.dart    Partida: estado, produção, voo, chegada, IA, diplomacia, fim de jogo, jogo salvo (sem tela)
app/lib/game/{economia,mercado,bolsa}.dart  modo Economia, em `part` da Partida: dinheiro e dívida; trocas entre potências; recursos com preço movido pela guerra e pelo que há à venda, descobertas, notícias, encomendas, ações de empresas e acordos
app/lib/game/tipos.dart      Modo (Simples/Realista), TipoTerritorio (Potência/Comum/Remoto) e Melhoria
app/lib/game/campanha.dart   as 7 missões (kMissoes), configDaMissao e estrelas
app/lib/game/pontuacao.dart  calcularPontos
app/lib/services/            JogoSalvo, Recordes, ProgressoCampanha (shared_preferences) e Som (sons e vibração)
app/lib/features/jogo/       JogoScreen (gestos + ticker), MapaPainter (desenho), JogadoresPanel, ContinentesBar, Camera, desenho.dart, recados.dart (linha de mensagens)
app/lib/features/menu/       MenuScreen (NOVO JOGO em 4 passos, RETOMAR, CAMPANHA, desafio do dia, recordes, som)
app/lib/theme/cores.dart     todas as cores, emblemas e nomes das 18 identidades
```

**Coordenadas.** O mapa vive em "unidades de mapa" (~1781 × 776, projeção Natural Earth). A `Camera` converte para pixels (`escala`, `desloc`). Geometria dos países é desenhada com o canvas escalado; emblema, número, aviões e seta são desenhados em pixels, para não crescerem com o zoom.

**Laço do jogo.** `JogoScreen` tem um `Ticker`; cada quadro chama `Partida.avancar(dt)` (dt limitado a 0,05 s) e repinta pelo `ValueNotifier` `_quadro`, sem `setState`. O `build` da tela só roda com `setState`: o que muda sozinho e aparece fora do mapa ouve `_quadro`.

**Mensagens.** Tudo o que o jogo diz durante a partida passa pela `FilaDeRecados` (`recados.dart`) e sai numa linha só, embaixo, ao lado do disquete (pedido do dono): primeiro a resposta ao toque, depois os fatos (o urgente para o jogador na frente), depois o que continua valendo (pausado, missão, encomenda que dá para entregar). A que não cabe corre como letreiro. Nada de caixa nova em cima do mapa.

**Regras** (mecânica do State.io no mundo inteiro, mais as nossas):
- Território com dono produz 1 avião/s até o limite de 99 (150 com Depósito); neutro não produz. A IA produz a fração do nível dela; a velocidade dos aviões novos (botão no topo) multiplica a produção de todos.
- Arrastar de um país seu para outro envia todas as tropas inteiras, em aviões; vários países seus no mesmo arrasto atacam juntos. Tocar no seu país o marca e tocar no destino manda; tocar de novo no seu país antes do destino manda só 50% (o 3º toque desmarca; segurar 0,9 s só marca). Com o **modo automático** ligado (botão do topo), tocar no seu país divide os aviões dele entre os 2 seus com menos (`Partida.distribuir`).
- Chegada: no país próprio ou de aliado soma; no alheio subtrai, e só conquista quem passa da defesa (empate mantém o dono); o que sobra vira a guarnição. No Realista a defesa multiplica a tropa de quem é atacado.
- Os aviões voam em linha reta a 16,25 unidades/s (×1,5 com Aeroporto), por cima de tudo. Cada avião vale 1 e tem a própria posição (`Esquadrao.progressoDe`): saem em fila, um a cada 0,17 a 0,2 s (`passo`; 99 aviões em ~16 s), no máximo 3 lado a lado (`colunaDoAviao`, pedido do dono), e cada um muda o número do destino em 1 ao chegar.
- A velocidade do jogo (0,25× a 3×) multiplica o `dt` da partida: produção, voo e IA andam juntos.
- **Territórios = países juntados.** País menor que a Bolívia (a régua do dono; 100 territórios, 37 jogáveis) vira parte do vizinho com quem mais divide fronteira (ilha: vizinho mais perto do mesmo continente, até 450 unidades). O grupo leva o id e o nome do maior membro; `Territorio.membros` lista todos, e `Mundo.indiceDe('LSO')` devolve o território da África do Sul.
- **Fim do jogo livre:** vitória quando não resta inimigo vivo (só você e seus aliados têm território ou aviões em voo; neutros podem sobrar); derrota quando você fica sem território. Com limite de tempo, vence o grupo com mais mundo. **Missão:** só vale ter sozinho todos os países da missão; aliado não conta.
- **Jogadores:** 4 a 18 (você + 3 a 17 IAs; pedido do dono), cada um com cor, emblema e nome em `Cores`. A missão da campanha tem o número dela (de 2 a 7 rivais). No mapa, o emblema fica no centro do país; no Economia, o centro mostra o que o país produz e o emblema vai ao lado do número.
- **Níveis:** fácil, normal e difícil mudam a inteligência das IAs (ritmo, hesitação, produção, junção de origens, margem, defesa e retaliação) e a diplomacia; ver a skill `niveis-ia`.
- **Diplomacia:** painel Jogadores, uma linha por jogador ou aliança, com Aliar-se, Guerra e Reforços na própria linha. Aliança de no máximo 3; a IA exige mais aviões do proponente em 40% (fácil), 60% (normal) ou 80% (difícil) das vezes; aliados não se atacam e se reforçam; a guerra faz a IA priorizar você; as IAs se aliam entre si e convidam você. Regras completas na skill `diplomacia-aliancas`.
- **Modo Realista:** tipos de território, melhorias e neblina; skill `modo-realista`.
- **Aviões bônus:** +10, +20, +30 ou +50 no país inicial do jogador, escolhido no menu.
