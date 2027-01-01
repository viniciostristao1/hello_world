---
name: mercado-mundial
description: Conduz o Mercado mundial do modo Economia do Hello World (fase 3 do plano; Mercado vivo desde a v0.28.0): tabela de propostas entre facções, troca direta com aliado, compra e venda por dinheiro com neutro, nada com quem está em guerra, preço de mercado que anda, reserva, ajustar e IAs negociando entre si. Usar ao implementar, mudar ou simular o mercado ou uma regra de troca. Não usar para renda, evoluções e dívida (modo-economia) nem para aliança e guerra em si (diplomacia-aliancas).
---

# Mercado mundial — Hello World (modo Economia, fase 3)

Fonte da verdade: [`docs/ECONOMIA_PLANO.md`](../../../docs/ECONOMIA_PLANO.md) §4 e §4.1 (regras), §12 (decisões do dono) e §15 (Mercado vivo: desenho, decisões e simulações). Estado em 16/12/2026: **no jogo desde a v0.20.0**; **Mercado vivo na v0.28.0** (preço de mercado por item, IAs negociando entre si, reserva, ajustar, retirada automática, espera de 60 s para revender nível). Código: `app/lib/game/mercado.dart` (parte de `partida.dart`, `extension RegrasMercado`); números em `ParametrosEconomia` e índices em `EstadoEconomia.indice` (`economia.dart`); tela `_MercadoDialog` em `jogo_screen.dart`. Testes: `mercado_test.dart` (regras) e `economia_tela_test.dart` (tela).

## 0. Portão
- Regras com "decisão do dono" não mudam sem OK dele: quem negocia com quem, o que se negocia, avião só entre aliados, aviões de troca no ar atacam se a aliança acaba, nível pelo destino × índice (decisão 6), preço travado com "ajustar", IAs entre si.
- Tudo atrás de `economia`; o Simples e o Realista não mudam. Sorteio novo só nesse ramo (o Mercado não sorteia: a vez das IAs gira pelo relógio).
- Números do §15.3 (passo de 4%, meia-vida de 120 s, limites, base 0,85, 2 por IA, mesa 3, retirada 30%, espera de 60 s): pontos de partida, livres para acertar, mas sempre com a simulação M-a (portão: índice preso num limite > 20% do tempo ou > 1 troca entre IAs a cada 10 s reprova) e com os testes "manipular não paga", "nível pelo destino" e "a IA paga pelo nível o preço de mercado" verdes.
- **Nível nunca com preço fixo** (decisão do dono, v0.21.0): com preço fixo, construir para vender vira bomba de dinheiro.
- **Construir para vender ainda dá lucro** (o nível sai do país mais barato de quem vende e chega como o 2º ou o 3º de quem compra). Medido (plano §15.10, M-c): sem trava, de 2 a 4 vezes a renda de uma Educação a partir do minuto 5; com a espera de 60 s, perto dela até o minuto 10 e de 1,5 a 3 vezes depois (a v0.27.0 já dava de 3 a 3,5 vezes). Travar mais é **decisão do dono** (opções no §15.10).
- **A IA decide pelo valor dela, nunca pela tendência do preço** (§15.5d): sem isso, as IAs entre si viram espiral.

