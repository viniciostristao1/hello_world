# ARQUITETURA.md — como o jogo é montado

Padrão: regras separadas da tela. O que decide o jogo (`game/`) não importa nada de widget e roda em teste sem Flutter de tela.

```
scripts/gerar_mapa.py     Natural Earth 50m → app/assets/mundo.json; junta os países pequenos (rodar só se o mapa mudar)
app/assets/mundo.json     territórios: id ISO, nome pt, continente, jogável, membros, âncora, anéis (décimos de unidade)
app/assets/fundo_menu.jpg arte de fundo do menu (enviada pelo dono em 13/12/2026)
app/lib/models/mundo.dart Territorio (geometria, `contem`) e Mundo (carrega, `ondeToca`)
app/lib/game/partida.dart Partida: estado, produção, voo, chegada, IA, fim de jogo (sem tela)
app/lib/features/jogo/    JogoScreen (gestos + ticker), MapaPainter (desenho), Camera, desenho.dart
app/lib/features/menu/    MenuScreen (rivais e nível)
app/lib/theme/cores.dart  todas as cores
```

**Coordenadas.** O mapa vive em "unidades de mapa" (~1781 × 776, projeção Natural Earth). A `Camera` converte para pixels (`escala`, `desloc`). Geometria dos países é desenhada com o canvas escalado; emblema, número, aviões e seta são desenhados em pixels, para não crescerem com o zoom.

**Laço do jogo.** `JogoScreen` tem um `Ticker`; cada quadro chama `Partida.avancar(dt)` (dt limitado a 0,05 s) e repinta pelo `ValueNotifier`, sem `setState`.

**Regras (iguais ao State.io).**
- Território com dono produz 1 tropa/s até o teto de 99; neutro não produz.
- Arrastar de um território seu para outro envia todas as tropas inteiras, em aviões; vários territórios seus no mesmo arrasto atacam juntos.
- Chegada: no território próprio soma; no alheio subtrai, e só conquista quem passa de zero (empate mantém a defesa); o que sobra vira a guarnição.
- Os aviões voam em linha reta a 16,25 unidades/s (1/16 da v0.1; a v0.10.0 cortou a metade de novo, pedido do dono), por cima de tudo: não há fronteira a respeitar, o jogo é mundial.
- A velocidade do jogo (0,25×, 0,5×, 1×, 1,5×, 2×, 3×) multiplica o `dt` da partida: produção, voo e IA andam juntos.
- **Territórios = países juntados.** País menor que a Bolívia (a régua do dono; 100 territórios, 37 jogáveis) vira parte do vizinho com quem mais divide fronteira (ilha: vizinho mais perto do mesmo continente, até 450 unidades). O grupo leva o id e o nome do maior membro; `Territorio.membros` lista todos, e `Mundo.indiceDe('LSO')` devolve o território da África do Sul.
- **Fim do jogo:** vence o jogador quando ele e os aliados têm todos os territórios do mapa (neutros inclusive); perde quando fica sem território (aviões em voo não contam).
- **Níveis:** fácil, normal e difícil mudam a inteligência das IAs (ritmo, hesitação, produção, junção de origens, margem, defesa e retaliação) e a diplomacia; ver a skill `niveis-ia`.
- **Jogadores:** o jogo vai de 2 a 12 (você + 1 a 11 IAs), cada um com cor, emblema e nome em `Cores`.
- **Diplomacia:** painel Jogadores → tocar num jogador → Aliar-se ou Declarar guerra. Aliança de no máximo 3; a IA exige mais aviões do proponente em 40% (fácil), 60% (normal) ou 80% (difícil) das vezes; aliados não se atacam e se reforçam; a guerra faz a IA priorizar você (e, menos, seus aliados); as IAs se aliam entre si e convidam você (Aceitar/Recusar), uma dupla pode convidar o terceiro, e o fácil convida mais cedo que o difícil. Regras completas na skill `diplomacia-aliancas`.
- **Aviões bônus:** +10, +20, +30 ou +50 no país inicial do jogador, escolhido no menu.
