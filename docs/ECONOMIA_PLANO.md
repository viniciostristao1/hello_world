# Plano — Modo Economia (rascunho para aprovação)

Estado: **plano aprovado pelo dono em 15/12/2026; nada implementado.** Nasceu de um debate com o dono em 14–15/12/2026. Decisões 1 a 4 e 6 da §10 seguem as sugestões; a 5 foi decidida pelo dono (o modo nasce do **Realista**).
Números são **pontos de partida**: serão acertados por simulação (duelos headless, como em `niveis-ia`).

## 1. Ideia em uma frase
Um terceiro modo, **Economia**, que **nasce do Realista** (herda os 3 tipos de território, as melhorias e a defesa do número no mapa). Simples e Realista **não mudam**. A economia é o motor da guerra:
a ação continua sendo o principal e **se vence conquistando o mundo** (como hoje). Quem cuida mal da economia perde força.

Regra de ouro para não virar planilha: **poucos números, cada decisão é um toque, o efeito aparece logo no mapa.**

## 2. Recursos
| Recurso | O que é | De onde vem | Para que serve |
|---|---|---|---|
| **Aviões** | como hoje | produção de cada país (as **fábricas** aumentam) | atacar e defender |
| **Dinheiro** | uma conta só por facção | renda dos países (povo × quanto rende) + rotas de comércio | investir e pagar dívidas |
| **Povo** | tamanho/capacidade de cada país | cresce sozinho se o país vai bem | multiplica a renda |

- Dinheiro **não compra avião direto** (senão o jogador só empilha dinheiro e a produção perde o sentido).
- Dinheiro por segundo = povo × rendimento por pessoa. A **educação** aumenta o rendimento por pessoa.
- Primeira versão: o povo pode ser só um bônus interno de renda, sem número visível por país (decidir na fase 1).

## 3. Investimentos (toque no país, como as melhorias do Realista)
| Investimento | Efeito |
|---|---|
| **Fábricas** | mais produção de aviões e um pouco mais de dinheiro |
| **Infraestrutura** | maior **alcance** dos aviões e maior **limite de aviões** no país |
| **Educação** | mais rendimento do povo (efeito lento; **não é negociável**) |

- **Alcance:** o avião só vai até uma distância máxima. Para chegar longe, avança-se país a país. Ilhas/países distantes exigem infraestrutura alta (ou porto, a decidir). Só existe no modo Economia.
- ⚠️ **O Realista NÃO muda em nada: lá as melhorias continuam custando aviões, como hoje (decisão do dono, 15/12/2026).** O que segue abaixo vale **só dentro do modo Economia** (um modo separado, que apenas parte do Realista).
- **No modo Economia, evoluir NÃO custa aviões (decisão do dono, 15/12/2026).** No modo Economia, tudo que evolui um território — os 3 investimentos novos **e** as melhorias herdadas do Realista (Fortaleza, Porto, Aeroporto, Depósito) — só se consegue de duas formas: **pagando com dinheiro** ou **recebendo de um aliado numa troca** (§4). Aviões ficam só para atacar, defender e como moeda de troca.
- Cada investimento tem níveis e custo crescente. Conquistado, o país **perde** o investimento (como as melhorias do Realista) ou perde parte — a decidir.

## 4. Comércio entre aliados (troca de conteúdos)
Livre comércio = **aliados trocando coisas diferentes**, sem taxa:
- avião ⇄ dinheiro
- melhoria do Realista (Fortaleza, Porto, Aeroporto, Depósito) ⇄ avião ou dinheiro (a mesma ideia da fábrica)
- fábrica ⇄ avião
- avião ⇄ fábrica
- **educação nunca se negocia.**

Como funciona:
- O jogador faz uma **oferta** ("dou X, quero Y") a um aliado; a IA aceita se o valor for justo para ela (regra de valor por tabela, com margem que depende do nível e da relação).
- A IA também faz ofertas ao jogador (como convida para aliança hoje) e o painel de avisos mostra de forma curta.
- Trocar com aliado reaproveita a diplomacia existente (aliança de até 3, guerra, traição).
- Imposto de importação/exportação: **fora da primeira versão** (fica como ideia da fase 5).

## 5. Dívida, juros e inflação
- **Empréstimo:** botão que entra dinheiro agora. Antes de aceitar mostra a **taxa** e o **vencimento**.
- **Inflação = juros.** A taxa sobe quanto maior é a dívida em relação à renda. (Sem outro número de "inflação": o dono quis assim.)
- **Prazos:** curto (~2 min), médio (~5 min), longo (~10 min). Longo = juros um pouco maiores. (Um "ano" de jogo ≈ 30 s reais.)
- **Vencimento:** o jogo cobra principal + juros.
  - Sem dinheiro: pode **rolar** a dívida (vira dívida nova com juros maiores).
  - Passou do limite: **calote.**