## 0.1 Bolsa (v0.34.0; revista na v0.35.0, na v0.37.0, na v0.38.0 e na v0.39.0): recursos, descobertas, notícias, encomendas, ações e acordos
Regras e números: plano §16.1; o que cada coisa vale e por que os números são esses: plano §17 a §20. Código: `game/bolsa.dart` (`NumerosBolsa`, `RegrasBolsa`), tela `features/jogo/bolsa_tela.dart` e as peças do movimento em `pregao.dart` (letreiro, gráfico, piscadas); testes `bolsa_test.dart`, `economia_tela_test.dart` e `mercado_vivo_test.dart`. Ao mexer:
- **"o diferencial do jogo, mas não o determinante" (decisão 23 do dono).** Portão: os jeitos do `test/sim/mercado_valor_sim.dart` (robô que ataca igual e só muda o que faz com o dinheiro), rodados pelo `scripts/sim_rapida/roda.sh valor` (0,15 s de CPU por partida; 6 vezes 40, somadas pelo `junta.py`), com 6 jogadores no normal, em pontos contra quem só evolui: `completo` de +5 a +15, `casual` positivo, `cego` no zero ou abaixo, `avioes` abaixo de zero. Passou de +15, virou determinante. Com 4 jogadores dá perto de zero (rende dinheiro e não muda quem vence; dois consertos medidos e recusados, plano §19.3). Comparar sempre com o erro ao lado (±) e **medir cada parte sem os acordos** (a paz sozinha dá ~7 pontos ao robô e esconde uma parte que não rende: foi assim com os minérios);
- **avião é a alavanca, dinheiro não:** renda +25% vale ~6 pontos; petróleo (voo) ou alimentos (produção) ligados sem parar valeram de 25 a 53. Efeito de recurso que vira avião só fraco, mais caro para quem tem mais países e com a espera de 90 s; medir com ele usado sem parar (`petroleo`, `alimentos`);
- **o Mercado anda com o jogo (v0.39.0, decisão 28):** nada muda de lugar sozinho embaixo do dedo (`_Vaga`), a mensagem conta o resultado de verdade (`_negociar`), e fato novo do Mercado entra no letreiro (`FatosDoMercado`), nunca em janela nova. Verde subiu, vermelho caiu, contra 1 min atrás;
- **o preço se explica inteiro:** produção × uso × negócios (`porQueDoPreco`, teste "explica o preço inteiro"). Força nova no preço entra nessa conta e no texto do toque no gráfico;
- **nenhum sorteio:** preço, notícia e encomenda só saem de fato da partida;
- **o preço depende só de quanto há à venda (`folga`), nunca do caminho:** comprar e vender em seguida perde exatamente as duas taxas, em qualquer quantidade (testes "perde as duas taxas" dos recursos e das ações). Número que faça a compra e a venda verem preços diferentes abre bomba de dinheiro;
- **ninguém pode concentrar** (decisão 27 do dono, v0.38.0): no `scripts/sim_rapida/roda.sh vivo`, a parte de quem mais guarda um recurso (hoje 7% no meio do tempo e 25% nos piores momentos), e nenhum país com mais de 25% de uma empresa (`maximoPorPais`). Quem segura isso é o preço (`elasticidade`: cada lote custa 6% a mais que o anterior), a oferta grande (`aVenda`) e as descobertas; medir ao mexer em qualquer um deles;
- **descoberta também é fato:** quanto mais caro o recurso, mais depressa enche o medidor (`busca`), e o país é o que menos produz (`_ondeDescobrir`), nunca sorteio nem prêmio a quem já lidera;
- **rival que mexe no preço aparece na tela** (`Negocio`, os 2 últimos por cartão), e as IAs seguem as mesmas regras do jogador;
- **empresa só lucra com fato da partida** (`lucroDa`); conta em dinheiro sobe a partida toda porque todos enriquecem: dividir pela renda do mundo (`_obra`);
- **tela: uma linha por coisa, ícone no lugar de palavra; o toque explica no rodapé** (decisão 26); botão apagado, tocado, diz por quê;
- **risco é regra do dono (decisão 22):** no grupo `BR` do `economia_sim.dart`, comprar às cegas tem de dar média negativa e comprar na baixa, média positiva com perdas;
- **acordo só acaba com ataque que decola** contra o parceiro, guerra ou eliminação: aviões que já voavam quando o alvo mudou de dono não contam (era assim que ele durava ~25 s);
- notícia demais cansa: ficar perto de 3 a 4 por minuto (a linha do `mercado_valor_sim` conta); no mapa só passa a de 15% ou mais ou a que é com o jogador (`noticiaNaLinha`; plano §17.8), e mensagem nova vai para a linha de baixo (`recados.dart`), nunca em cima do mapa;
- número novo muda também o guia (`como_jogar_economia.dart` lê `NumerosBolsa`; o texto em volta é fixo).
As seções abaixo tratam da aba **Trocas**.

## 1. Regras (decisões do dono, 15/12/2026)
| Com quem | O que se negocia |
|---|---|
| Aliado | troca direta: aviões, dinheiro, níveis de Fábrica e de Infraestrutura (item por item diferente) |
| Neutro (`Relacao.neutra`: facção sem aliança e sem guerra com você, não o território sem dono) | só por dinheiro, comprando ou vendendo níveis; **nunca aviões** |
| Em guerra | nada |

- **Educação nunca se negocia.** As mesmas regras valem entre IAs.
- **Avião por dinheiro só entre aliados e com limite:** a IA só vende aviões que sobram e espera 30 s entre trocas com a mesma facção (`esperaMercado`).
- **Aviões de troca voam de verdade** (`_decolar`). Se a aliança acaba no voo, **atacam** ao chegar (`_chegada`). Se o país de destino cai no voo, seguem para outro país do comprador (`Esquadrao.entrega`).
- Dinheiro e níveis passam na hora: o doador perde um nível no país dele de nível mais baixo (fora os que ganharam nível há menos de 60 s) e o receptor ganha no país onde a IA compraria.

