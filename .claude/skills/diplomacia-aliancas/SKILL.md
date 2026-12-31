---
name: diplomacia-aliancas
description: Conduz qualquer mudança nas alianças e na diplomacia do Hello World: aliar-se, declarar guerra, convites das IAs (inclusive de dupla), aliança de até 3, regra dos aviões por nível, espera após recusa, prioridade de alvo da IA. Usar quando o dono pedir regra, número ou texto de aliança ou guerra, ou ao achar bug nelas. Não usar para o visual do painel sem mudar regra, nem para publicar (publicar-conquista).
---

# Diplomacia e alianças — Hello World

Fonte da verdade: `AGENTS.md` §2 (Lógica central → Diplomacia) e `ARQUITETURA.md`. Esta skill detalha as regras, o código, as receitas de mudança e as armadilhas. Se divergir do AGENTS, vale o AGENTS e a skill é corrigida na hora.

## 0. Portão
- **Número por nível, a regra dos 80% e o limite de 3 são decisões do dono.** Mudá-los pede o OK dele (cite o valor atual e o novo). Corrigir bug, texto de tela e teste não pede.
- Ação diplomática nova (paz, aliança que manda tropas) é escopo novo: proponha em `IDEIAS.md` com a sua sugestão e espere o "pode fazer".
- A VPS segue o `PROTOCOLO_VPS.md`: um `flutter` por vez, `--concurrency=1`.

## 1. As regras vigentes e de onde vieram
Pedido literal do dono (13/12/2026), marcado **[dono]**; o que foi decisão minha vem marcado **[minha]** e deve ser confirmado se virar discussão.

1. **[dono]** O painel Jogadores lista os jogadores; cada linha tem os botões na própria linha (sem diálogo): **Reforços** ao lado de "Aliado", **Guerra** ao lado de "Neutro" e "Inimigo" (inimigo = jogador numa aliança de outros) e, **[minha]**, também **Aliar-se** nessas linhas e **Guerra** nos aliados (rompe a aliança). Desde a v0.24.0 o painel é um placar (uma linha por jogador, você incluído; aliança = borda da linha; botões redondos fixos `aliar_f`/`reforcos_f` e `guerra_f` que valem para o grupo todo). Abrir o painel pausa o jogo e ele continua pausado ao fechar.
1a. **[dono]** **Reforços:** o aliado manda aviões parados ao território do jogador que mais precisa (ver `Partida.pedirReforcos`; 50/40/30% por nível, espera de 30 s por aliado, **[minha]**).
2. **[dono]** Uma aliança tem **no máximo 3 jogadores** (`kMaxAlianca`).
3. **[dono]** Aliar-se: a IA decide pelos **aviões**. No **difícil**, em 80% das vezes ela só aceita se o proponente tiver mais aviões que ela; nos outros níveis a exigência é menor (**[minha]**: fácil 40%, normal 60%).
4. **[dono]** Declarar guerra faz a IA **priorizar** o jogador como alvo; não aumenta a frequência dos ataques.
5. **[dono]** As IAs se aliam **entre si** e **convidam o jogador**. Uma dupla já aliada pode convidar um terceiro: um dos dois convida, e aceitar fecha a aliança de três.
6. **[dono]** Nível fácil: a IA convida o jogador **antes** (e mais vezes) que no difícil.
7. **[minha]** "Mais aviões" = aviões parados nos territórios mais os que estão voando (`forca`); a força que convence é a da **aliança inteira** do proponente (`forcaGrupo`), contra cada membro da aliança do alvo.
8. **[minha]** Recusado, o jogador espera 20 s de jogo para insistir com o mesmo (`kEsperaAposRecusa`), senão bastaria tentar até dar certo.
9. **[minha]** Aliados não se atacam; tropas mandadas a território de aliado **reforçam** em vez de atacar. A IA nunca escolhe aliado como alvo.
10. **[minha]** Guerra: o alvo em guerra com a IA ganha −20 de pontos na escolha; aliado de quem está em guerra com ela, −8.
11. **[minha]** Declarar guerra a um aliado tira **quem declarou** da aliança; os outros seguem aliados. Aliar-se encerra as guerras entre os novos aliados.
12. **[minha]** A IA não convida o jogador em nome de uma aliança em que alguém esteja em guerra com ele.
13. **[minha]** O convite some em 25 s se o jogador não responder; a decisão dele não passa pela regra dos aviões.
14. **[dono]** O jogo acaba com **vitória** quando **não resta inimigo vivo** (só o jogador e aliados têm território, mesmo com neutros livres; mudou em 14/12/2026), e com **derrota** quando o jogador fica sem território (pedido de 14/12/2026). Por isso alianças ganham juntas e não é preciso trair para vencer; o botão Guerra nos aliados continua para quem quiser romper.

