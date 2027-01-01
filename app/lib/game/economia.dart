part of 'partida.dart';

// Modo Economia (plano em docs/ECONOMIA_PLANO.md; skill `modo-economia`). Só vale com
// `Modo.economia`: nada aqui roda no Simples nem no Realista. Tudo conta em segundos de jogo, então
// o botão de velocidade acelera a economia junto com os aviões.

/// Evoluções de um território no Economia (as melhorias do Realista não existem aqui).
enum Evolucao {
  fabrica('Fábrica', '+25% de aviões e um pouco de dinheiro'),
  infra('Infraestrutura', 'aviões que saem daqui voam 25% mais rápido'),
  educacao('Educação', '+35% de dinheiro e +10% de aviões (chega em 1 min)');

  const Evolucao(this.nome, this.efeito);

  final String nome;
  final String efeito;
}

/// Como uma IA gasta o dinheiro (as simulações comparam estratégias; no jogo todas usam a equilibrada).
enum EstrategiaIA { equilibrada, nada, fabrica, educacao, infra }

/// Números do modo Economia. Pontos de partida acertados por simulação (`test/sim/economia_sim.dart`).
class ParametrosEconomia {
  const ParametrosEconomia({
    this.velocidadePorInfra = 0.25,
    this.rendaPotencia = 1.5,
    this.rendaComum = 1.0,
    this.rendaRemoto = 0.5,
    this.producaoPorFabrica = 0.25,
    this.rendaPorFabrica = 0.2,
    this.rendaPorEducacao = 0.35,
    this.producaoPorEducacao = 0.10,
    this.rampaEducacao = 60,
    this.custoFabrica = const [144, 288, 576],
    this.custoInfra = const [96, 192, 384],
    this.custoEducacao = const [120, 240, 480],
    this.povoNaConquista = 0.4,
    this.recuperacaoPovo = 1 / 90,
    this.dinheiroInicial = 0,
    this.prazoDivida = 120,
    this.jurosIniciais = 0.2,
    this.jurosPorRenovacao = 0.2,
    this.faltasFimDeJogo = 3,
    this.minutosDeRenda = 1,
    this.minutosDeRendaSegundo = 0.5,
    this.jurosSegundo = 0.4,
    this.iaUsaEmprestimo = true,
    this.pesosIA = const (fabrica: 1, educacao: 1, infra: 2),
    this.valorAviao = 2,
    this.urgenciaAviao = 0.5,
    this.margemMercado = const (facil: 0.05, normal: 0.15, dificil: 0.3),
    this.prazoProposta = 90,
    this.propostasDoJogador = 3,
    this.esperaMercado = 30,
    this.chanceProporIA = 0.2,
    this.inicioPropostasIA = 35,
    this.avioesPorTroca = 40,
    this.capitalNoComeco = 1,
    this.comecoAte = 120,
    this.baseAviao = 1,
    this.baseNivel = 0.85,
    this.passoIndice = 0.04,
    this.valorPassoIndice = 100,
    this.meiaVidaIndice = 120,
    this.limitesAviao = (0.6, 1.8),
    this.limitesNivel = (0.75, 1.0),
    this.propostasPorIA = 2,
    this.mesaIA = 3,
    this.retiradaMercado = 0.3,
    this.esperaRevenda = 60,
    this.bolsaAtiva = true,
    this.descontoPressa = 0.2,
    this.caixaBaixo = 100,
  });

  /// A IA apertada (dívida, ou ataque com o caixa vazio) vende um nível abaixo do preço de mercado, mas
  /// nunca abaixo do que ele vale para ela (v0.35.0).
  final double descontoPressa;

  /// Abaixo disto, a IA atacada vende um nível com pressa.
  final double caixaBaixo;

  /// Bolsa de recursos ligada (`bolsa.dart`, v0.34.0); desligada só na simulação, para comparar.
  final bool bolsaAtiva;

  /// Cada nível de Infraestrutura deixa os aviões que saem do país tanto mais rápidos (0,25 = +25%).
  /// Não há alcance: o dono tirou (15/12/2026) porque travava a partida (plano §14).
  final double velocidadePorInfra;

  /// Dinheiro por segundo de um país com povo cheio, sem educação nem fábrica, por tipo.
  final double rendaPotencia;
  final double rendaComum;
  final double rendaRemoto;

  /// Cada nível de Fábrica soma isto à produção de aviões (0,25 = +25%) e à renda ($/s).
  final double producaoPorFabrica;
  final double rendaPorFabrica;