## 2. Onde está cada peça
| Peça | Código |
|---|---|
| Quem troca o quê | `podeTrocar`; para a IA propor, o jogador conta se pode se aliar (`_podeComAlianca`) |
| Preço de mercado: índice por item (avião, Fábrica, Infraestrutura), preço do avião, nível pelo destino × índice | `indiceDe`, `precoAviao`, `precoNivelPara`, `valorDeMercado`; `EstadoEconomia.indice`; `baseAviao`, `baseNivel`, `limitesAviao`, `limitesNivel` |
| O preço anda: troca (passo × min(1, V ÷ 100)), vencida (meio passo), volta à base (meia-vida) | `_moverIndice`, `_mudarIndice`, `_valorDaTroca`; volta em `_mercadoAvancar`; `passoIndice`, `valorPassoIndice`, `meiaVidaIndice` |
| Valor para a IA (avião pelo mercado, +50% sob ataque; nível recebido ≤ mercado e ≤ custo ÷ (1 + m); nível dado ≥ custo do que perde × (1 + m) e ≥ mercado de quem compra) | `valorRecebido`, `valorDado(f, o, para:)`, `iaAceita`, `ganhoDe`, `valorAviaoPara`, `margemMercado`, `sobAtaque` |
| Selo do jogador contra o mercado (nível que ele vende: o da IA que mais paga) | `ganhoNoMercado`, `ganhoMercadoDa`, `_mercadoDoQueDa`; tela `_porCento` e `_seloGanho` (polegar e %; menos de $ 1 = "justo"; nunca em dinheiro: o dono lia como o que ia receber) |
| O que cada um pode dar, com a reserva (dinheiro preso; aviões prometidos ≤ o que pode dar) | `avioesParaTroca`, `dinheiroParaTroca`, `reservadoDinheiro`, `dinheiroLivre` (também em `evoluir`), `avioesPrometidos`, `temParaTrocar` |
| País que perde e que ganha o nível; espera de 60 s para revender | `_paisQuePerde`, `paisQueGanha`, `esperaParaVender`; `EstadoEconomia.nivelEm`, `esperaRevenda` |
| Mesa: publicar (com `aMercado` e `ganho0`), retirar, aceitar (`querPara` na venda "a preço de mercado"), ajustar, vencimento e retiradas automáticas (ataque, mercado 30% contra, dinheiro reservado levado pela dívida) | `publicarProposta`, `retirarProposta`, `podeAceitar`, `aceitarProposta`, `ajustarProposta`, `_mercadoAvancar`, `_tirarDoJogador`; `retiradaMercado` |
| IA: aceita a 1ª proposta que lhe dá lucro (de quem for); põe até `propostasPorIA` (2) sem repetir itens, a mesa buscando `mesaIA` (3), só se alguém pode fechar | `_mercadoIA`, `_proporIA`, `_propostasDaIA`, `_alguemPode`, `_aindaVale` |
| Preço da proposta do jogador (lado, justo = sugerido = mercado arredondado a favor do outro lado, teto) | `precoNoQuero`, `precoDaProposta`; tela `_ajustarPreco` |
| Prévia ao montar (cada IA: aceita ou quanto pagaria/pediria; tocar no símbolo põe esse preço) | `previaProposta`; tela `_conferencia`, `_quem`, `_quantoPedem`, `_detalhe`, `_precoDa`, `_nivelNaTroca` (contra construir ou refazer) |
| Trocar agora: se uma IA aceita e a espera da dupla acabou, fecha na hora (v0.35.0) | `quemFecha`, `fecharAgora`; tela abre no melhor negócio de nível (`_abrirNaMelhor`) |
| IA apertada (dívida, ou atacada com menos de $ 100 livres) vende nível até 20% abaixo do mercado de quem aceita, nunca abaixo do que vale para ela (v0.35.0) | `querPara`, `_alguemPode`, `_propostasDaIA`; `descontoPressa`, `caixaBaixo` |
| Encomendas de recurso (v0.35.0), no alto da mesa | `_encomendar`, `podeEntregar`, `entregar`, `ganhoDaEncomenda` (`bolsa.dart`); tela `_encomenda` |
| Jogo salvo (`prop` com `aMercado`/`ganho0` opcionais, `pid`, `merc`, `idx`, `nivEm`) e avisos (`EventoMercado`: aceita, nova, retirada, mercadoContra, semDinheiro) | `EstadoEconomia.toJson`/`carregar` |
| Tela (layout A do dono, v0.21.4; linhas únicas na v0.37.0): dinheiro livre e cadeado com a reserva (`mercado_reserva`) no alto da janela; mesa com uma linha por proposta (selo `ganho_N`, anel `prazo_N`, `ajustar_N`, `retirar_N`, `aceitar_N`; o toque na linha `proposta_N` conta o resto em `bolsa_msg`, por cima do letreiro; cada proposta no seu lugar, `_Vaga`, v0.39.0); Dou e Quero ("20/40": os aviões que dá para dar); conferência; no rodapé, os preços (`precos_mercado`), o letreiro e as regras no ? (que param o jogo) | `jogo_screen.dart` |

