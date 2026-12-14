# Auditoria geral do Hello World — 2026-12-14 (v0.17.0 → v0.17.1)

Pedido do dono: auditar e reescrever o que estiver errado no código, na lógica, nas regras e nas skills. As decisões dele (lista no AGENTS §2 e nas skills) não foram reabertas; o que parece ruim nelas virou sugestão.

**Como foi conferido:** leitura de `game/`, `services/`, `features/` e de todos os docs e skills; `flutter analyze` e a suíte inteira antes (175 verdes) e depois (179 verdes), um comando por vez; cada bug com um teste que falhou antes da correção e passou depois; travas do `release.sh` testadas com versão errada e com commit não enviado (recusou nas duas, sem publicar); duelos de IA medidos com um teste temporário.

## Bugs corrigidos (todos com teste)

| # | Onde | O que acontecia | Gravidade |
|---|---|---|---|
| 1 | `jogo_screen.dart` `_sons` | O som de conquista tocava sozinho no 1º quadro da partida e ao continuar um jogo retomado (a contagem anterior começava em 0). | importante |
| 2 | `jogo_screen.dart` `_reiniciar` | "Jogar de novo" mantinha o relógio do último alerta da partida velha: numa partida de 10 min, o alerta de ataque da nova ficava mudo por ~10 min. Também herdava o tempo jogado (o cartão Retomar mostrava minutos a mais), a seleção, o convite e os números animados. | importante |
| 3 | `jogo_screen.dart` `_FimDeJogo(sozinho:)` | Depois da regra "vitória = nenhum inimigo vivo" (v0.14.0), vencer sem aliados com neutros sobrando dizia "Você e seus aliados conquistaram o mundo!". | menor |
| 4 | `jogo_screen.dart` `_aCadaQuadro` | País marcado que era conquistado saía da seleção, mas a faixa "Agora toque no destino" e o botão de melhorias ficavam na tela (o `build` só roda com `setState`). | menor |
| 5 | `menu_screen.dart` passo 3 | O menu dizia que a neblina mostra "?"; o dono tirou o "?" na v0.15.1. | menor |
| 6 | `services/som.dart` `tocar` | Quando o `play` falhava, o player era descartado e o `onPlayerComplete.first` virava erro não tratado; vários sons iguais no mesmo instante abriam vários players. Agora o erro é tratado e cada som abre no máximo um player a cada 150 ms. Não dá para testar sem aparelho. | menor |
| 7 | `services/recordes.dart` `apagar` | Única função de persistência sem `try`: uma falha do `shared_preferences` virava exceção. | menor |

## Entrega e CI
- **`scripts/release.sh`** agora recusa publicar, sem criar nada, se a versão não é a do `pubspec.yaml`, se o último commit do app não está no `origin/main`, se a CI dele não terminou com sucesso ou se o APK de `ci-latest` é idêntico ao do último release. Antes isso era só texto na skill, e foi o que deixou sair o APK velho com nome novo na v0.15.0.
- **CI:** cache do Gradle (`setup-java`) e do Flutter, e até 3 tentativas do build contra a falha passageira de rede do Gradle (erro 429 do Maven). O APK gerado não muda.

## Documentação e skills (estavam diferentes do código)
- **AGENTS §1:** "cópia fiel do State.io" virou o que o dono esclareceu: fiel na mecânica (mapa de territórios, arrastar), com as nossas melhorias (tocar para marcar e tocar no destino, o mundo inteiro); nome, visual e fases próprios. Mesmo ajuste no item 6 do `CLAUDE.md`.
- **AGENTS §2:** pacotes (faltava `audioplayers`); duas armadilhas repetidas do `rootBundle` viraram uma; velocidade dos aviões 65 → 16,25; menu com 4 passos (dizia 3, com a produção que saiu do menu); "a produção do difícil é a do normal" (o difícil produz 100%, o normal 80%); "reforçar território seu é só pelo arrasto" contradizia o toque que remaneja; texto da vitória; três armadilhas novas desta auditoria.
- **AGENTS §4, §7 e §8:** travas do `release.sh` e da CI; estado com a contagem real de testes (a linha "105 verdes" era velha), o que não foi visto em aparelho e a pergunta em aberto; estrutura com as 6 skills, os 11 arquivos de teste e o `IMPOSSIVEL.md`.
- **ARQUITETURA.md:** reescrito. Dizia que a vitória exige todos os territórios, que o jogo vai até 12 jogadores, que a diplomacia é por diálogo, e não citava tipos, campanha, pontuação nem serviços.
- **Skills:** `modo-realista` (38 → 37 países; numeração; duelo medido), `niveis-ia` (nota do alvo com defesa, produção do tipo e região; melhorias; duelos de 14/12), `diplomacia-aliancas` (`_Convite` no lugar de `_PedidoEAvisos`; largura do cartão; a traição da IA no Realista), `publicar-conquista` (o `release.sh` confere sozinho; numeração repetida), `campanha` (jogador fora da região; missões sem neutro).
- **Código:** dois comentários velhos ("12 jogadores", neblina com "?").

## Medido (equilíbrio, só relatado)
Duelos de 2 IAs, jogador parado, sem diplomacia, 16 sementes (posições trocadas nas pares), 420 s:

| Modo | difícil × normal | normal × fácil | difícil × fácil | melhorias no fim (16 jogos) |
|---|---|---|---|---|
| Simples | 16 a 0 | 16 a 0 | 16 a 0 | — |
| Realista | 16 a 0 | 16 a 0 | 16 a 0 | 610 / 135 / 616 |

A ordem fácil < normal < difícil continua com as melhorias. O difícil compra muito (~38 melhorias por partida); contra um humano isso pode pesar no Realista, e só jogando se sabe.

## Conferido e sem problema
- Missões: todos os países existem e são jogáveis; nenhuma missão tem mais IAs que países (2 e 3 empatam: 4 países, 4 jogadores).
- Jogo salvo: missão inválida, dono fora do intervalo ou dado quebrado fazem `deJson` devolver nulo (o menu descarta o salvo); `alvos` (`late final`) só é lido depois de `config` pronto.
- Melhorias: a divisão do custo termina sempre (só compra se o total cobre) e não tira de país vazio.
- Desenho: o `MapaPainter` guarda os números em cache; a neblina custa 37 × 37 distâncias por quadro, pouco.

## Não verificado
- Nada em aparelho: sons, vibração, segurar 0,9 s, pulso do botão Jogadores, neblina, gráfico do fim, botão de melhorias, desempenho.
- Se as missões 2 e 3 (sem país neutro) são vencíveis por um humano, e se as estrelas (1/3 e 2/3 do tempo) estão justas.
- A nova tentativa e o cache da CI só se provam no próximo build com falha de rede.

## Sugestões ao dono (não mudei)
1. **Missão:** o jogador podia conquistar neutros fora da região, onde nenhuma IA ataca, e produzir em paz. Sugestão: na missão, o jogador também só manda aviões para países da região. **Aprovada e feita na v0.17.2** ("pode limitar a missão à região").
2. **Realista no difícil:** se o difícil parecer duro demais jogando, o primeiro ajuste é a chance de melhorar (90%), não a inteligência.
3. Um processo de teste do Flutter ficou esquecido na VPS desde 13/12 22:42 (pid 1377341, 2 MB, desta pasta). Não é desta sessão; deixei como estava, pelo PROTOCOLO_VPS. **Encerrado em 14/12/2026 com a ordem do dono** ("pode encerrar o processo de teste esquecido").