  /// Cada nível de Educação multiplica a renda do país por (1 + [rendaPorEducacao]) e soma
  /// [producaoPorEducacao] à produção de aviões (decisão do dono, 15/12/2026: +10%), chegando aos
  /// poucos em [rampaEducacao] segundos.
  final double rendaPorEducacao;
  final double producaoPorEducacao;
  final double rampaEducacao;

  /// Custo de cada nível, em ordem (o tamanho da lista é o nível máximo). O dobro do rascunho: pelo
  /// preço do rascunho a IA comprava quase tudo e escolher não pesava (plano §14). +20% na v0.25.0
  /// (pedido do dono: "uns 20% mais caras"; eram 120/240/480, 80/160/320 e 100/200/400). Para mudar
  /// preço de novo: skill `modo-economia` §6.
  final List<int> custoFabrica;
  final List<int> custoInfra;
  final List<int> custoEducacao;

  /// Fração do povo que fica quando o país é conquistado (a revolta) e quanto volta por segundo.
  /// 40%: a partida fica tão curta quanto com 30% e a economia pesa um pouco mais (plano §14).
  final double povoNaConquista;
  final double recuperacaoPovo;

  final double dinheiroInicial;

  /// Dívida (decisão do dono, 15/12/2026): prazo de 2 min, 20%, cada renovação soma 20 pontos, a
  /// 3ª falta termina o jogo; empréstimo de até 1 min da renda, um por vez.
  final double prazoDivida;
  final double jurosIniciais;
  final double jurosPorRenovacao;
  final int faltasFimDeJogo;
  final double minutosDeRenda;

  /// O 2º empréstimo (v0.25.0, pedido do dono: "mais caro, lógico, mas que não seja tão vantagem ir
  /// pegando empréstimo e enriquecendo"): só com o 1º aberto, até [minutosDeRendaSegundo] da renda,
  /// a [jurosSegundo] (renovar soma os mesmos +20 pontos: 60%, depois 80%). A conta (plano §5.1): o
  /// investimento que mais rende devolve ~39% do preço em 2 min (Educação 1 numa Potência, com os 60 s
  /// de chegada); 40% em 2 min não se paga em dinheiro: serve para a pressa (defesa, ataque), não para
  /// enriquecer. Metade do valor: as duas dívidas juntas (1,2 + 0,7 min de renda) cabem nos 2 min de
  /// renda, sem sobra. A IA não pega o 2º.
  final double minutosDeRendaSegundo;
  final double jurosSegundo;

  /// Simulação: a IA pega empréstimo para investir.
  final bool iaUsaEmprestimo;

  /// Quanto a IA equilibrada compra de cada evolução (proporção; compra a mais atrasada). Mais
  /// Infraestrutura: é a evolução que mais pesa sozinha e encurta a partida (plano §14).
  final ({double fabrica, double educacao, double infra}) pesosIA;

  // ---- Mercado (fase 3; `mercado.dart`) ----

  /// Valor justo de um avião em dinheiro. Avião a 2: um país Comum rende ~1/s e produz ~1 avião/s,
  /// e o dinheiro não pode virar loja de aviões (plano §2). O nível de Fábrica e de Infraestrutura
  /// não tem valor fixo: vale o custo real (`valorRecebido` e `valorDado` em `mercado.dart`).
  final double valorAviao;

  /// Quanto a mais vale um avião para quem está sob ataque (0,5 = $3 em vez de $2). É o que faz a
  /// troca de aviões valer para os dois lados (v0.21.2, pedido do dono: "as propostas têm que fazer
  /// sentido"): quem está seguro dá avião por mais de $2 a quem está sob ataque, e os dois ganham.
  final double urgenciaAviao;

  /// Lucro que a IA exige numa troca, por nível (aceita se recebe ≥ dá × (1 + margem)). Com margem
  /// dos dois lados, comprar e revender à mesma IA sempre perde.
  final ({double facil, double normal, double dificil}) margemMercado;

  /// Segundos que uma proposta fica na mesa; quantas o jogador deixa abertas (a IA, uma).
  final double prazoProposta;
  final int propostasDoJogador;

  /// Segundos entre duas trocas da mesma dupla (decisão do dono para avião por dinheiro; vale para
  /// todas as trocas, para a IA não virar loja).
  final double esperaMercado;

  /// Chance, na jogada, de a IA sem proposta aberta pôr uma na mesa.
  final double chanceProporIA;