## 3. O que está testado (em `mercado_test.dart`)
- Quem negocia o quê; publicar (ter o que dá, nível de um em um, até 3); prazo; a IA vende o nível pelo custo do que perde mais a margem.
- **Nível pelo destino** (decisão 6): o 1º nível da IA que vira o seu 2º custa $ 288 × 0,85 = $ 245 (recusa $ 166 e $ 244); a compra sobe a Fábrica 4%.
- **A IA paga pelo nível o preço de mercado**: 1º dela até $ 122; depois o 2º pelo índice do momento; nunca mais que construir.
- Espera de 30 s por dupla; comprar e revender aviões perde; **manipular não paga** (de 1 a 10 rodadas de compra e revenda, aviões e nível, por `aceitarProposta`, sem a espera de 60 s).
- Aviões (sobra do aliado, ataque se a aliança acaba, desvio se o destino cai, 2 países com mais aviões); prévia (quem aceita, quanto pede a mais barata).
- Abertura: 1ª proposta entre 35 e 50 s, com lucro para a IA; até 2 por IA sem repetir (a que pede aliança e a de nível; o dinheiro dela fica reservado); a normal compra nível a 0,85 e a difícil só abaixo (0,75: $ 72); as propostas das IAs dão lucro a elas e alguém pode aceitar.
- Preço da sua proposta: o sugerido é o mercado; teto; a proposta da IA que ela não faria mais (o ataque contra ela acabou) sai da mesa.
- Mercado vivo: índice (passo proporcional, limites, vencida meio passo, meia-vida); reserva (evolução e outra proposta; dívida tira a proposta com aviso; aviões prometidos); retirada por mercado 30% contra (25% fica); ajustar (preço de mercado, mesmo prazo, dinheiro livre); venda "a preço de mercado" (cada um paga o do seu destino); **IAs entre si** (a aliada atacada compra aviões da outra e o avião sobe; em guerra, não); jogo salvo (índices, `aMercado`, `ganho0`; salvo antigo na base); **espera de 60 s** (construído e comprado; jogo salvo guarda).
- Retirada da sua que dá aviões quando o ataque começa (v0.26.0).
- Tela (`economia_tela_test.dart`): preço posto no mercado, selo de polegar e %, linha de preços, reserva com cadeado e dinheiro livre, ajustar (apaga quando já está no mercado), IA apagada com o preço e acesa com "aceita", caixa verde só se alguma IA aceita, venda "a preço de mercado" da IA apertada, regras no ?; guia "Como jogar o Economia" (o texto do Mercado sai de `ParametrosEconomia`: regra nova muda também o texto fixo de `como_jogar_economia.dart`).

## 4. Simular
No `test/sim/economia_sim.dart` (skill `modo-economia` §3), um grupo por vez:
- `M-a` (portão das IAs entre si): diplomacia ligada, 4, 6 e 15 jogadores, normal e difícil, com e sem Mercado (`propostasPorIA: 0`); imprime duração, trocas entre IAs por minuto, mesa, faixa do índice, tempo preso num limite e o veredito.
- `M-a2`: só 15 jogadores no difícil, 48 sementes, sem Mercado, com 2 e com 1 proposta por IA (o caso em que o Mercado alonga a partida: 21,2 → 24,4 min; com 1 por IA, 22,3).
- `M-c` (construir para vender): jogador roteirizado que só constrói um 1º nível de Fábrica e vende, nos minutos 0, 5 e 10; lucro por minuto contra a Educação (~$ 31/min).
Registrar no §15.10 do plano.
