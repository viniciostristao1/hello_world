# Plano — Modo Economia

**Estado:** plano aprovado pelo dono em 15/12/2026 (revisado em seguida); **nada implementado**.
Nasceu de um debate entre o dono e o Claude em 14–15/12/2026. Os números são **pontos de partida**:
serão acertados por simulação (duelos headless, como em `niveis-ia`) antes de qualquer versão.

Como ler: §1 a §8 são as regras; §9 as fases; §10 o impacto no código; §11 os testes;
§12 as decisões já tomadas pelo dono; **§13 as dúvidas e riscos conhecidos** (ponto de partida de uma auditoria).

## 1. Ideia
Um terceiro modo, **Economia**, ao lado de Simples e Realista. Ele **nasce do Realista**: herda os 3 tipos de
território (Potência, Comum, Remoto), as melhorias (Fortaleza, Porto, Aeroporto, Depósito), a neblina e o número do
mapa já com a defesa. **O Simples e o Realista não mudam em nada** (no Realista as melhorias continuam custando aviões).

A economia é o **motor da guerra**: a ação continua sendo o principal e **vence quem conquista o mundo**. Quem cuida mal
da economia perde força. Regra para não virar planilha: **poucos números, cada decisão é um toque, o efeito aparece logo
no mapa.**

## 2. Recursos
| Recurso | O que é | De onde vem | Para que serve |
|---|---|---|---|
| **Aviões** | como hoje, por território | produção de cada território (fábricas e Porto aumentam) | atacar, defender e moeda de troca com aliados |
| **Dinheiro** | uma conta por facção | renda dos territórios (§2.1) | comprar investimentos e melhorias; pagar dívidas |
| **Povo** | capacidade de renda de cada território | cresce sozinho se o território vai bem | multiplica a renda |

- Dinheiro **não compra avião direto** (senão só se empilharia dinheiro e a produção perderia o sentido).
- A conta de dinheiro (e as dívidas) é **da facção**, não do território. Território conquistado muda de dono, a conta não.
- Facção eliminada: a conta e as dívidas somem junto.

### 2.1 Renda
`renda por segundo = soma, nos territórios da facção, de povo × rendimento por pessoa + bônus de fábricas`
- A **educação** aumenta o rendimento por pessoa daquele território. Efeito lento.
- As **fábricas** acrescentam um bônus de dinheiro e, principalmente, produção de aviões.
- O **tipo do território** (Potência, Comum, Remoto) dá o povo e o rendimento base (valores a definir).
- Primeira versão: o povo pode ser só um multiplicador interno por território, sem número visível (decidir na fase 1).

## 3. Evoluir um território (só no modo Economia)
**Regra do dono: no modo Economia, evoluir não custa aviões.** Tudo que evolui um território só se obtém de duas formas:
**pagando com dinheiro** ou **recebendo de um aliado numa troca** (§4). Aviões ficam para atacar, defender e como moeda de troca.

| Evolução | Efeito | Origem |
|---|---|---|
| **Fábrica** (níveis) | mais produção de aviões e um pouco mais de dinheiro | nova |
| **Infraestrutura** (níveis) | maior **alcance** dos aviões | nova |
| **Educação** (níveis) | mais rendimento do povo | nova; **não negociável** |
| Fortaleza, Porto, Aeroporto, Depósito | como no Realista (defesa ×1,5; produção ×1,5; velocidade ×1,5; limite 150) | herdadas; no Economia passam a custar dinheiro |

- Cada evolução tem custo em dinheiro crescente. Conquistado, o território **perde** as evoluções (como as melhorias do
  Realista hoje). Se perde tudo ou só parte: ver §13.
- **Alcance** (só no Economia): o avião só vai até uma distância máxima; para ir longe, avança-se país a país. Ilhas e
  países distantes exigem infraestrutura alta. Vale para o jogador, para as IAs, para o modo automático e para o reforço de aliados.

## 4. Comércio entre aliados (troca de conteúdos)
"Livre comércio" aqui = **aliados trocando coisas diferentes, sem taxa**. Itens negociáveis:
**aviões, dinheiro, níveis de fábrica e as melhorias herdadas** (Fortaleza, Porto, Aeroporto, Depósito).
**Educação nunca se negocia.** (Infraestrutura: ver §13.)