  /// Segundos de jogo a partir dos quais as IAs põem propostas (aceitar, aceitam desde que jogam,
  /// `Dificuldade.graca`: fácil 20 s, normal 15, difícil 8 desde a v0.29.0). Pedido do dono (v0.21.1): primeiras negociações em até 1:30 de relógio a 0,5×,
  /// ou seja, 45 s de jogo; com 35, a 1ª sai entre ~35 e ~45 s (simulação no `ECONOMIA_PLANO`).
  final double inicioPropostasIA;

  /// No máximo tantos aviões numa proposta da IA.
  final int avioesPorTroca;

  /// A guarda do último território (`kGuardaMax`; era a defesa da capital até a v0.28.0) vale tantas
  /// vezes mais até [comecoAte] segundos de jogo (1 = como nos outros modos). Alavanca medida para
  /// segurar as eliminações do começo (`docs/DIVISAO_PAISES_PLANO.md` §5); desligada.
  final double capitalNoComeco;
  final double comecoAte;

  // ---- Mercado vivo (v0.28.0, plano §15.3; pontos de partida a acertar por simulação) ----

  /// Índice de preço de base do avião (× `valorAviao`) e dos níveis (× o custo de construir o nível
  /// de destino). Nível a 0,85: com 1,00 nenhuma IA compra (construir sairia igual, e ela quer
  /// margem); comprar sai ~15% mais barato que construir.
  final double baseAviao;
  final double baseNivel;

  /// Uma troca mexe o índice em até [passoIndice] (4%, menos que a margem da IA fácil: mexer o preço
  /// nunca paga a própria margem), na proporção do valor dela até [valorPassoIndice] ($100).
  final double passoIndice;
  final double valorPassoIndice;

  /// O índice volta à base com meia-vida de tantos segundos de jogo.
  final double meiaVidaIndice;

  /// Limites do índice: avião $1,20 a $3,60; nível 75% a 100% do custo de construir.
  final (double, double) limitesAviao;
  final (double, double) limitesNivel;

  /// Propostas abertas por IA e quantas propostas de IA a mesa busca ter (decisão 7 do dono:
  /// "várias propostas").
  final int propostasPorIA;
  final int mesaIA;

  /// A proposta do jogador sai sozinha quando o mercado anda tanto (30% do valor dela) contra ele.
  final double retiradaMercado;

  /// Nível construído ou comprado há menos disso (segundos de jogo) não se vende (plano §15.2,
  /// item 2: a simulação M-c mostrou que construir um 1º nível para vender como o 2º de uma IA
  /// rendia de 2 a 4 vezes a Educação; saída combinada com o dono).
  final double esperaRevenda;

  List<int> custos(Evolucao e) => switch (e) {
    Evolucao.fabrica => custoFabrica,
    Evolucao.infra => custoInfra,
    Evolucao.educacao => custoEducacao,
  };

  double rendaDoTipo(TipoTerritorio t) => switch (t) {
    TipoTerritorio.potencia => rendaPotencia,
    TipoTerritorio.comum => rendaComum,
    TipoTerritorio.remoto => rendaRemoto,
  };
}

/// O que aconteceu com a dívida do jogador, para a tela avisar.
enum EventoDivida { paga, renovada }

class EventoEconomia {
  EventoEconomia(this.tipo, this.em, this.valor, this.faltas);

  final EventoDivida tipo;

  /// `Partida.tempo` em que aconteceu.
  final double em;

  /// Quanto foi pago, ou quanto se deve depois de renovar.
  final double valor;

  /// Faltas da dívida depois do fato (2 = a próxima termina o jogo).
  final int faltas;
}

/// A dívida aberta de uma facção (só uma por vez).
class Divida {
  Divida(this.devido, this.vence);

  /// Quanto se deve agora (principal mais juros).
  double devido;

  /// `Partida.tempo` do vencimento.
  double vence;

  /// Quantas vezes não pagou no vencimento (cada falta renova com juros maiores).
  int faltas = 0;

  /// O dono pediu para renovar em vez de pagar no próximo vencimento (conta como falta).
  bool renovar = false;
}

/// Estado da economia de uma partida: conta e dívida por facção; níveis e povo por território.
class EstadoEconomia {
  EstadoEconomia(int faccoes, int territorios)
    : dinheiro = List.filled(faccoes, 0.0),
      divida = List.filled(faccoes, null),
      segunda = List.filled(faccoes, null),
      niveis = {
        for (final e in Evolucao.values) e: List.filled(territorios, 0),
      },
      educacaoEfetiva = List.filled(territorios, 0.0),
      povo = List.filled(territorios, 1.0),
      gasto = List.filled(faccoes, 0.0),
      compras = List.generate(
        faccoes,
        (_) => {for (final e in Evolucao.values) e: 0},
      ),
      emprestimos = List.filled(faccoes, 0),
      trocas = List.filled(faccoes, 0),
      faltasTotais = List.filled(faccoes, 0),
      faliuEm = List.filled(faccoes, null),
      bolsa = EstadoBolsa(faccoes, territorios);

