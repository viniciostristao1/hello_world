# APRENDIZADOS.md — diário técnico (Conquista Mundo)

Topo = mais recente. O agente lê só as ~5 do topo; a regra curta de um erro que custou caro vai para o `AGENTS.md` §2. Passou de 15 entradas: as velhas vão para `docs/aprendizados/`.

## 2026-12-13 — v0.1.0 (estrutura inicial e primeira versão jogável)
- **Causa:** o dono quis um jogo igual ao State.io, mas com o mundo inteiro (o original cobre uma região por fase). Esta foi a sessão que montou o projeto pela Bíblia.
- **Feito:**
  - mapa: `scripts/gerar_mapa.py` converte o Natural Earth 50m (países, domínio público) em `app/assets/mundo.json` (projeção Natural Earth, Douglas-Peucker, âncora = ponto interno mais afastado das bordas, ~841 KB);
  - regras puras em `lib/game/partida.dart` (sem tela, testáveis): produção, aviões em voo, conquista, IA;
  - tela: arrasto a partir de país próprio = seta + aviões; arrasto no vazio = mover o mapa; pinça = zoom; passar por vários países próprios soma as tropas no mesmo ataque.
- **Validação:** `analyze`, suíte de testes e prévia em PNG (resultado no §7 do AGENTS).
- **Decisões minhas, a confirmar com o dono:** jogo deitado (paisagem); vitória = eliminar todos os rivais (regra do State.io), não precisa tomar os neutros; 7 facções no máximo; países pequenos demais para tocar ficam só no desenho.
