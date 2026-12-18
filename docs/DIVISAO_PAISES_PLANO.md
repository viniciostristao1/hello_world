# Plano — Dividir países grandes (só no modo Economia)

**Estado:** plano de 16/12/2026; **no jogo desde a v0.27.0** (16/12/2026, "concordo com tudo" do dono, sem cortar Cazaquistão
nem Índia/Paquistão). A medição com o mapa de verdade está na §5.1; as decisões, na §10.
**FATO** = visto no código ou medido; **HIPÓTESE** = a confirmar; **DECISÃO DO DONO** = só ele muda.

## 1. Pedido e decisões
- **Pedido do dono:** Rússia em 3; EUA, Brasil, Austrália, Canadá e China em 2. O objetivo é a partida durar mais,
  mesmo com 15 jogadores.
- **DECISÃO DO DONO (16/12/2026):** só no Economia ("os países você pode dividir apenas no modo economia").
- **FATO:** essa lista dá **44** territórios jogáveis, não 46: 37 + 2 (Rússia em 3) + 5 (um a mais em cada um dos
  outros). Para chegar a 46 faltam 2 cortes (§10, decisão 2).

## 2. Por que só no Economia
| Onde vale a divisão | O que quebra |
|---|---|
| Todos os modos | campanha (missões e o "mundo todo tem 37" de `campanha_test.dart`), desafio do dia, recordes de todos os modos (25 pontos por território), **todo jogo salvo de antes** (a assinatura do mapa muda e o menu descarta), tipos do Realista e os duelos medidos |
| Realista e Economia | o mesmo, menos o Simples |
| **Só Economia (decisão do dono)** | só os recordes do Economia (§6) e nada de jogo salvo, se o mapa for escolhido pela assinatura (§7). Campanha e desafio do dia nunca são Economia; o Simples e o Realista ficam idênticos |

## 3. Como dividir
- **FATO:** o repositório não tem dado de estados ou províncias. O `mundo.json` sai do `scripts/gerar_mapa.py` a partir
  do Natural Earth 50m **admin-0** (o geojson é baixado na hora de gerar e não fica no repositório), e não se edita à
  mão (AGENTS §1).
- **Recomendado:** cortar o país por **meridiano ou paralelo** dentro do `gerar_mapa.py`, em lon/lat, **antes** de
  projetar e **antes** de juntar os países pequenos. O contorno de fora não muda (os vizinhos ficam iguais). A linha de
  corte é uma só lista de pontos, densificada de 1 em 1 grau para acompanhar a curva do meridiano na projeção, usada
  pelas duas partes: fronteira colada por construção. Sem dado novo.
- **Alternativa, não recomendada agora:** Natural Earth **admin-1** (estados) agrupados. A divisão fica com os limites
  reais, mas é mais um arquivo para baixar, e o contorno de fora dos estados não bate ponto a ponto com o admin-0: sobram
  frestas com os vizinhos. É mais código para ajustar.