  ParametrosEconomia p = const ParametrosEconomia();

  final List<double> dinheiro;

  /// Recursos, ações, acordos e notícias (`bolsa.dart`).
  final EstadoBolsa bolsa;

  /// O 1º empréstimo aberto de cada facção.
  final List<Divida?> divida;

  /// O 2º empréstimo (só do jogador; pego com o 1º aberto, v0.25.0). Pode ficar sozinho se o 1º é pago.
  final List<Divida?> segunda;
  final Map<Evolucao, List<int>> niveis;

  /// Educação que já faz efeito (sobe até o nível comprado em `rampaEducacao` segundos).
  final List<double> educacaoEfetiva;

  /// Povo de cada território, de 0 a 1 (1 = cheio). Cai na conquista e volta aos poucos.
  final List<double> povo;

  /// Estratégia de cada IA (simulação); sem entrada, a equilibrada.
  final Map<int, EstrategiaIA> estrategia = {};

  /// IAs que não pegam empréstimo (simulação: comparar com e sem).
  final Set<int> semEmprestimo = {};

  // ---- medição (simulações) ----
  final List<double> gasto;
  final List<Map<Evolucao, int>> compras;
  final List<int> emprestimos;
  final List<int> faltasTotais;
  final List<double?> faliuEm;

  /// O jogador saiu do jogo pela 3ª falta.
  bool jogadorFaliu = false;

  /// Fatos da dívida do jogador (para os avisos da tela).
  final List<EventoEconomia> eventos = [];

  // ---- Mercado (`mercado.dart`) ----

  /// Propostas na mesa, da mais velha para a mais nova.
  final List<Proposta> propostas = [];

  /// Quando (tempo de jogo) cada país ganhou o último nível de cada evolução, construído ou
  /// comprado (`esperaRevenda`; v0.28.0).
  final Map<Evolucao, Map<int, double>> nivelEm = {
    for (final e in Evolucao.values) e: <int, double>{},
  };
  int proximaProposta = 1;

  /// Até quando (tempo de jogo) cada dupla espera para trocar de novo (chave = `Partida._chave`).
  final Map<int, double> mercadoAte = {};

  /// Trocas feitas por facção (medição).
  final List<int> trocas;

  /// Fatos do Mercado para os avisos da tela (propostas aceitas e novas da IA).
  final List<EventoMercado> eventosMercado = [];

  /// As últimas trocas fechadas, de todos: a tela mostra quem levou cada proposta (v0.39.0; não vão para o
  /// jogo salvo).
  final List<TrocaFechada> fechadas = [];

  /// O jogador estava sob ataque no último segundo de jogo (para tirar da mesa, quando o ataque
  /// começa, a proposta dele que dá aviões). Não vai para o jogo salvo.
  bool jogadorSobAtaque = false;

  /// Índice de preço do Mercado vivo (v0.28.0): avião, Fábrica e Infraestrutura (`ItemMercado.posicaoIndice`).
  late final List<double> indice = [p.baseAviao, p.baseNivel, p.baseNivel];

  /// Segundos até as IAs conferirem de novo a mesa vazia (`_mercadoAvancar`; não vai no jogo salvo).
  double relogioMercado = 0;

  /// Para o jogo salvo (os números de `p` não vão: são os padrões).
  Map<String, dynamic> toJson() => {
    'din': dinheiro,
    'div': [
      for (final d in divida)
        d == null ? null : [d.devido, d.vence, d.faltas, d.renovar],
    ],
    'div2': [
      for (final d in segunda)
        d == null ? null : [d.devido, d.vence, d.faltas, d.renovar],
    ],
    'niv': {for (final e in Evolucao.values) e.name: niveis[e]},
    'edu': educacaoEfetiva,
    'povo': povo,
    'comp': [
      for (final c in compras) [for (final e in Evolucao.values) c[e]],
    ],
    'prop': [
      for (final p in propostas)
        [
          p.id,
          p.de,
          p.da.item.name,
          p.da.qtd,
          p.quer.item.name,
          p.quer.qtd,
          p.expira,
          if (p.aMercado || p.ganho0 != 0) ...[p.aMercado ? 1 : 0, p.ganho0],
        ],
    ],
    'idx': indice,
    'bolsa': bolsa.toJson(),
    'pid': proximaProposta,
    'merc': {for (final e in mercadoAte.entries) '${e.key}': e.value},
    'nivEm': [
      for (final e in nivelEm.entries)
        for (final x in e.value.entries) [e.key.index, x.key, x.value],
    ],
  };