### Tabela por nível (`Dificuldade` em `app/lib/game/partida.dart`)
| Nível | 1º convite ao jogador a partir de | Rodada de diplomacia de cada IA | Chance de a rodada virar convite | IA exige mais aviões |
|---|---|---|---|---|
| fácil | 8 s | a cada 12 a 25 s | 70% | 40% |
| normal | 25 s | a cada 25 a 50 s | 50% | 60% |
| difícil | 60 s | a cada 40 a 80 s | 25% | 80% |

A inteligência de combate por nível está na skill `niveis-ia`. "IA exige mais aviões" quer dizer: se o proponente é mais fraco, a IA recusa com essa chance e aceita nas demais. Proponente mais forte é sempre aceito.

## 2. Mapa do código
- `Partida` (`app/lib/game/partida.dart`), sem import de widget:
  - estado: `aliancas` (lista de conjuntos de 2 a 3 facções), `_guerras` (chaves `a*100+b`), `avisos`, `pedido` (`PedidoAlianca`), `_esperaAte`;
  - consulta: `membrosAlianca(f)` (devolve o conjunto **vivo**; não o altere de fora), `aliados`, `emGuerra`, `relacao`, `forca`, `forcaGrupo`, `cabeAlianca`, `esperaPara`;
  - ação: `propor(de, para)` → `RespostaAlianca`, `declararGuerra(de, contra)`, `responderPedido(aceitar)`;
  - IA: `_diplomaciaIA(f)` (convida o jogador ou propõe a outra IA), `alvoDaIA(f)` (escolha de alvo, testável), `_proximaDiplomacia()`;
  - interruptores de teste: `iaAtiva` (combate), `diplomaciaAtiva`, `exigeAvioesForcado` (1 = sempre exige, 0 = nunca).
- Telas: `app/lib/features/jogo/jogadores_panel.dart` (painel em linhas: uma por jogador ou por aliança, membros em colunas; botões Reforços e Guerra nos aliados, Aliar-se e Guerra nos demais; textos das respostas) e `jogo_screen.dart` (cartão do convite `_Convite` e `_textoDoConvite`; os avisos de aliança e guerra na linha de mensagens, `recados.dart`).
- Testes: `app/test/partida_test.dart` (grupos `diplomacia`, `diplomacia por nível`) e `app/test/jogo_screen_test.dart` (painel, convite, espera).

## 3. Receitas
- **Mudar um número de nível:** editar o enum `Dificuldade`; ajustar `taxaDeRecusa` e `primeiroConvite` nos testes se o valor mudou; atualizar a tabela acima e o AGENTS §2 no mesmo commit.
- **Mudar a regra de aceitação:** só em `propor`. Qualquer chamada nova a `_rng` ali muda a sequência de todo o jogo; não sorteie quando o proponente é mais forte (hoje não sorteia).
- **Mudar o limite de alianças:** `kMaxAlianca`; o texto "máximo 3" aparece em `jogadores_panel.dart`, `ARQUITETURA.md` e no teste "uma aliança tem no máximo 3 jogadores".
- **Mudar quem convida quando:** `_diplomaciaIA` e os campos `pedidoDesde`, `diploMin`, `diploMax`, `chancePedido`.
- **Mudar a prioridade de alvo:** `alvoDaIA`; o teste "a IA prioriza atacar quem declarou guerra a ela" monta o cenário com margens de 12 e 8 pontos; se mudar os −20/−8, recalcule as margens. Desde a v0.29.0 a IA com menos de 3 países só ataca neutros, quem a ataca e quem está em guerra com ela (`kExpansaoIA`); por isso o cenário dá 3 países à IA. Atacar não declara guerra (só `declararGuerra`).
- **Mensagem nova ao jogador:** `RespostaAlianca` ganha valor; o `switch` de `textoDaResposta` não compila sem tratá-lo (é a rede de segurança).

