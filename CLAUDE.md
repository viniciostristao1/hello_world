# CLAUDE.md — Hello World

Carregado sozinho em toda sessão. As regras vivem no `AGENTS.md`; aqui fica só o que mais se esquece.

1. Ler o `AGENTS.md` inteiro (§0 a §8) antes de agir.
2. Ao abrir a sessão: `git log -5` e o §7 do `AGENTS.md`.
3. Skills do projeto (tabela no §0): `publicar-conquista`, `diplomacia-aliancas` (aliança e guerra), `niveis-ia` (fácil, normal, difícil), `campanha` (7 missões, estrelas), `modo-realista` (3 tipos de território, número com defesa), `pontuacao-recordes` (pontos, recordes, Relâmpago).
4. Do diário (`APRENDIZADOS.md`), só as ~5 entradas do topo. Antes de propor algo novo, o `IMPOSSIVEL.md` (se existir).
5. Verificação pelo `PROTOCOLO_VPS.md`: um `flutter` por vez, `--concurrency=1`. APK só pela CI.
6. O jogo é cópia fiel do State.io (arrastar de um país para outro, ou tocar no seu e depois no destino, manda todas as tropas em aviões), só que com o mundo inteiro.
7. Ao fechar: §7 em dia, `python3 scripts/guarda_docs.py` dando "ok" e `git add` por caminho (nunca `-A`).