  /// Lê o que [toJson] gravou. Lança erro se o formato não bate (o `deJson` trata).
  void carregar(Map<String, dynamic> j) {
    List<double> nums(String k, int n) {
      final l = j[k] as List;
      if (l.length != n) throw const FormatException('tamanho');
      return [for (final v in l) (v as num).toDouble()];
    }

    dinheiro.setAll(0, nums('din', dinheiro.length));
    Divida? umaDivida(List? d) => d == null
        ? null
        : (Divida((d[0] as num).toDouble(), (d[1] as num).toDouble())
            ..faltas = d[2] as int
            ..renovar = d[3] as bool);
    final div = j['div'] as List;
    // 2º empréstimo (v0.25.0): salvo antigo não tem
    final div2 = (j['div2'] as List?) ?? List.filled(segunda.length, null);
    for (var f = 0; f < divida.length; f++) {
      divida[f] = umaDivida(div[f] as List?);
      segunda[f] = umaDivida(div2[f] as List?);
    }
    final niv = j['niv'] as Map<String, dynamic>;
    for (final e in Evolucao.values) {
      final l = niv[e.name] as List;
      if (l.length != niveis[e]!.length) throw const FormatException('tamanho');
      niveis[e]!.setAll(0, [for (final v in l) v as int]);
    }
    educacaoEfetiva.setAll(0, nums('edu', educacaoEfetiva.length));
    povo.setAll(0, nums('povo', povo.length));
    final comp = j['comp'] as List;
    for (var f = 0; f < compras.length; f++) {
      final c = comp[f] as List;
      for (var k = 0; k < Evolucao.values.length; k++) {
        compras[f][Evolucao.values[k]] = c[k] as int;
      }
    }
    // Mercado (v0.20.0): salvo antigo não tem; abre com a mesa vazia
    propostas.clear();
    for (final l in (j['prop'] as List?) ?? const []) {
      final v = l as List;
      propostas.add(
        Proposta(
          v[0] as int,
          v[1] as int,
          Oferta(ItemMercado.values.byName(v[2] as String), v[3] as int),
          Oferta(ItemMercado.values.byName(v[4] as String), v[5] as int),
          (v[6] as num).toDouble(),
          aMercado: v.length > 7 && v[7] == 1,
          ganho0: v.length > 8 ? (v[8] as num).toDouble() : 0,
        ),
      );
    }
    // Mercado vivo (v0.28.0): salvo antigo não tem índice; abre na base
    final idx = j['idx'] as List?;
    if (idx != null && idx.length == indice.length) {
      for (var k = 0; k < indice.length; k++) {
        indice[k] = (idx[k] as num).toDouble();
      }
    }
    // Bolsa (v0.34.0): salvo antigo não tem; abre com o armazém vazio e os preços normais
    final bo = j['bolsa'] as Map<String, dynamic>?;
    if (bo != null) dinheiro[kJogador] += bolsa.carregar(bo);
    proximaProposta = (j['pid'] as int?) ?? proximaProposta;
    mercadoAte.clear();
    for (final e in ((j['merc'] as Map?) ?? const {}).entries) {
      mercadoAte[int.parse(e.key as String)] = (e.value as num).toDouble();
    }
    // v0.28.0; salvo antigo: todos os níveis contam como antigos
    for (final m in nivelEm.values) {
      m.clear();
    }
    for (final v in (j['nivEm'] as List?) ?? const []) {
      final l = v as List;
      nivelEm[Evolucao.values[l[0] as int]]![l[1] as int] = (l[2] as num)
          .toDouble();
    }
  }

  int nivel(Evolucao e, int i) => niveis[e]![i];

  /// Custo do próximo nível de [e] em [i] (nulo se já está no máximo).
  int? custo(Evolucao e, int i) {
    final c = p.custos(e);
    final n = nivel(e, i);
    return n < c.length ? c[n] : null;
  }