Trocas possíveis: qualquer item por outro item diferente (ex.: aviões por dinheiro, fábrica por aviões, melhoria por dinheiro).
- O jogador faz uma **oferta** ("dou X, quero Y") a um aliado; a IA aceita se o valor for justo para ela (tabela de valor
  por tabela, com margem que depende do nível da IA e da relação).
- A IA também faz ofertas ao jogador (como convida para aliança hoje); aparece no painel de avisos de forma curta.
- Aviões trocados **viajam de verdade**: saem de um território do doador e chegam ao território do receptor como o reforço a aliado que já existe.
- Dinheiro e níveis passam na hora. Para um nível, o doador **perde** o nível num território escolhido e o receptor **ganha** em outro.
- Só entre aliados (aliança de até 3, a diplomacia que já existe). Se a aliança acaba, o que já foi trocado fica.
- Imposto de importação/exportação: **fora** da primeira versão (ideia da fase 5).

## 5. Dívida, juros e inflação
- **Empréstimo:** botão que entra dinheiro agora, vindo de um "banco" do jogo (nas fases 2 e 3). Antes de aceitar mostra **taxa** e **vencimento**.
- **Inflação = juros.** A taxa sobe quanto maior é a dívida em relação à renda. Não há outro número de "inflação" (decisão do dono).
- **Prazos:** curto (~2 min), médio (~5 min), longo (~10 min). Prazo longo tem juros um pouco maiores. Tempo em segundos de jogo.
- **Vencimento:** o jogo cobra principal + juros. Sem dinheiro, o jogador pode **rolar** a dívida (vira dívida nova com juros maiores).
- **Calote:** quando a dívida passa do limite (§13). Efeito (decisão do dono): **produção, rendimento do povo e infraestrutura caem**. Não se perde território por isso.
- **Dívida entre países** (fase 4): empréstimo de um aliado; o calote contra outro país pode ser **negociado** (prazo maior, perdão parcial em troca de algo, como aviões).

## 6. Vitória e derrota
- Vitória: **conquistar o mundo** (não resta inimigo vivo), igual ao jogo livre. Derrota: ficar sem território.
- A economia só decide **quem chega lá**. As regras novas da v0.18.3 continuam valendo no Economia: capital defende ×2 e IAs só atacam após 30 s.
- Campanha, Desafio do dia, Relâmpago (limite de tempo) e Recordes: **ficam fora do Economia** por enquanto (§12).

## 7. Interface
- Barra no topo: **dinheiro (+ por segundo)**, **dívida** e **taxa atual**.
- Toque num território: painel curto com as evoluções (mesmo estilo das melhorias do Realista), preços em dinheiro.
- Botão **Empréstimo** (3 prazos, mostra a taxa) e **Dívidas** (lista com vencimento e contagem regressiva); botão **Trocas** (oferta a aliado).
- Avisos curtos: vencimento, oferta recebida, calote (regra dos avisos da v0.18.2: no máximo 2 de uma vez).
- Menu NOVO JOGO: no passo "modo de jogo", três opções: Simples / Realista / Economia. No Economia a neblina continua como no Realista.

## 8. IAs
- Investem em dinheiro quando sobra (a ordem de prioridade depende do nível: fácil lento, difícil decide rápido).
- Aceitam trocas justas e fazem ofertas a aliados.
- Tomam empréstimo só quando há uso (investimento ou guerra), respeitam o limite; o difícil evita calote.
- Respeitam o alcance dos aviões ao escolher alvos.

## 9. Fases de entrega (cada uma testável sozinha, só com aprovação do dono)
1. **Base:** `Modo.economia` no menu; dinheiro; renda; fábrica, infraestrutura (alcance) e educação; melhorias do Realista pagas em dinheiro; IA investindo; salvo. **Sem dívida nem troca.**
2. **Dívida e juros:** empréstimo do banco, prazos, vencimento, rolar, calote e efeitos.
3. **Trocas entre aliados:** ofertas do jogador e da IA (aviões, dinheiro, fábrica, melhorias).
4. **Dívida entre países** e negociação do calote.
5. **Extras (só se o dono quiser):** imposto de importação, eventos (crise/boom), povo visível, pontuação própria nos Recordes.