- **Calote** (decisão do dono): a **produção, o rendimento do povo e a infraestrutura caem** por um tempo (e se recuperam se a dívida for resolvida). Não perde território na hora.
- **Contra outros países:** dívida com outro país (aliado) pode ser **negociada** (prazo maior, perdão parcial em troca de algo, como aviões). Fase final.

## 6. Vitória e derrota
- Vitória: **conquistar o mundo** (não resta inimigo vivo), igual ao jogo livre. Campanha e missões continuam possíveis depois.
- Derrota: igual hoje (fica sem território).
- A economia só decide **quem chega lá**: sem renda não há investimento; com dívida demais, o calote enfraquece.

## 7. Telas e interface (para a ação continuar no centro)
- Barra no topo: **dinheiro (+ por segundo)**, **dívida** e **taxa atual**.
- Toque num país: painel curto com 3 investimentos (mesmo estilo das melhorias do Realista).
- Botão **Empréstimo** (3 prazos, mostra a taxa) e **Dívidas** (lista com vencimento e contagem regressiva).
- Aviso curto quando a dívida vence, quando alguém faz oferta e quando há calote (sem poluir, regra dos avisos da v0.18.2: máx. 2).
- Menu NOVO JOGO: o modo Economia aparece no passo "modo de jogo" (Simples / Realista / Economia). No código, `Modo.economia` herda o comportamento de `Modo.realista` (`realista` passa a valer também para ele).

## 8. IAs
- A IA investe quando sobra dinheiro (prioridade por nível: fácil lento, difícil decide rápido).
- Faz ofertas de troca a aliados e aceita as justas.
- Toma empréstimo só quando tem uso (investimento/guerra) e respeita o limite; o difícil evita calote.

## 9. Fases de entrega (cada uma testável sozinha)
1. **Base:** modo Economia no menu; dinheiro; renda; fábricas, infraestrutura (alcance + limite) e educação; IA investindo; salvo. Sem dívida nem troca.
2. **Dívida e juros:** empréstimo, prazos, vencimento, rolar, calote e efeitos.
3. **Trocas entre aliados:** ofertas do jogador e da IA (avião, dinheiro, fábrica).
4. **Dívida entre países e negociação do calote.**
5. **Extras (se o dono quiser):** imposto de importação, eventos (crise/boom), povo visível, pontuação própria nos Recordes.

## 10. Coisas que ainda preciso decidir (e o que sugiro)
1. **Fábrica trocada de dono:** como se "transfere" uma fábrica entre aliados? Sugestão: o nível sobe no país escolhido do receptor e desce no do doador.
2. **Alcance:** distância em quê? Sugestão: nº de países de "salto" a partir do território de origem, ou distância no mapa. Ver `ancora` dos territórios.
3. **Valor justo das trocas:** tabela fixa (ex.: 1 nível de fábrica ≈ X aviões ≈ Y dinheiro), ajustada por simulação.
4. **Limite de dívida** em relação à renda e fórmula da taxa (ex.: taxa = base + k × dívida/renda), ajustados por simulação.
5. **Base do modo (decidido pelo dono; custo em dinheiro, 15/12):** o modo Economia **nasce do Realista**: tipos de território (Potência, Comum, Remoto), Fortaleza, Porto, Aeroporto, Depósito e neblina continuam. A economia entra por cima. Decidido: **só no modo Economia** as melhorias herdadas do Realista **deixam de custar aviões** (no Realista continuam com aviões, intocado) e passam a custar **dinheiro**, junto com os 3 investimentos novos. A fase 1 deve só trocar a moeda do custo (`Partida.melhorar` ganha o ramo do modo Economia) e rebalancear os preços em dinheiro. A revisar: Depósito (limite) e Aeroporto (velocidade) × Infraestrutura (alcance e limite), para não duplicar efeito — sugestão: Depósito e Aeroporto continuam como são, e a Infraestrutura só cuida do alcance.
6. **Campanha e Desafio do dia:** ficam só no Simples/Realista por enquanto.

## 11. Testes e qualidade (o que não pode faltar)
- Regras puras em `lib/game/` (sem tela), testes headless: renda, investimento, alcance, juros, vencimento, rolagem, calote, troca justa, salvo (`toJson/deJson`).
- Simulação IA×IA para acertar números (duelos, medição de duração da partida).
- Prévia em PNG das telas novas antes de publicar.
- O modo Economia herda todos os testes do Realista: eles devem continuar passando com `Modo.economia`.
- Nova skill do projeto (`economia`) quando a fase 1 for aprovada, e entrada no `AGENTS.md` §0.
- Nada vai para o jogo antes da aprovação do dono, fase por fase.