  /// Conquista = revolta do povo (decisão do dono): o país perde todas as evoluções e parte do povo.
  void revolta(int i) {
    for (final e in Evolucao.values) {
      niveis[e]![i] = 0;
    }
    educacaoEfetiva[i] = 0;
    povo[i] = math.max(0.05, povo[i] * p.povoNaConquista);
  }
}

/// Regras do Economia dentro da `Partida` (acessam o estado privado; ver `partida.dart`).
extension RegrasEconomia on Partida {
  EstadoEconomia get _eco => eco!;

  /// Dinheiro por segundo do território [i] para o dono dele. Segue o mesmo multiplicador da produção
  /// de aviões (nível da IA e botão de produção), como os aviões.
  double rendaEm(int i) {
    final d = estado[i].dono;
    if (d == kNeutro) return 0;
    final p = _eco.p;
    final base =
        p.rendaDoTipo(tipo(i)) *
            _eco.povo[i] *
            (1 + p.rendaPorEducacao * _eco.educacaoEfetiva[i]) +
        p.rendaPorFabrica * _eco.nivel(Evolucao.fabrica, i);
    // alimentos usados: o povo rende mais (v0.35.0)
    final comida = tempo < _eco.bolsa.alimentoAte[d]
        ? 1 + NumerosBolsa.rendaAlimento
        : 1.0;
    return base * comida * _producaoDe(d);
  }

  /// Renda total da facção [f] por segundo.
  double rendaDe(int f) {
    var s = 0.0;
    for (final i in mundo.jogaveis) {
      if (estado[i].dono == f) s += rendaEm(i);
    }
    return s;
  }

  /// Fator da Infraestrutura e do petróleo na velocidade dos aviões que saem de [i].
  double _fatorVoo(int i) =>
      (1 + _eco.p.velocidadePorInfra * _eco.nivel(Evolucao.infra, i)) *
      (tempo < _eco.bolsa.combustivelAte[estado[i].dono]
          ? NumerosBolsa.fatorCombustivel
          : 1);

  /// Fator da Fábrica e da Educação (que chega aos poucos) na produção de aviões de [i].
  double _fatorProducao(int i) =>
      1 +
      _eco.p.producaoPorFabrica * _eco.nivel(Evolucao.fabrica, i) +
      _eco.p.producaoPorEducacao * _eco.educacaoEfetiva[i];

  /// Compra o próximo nível de [e] em [i] para [f]. Devolve se comprou.
  bool evoluir(int i, Evolucao e, int f) {
    if (!economia || !iniciada || acabou || estado[i].dono != f) return false;
    final c = custoPara(f, e, i);
    // o dinheiro reservado nas propostas da mesa não se gasta (v0.28.0, plano §15.5b)
    if (c == null || dinheiroLivre(f) < c) return false;
    _eco.dinheiro[f] -= c;
    _eco.niveis[e]![i]++;
    _eco.nivelEm[e]![i] = tempo;
    _eco.bolsa.desconto[f] = false;
    _eco.gasto[f] += c;
    _obra(c);
    _eco.compras[f][e] = _eco.compras[f][e]! + 1;
    return true;
  }

  /// O próximo empréstimo de [f] é o 2º (o 1º está aberto)?
  bool proximoEhSegundo(int f) => _eco.divida[f] != null;

  /// Quanto [f] pode pegar emprestado agora: sem dívida, o 1º (até `minutosDeRenda` da renda); com
  /// o 1º aberto, o 2º (até `minutosDeRendaSegundo`); com os dois, nada.
  double limiteEmprestimo(int f) {
    if (_eco.divida[f] == null) {
      return (rendaDe(f) * 60 * _eco.p.minutosDeRenda).floorToDouble();
    }
    if (_eco.segunda[f] != null) return 0;
    return (rendaDe(f) * 60 * _eco.p.minutosDeRendaSegundo).floorToDouble();
  }

  /// Juros do próximo empréstimo de [f] (20% o 1º, 40% o 2º).
  double jurosDoProximo(int f) =>
      proximoEhSegundo(f) ? _eco.p.jurosSegundo : _eco.p.jurosIniciais;

  /// Pega o próximo empréstimo inteiro que cabe (o 1º ou, com ele aberto, o 2º). Devolve o valor (0
  /// se não pôde).
  double pegarEmprestimo(int f) {
    if (!economia || acabou) return 0;
    final v = limiteEmprestimo(f);
    if (v < 1) return 0;
    final segunda = proximoEhSegundo(f);
    final d = Divida(v * (1 + jurosDoProximo(f)), tempo + _eco.p.prazoDivida);
    if (segunda) {
      _eco.segunda[f] = d;
    } else {
      _eco.divida[f] = d;
    }
    _eco.dinheiro[f] += v;
    _eco.emprestimos[f]++;
    return v;
  }