- **Fronteiras reais desde a v0.29.0** (pedido do dono, 18/12/2026: "quero uma noção de realidade, nem que seja
  simulando fronteira, turvando", aceitando partes de tamanhos diferentes). Na v0.27.0 a Rússia tinha uma divisa com
  dois cortes (uma corda solta entre a Sibéria e o Extremo Oriente) e as outras eram retas. Agora o gerador baixa
  também o admin-1 (`--estados`, obrigatório com `--dividir`) e, para cada corte:
  1. junta os estados de cada parte (`DIVISOES`: campo do admin-1 e grupos);
  2. pega a fronteira comum mais longa (`fronteira`);
  3. turva os trechos retos com mais de 1° (`turva`), como o 60°N do Canadá. É um deslocamento do ponto do meio, com
     sorteio fixo por país (`divisa-<id>`), e o resto da fronteira fica como é;
  4. recorta o contorno do admin-0 por essa linha (`regiao` e `recorta`). O contorno de fora não muda e não sobra
     fresta com os vizinhos. As pontas do corte saem do país por pontos escritos à mão (`ini` e `fim`), e um
     cruzamento fora da linha é erro.
- **Os cortes** (v0.27.0 por meridiano e paralelo, protótipo no §5; v0.29.0 pelos estados):

| País | Corte (v0.27.0 → v0.29.0) | Partes (id · nome) | Países pequenos que já entram juntos hoje |
|---|---|---|---|
| Rússia | 60°L e 110°L → distritos Central, Noroeste e Volga × Urais e Sibéria × Extremo Oriente | `RUS` Rússia Europeia · `RUS_SIB` Sibéria · `RUS_ORI` Extremo Oriente | UKR, BLR, FIN, EST, LVA, LTU, MDA, GEO, ARM, AZE → Rússia Europeia |
| EUA | 100°O → região Oeste do Natural Earth (Montana, Wyoming, Colorado e Novo México na divisa) | `USA` EUA Leste · `USA_O` EUA Oeste (com Alasca e Havaí) | — |
| Canadá | 60°N → Yukon, Territórios do Noroeste e Nunavut (o 60°N turvado; as ilhas de Nunavut pelo mar da Baía e do Estreito de Hudson) | `CAN` Canadá Sul · `CAN_N` Canadá Norte | — |
| Brasil | 10°S → estados do Norte e do Nordeste × Centro-Oeste, Sudeste e Sul (de Rondônia/Mato Grosso até a Bahia/Espírito Santo) | `BRA` Brasil Sul · `BRA_N` Brasil Norte (com o Nordeste) | VEN, GUY, SUR → Norte; PRY, URY → Sul |
| Austrália | 129°L, o limite real da Austrália Ocidental (turvado) | `AUS` Austrália Oriental · `AUS_O` Austrália Ocidental | NZL → Oriental |
| China | 100°L → Xinjiang, Tibete e Qinghai × o resto (as serras de Qilian e de Hengduan, pelas divisas de Gansu, Sichuan e Yunnan) | `CHN` China Leste · `CHN_O` China Oeste | JPN, KOR, PRK, HKG, MAC → Leste; KAS → Oeste |

- **Áreas que mudaram na v0.29.0** (unidades do mapa): Brasil Norte 13.756 → 15.683 e Sul 10.955 → 9.117; EUA Oeste
  10.605 → 8.751 e Leste 11.727 → 13.581; Sibéria 22.629 → 24.644; China Oeste 10.376 → 9.612. As outras partes mudaram
  pouco; ids, ordem, países juntados e a régua dos neutros (`ar`) ficaram iguais, e o `mundo.json` saiu idêntico.

- **Ids estáveis:** a parte principal fica com o id do país, para os membros juntados continuarem achando o
  território (`indiceDe('UKR')`) e o tipo continuar valendo. As outras partes ganham um sufixo. Como o gerador ordena
  por id, os índices de todos os territórios mudam nesse arquivo; por isso ele é um arquivo à parte, com assinatura
  própria (§7).
- **O gerador confere sozinho:**
  - toda parte é maior que a Bolívia (senão seria juntada a um vizinho);
  - cada parte tem anel principal e âncora dentro dele;
  - os pontos do corte são os mesmos nas duas partes.

  Também acerta a linha de data: o pedaço de Chukotka além de 180° vai para o Extremo Oriente, e as Aleutas além de
  180° vão para o EUA Oeste.
- **Vizinhos:** no jogo não há vizinhança. O avião voa de qualquer país a qualquer outro, e o Economia não tem alcance.
  Então nenhuma parte fica "sem vizinho" no jogo. No mapa, cada parte encosta na outra pelo corte.
- **Toque e desenho:** a menor parte (Austrália Ocidental) tem mais que o dobro da área da Bolívia, então dá para tocar.
  Para o `CustomPainter`, são +7 territórios e poucos pontos de corte (o `Path` de cada um é guardado). HIPÓTESE: o
  custo é desprezível; não foi medido em aparelho. A neblina segue com alcance de 330 e não muda.

## 4. Impacto por módulo
| Módulo | Muda |
|---|---|
| `scripts/gerar_mapa.py` | opção `--dividir` com a tabela de cortes; gera `app/assets/mundo_economia.json` (cerca de +0,9 MB no APK) e grava a régua dos neutros (§6) |
| `models/mundo.dart` | `Mundo.carregar(arquivo)`; `areaRef` lida do arquivo (sem ela, a maior área, como hoje) |
| `game/partida.dart` | `Partida.nova` usa `areaRef` para os aviões neutros iniciais; o resto do motor não muda (as listas do `eco` são por território) |
| `game/tipos.dart` | tipos das 7 partes novas (§6, decisão 3) |
| Menu e `JogoScreen` | o Economia abre com o mapa dividido; o Simples, o Realista, a campanha e o desafio do dia com o de hoje. O mapa novo é carregado quando o Economia é escolhido |
| Jogo salvo (`JogoSalvo`, `JogosSalvos`, `deJson`) | escolhe o mapa pela assinatura (§7) |
| `game/pontuacao.dart` | o termo de territórios é normalizado (§6, decisão 5) |
| Campanha, desafio do dia, Continentes, neblina | nada (as janelas dos continentes são as mesmas) |
| Guia do Economia | uma linha: "no Economia, Rússia, EUA, Canadá, Brasil, China e Austrália vêm divididos" |

## 5. Medição (simulação headless, 16/12/2026)
**Como:** partidas só de IAs no Economia, como no `economia_sim.dart`: o jogador parado na Groenlândia com 9999 aviões,
diplomacia desligada e a partida terminando quando sobra 1 IA, até 30 min. O mapa de 44 é um **protótipo**: o
`mundo.json` de hoje cortado pelos meridianos e paralelos da §3, com a fronteira interna em linha reta. As 7 partes
novas são **Comum** (a parte que manteve o id ficou com o tipo do país). "Neutros de hoje" quer dizer que os aviões
neutros iniciais foram calculados com a maior área de hoje (a Rússia inteira); "ingênuo" quer dizer com a maior área
do mapa novo.

**Normal, 48 sementes:**

| Jogadores | Mapa | Mediana | Metade das IAs fora | Acabam ≤ 15 min | ≤ 30 min | IAs vivas aos 4 min |
|---|---|---|---|---|---|---|
| 4 | 37 (hoje) | 18,9 min | 18,9 min | 22 | 41 | 2,6 de 3 |
| 4 | **44, neutros de hoje** | > 30 | > 30 | 9 | 23 | 2,7 |
| 4 | 44, ingênuo | 7,9 | 7,9 | 33 | 39 | 2,3 |
| 6 | 37 (hoje) | 20,5 | 6,1 | 19 | 37 | 3,6 de 5 |
| 6 | **44, neutros de hoje** | > 30 | 6,5 | 9 | 22 | 3,6 |
| 6 | 44, ingênuo | 8,9 | 6,1 | 33 | 38 | 3,6 |
| 15 | 37 (hoje) | 24,4 | 4,0 | 5 | 35 | 7,5 de 14 |
| 15 | **44, neutros de hoje** | > 30 | 4,4 | 7 | 20 | 7,8 |
| 15 | 44, ingênuo | > 30 | 3,8 | 11 | 20 | 7,3 |

**Difícil e fácil, 24 sementes (44 com os neutros de hoje):**

| Jogadores | Nível | 37: mediana | 44: mediana | 37: metade fora | 44: metade fora | 37: ≤ 15 / ≤ 30 | 44: ≤ 15 / ≤ 30 |
|---|---|---|---|---|---|---|---|
| 6 | difícil | 9,0 min | 8,4 min | 8,3 min | 8,0 min | 23 / 24 | 21 / 24 |
| 15 | difícil | 15,0 | 16,8 | 9,3 | 10,1 | 13 / 24 | 8 / 23 |
| 6 | fácil | > 30 | > 30 | 11,8 | 19,9 | 0 / 1 | 0 / 0 |
| 15 | fácil | > 30 | > 30 | 4,7 | 5,7 | 0 / 1 | 0 / 0 |

**Regra candidata para o começo: cada IA começa com 2 países** (o dela e o neutro mais perto). Normal, 48 sementes:

| Jogadores | Mapa | Mediana | Metade das IAs fora | ≤ 15 | ≤ 30 | IAs vivas aos 4 min |
|---|---|---|---|---|---|---|
| 6 | 37 + 2 países | 22,9 min | 7,2 min (hoje 6,1) | 14 | 37 | 3,9 |
| 6 | 44 + 2 países | > 30 | 6,7 | 3 | 22 | 3,9 |
| 15 | 37 + 2 países | > 30 | 5,8 (hoje 4,0) | 2 | 19 | 9,4 |
| 15 | 44 + 2 países | > 30 | 5,7 | 0 | 11 | 9,7 |

**O que dizem os números:**
1. **FATO:** com os neutros de hoje, a divisão deixa a partida de IAs **bem mais longa** no normal: em 30 min acabam
   23, 22 e 20 de 48 (4, 6 e 15 jogadores), contra 41, 37 e 35 hoje. No difícil muda pouco com 6 jogadores e alonga
   um pouco com 15. O fácil não termina sozinho em nenhum dos dois mapas.
2. **FATO:** a divisão **não segura as eliminações do começo.** Metade das IAs sai em ~4 min com 15 jogadores (4,0
   contra 4,4) e em ~6 min com 6 (6,1 contra 6,5). Ela alonga o meio e o fim (há mais países a tomar), não o começo,
   que é decidido por cada facção nascer com 1 país só.
3. **FATO:** **sem fixar a régua dos neutros, a divisão faz o contrário.** A maior área passa a ser a de uma parte
   (24.615 contra 64.581), todos os neutros do mundo ganham aviões (640 → 939 no total; com a régua de hoje, 754) e as
   partidas de 4 e 6 jogadores **encurtam**: acabam em 15 min 33 de 48, contra 22 e 19 hoje. HIPÓTESE do porquê: com
   os neutros caros, as IAs se atacam mais cedo. Fixar a régua é obrigatório.
4. **FATO:** começar com 2 países atrasa um pouco as primeiras eliminações (metade fora: 4,0 → 5,8 min com 15
   jogadores) e alonga ainda mais o todo. É um efeito pequeno no começo.
5. **Resposta:** a divisão resolve "partida curta" no sentido de **partida inteira mais longa**, talvez até demais com
   4 a 6 jogadores (menos da metade termina em 30 min). Ela **não basta** para o "metade some nos primeiros minutos":
   para isso precisa de uma regra para o começo (§6, decisão 6).

**Ressalvas (os números são direção, não valor exato):**
- partida só de IAs: o jogador de verdade fecha a partida mais cedo;
- diplomacia desligada: com alianças, nenhuma partida de IAs acaba;
- as partes novas como Comum: com os tipos recomendados (5 Remotos, que produzem 0,6 e defendem ×1,4), a partida deve
  alongar mais;
- polígonos do protótipo;
- mediana instável: a partida ou acaba cedo ou se arrasta, então valem mais as contagens ≤ 15 e ≤ 30;
- ruído: ±7 é acaso com 48 sementes; ±4 com 24.

### 5.1 Medição com o mapa de verdade (v0.27.0, 24 sementes, normal)
O `mundo_economia.json` gerado (cortes em lon/lat antes de projetar, partes com os tipos da §6) e os aviões neutros
pela régua do arquivo (a de hoje), como nas partidas acima.

| Jogadores | Mapa | Mediana | Metade das IAs fora | ≤ 15 / ≤ 20 / ≤ 30 min | IAs vivas aos 2 e 4 min |
|---|---|---|---|---|---|
| 6 | 37 (hoje) | 20,5 min | 6,3 min | 10 / 12 / 18 | 4,9 / 3,8 de 5 |
| 6 | **44** | **17,7** | 5,5 | 12 / **14** / 18 | 4,8 / 3,9 |
| 15 | 37 (hoje) | 23,5 | 4,0 | 2 / 6 / 20 | 10,5 / 7,4 de 14 |
| 15 | **44** | 27,8 | 4,8 | 4 / 7 / 15 | 10,8 / 8,0 |

- **Meta do dono (decisão 4, recomendação aceita): metade das partidas em até 20 min com 6 jogadores no normal.** Com
  a régua de hoje, 14 de 24 acabam em até 20 min: cumpre. Outras réguas (48.000, 38.000, 30.000) deram medianas de 25,1,
  23,4 e 9,9 min, sem tendência clara (ruído de ±4 em 24 sementes). Fica a do arquivo.
- O protótipo da §5 alongava mais (polígonos retos e partes Comuns); o mapa de verdade, com 5 partes Remotas, ficou
  perto do de hoje com 6 jogadores e mais longo com 15.
- **Alavancas do começo (decisão 6):**

| Jogadores | Regra | Mediana | Metade das IAs fora | ≤ 20 min | IAs vivas aos 2 e 4 min |
|---|---|---|---|---|---|
| 6 | nenhuma | 17,7 | 5,5 | 14 de 24 | 4,8 / 3,9 |
| 6 | cada IA com 2 países | 28,6 | 7,4 | 5 | 4,7 / 3,9 |
| 6 | capital ×2 nos 2 primeiros minutos | 24,7 | 6,2 | 8 | 4,9 / 3,8 |
| 15 | nenhuma | 27,8 | 4,8 | 7 | 10,8 / 8,0 |
| 15 | cada IA com 2 países | > 30 | 6,1 | 1 | 12,8 / 10,1 |
| 15 | capital ×2 nos 2 primeiros minutos | > 30 | 5,7 | 6 | 12,3 / 9,8 |

  As duas seguram o começo (mais IAs vivas aos 2 e 4 min) e as duas quebram a meta de 20 min. **Decisão do Claude:
  nenhuma ligada.** A capital ficou como parâmetro desligado (`ParametrosEconomia.capitalNoComeco`, padrão 1, com
  teste): ligar é mudar um número. Os 2 países não entraram no código.

## 6. Balanceamento
- **Régua dos neutros fixa (obrigatório):** os aviões neutros iniciais usam a maior área do mapa de hoje (a Rússia
  inteira, gravada no arquivo do mapa). Assim, os países fora da divisão começam iguais a hoje, e cada parte começa com
  17 a 23 aviões, contra 22 a 30 do país inteiro.
- **Capital ×3** (todos os modos desde a v0.21.2): não muda. Na v0.29.0 virou a guarda de 50 aviões no último país,
  em todos os modos (pedido do dono, 18/12/2026; `capitalNoComeco` passou a multiplicar a guarda, ainda desligado).
- **Tipos das partes** (decisão 3): recomendo que a parte principal fique com o tipo do país. EUA Leste, Canadá Sul,
  Austrália Oriental e China Leste ficam Potência; Rússia Europeia e Brasil Sul ficam Comum. Para as partes novas:
  - **Remoto** (gelo, deserto, montanha, como Groenlândia, Mongólia e Cazaquistão): Canadá Norte, Sibéria, Extremo
    Oriente, China Oeste e Austrália Ocidental;
  - **Comum:** EUA Oeste e Brasil Norte. Duas Potências lado a lado deixariam a América do Norte rica demais; o EUA
    Oeste como Comum é o que foi medido.
- **Pontuação** (decisão 5): o termo "25 por território" vira 25 × 37 ÷ jogáveis por território. No mapa de 37, os
  pontos são os mesmos de hoje; no de 44, o recorde do Economia continua comparável. Pela skill
  `pontuacao-recordes`, isso é avisado ao dono.

## 7. Jogo salvo e migração
- O mapa novo tem outra assinatura (`assinaturaDe`: número de territórios, de jogáveis e o último id). O salvo guarda
  `sig`.
- Ao abrir (Retomar e Jogos salvos), o jogo **escolhe o mapa pela assinatura, não pelo modo**. O Economia salvo antes
  da divisão continua no mapa de 37, e o novo vai no de 44. Assim nenhum jogo salvo se perde. "Não abre mais" só
  aparece se nenhum mapa bater.
- As listas do `eco` (níveis, povo) são por território: valem sempre para o mapa do salvo.
- HIPÓTESE: a assinatura de hoje distingue os dois mapas (100:37 contra 107:44). Para não depender de contagem, o
  arquivo novo pode levar um nome de mapa na assinatura.

## 8. Testes a criar
- Mapa (`mundo_test.dart`, para o arquivo novo):
  - 107 territórios e 44 jogáveis;
  - os 13 ids das partes, cada parte maior que a Bolívia e com a âncora dentro;
  - os pontos do corte iguais nas duas partes;
  - membros: UKR → Rússia Europeia, VEN → Brasil Norte, JPN → China Leste, NZL → Austrália Oriental;
  - assinatura diferente da do mapa de 37.
- O Simples, o Realista, a campanha e o desafio do dia continuam no mapa de 37 (`menu_test`, `campanha_test`).
- Neutros pela régua fixa: país fora da divisão começa com os mesmos aviões nos dois mapas (`economia_test`).
- Jogo salvo: o Economia salvo no mapa de 37 abre no de 37; o novo abre no de 44; a lista de Jogos salvos mostra os
  dois (`jogo_salvo_test`).
- Tipos das partes (`economia_test`).
- Pontuação: no mapa de 37, os mesmos pontos de hoje (`recordes_test`).
- Prévia em PNG do mapa (teste temporário), conferida antes de publicar, com um toque em cada parte.

## 9. Fases (cada uma testável; só com "pode implementar")
- **B1. Gerador:** cortes no `gerar_mapa.py` (`--dividir`), o arquivo `mundo_economia.json` com a régua e os testes do
  mapa. O jogo ainda não o usa.
- **B2. Jogo:** `Mundo.carregar(arquivo)`, `areaRef`, o Economia no mapa novo, salvo pela assinatura, tipos das partes,
  pontuação normalizada e prévia em PNG.
- **B3. Medir de novo** com os tipos e os polígonos de verdade (grupo D no `economia_sim.dart`, diplomacia ligada e
  desligada) e mostrar ao dono a prévia do mapa e a duração. Número de balanceamento só muda com o OK dele.
- **B4. Publicar** (skill `publicar-conquista`).

## 10. Decisões (16/12/2026: "concordo com tudo", sem cortar Cazaquistão nem Índia/Paquistão)
1. **Começar:** feito na v0.27.0 (B1 e B2), com a medição B3 na §5.1.
2. **44 territórios.** Cazaquistão e Índia/Paquistão não se dividem (dono).
3. **Tipos das partes:** os da §6 (`kRemotos` em `tipos.dart`).
4. **Meta de duração do Economia:** metade das partidas de IAs em até 20 min com 6 jogadores no normal. Cumprida com a
   régua de hoje (§5.1).
5. **Pontuação normalizada:** feita (`kJogaveisReferencia` em `pontuacao.dart`).
6. **Regra para o começo:** medidas as duas alavancas (§5.1); nenhuma ligada, porque as duas quebram a meta do item 4.

Texto do plano antes da implementação (as recomendações que o dono aceitou):

1. **Começar?** Recomendo B1 e B2 juntos e a medição B3 antes de publicar.
2. **44 ou 46 territórios?** Recomendo **44** (a lista pedida): o efeito medido já é grande. Para 46, os candidatos
   são Cazaquistão em 2 e Índia/Paquistão (o Paquistão hoje está juntado à Índia).
3. **Tipos das partes:** os da §6.
4. **Meta de duração do Economia:** o plano do Economia tinha 15 min (§14 de `ECONOMIA_PLANO.md`). Com a divisão,
   menos da metade das partidas de IAs normais termina em 30 min. Qual é a meta nova?
5. **Pontuação normalizada** (§6): recomendo sim.
6. **Regra para o começo** (a divisão não segura as eliminações dos primeiros minutos): recomendo medir antes 2
   alavancas, cada IA com 2 países (medido acima: efeito pequeno) e capital mais forte só nos 2 primeiros minutos (não
   medida), e só então escolher.
