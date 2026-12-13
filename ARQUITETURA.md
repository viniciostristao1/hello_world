# ARQUITETURA.md — como o jogo é montado

Padrão: regras separadas da tela. O que decide o jogo (`game/`) não importa nada de widget e roda em teste sem Flutter de tela.

```
scripts/gerar_mapa.py     Natural Earth 50m → app/assets/mundo.json (rodar só se o mapa mudar)
app/assets/mundo.json     países: id ISO, nome pt, continente, jogável, âncora, anéis (décimos de unidade)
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
- Os aviões voam em linha reta a 260 unidades/s, por cima de tudo (não há fronteira a respeitar: o jogo é mundial).
- Vence quem elimina todos os rivais; perde quem fica sem território e sem avião no ar.