  /// A dívida [segunda] (o 2º empréstimo) ou o 1º de [f].
  Divida? dividaDe(int f, {bool segunda = false}) =>
      segunda ? _eco.segunda[f] : _eco.divida[f];

  /// Quanto [f] deve ao todo (os dois empréstimos).
  double devidoTotal(int f) =>
      (_eco.divida[f]?.devido ?? 0) + (_eco.segunda[f]?.devido ?? 0);

  /// Paga a dívida (o 1º empréstimo ou, com [segunda], o 2º) antes do vencimento. Devolve se pagou.
  bool pagarDivida(int f, {bool segunda = false}) {
    final d = dividaDe(f, segunda: segunda);
    if (d == null || _eco.dinheiro[f] < d.devido) return false;
    _quitar(f, d, segunda);
    return true;
  }

  void _quitar(int f, Divida d, bool segunda) {
    _eco.dinheiro[f] -= d.devido;
    if (segunda) {
      _eco.segunda[f] = null;
    } else {
      _eco.divida[f] = null;
    }
    if (f == kJogador) {
      _eco.eventos.add(
        EventoEconomia(EventoDivida.paga, tempo, d.devido, d.faltas),
      );
    }
  }

  /// [f] pede para renovar no próximo vencimento em vez de pagar (conta como falta), ou desiste.
  /// Devolve se havia dívida.
  bool pedirRenovacao(int f, bool renovar, {bool segunda = false}) {
    final d = dividaDe(f, segunda: segunda);
    if (d == null) return false;
    d.renovar = renovar;
    return true;
  }

  /// Um passo da economia: renda, povo, educação chegando e vencimentos.
  void _economiaAvancar(double dt) {
    final e = _eco;
    for (final i in mundo.jogaveis) {
      final d = estado[i].dono;
      if (d == kNeutro) continue;
      e.dinheiro[d] += rendaEm(i) * dt;
      if (e.povo[i] < 1) {
        e.povo[i] = math.min(1, e.povo[i] + e.p.recuperacaoPovo * dt);
      }
      final alvo = e.nivel(Evolucao.educacao, i).toDouble();
      if (e.educacaoEfetiva[i] < alvo) {
        e.educacaoEfetiva[i] = math.min(
          alvo,
          e.educacaoEfetiva[i] + dt / e.p.rampaEducacao,
        );
      }
    }
    for (var f = 0; f < faccoes; f++) {
      for (final segunda in const [false, true]) {
        final d = segunda ? e.segunda[f] : e.divida[f];
        if (d == null || tempo < d.vence) continue;
        if (!d.renovar && e.dinheiro[f] >= d.devido) {
          _quitar(f, d, segunda);
          continue;
        }
        d.faltas++;
        e.faltasTotais[f]++;
        if (d.faltas >= e.p.faltasFimDeJogo) {
          _falir(f);
          break;
        }
        // 1º: +40% na 1ª falta, +60% na 2ª (20% iniciais + 20 pontos por renovação); 2º: 60%, 80%
        final base = segunda ? e.p.jurosSegundo : e.p.jurosIniciais;
        d.devido *= 1 + base + e.p.jurosPorRenovacao * d.faltas;
        d.vence += e.p.prazoDivida;
        d.renovar = false;
        if (f == kJogador) {
          e.eventos.add(
            EventoEconomia(EventoDivida.renovada, tempo, d.devido, d.faltas),
          );
        }
      }
    }
    _bolsaAvancar(dt);
    _mercadoAvancar(dt);
  }

  /// 3ª falta (decisão do dono): o jogador perde; a IA sai do jogo e os países dela ficam neutros
  /// com os aviões que têm.
  void _falir(int f) {
    _eco.faliuEm[f] = tempo;
    _eco.divida[f] = null;
    _eco.segunda[f] = null;
    _eco.dinheiro[f] = 0;
    if (f == kJogador) {
      _eco.jogadorFaliu = true;
      resultado = Resultado.derrota;
      return;
    }
    for (final i in mundo.jogaveis) {
      if (estado[i].dono != f) continue;
      estado[i]
        ..dono = kNeutro
        ..mudouEm = tempo;
      _eco.revolta(i);
    }
    esquadroes.removeWhere((s) => s.dono == f);
  }

