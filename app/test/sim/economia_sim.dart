import 'package:conquista_mundo/game/partida.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ajuda.dart';

/// Simulações do modo Economia (skill `modo-economia` §3). Não é teste de regra: imprime medidas.
/// Rodar UM grupo por vez (PROTOCOLO_VPS), por exemplo:
///   flutter test test/sim/economia_sim.dart --plain-name 'E1'
/// As baterias com alcance (antes de o dono tirar o alcance) e a da Fábrica subindo o limite de 99 (descartada)
/// estão no plano §14.
///
/// Partida só de IAs: o jogador fica parado na Groenlândia com 9999 aviões (ninguém o toma) e a
/// partida "acaba" quando sobra uma IA viva. Duelo: 2 IAs, posições trocadas a cada semente, vence
/// quem tem mais mundo no fim.
void main() {
  // o mapa do modo Economia (44 países); até a v0.33.0 as medidas saíram do mapa de 37
  final mundo = carregarMundoEconomiaDeTeste();
  final grl = idx(mundo, 'GRL');
  const passo = 0.1;
  const marcos = [300, 600, 900, 1200, 1800];

  int vivas(Partida p) => [
    for (var f = 1; f < p.faccoes; f++)
      if (p.viva(f)) f,
  ].length;

  Partida montar({
    required int ias,
    required int semente,
    Modo modo = Modo.economia,
    Dificuldade nivel = Dificuldade.normal,
    ParametrosEconomia? par,
    EstrategiaIA? todas,
    bool diplomacia = false,
  }) {
    final p = Partida.nova(
      mundo,
      Config(
        adversarios: ias,
        semente: semente,
        dificuldade: nivel,
        modo: modo,
      ),
    )..diplomaciaAtiva = diplomacia;
    if (par != null) p.eco!.p = par;
    if (todas != null) {
      for (var f = 1; f <= ias; f++) {
        p.eco!.estrategia[f] = todas;
      }
    }
    p.iniciar(grl);
    p.estado[grl].tropas = 9999;
    return p;
  }

  /// Joga até sobrar uma IA (ou [ate] segundos) e resume.
  Map<String, num> jogar(Partida p, {double ate = 1800}) {
    final vivosEm = <int, int>{};
    double? fim;
    var k = 0;
    var t = 0.0;
    while (t < ate) {
      p.avancar(passo);
      t += passo;
      while (k < marcos.length && t >= marcos[k] - 1e-9) {
        vivosEm[marcos[k]] = vivas(p);
        k++;
      }
      if (t > 31 && vivas(p) <= 1) {
        fim = t;
        break;
      }
    }
    for (; k < marcos.length; k++) {
      vivosEm[marcos[k]] = vivas(p);
    }
    final r = <String, num>{
      'fim': fim ?? double.infinity,
      for (final m in marcos) 'v$m': vivosEm[m]!,
    };
    final e = p.eco;
    if (e != null) {
      final ias = p.faccoes - 1;
      num soma(num Function(int f) g) =>
          [for (var f = 1; f <= ias; f++) g(f)].fold<num>(0, (a, b) => a + b);
      r['gasto'] = soma((f) => e.gasto[f]) / ias;
      for (final ev in Evolucao.values) {
        r[ev.name] = soma((f) => e.compras[f][ev]!) / ias;
      }
      r['emprest'] = soma((f) => e.emprestimos[f]) / ias;
      r['faltas'] = soma((f) => e.faltasTotais[f]) / ias;
      r['falidas'] = soma((f) => e.faliuEm[f] == null ? 0 : 1);
      r['rendaFim'] = soma((f) => p.viva(f) ? p.rendaDe(f) : 0);
    }
    return r;
  }

  String min(num s) => s.isInfinite ? '>30' : (s / 60).toStringAsFixed(1);

  /// Bateria de [jogos] sementes; imprime a mediana do fim, quantas acabam até 15 e 30 min e as
  /// médias do resto.
  void bateria(
    String nome, {
    required int ias,
    int jogos = 16,
    Modo modo = Modo.economia,
    Dificuldade nivel = Dificuldade.normal,
    ParametrosEconomia? par,
    EstrategiaIA? todas,
  }) {
    final rs = [
      for (var s = 1; s <= jogos; s++)
        jogar(
          montar(
            ias: ias,
            semente: s,
            modo: modo,
            nivel: nivel,
            par: par,
            todas: todas,
          ),
        ),
    ];
    final fins = [for (final r in rs) r['fim']!]..sort();
    final med = fins[fins.length ~/ 2];
    double media(String k) =>
        rs.fold<double>(0, (a, r) => a + (r[k] ?? 0)) / rs.length;
    final ate15 = fins.where((f) => f <= 900).length;
    final ate30 = fins.where((f) => f <= 1800).length;
    final b = StringBuffer(
      'SIM|$nome|${ias + 1} jog|${nivel.name}|mediana ${min(med)} min'
      '|acabam <=15min $ate15/$jogos, <=30min $ate30/$jogos'
      '|IAs vivas 5/10/15/20 min: ${media('v300').toStringAsFixed(1)}/'
      '${media('v600').toStringAsFixed(1)}/${media('v900').toStringAsFixed(1)}/'
      '${media('v1200').toStringAsFixed(1)}',
    );
    if (rs.first.containsKey('gasto')) {
      b.write(
        '|gasto/IA ${media('gasto').toStringAsFixed(0)}'
        '|fab ${media('fabrica').toStringAsFixed(1)} inf ${media('infra').toStringAsFixed(1)}'
        ' edu ${media('educacao').toStringAsFixed(1)}'
        '|emprest ${media('emprest').toStringAsFixed(2)} faltas ${media('faltas').toStringAsFixed(2)}'
        ' falidas ${media('falidas').toStringAsFixed(2)}',
      );
    }
    // ignore: avoid_print
    print(b);
  }

  /// Duelo: IA A contra IA B, 2 IAs, [jogos] sementes, posições trocadas nas pares. Vitórias de A.
  void duelo(
    String nome, {
    required EstrategiaIA a,
    required EstrategiaIA b,
    bool emprestimoA = true,
    bool emprestimoB = true,
    int jogos = 16,
    double segundos = 900,
    Dificuldade nivel = Dificuldade.normal,
    ParametrosEconomia? par,
  }) {
    var va = 0, elim = 0, ga = 0.0, gb = 0.0, parte = 0.0;
    for (var s = 1; s <= jogos; s++) {
      final troca = s.isEven;
      final fa = troca ? 2 : 1, fb = troca ? 1 : 2;
      final p = montar(ias: 2, semente: s, nivel: nivel, par: par);
      p.eco!.estrategia[fa] = a;
      p.eco!.estrategia[fb] = b;
      if (!emprestimoA) p.eco!.semEmprestimo.add(fa);
      if (!emprestimoB) p.eco!.semEmprestimo.add(fb);
      for (var t = 0.0; t < segundos; t += passo) {
        p.avancar(passo);
        if (t > 31 && (!p.viva(1) || !p.viva(2))) break;
      }
      final da = p.dominio(fa), db = p.dominio(fb);
      if (da > db) va++;
      if (!p.viva(1) || !p.viva(2)) elim++;
      parte += da + db == 0 ? 0.5 : da / (da + db);
      ga += p.eco!.gasto[fa];
      gb += p.eco!.gasto[fb];
    }
    // ignore: avoid_print
    print(
      'SIM|$nome|${a.name}${emprestimoA ? '' : '(sem empr.)'} x '
      '${b.name}${emprestimoB ? '' : '(sem empr.)'}|${nivel.name}'
      '|A vence $va/$jogos|mundo de A ${(parte / jogos * 100).round()}%'
      '|eliminação $elim/$jogos|gasto A ${(ga / jogos).toStringAsFixed(0)} B ${(gb / jogos).toStringAsFixed(0)}',
    );
  }

  const j = 24;
  const n = EstrategiaIA.nada;
  const eq = EstrategiaIA.equilibrada;

  // B: Bolsa de recursos (v0.34.0, plano §16): duração com e sem ela, e como o preço anda. Um jogador
  // que só compra abaixo de 0,95 e vende acima de 1,15 mede se vale a pena.
  for (final ligada in [false, true]) {
    test('B Bolsa ${ligada ? 'ligada' : 'desligada'}', () {
      final par = ParametrosEconomia(bolsaAtiva: ligada);
      bateria('B bolsa $ligada', ias: 5, jogos: 16, par: par);
    });
  }

  // BR: risco. Compra um lote de cada recurso a cada 20 s, sem olhar o preço, e vende 60 s depois.
  test('BR Bolsa: compras às cegas que dão prejuízo', () {
    for (final (nome, teto) in [('às cegas', 9.0), ('só abaixo de 0,90', 0.90)]) {
      var n = 0, perdas = 0, soma = 0.0, pior = 0.0, melhor = 0.0;
      for (var s = 1; s <= 8; s++) {
        final p = montar(ias: 5, semente: s);
        final abertas = <(double, Recurso, double)>[];
        var prox = 30.0;
        for (var t = 0.0; t < 900 && (t < 31 || vivas(p) > 1); t += passo) {
          p.avancar(passo);
          if (t >= prox) {
            prox += 20;
            for (final r in Recurso.values) {
              if (p.bolsa.indice(r) < teto) {
                abertas.add((t, r, p.custoDoLote(r)));
              }
            }
          }
          while (abertas.isNotEmpty && t - abertas.first.$1 >= 60) {
            final (_, r, c) = abertas.removeAt(0);
            final g = p.valorDoLote(r) / c - 1;
            n++;
            soma += g;
            if (g < 0) perdas++;
            if (g < pior) pior = g;
            if (g > melhor) melhor = g;
          }
        }
      }
      String pc(double v) => '${(v * 100).round()}%';
      // ignore: avoid_print
      print('SIM|BR|$nome|$n compras|com prejuízo ${pc(perdas / n)}|média ${pc(soma / n)}'
          '|pior ${pc(pior)}|melhor ${pc(melhor)}');
    }
  });

  test('BP Bolsa: preços, notícias e lucro', () {
    for (var s = 1; s <= 8; s++) {
      final p = montar(ias: 5, semente: s);
      final e = p.eco!;
      final lo = List.filled(3, 9.0), hi = List.filled(3, 0.0);
      var not = 0, extra = 0.0;
      e.dinheiro[kJogador] = 300;
      Noticia? ultima;
      for (var t = 0.0; t < 900 && (t < 31 || vivas(p) > 1); t += passo) {
        p.avancar(passo);
        for (final r in Recurso.values) {
          final v = e.bolsa.indice(r);
          if (v < lo[r.index]) lo[r.index] = v;
          if (v > hi[r.index]) hi[r.index] = v;
          if (v < 1.02) p.comprarRecurso(kJogador, r);
          if (v > 1.2) p.venderRecurso(kJogador, r);
        }
        if (e.bolsa.noticias.isNotEmpty && e.bolsa.noticias.last != ultima) {
          ultima = e.bolsa.noticias.last;
          not++;
        }
        extra = e.bolsa.lucro;
      }
      String l(List<double> x) => x.map((v) => v.toStringAsFixed(2)).join('/');
      // ignore: avoid_print
      print('SIM|BP|semente $s|fim ${min(p.tempo)}|menor ${l(lo)}|maior ${l(hi)}'
          '|notícias $not|lucro ${extra.round()}|vendas ${e.bolsa.vendasDoJogador}'
          '|negócios das IAs ${e.bolsa.negociosDasIAs}');
    }
  });

  test('E1 duração: Realista de hoje x Economia, por nível', () {
    for (final ias in [3, 5, 14]) {
      bateria('E1 Realista hoje', ias: ias, modo: Modo.realista, jogos: j);
      bateria('E1 Economia', ias: ias, jogos: j);
    }
    for (final nv in [Dificuldade.facil, Dificuldade.dificil]) {
      for (final ias in [5, 14]) {
        bateria('E1 Economia', ias: ias, nivel: nv, jogos: j);
      }
    }
  });

  test('E2 duelos de estratégia', () {
    for (final a in [
      eq,
      EstrategiaIA.fabrica,
      EstrategiaIA.educacao,
      EstrategiaIA.infra,
    ]) {
      duelo('E2', a: a, b: n, jogos: j);
    }
    duelo('E2', a: EstrategiaIA.fabrica, b: EstrategiaIA.educacao, jogos: j);
    duelo('E2', a: EstrategiaIA.fabrica, b: EstrategiaIA.infra, jogos: j);
    duelo('E2', a: EstrategiaIA.educacao, b: EstrategiaIA.infra, jogos: j);
    duelo('E2', a: eq, b: EstrategiaIA.fabrica, jogos: j);
    for (final d in Dificuldade.values) {
      duelo('E2', a: eq, b: eq, emprestimoB: false, nivel: d, jogos: j);
    }
  });

  test('E3 Educação: quanto de produção', () {
    for (final pe in [0.0, 0.10, 0.15, 0.20]) {
      final par = ParametrosEconomia(producaoPorEducacao: pe);
      final nome = 'E3 educação +${(pe * 100).round()}% aviões';
      duelo(nome, a: EstrategiaIA.educacao, b: n, par: par, jogos: j);
      duelo(
        nome,
        a: EstrategiaIA.educacao,
        b: EstrategiaIA.fabrica,
        par: par,
        jogos: j,
      );
      duelo(nome, a: eq, b: n, par: par, jogos: j);
    }
  });

  test('E4 povo que fica na conquista', () {
    for (final f in [1.0, 0.5, 0.3, 0.2]) {
      final par = ParametrosEconomia(povoNaConquista: f);
      for (final ias in [3, 5]) {
        bateria(
          'E4 povo fica ${(f * 100).round()}%',
          ias: ias,
          par: par,
          jogos: j,
        );
      }
    }
  });

  test('E5 força dos efeitos (48 sementes)', () {
    final variantes = <String, ParametrosEconomia>{
      'padrão': const ParametrosEconomia(),
      'preço do rascunho': const ParametrosEconomia(
        custoFabrica: [60, 120, 240],
        custoInfra: [40, 80, 160],
        custoEducacao: [50, 100, 200],
      ),
      'efeitos fortes (fáb 40%, infra 35%, edu 15%)': const ParametrosEconomia(
        producaoPorFabrica: 0.40,
        velocidadePorInfra: 0.35,
        producaoPorEducacao: 0.15,
      ),
    };
    for (final v in variantes.entries) {
      duelo('E5 ${v.key}', a: eq, b: n, par: v.value, jogos: 48);
      duelo(
        'E5 ${v.key}',
        a: EstrategiaIA.educacao,
        b: n,
        par: v.value,
        jogos: 48,
      );
      bateria('E5 ${v.key}', ias: 5, par: v.value, jogos: 24);
    }
  });

  test('E6 povo x peso da economia (48 sementes)', () {
    final variantes = <String, ParametrosEconomia>{
      'povo 30%': const ParametrosEconomia(povoNaConquista: 0.3),
      'povo 40%': const ParametrosEconomia(povoNaConquista: 0.4),
      'povo 50%': const ParametrosEconomia(povoNaConquista: 0.5),
      'povo 30%, começa com 120': const ParametrosEconomia(
        povoNaConquista: 0.3,
        dinheiroInicial: 120,
      ),
    };
    for (final v in variantes.entries) {
      duelo('E6 ${v.key}', a: eq, b: n, par: v.value, jogos: 48);
      duelo(
        'E6 ${v.key}',
        a: EstrategiaIA.infra,
        b: n,
        par: v.value,
        jogos: 48,
      );
      for (final ias in [3, 5]) {
        bateria('E6 ${v.key}', ias: ias, par: v.value, jogos: 48);
      }
    }
  });

  test('E7 pesos da IA equilibrada (48 sementes)', () {
    final variantes = <String, ParametrosEconomia>{
      'pesos 2-1-1 (fáb-edu-infra)': const ParametrosEconomia(
        pesosIA: (fabrica: 2, educacao: 1, infra: 1),
      ),
      'pesos 1-1-1': const ParametrosEconomia(
        pesosIA: (fabrica: 1, educacao: 1, infra: 1),
      ),
      'pesos 1-1-2 (padrão)': const ParametrosEconomia(),
      'pesos 1-0,5-3': const ParametrosEconomia(
        pesosIA: (fabrica: 1, educacao: 0.5, infra: 3),
      ),
    };
    for (final v in variantes.entries) {
      duelo('E7 ${v.key}', a: eq, b: n, par: v.value, jogos: 48);
      duelo(
        'E7 ${v.key}',
        a: eq,
        b: EstrategiaIA.infra,
        par: v.value,
        jogos: 48,
      );
      bateria('E7 ${v.key}', ias: 5, par: v.value, jogos: 48);
    }
  });

  test('E8 relatório: cada evolução (48 sementes)', () {
    const f = EstrategiaIA.fabrica,
        e = EstrategiaIA.educacao,
        i = EstrategiaIA.infra;
    for (final a in [eq, f, e, i]) {
      duelo('E8', a: a, b: n, jogos: 48);
    }
    for (final (a, b) in [(f, e), (f, i), (e, i), (eq, f), (eq, e), (eq, i)]) {
      duelo('E8', a: a, b: b, jogos: 48);
    }
    for (final a in [eq, f, e, i]) {
      duelo('E8', a: a, b: n, jogos: 48, nivel: Dificuldade.dificil);
    }
  });

  test('E9 preços +20% (v0.25.0, pedido do dono)', () {
    // os preços de antes da v0.25.0 contra os de hoje, nas mesmas sementes
    const antes = ParametrosEconomia(
      custoFabrica: [120, 240, 480],
      custoInfra: [80, 160, 320],
      custoEducacao: [100, 200, 400],
    );
    for (final ias in [3, 5]) {
      bateria('E9 preços de antes', ias: ias, jogos: 48, par: antes);
      bateria('E9 preços +20%', ias: ias, jogos: 48);
    }
  });

  /// M-a (plano §15.8, portão das IAs entre si): diplomacia ligada; a cada segundo, o índice de
  /// cada item e a mesa; no fim, as trocas entre IAs (o jogador parado não troca) e a duração.
  /// Reprova: índice preso num limite mais de 20% do tempo ou mais de 1 troca entre IAs a cada 10 s.
  void bateriaMercado(
    String nome, {
    required int ias,
    int jogos = 24,
    Dificuldade nivel = Dificuldade.normal,
    ParametrosEconomia? par,
  }) {
    final fins = <double>[];
    var trocas = 0, amostras = 0, foraAviao = 0;
    var minutos = 0.0, mesa = 0.0, dinheiro = 0.0;
    final mn = [9.0, 9.0, 9.0], mx = [0.0, 0.0, 0.0];
    final preso = [0, 0, 0];
    for (var s = 1; s <= jogos; s++) {
      final p = montar(
        ias: ias,
        semente: s,
        nivel: nivel,
        par: par,
        diplomacia: true,
      );
      final e = p.eco!, pe = e.p;
      double? fim;
      var t = 0.0;
      while (t < 1800) {
        p.avancar(passo);
        t += passo;
        if ((t - passo + 1e-9).floor() != (t + 1e-9).floor()) {
          amostras++;
          mesa += e.propostas.length;
          for (var k = 0; k < 3; k++) {
            final v = e.indice[k];
            final (lo, hi) = k == 0 ? pe.limitesAviao : pe.limitesNivel;
            if (v < mn[k]) mn[k] = v;
            if (v > mx[k]) mx[k] = v;
            if (v <= lo + 1e-6 || v >= hi - 1e-6) preso[k]++;
          }
          if (e.indice[0] < 0.8 || e.indice[0] > 1.25) foraAviao++;
        }
        if (t > 31 && vivas(p) <= 1) {
          fim = t;
          break;
        }
      }
      fins.add(fim ?? double.infinity);
      var n = 0;
      for (var f = 1; f < p.faccoes; f++) {
        n += e.trocas[f];
      }
      trocas += n ~/ 2;
      minutos += t / 60;
      final vivasAgora = [
        for (var f = 1; f < p.faccoes; f++)
          if (p.viva(f)) e.dinheiro[f],
      ];
      if (vivasAgora.isNotEmpty) {
        dinheiro +=
            vivasAgora.fold<double>(0, (a, b) => a + b) / vivasAgora.length;
      }
    }
    fins.sort();
    String pc(int x) => '${(100 * x / amostras).toStringAsFixed(0)}%';
    String f2(double v) => v.toStringAsFixed(2);
    final porMin = trocas / minutos;
    final reprova = preso.any((x) => x > 0.2 * amostras) || porMin > 6
        ? 'REPROVA'
        : 'passa';
    // ignore: avoid_print
    print(
      'SIM|$nome|${ias + 1} jog|${nivel.name}|mediana ${min(fins[fins.length ~/ 2])} min'
      '|acabam <=20min ${fins.where((f) => f <= 1200).length}/$jogos'
      '|trocas IA-IA ${porMin.toStringAsFixed(2)}/min ($trocas)'
      '|mesa ${(mesa / amostras).toStringAsFixed(1)}'
      '|avião ${f2(mn[0])}-${f2(mx[0])} fora 0,8-1,25 ${pc(foraAviao)} preso ${pc(preso[0])}'
      '|fáb ${f2(mn[1])}-${f2(mx[1])} preso ${pc(preso[1])}'
      '|inf ${f2(mn[2])}-${f2(mx[2])} preso ${pc(preso[2])}'
      '|dinheiro IA ${dinheiro ~/ jogos}|$reprova',
    );
  }

  test('M-a Mercado vivo: IAs entre si (portão do M4, plano §15.8)', () {
    // sem Mercado: as IAs não põem proposta (o jogador parado também não), nada troca
    const semMercado = ParametrosEconomia(propostasPorIA: 0);
    for (final ias in [3, 5, 14]) {
      for (final nv in [Dificuldade.normal, Dificuldade.dificil]) {
        bateriaMercado('M-a sem Mercado', ias: ias, nivel: nv, par: semMercado);
        bateriaMercado('M-a Mercado vivo', ias: ias, nivel: nv);
      }
    }
  });

  test(
    'M-a2 15 jogadores no difícil, 48 sementes (conferir o alongamento da M-a)',
    () {
      const semMercado = ParametrosEconomia(propostasPorIA: 0);
      const umaPorIA = ParametrosEconomia(propostasPorIA: 1);
      const d = Dificuldade.dificil;
      bateriaMercado(
        'M-a2 sem Mercado',
        ias: 14,
        nivel: d,
        jogos: 48,
        par: semMercado,
      );
      bateriaMercado('M-a2 Mercado vivo', ias: 14, nivel: d, jogos: 48);
      bateriaMercado(
        'M-a2 1 por IA',
        ias: 14,
        nivel: d,
        jogos: 48,
        par: umaPorIA,
      );
    },
  );

  /// M-c (plano §15.8): o jogador só constrói um 1º nível de Fábrica e o vende pelo mercado da IA
  /// que mais paga, por 5 min, com dinheiro de sobra; lucro por minuto (vendas − construção).
  /// Comparar com a renda de 1 Educação numa Potência (+0,525/s = ~$31/min, por $120).
  void construirParaVender(
    String nome, {
    int jogos = 24,
    Dificuldade nivel = Dificuldade.normal,
    ParametrosEconomia? par,
    double inicio = 0,
  }) {
    final lucros = <double>[];
    var vendas = 0;
    for (var s = 1; s <= jogos; s++) {
      final p = montar(ias: 5, semente: s, nivel: nivel, par: par);
      final e = p.eco!;
      // o jogador fica parado até [inicio] (as IAs enriquecem) e então só constrói e vende
      var t = 0.0;
      while (t < inicio) {
        p.avancar(passo);
        t += passo;
      }
      e.dinheiro[kJogador] = 5000;
      var lucro = 0.0;
      var vistos = e.eventosMercado.length;
      while (t < inicio + 300) {
        p.avancar(passo);
        t += passo;
        for (; vistos < e.eventosMercado.length; vistos++) {
          final ev = e.eventosMercado[vistos];
          if (ev.tipo == TipoEventoMercado.aceita) {
            lucro += ev.proposta.quer.qtd;
            vendas++;
          }
        }
        if ((t - passo + 1e-9).floor() == (t + 1e-9).floor()) continue;
        if (e.propostas.any((x) => x.de == kJogador)) continue;
        if (e.nivel(Evolucao.fabrica, grl) == 0) {
          final c = e.custo(Evolucao.fabrica, grl)!;
          if (p.evoluir(grl, Evolucao.fabrica, kJogador)) lucro -= c;
        }
        const da = Oferta(ItemMercado.fabrica, 1);
        final r = p.precoDaProposta(da, const Oferta(ItemMercado.dinheiro, 1));
        if (r != null && e.nivel(Evolucao.fabrica, grl) > 0) {
          p.publicarProposta(
            kJogador,
            da,
            Oferta(ItemMercado.dinheiro, r.sugerido),
          );
        }
      }
      // a Fábrica que sobrou vale o que custou (não conta como prejuízo)
      if (e.nivel(Evolucao.fabrica, grl) > 0) {
        lucro += e.p.custoFabrica.first;
      }
      lucros.add(lucro / 5);
    }
    lucros.sort();
    final media = lucros.fold<double>(0, (a, b) => a + b) / jogos;
    // ignore: avoid_print
    print(
      'SIM|$nome|${nivel.name}|min ${inicio ~/ 60} a ${inicio ~/ 60 + 5}|lucro/min mediana \$${lucros[jogos ~/ 2].toStringAsFixed(0)}'
      ' média \$${media.toStringAsFixed(0)} máx \$${lucros.last.toStringAsFixed(0)}'
      '|vendas ${(vendas / jogos).toStringAsFixed(1)} em 5 min'
      '|Educação 1 numa Potência: ~\$31/min',
    );
  }

  test('M-c construir para vender (plano §15.8)', () {
    for (final nv in [Dificuldade.facil, Dificuldade.normal]) {
      for (final ini in [0.0, 300.0, 600.0]) {
        construirParaVender('M-c', nivel: nv, inicio: ini);
      }
    }
  });

  /// G1 (v0.29.0, pedido do dono de 18/12/2026): guarda de 50 no último território, IAs que começam
  /// pelos neutros (até 3 países), reserva de 25% em casa e começo em 20/15/8 s. Só IAs, nos 3 modos
  /// (o Economia no mapa de 44); mede a duração, as IAs vivas e quantos neutros sobram. Usa só a API
  /// que a v0.28.0 já tinha: a mesma bateria roda numa cópia da v0.28.0 para comparar.
  test('G1 IAs: neutros primeiro e guarda (3 modos)', () {
    final mundoEco = carregarMundoEconomiaDeTeste();
    const marcosN = [120, 300, 600];
    for (final modo in [Modo.classico, Modo.realista, Modo.economia]) {
      final m = modo == Modo.economia ? mundoEco : mundo;
      final g = idx(m, 'GRL');
      for (final nivel in [Dificuldade.normal, Dificuldade.dificil]) {
        for (final ias in [3, 5, 14]) {
          final fins = <double>[];
          final vivasEm = {for (final k in marcos) k: 0.0};
          final neutrosEm = {for (final k in marcosN) k: 0.0};
          var cedo = 0;
          const jogos = 24;
          for (var s = 1; s <= jogos; s++) {
            final p = Partida.nova(
              m,
              Config(
                adversarios: ias,
                semente: s,
                dificuldade: nivel,
                modo: modo,
              ),
            )..diplomaciaAtiva = false;
            p.iniciar(g);
            p.estado[g].tropas = 9999;
            int neutros() => [
              for (final i in m.jogaveis)
                if (p.estado[i].dono == kNeutro) i,
            ].length;
            var t = 0.0;
            double? fim;
            final ok = <int>{};
            while (t < 1800) {
              p.avancar(passo);
              t += passo;
              for (final k in marcosN) {
                if (t >= k && ok.add(k)) {
                  neutrosEm[k] = neutrosEm[k]! + neutros();
                }
              }
              for (final k in marcos) {
                if (t >= k && ok.add(-k)) vivasEm[k] = vivasEm[k]! + vivas(p);
              }
              if (t > 31 && vivas(p) <= 1) {
                fim = t;
                break;
              }
            }
            for (final k in marcosN) {
              if (ok.add(k)) neutrosEm[k] = neutrosEm[k]! + neutros();
            }
            for (final k in marcos) {
              if (ok.add(-k)) vivasEm[k] = vivasEm[k]! + vivas(p);
            }
            if (fim != null && fim <= 300) cedo++;
            fins.add(fim ?? double.infinity);
          }
          fins.sort();
          String med(Map<int, double> x, int k) =>
              (x[k]! / jogos).toStringAsFixed(1);
          // ignore: avoid_print
          print(
            'SIM|G1|${modo.name}|${ias + 1} jog|${nivel.name}|mediana ${min(fins[jogos ~/ 2])} min'
            '|acabam <=15/<=20/<=30 min ${fins.where((f) => f <= 900).length}/'
            '${fins.where((f) => f <= 1200).length}/${fins.where((f) => f <= 1800).length} de $jogos'
            '|acabam em 5 min $cedo'
            '|IAs vivas 5/10/15/20 min ${med(vivasEm, 300)}/${med(vivasEm, 600)}/'
            '${med(vivasEm, 900)}/${med(vivasEm, 1200)}'
            '|neutros 2/5/10 min ${med(neutrosEm, 120)}/${med(neutrosEm, 300)}/${med(neutrosEm, 600)}'
            ' de ${m.jogaveis.length - ias - 1}',
          );
        }
      }
    }
  });
}