## 4. Conferência
1. Escreva primeiro o teste que falha (regra) ou a asserção de tela.
2. Teste de regra determinístico: `nova()` em `partida_test.dart` já desliga `iaAtiva` e `diplomaciaAtiva`; o helper `jogo()` ainda força `exigeAvioesForcado = 1`. Ligue só o que o teste precisa.
3. Teste de taxa (recusa 40/60/80%) é estatístico, com 600 propostas e tolerância de 7 pontos: se a regra de sorteio mudar, reconfira em vez de alargar a tolerância.
4. Em `app/`, um comando por vez: `flutter analyze lib/ test/`, depois `flutter test --concurrency=1` (suíte inteira).
5. Mudou tela do painel ou do convite: prévia em PNG (AGENTS §3); o diálogo fica fora do `RepaintBoundary`, então envolva o `MaterialApp` inteiro.

## 5. Armadilhas já vistas
- **Empate não convence:** `fd <= forca(m)` recusa; em teste, dê folga de pelo menos 1 avião.
- **A espera vale só para o jogador** (`de == kJogador`); IA propondo em loop não tem espera, e `declararGuerra` desfaz a aliança para repetir a proposta.
- **Teste sem `exigeAvioesForcado`** passa a ser aleatório depois que o nível entrou: quem testa recusa precisa forçar 1.
- **`aliancas` é mutado por `declararGuerra`** (tira o membro do conjunto vivo e remove o conjunto com menos de 2).
- **Convite de dupla:** o texto vem de `membrosAlianca(ped.de)`; um convite de IA sozinha e um de dupla têm frases diferentes, e há teste para as duas.
- **Largura do cartão do convite:** o cartão tem 270 px e o texto é `Expanded` com até 3 linhas e reticências; sem isso estoura em tela estreita.
- **`dart format` e lints:** o formatador quebra `if` de uma linha; `dart fix --apply` põe as chaves.

## 6. Entrega
Resposta curta para o celular: o que mudou na regra, em quais níveis, o que é **[dono]** e o que é **[minha]** (para ele confirmar), a saída dos testes e o que não foi conferido. No mesmo commit: AGENTS §2 e §7, `ATUALIZACOES.md`, `APRENDIZADOS.md` e esta skill, se a regra mudou.

## Tratados e traição
Não existem mais (tirados em 14/12/2026): só aliado, neutro e inimigo; guerra declarada faz a IA atacar esse inimigo de preferência; sair de uma aliança não tem punição. Resta uma regra do Realista: a IA bem mais forte às vezes declara guerra a um aliado fraco (`_traicaoDaIA`, 1/2,5/5% por rodada), inclusive ao jogador; na missão isso só antecipa a guerra que ele teria de declarar. A skill `modo-realista` guarda os tipos de território.

## Alianças dinâmicas (v0.11.0)
- Eliminado sai da aliança em `_recontar` e libera a vaga (máx. 3 vivos); o painel o mostra apagado no rodapé "Eliminados". Sem território mas com aviões no ar (ainda vivo e na aliança): apagado no grupo, "sem território: só aviões no ar", e grupo todo assim fica "Sem território" com os botões apagados (v0.21.2, pedido do dono; `_fora`, chave `fora_N`). Fora do Mercado também.
- A IA aliada sai da aliança com `kChanceSairAlianca` (4% por rodada); não subir sem pedido do dono.
- Convite pendente de IA cai se a aliança dela ganha um inimigo do jogador.
