# APRENDIZADOS.md — diário técnico (Hello World)

Topo = mais recente. O agente lê só as ~5 do topo; a regra curta de um erro que custou caro vai para o `AGENTS.md` §2. Passou de 15 entradas: as velhas vão para `docs/aprendizados/`.

## 2026-12-13 — v0.1.1 (mapa só pintava e respondia numa faixa de 64 px)
- **Causa:** o dono jogou a v0.1.0 e não viu as quantidades nem conseguiu arrastar. No `Stack` da `JogoScreen`, o aviso "Toque no país…" (filho não posicionado que expande) mantinha a pilha em tela cheia; ao começar a partida ele some e a pilha encolhe para o maior filho restante, a barra do topo (64 px). O `Positioned.fill` do mapa seguiu a pilha: pintura e toque só nessa faixa.
- **Por que passou:** meus testes de arrasto iniciavam a partida chamando `partida.iniciar` direto, sem o `setState` do toque, então o aviso nunca sumia. A prévia estática também não mostrava (pintava o painter sozinho, fora do widget).
- **Feito:** `Stack(fit: StackFit.expand)` e a barra do topo em `Positioned(top/left/right: 0)` (o `expand` a esticou até o meio da tela na 1ª tentativa); botão de velocidade 1×/2×/0,5× (`JogoScreenState.velocidade`).
- **Validação:** teste que falhava (mapa 800×64 em vez de 800×400) antes do conserto e passa depois; teste da barra no topo; teste da velocidade; captura da tela real rodando (RepaintBoundary) mostrando emblema e número em todos os países. 25 testes.
- **Lacuna fechada:** a prévia agora é da `JogoScreen` inteira, com o toque de início, e não só do painter.

## 2026-12-13 — v0.1.0 (estrutura inicial e primeira versão jogável)
- **Causa:** o dono quis um jogo igual ao State.io, mas com o mundo inteiro (o original cobre uma região por fase). Esta foi a sessão que montou o projeto pela Bíblia.
- **Feito:**
  - mapa: `scripts/gerar_mapa.py` converte o Natural Earth 50m (países, domínio público) em `app/assets/mundo.json` (projeção Natural Earth, Douglas-Peucker, âncora = ponto interno mais afastado das bordas, ~841 KB);
  - regras puras em `lib/game/partida.dart` (sem tela, testáveis): produção, aviões em voo, conquista, IA;
  - tela: arrasto a partir de país próprio = seta + aviões; arrasto no vazio = mover o mapa; pinça = zoom; passar por vários países próprios soma as tropas no mesmo ataque.
- **Validação:** `analyze`, suíte de testes e prévia em PNG (resultado no §7 do AGENTS).
- **Decisões minhas, a confirmar com o dono:** jogo deitado (paisagem); vitória = eliminar todos os rivais (regra do State.io), não precisa tomar os neutros; 7 facções no máximo; países pequenos demais para tocar ficam só no desenho.