## 10. Impacto no código (onde mexer, para o Opus conferir)
- `Modo` (enum) ganha `economia`; hoje o código usa `realista` em ~15 lugares fora de `partida.dart` (menu, jogo, painter, salvo, pontuação): decidir se `realista` passa a ser verdadeiro também para o Economia ou se há um getter novo.
- `Partida.melhorar` (custo hoje em aviões, dividido entre todos os territórios do dono): ganha o ramo em dinheiro.
- `Partida.enviar`, `distribuir` (modo automático), `alvoDaIA` e reforço de aliados: respeitar o alcance.
- `EstadoTerritorio` (guarda `melhorias` em bits): níveis de fábrica/infra/educação precisam de campos novos.
- Salvo (`toJson/deJson`): novos campos com padrão seguro para saves antigos.
- Pontuação/recordes: hoje o realista multiplica ×1,25; o Economia fica fora dos Recordes até a fase 5.
- Skills e docs: nova skill `economia`; `AGENTS.md` §0; `modo-realista` ganha aviso de que o Economia herda dele.

## 11. Testes e qualidade
- Regras puras em `lib/game/` (sem tela), testes headless: renda, investimento, alcance, juros, vencimento, rolagem, calote, troca justa, salvo.
- Simulação IA×IA para acertar números (duelos e medição de duração da partida, como na v0.18.2).
- O Economia herda todos os testes do Realista; eles devem passar também com `Modo.economia`, e o Realista não pode mudar de resultado.
- Prévia em PNG das telas novas antes de publicar.
- Nada vai para o jogo antes da aprovação do dono, fase por fase.

## 12. Decisões já tomadas pelo dono
1. O Economia é um modo **separado**, que **nasce do Realista**. O Realista e o Simples não mudam (no Realista paga-se com aviões).
2. **Vitória por conquista** do mundo; a economia só ajuda.
3. No Economia, **evoluir não custa aviões**: só dinheiro ou troca com aliado. Educação não se negocia.
4. **Inflação = juros**, que sobem com a dívida; as dívidas têm prazo e vencimento.
5. **Calote:** produção, rendimento do povo e infraestrutura caem; contra outros países pode haver negociação.
6. Trocas entre aliados de conteúdos diferentes (aviões, dinheiro, fábrica, melhorias).
7. Campanha, Desafio do dia e Recordes ficam fora do Economia por enquanto (sugestão aceita).

## 13. Dúvidas e riscos conhecidos (para a auditoria)
1. **Sobreposição de efeitos:** Fábrica (produção) × Porto (produção ×1,5); Infraestrutura × Depósito (limite) e Aeroporto (velocidade). Sugestão: a Infraestrutura cuida só do **alcance**; Depósito e Aeroporto ficam como no Realista. (A versão anterior do plano dava à Infraestrutura "alcance e limite": ficou só alcance aqui.)
2. **Infraestrutura é negociável?** Sugestão: sim, como a fábrica (só a educação fica de fora). A decidir.
3. **Perda ao conquistar:** perde tudo (como o Realista hoje) ou só parte? Perder tudo castiga demais quem investiu muito num território.
4. **Alcance:** medido em saltos de território vizinho ou em distância no mapa (`ancora`)? Ilhas e Porto: o Porto resolve o alcance?
5. **Taxa fixa ou variável:** a taxa vale a do dia da contratação ou muda enquanto a dívida cresce? Taxa variável pode causar espiral (renda cai ao perder território, taxa sobe, mais calote).
6. **Escala de tempo:** taxa por "ano" de jogo (≈30 s reais) ou por segundo? Prazos estão em minutos de jogo.
7. **Limite de dívida** e fórmula da taxa (ex.: base + k × dívida/renda) e quantos empréstimos ao mesmo tempo: a simulação decide.
8. **Calote:** o efeito dura um tempo fixo ou até a dívida ser resolvida? Há risco de espiral (calote reduz renda, que dificulta pagar).
9. **Valor justo das trocas:** tabela de equivalência (avião ≈ dinheiro ≈ nível); risco de o jogador explorar a IA por margem de aceite.
10. **Dinheiro inicial** e o menu "aviões bônus" (hoje 0/25/50/100): no Economia viram dinheiro inicial, aviões ou ambos?
11. **Povo:** aparece em número ou fica só um multiplicador? Cresce até quê? Cai quando o território é atacado?
12. **Balanceamento geral:** a economia pode deixar a partida lenta demais ou favorecer quem fica parado; a simulação deve medir a duração e a vitória por nível.
13. **Interface:** muitos botões novos (empréstimo, dívidas, trocas, painel de evolução) numa tela que já tem muitos; avaliar o que vira menu.