  /// Quanto [f] guarda para a dívida: o devido, a partir de quando falta [janela] para vencer. O
  /// difícil guarda desde que pega (120 s), o normal nos últimos 90 s, o fácil nos últimos 75 s
  /// (pagar pede 1,2 min de renda em 2 min: guardando menos que 72 s de renda, não paga).
  double _reservaDivida(int f) {
    final d = _eco.divida[f];
    if (d == null) return 0;
    final janela = switch (nivel(f)) {
      Dificuldade.facil => 75.0,
      Dificuldade.normal => 90.0,
      Dificuldade.dificil => double.infinity,
    };
    return d.vence - tempo <= janela ? d.devido : 0;
  }

  /// Simulação: a mesma escolha de evolução da IA, para o jogador robô.
  @visibleForTesting
  bool investirParaTeste(int f) => _investirIA(f);

  /// A IA [f] escolhe uma evolução pela estratégia dela e compra (pegando empréstimo se precisa e
  /// pode). Devolve se comprou.
  bool _investirIA(int f) {
    final est = _eco.estrategia[f] ?? EstrategiaIA.equilibrada;
    if (est == EstrategiaIA.nada) return false;
    final meus = [
      for (final i in _palco)
        if (estado[i].dono == f) i,
    ];
    if (meus.isEmpty) return false;
    final escolha = _escolhaIA(f, est, meus);
    if (escolha == null) return false;
    final (i, ev) = escolha;
    final c = custoPara(f, ev, i)!;
    final livre = _eco.dinheiro[f] - _reservaDivida(f);
    if (livre < c) {
      // prudência: só pega com 3 países ou mais e sem ataque a caminho (perder país depois de
      // pegar pode levar à 3ª falta)
      if (!_eco.p.iaUsaEmprestimo ||
          _eco.semEmprestimo.contains(f) ||
          _eco.divida[f] != null ||
          meus.length < 3 ||
          meus.any((i) => _hostilIndo(f, i) > 0)) {
        return false;
      }
      if (livre + limiteEmprestimo(f) < c) return false;
      pegarEmprestimo(f);
    }
    return evoluir(i, ev, f);
  }

  (int, Evolucao)? _escolhaIA(int f, EstrategiaIA est, List<int> meus) {
    int? melhor(
      Evolucao ev,
      double Function(int) nota, {
      bool Function(int)? so,
    }) {
      int? m;
      var mn = -double.infinity;
      for (final i in meus) {
        if (_eco.custo(ev, i) == null) continue;
        if (so != null && !so(i)) continue;
        final v = nota(i);
        if (v > mn) {
          mn = v;
          m = i;
        }
      }
      return m;
    }

    // Fábrica: no país que mais produz e ainda não está cheio (cheio não produz).
    int? fabrica() => melhor(
      Evolucao.fabrica,
      _producaoEm,
      so: (i) => estado[i].tropas < tetoDe(i) - 10,
    );
    // Educação: no país que mais rende e não está sendo atacado (a conquista apaga tudo).
    int? educacao() =>
        melhor(Evolucao.educacao, rendaEm, so: (i) => _hostilIndo(f, i) == 0);
    // Infraestrutura: na maior base (é de onde saem os ataques).
    int? infra() => melhor(Evolucao.infra, (i) => estado[i].tropas);

    switch (est) {
      case EstrategiaIA.nada:
        return null;
      case EstrategiaIA.fabrica:
        final i = fabrica();
        return i == null ? null : (i, Evolucao.fabrica);
      case EstrategiaIA.educacao:
        final i = educacao();
        return i == null ? null : (i, Evolucao.educacao);
      case EstrategiaIA.infra:
        final i = infra();
        return i == null ? null : (i, Evolucao.infra);
      case EstrategiaIA.equilibrada:
        // compra o tipo mais atrasado na proporção de `pesosIA`
        final c = _eco.compras[f];
        final w = _eco.p.pesosIA;
        final opcoes = <(Evolucao, int?, double)>[
          (Evolucao.fabrica, fabrica(), w.fabrica),
          (Evolucao.educacao, educacao(), w.educacao),
          (Evolucao.infra, infra(), w.infra),
        ];
        (Evolucao, int)? escolhida;
        var menor = double.infinity;
        for (final (ev, i, peso) in opcoes) {
          if (i == null) continue;
          final atraso = c[ev]! / peso;
          if (atraso < menor) {
            menor = atraso;
            escolhida = (ev, i);
          }
        }
        return escolhida == null ? null : (escolhida.$2, escolhida.$1);
    }
  }
}
