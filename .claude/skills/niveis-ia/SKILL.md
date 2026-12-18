---
name: niveis-ia
description: Conduz mudanças na inteligência e na dificuldade das IAs do Hello World (fácil, normal, difícil): ritmo, produção, escolha de alvo, margem de ataque, defesa, hesitação. Usar quando o dono achar um nível fácil ou difícil demais, pedir comportamento novo de IA, ou ao ajustar um número do enum Dificuldade. Mede por duelos entre níveis. Não usar para diplomacia (diplomacia-aliancas) nem para o visual do menu.
---

# Níveis e inteligência das IAs — Hello World

Fonte da verdade: `AGENTS.md` §2 (Lógica central → Níveis) e o enum `Dificuldade` em `app/lib/game/partida.dart`. A diplomacia por nível mora na skill `diplomacia-aliancas`. O que foi tentado e não funcionou está em `IMPOSSIVEL.md`: **ler antes de propor um recurso novo de IA**.

## 0. Portão
- Recursos do modo Realista (tipos de território) ficam na skill `modo-realista`; a IA os respeita via `alvoDaIA` e `chanceTraicao`.
- Os números de cada nível e o que cada nível faz são decisão do dono. Mudar peso, ritmo ou comportamento pede o OK dele, com o valor atual e o novo. Ajustar para cumprir um pedido dele ("o fácil está médio") não pede de novo: faça, meça e reporte.
- A VPS segue o `PROTOCOLO_VPS.md`: um `flutter` por vez, `--concurrency=1`. Os duelos de calibração são testes longos: rode um de cada vez.

## 1. O que cada nível faz (v0.8.0)
| Parâmetro | Fácil | Normal | Difícil |
|---|---|---|---|
| `graca` (s de jogo antes de começar a jogar; v0.29.0, pedido do dono; 30/25/20 na v0.21.3; 30 para todos antes) | 20 | 15 | 8 |
| `intervaloIA` (s entre jogadas) | 9 | 5 | 1,3 |
| `passividade` (chance de não fazer nada) | 40% | 20% | 0 |
| `producao` (fração dos aviões/s) | 0,6 | 0,8 | 1,0 |
| `margem` (aviões a mais que a defesa) | 0 | 3 | 2 |
| `ruido` (embaralha a nota do alvo) | 14 | 6 | 0,8 |
| `multiOrigem` (junta territórios no ataque) | não | sim | sim |
| `defende` | não | não | sim |
| `reforcoAliado` (parte dos aviões parados que manda quando o jogador pede reforços) | 50% | 40% | 30% |

- **Neutros primeiro (v0.29.0, pedido do dono, todos os modos):** com menos de `kExpansaoIA` (3) países, a IA só escolhe neutros, quem a está atacando (`_agrideDe`) e quem está em guerra com ela; sem neutro no palco, qualquer um. Atacar outra IA não declara guerra: o pedido é para ela não se desgastar cedo.
- **Alvo (`alvoDaIA`):** nota = `forcaDefesa` (aviões + guarda, × defesa) + distância/50 + sorteio(ruido) − (produção do tipo − 1) × 8, menor vence (defesa e produção do tipo só mudam no Realista); nunca aliado; guerra declarada −20; aliado de inimigo −8; no difícil, quem está atacando a IA −12 (retaliação). Na missão, só países da região (`_palco`).
- **Melhorias (só Realista, `_melhorarIA`):** antes de atacar, a IA compra com a chance do nível (25/50/90%); detalhes na skill `modo-realista`.
- **Ataque (`planoDaIA`):** soma origens, das mais próximas do alvo, até passar de `forcaDefesa` + margem; de cada origem só saem 75% (`kReservaIA` 0,25 fica em casa, v0.29.0). O fácil só usa a maior base, então não vence alvos que ela sozinha não vence.
- **Defesa (`_defender`, só difícil):** para cada território da IA com aviões hostis a caminho, estima a defesa na chegada (aviões atuais + produção + guarda + reforços já voando); se não aguenta, manda reforço das bases mais próximas que cheguem antes. Território com aviões hostis a caminho também não serve de origem de ataque.
- **Regra do jogo que explica o desenho:** o ataque do jogador manda **todos** os aviões; o território de origem fica vazio. A IA que escolhe "o mais barato" ataca o território que o rival acabou de esvaziar, e foi isso que fez o difícil sem defesa perder do normal. Desde a v0.29.0 a IA deixa 25% em casa, e as IAs deixaram de ser o alvo mais barato umas das outras (o motivo dos neutros que sobravam a partida inteira).
- **Guarda do último território (v0.29.0, todos, jogador incluído; no lugar da capital ×3):** `kGuardaMax` 50 aviões que só defendem, caem primeiro e se refazem `kGuardaPorSeg` 1/s (× velocidade dos aviões novos); só valem com 1 país (`guardaEm`). O mapa mostra a guarda somada a quem ataca, com um escudo.

## 2. Como foi medido, e como medir de novo
Critério do dono: "o fácil está no mínimo médio" → o fácil tem de ser claramente mais fraco que o normal.

1. **Duelo:** duas IAs de níveis diferentes, o jogador parado, `diplomaciaAtiva = false`, 24 sementes, posições trocadas nas sementes pares, 420 s, vencedor = maior `dominio`. Use `Partida.nivelPorFaccao[f]` para dar a cada IA o seu nível. O teste permanente `campeonato` em `partida_test.dart` faz isso em versão curta (8 jogos, 360 s, passo 0,1 s) e exige 7 vitórias.
2. **Crescimento sozinho:** uma IA contra o jogador parado; território médio aos 120 s e 240 s, 12 sementes.
3. Resultados de referência. **14/12/2026 (v0.17.1, 16 sementes, 420 s):** Simples e Realista com melhorias, difícil × normal 16 a 0, normal × fácil 16 a 0, difícil × fácil 16 a 0. v0.7.0 (24 sementes, 420 s, normal antigo com intervalo 2,2 s e produção 1,0): difícil × normal 23 a 1; normal × fácil 24 a 0; difícil × fácil 24 a 0; crescimento sozinho aos 120 s: fácil ~7, normal ~26, difícil ~27. **v0.8.0**, depois de o dono achar o normal duro ("tão difícil quanto o difícil"): normal sozinho 14,3 aos 120 s e 32 aos 240 s; difícil × normal 15 a 1 (16 sementes) e normal × fácil 16 a 0. Candidatos medidos para o normal (intervalo, hesitação, produção, ruído → territórios aos 120 s): 3,6/0,15/0,85/5 → 19; 4,5/0,2/0,8/6 → 15,8; 5,5/0,25/0,75/6 → 12,9; 6,5/0,3/0,7/7 → 10,3 (perto demais do fácil, 7).
4. Para tentar um recurso novo: crie o teste temporário `test/_camp_test.dart` (duelo e crescimento), ligue o recurso só no difícil e compare com e sem ele **na mesma bateria**, um recurso por vez. Dois recursos juntos escondem qual ajuda e qual atrapalha (foi assim que achei os dois que atrapalhavam).

## 3. Receitas
- **"O fácil está difícil/fácil demais":** mexa em `intervaloIA`, `passividade` e `producao` do fácil (o crescimento sozinho responde rápido); confira o duelo normal × fácil; anote os novos números aqui e no AGENTS §2.
- **Recurso novo de IA:** consulte `IMPOSSIVEL.md`; implemente com flag no enum (`required`, todos os níveis preenchidos); teste unitário com cenário montado à mão (`cenarioDeDefesa` é o modelo) e duelo de calibração; só então o teste permanente.
- **Nível novo:** valor novo no enum, `nomesNivel` no menu, linha na tabela do menu e na diplomacia (`pedidoDesde`, `exigeAvioes`...), e o campeonato precisa de uma linha para ele.

## 4. Conferência
1. `flutter analyze lib/ test/` limpo; `flutter test --concurrency=1` com a suíte inteira (um comando por vez).
2. Testes que ancoram os níveis: `inteligência por nível` em `app/test/partida_test.dart` (parâmetros em ordem, produção por nível, fácil sem soma de origens, margem 0, defesa do difícil, retaliação, campeonato) e `IAs começam pelos neutros e guardam reserva` (neutros primeiro, retaliação, guerra, sem neutro, reserva, guarda no plano, jogo salvo); guarda e graça em `campanha_test.dart` ("partida mais longa").
3. Mexeu em número: rode também a bateria de duelos acima e anote o resultado no diário.

## 5. Armadilhas já vistas
- **Editar valores do enum por script:** um `re.sub` sem delimitar o bloco trocou os três níveis de uma vez. Confira o enum no fim (`sed -n` das linhas do enum) antes de medir.
- **`dart format` + `str.replace`:** depois de formatar, os trechos que seu script procura mudam de recuo; confirme que o `replace` casou (o script que escreve o arquivo deve falhar se não casou).
- **Prever a produção do alvo** deixou o difícil tímido contra inimigos; **remanejar o interior** não ajudou; **evacuar** território condenado é troca igual com atraso (ver `IMPOSSIVEL.md`).
- **Sorteio:** `alvoDaIA` e `planoDaIA` consomem o gerador (`ruido`); teste de cenário precisa de margem maior que o ruído do nível.
- **Teste longo:** o campeonato usa passo 0,1 s; não aumente jogos ou segundos sem medir o tempo da suíte.

## 6. Entrega
Resposta curta: o que mudou em cada nível, a tabela de duelos antes e depois, o que não foi conferido (jogo contra humano). No mesmo commit: AGENTS §2 e §7, `ATUALIZACOES.md`, `APRENDIZADOS.md`, `IMPOSSIVEL.md` se algo falhou, e esta skill se um número mudou.
