import 'package:conquista_mundo/game/partida.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ajuda.dart';

/// Simulações do modo Economia (skill `modo-economia` §3). Não é teste de regra: imprime medidas.
/// Rodar UM grupo por vez (PROTOCOLO_VPS), por exemplo:
///   flutter test test/sim/economia_sim.dart --plain-name 'E1'
///
/// Partida só de IAs: o jogador fica parado na Groenlândia com 9999 aviões (ninguém o toma) e a
/// partida "acaba" quando sobra uma IA viva. Duelo: 2 IAs, posições trocadas a cada semente, vence
/// quem tem mais mundo no fim.
void main() {
  final mundo = carregarMundoDeTeste();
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
  }) {
    final p = Partida.nova(
      mundo,
      Config(adversarios: ias, semente: semente, dificuldade: nivel, modo: modo),
    )..diplomaciaAtiva = false;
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
      num soma(num Function(int f) g) => [
        for (var f = 1; f <= ias; f++) g(f),
      ].fold<num>(0, (a, b) => a + b);
      r['semAlvo'] = soma((f) => e.semAlvo[f]);
      r['faltouAlc'] = soma((f) => e.faltouAlcance[f]) / ias;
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
        '|semAlvo ${media('semAlvo').toStringAsFixed(0)} faltouAlcance/IA ${media('faltouAlc').toStringAsFixed(0)}'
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
    var va = 0, ga = 0.0, gb = 0.0;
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
      if (p.dominio(fa) > p.dominio(fb)) va++;
      ga += p.eco!.gasto[fa];
      gb += p.eco!.gasto[fb];
    }
    // ignore: avoid_print
    print(
      'SIM|$nome|${a.name}${emprestimoA ? '' : '(sem empr.)'} x '
      '${b.name}${emprestimoB ? '' : '(sem empr.)'}|${nivel.name}'
      '|A vence $va/$jogos|gasto A ${(ga / jogos).toStringAsFixed(0)} B ${(gb / jogos).toStringAsFixed(0)}',
    );
  }

  const semLimite = ParametrosEconomia(alcanceMinimo: 1e9);

  test('E1 alcance sem infraestrutura (ninguém investe)', () {
    for (final ias in [3, 5, 14]) {
      bateria('E1 Realista hoje', ias: ias, modo: Modo.realista);
      bateria('E1 sem alcance', ias: ias, par: semLimite, todas: EstrategiaIA.nada);
      bateria('E1 alcance 255', ias: ias, todas: EstrategiaIA.nada);
    }
  });

  test('E2 economia completa (todas equilibradas, com empréstimo)', () {
    for (final ias in [3, 5, 14]) {
      bateria('E2 economia', ias: ias);
    }
  });

  test('E3 duelos de estratégia', () {
    const e = EstrategiaIA.equilibrada, n = EstrategiaIA.nada;
    duelo('E3', a: e, b: n);
    duelo('E3', a: EstrategiaIA.fabrica, b: n);
    duelo('E3', a: EstrategiaIA.educacao, b: n);
    duelo('E3', a: EstrategiaIA.infra, b: n);
    duelo('E3', a: EstrategiaIA.fabrica, b: EstrategiaIA.educacao);
    duelo('E3', a: EstrategiaIA.fabrica, b: EstrategiaIA.infra);
    duelo('E3', a: EstrategiaIA.educacao, b: EstrategiaIA.infra);
    duelo('E3', a: e, b: EstrategiaIA.fabrica);
    duelo('E3', a: e, b: e, emprestimoB: false);
  });

  test('E4 empréstimo por nível (6 jogadores)', () {
    for (final d in Dificuldade.values) {
      bateria('E4 empréstimo', ias: 5, nivel: d);
    }
  });

  test('E6 variantes para 15 min', () {
    const base = ParametrosEconomia();
    final variantes = <String, ParametrosEconomia>{
      'base': base,
      'alcance 350': const ParametrosEconomia(alcanceMinimo: 350),
      'alcance 450': const ParametrosEconomia(alcanceMinimo: 450),
      'infra +120': const ParametrosEconomia(alcancePorInfra: 120),
      'fabrica sobe teto +33': const ParametrosEconomia(tetoPorFabrica: 33),
      'custos x3': const ParametrosEconomia(
        custoFabrica: [180, 360, 720],
        custoInfra: [120, 240, 480],
        custoEducacao: [150, 300, 600],
      ),
      'teto+33 e custos x3': const ParametrosEconomia(
        tetoPorFabrica: 33,
        custoFabrica: [180, 360, 720],
        custoInfra: [120, 240, 480],
        custoEducacao: [150, 300, 600],
      ),
      'teto+33, infra+120, custos x3': const ParametrosEconomia(
        tetoPorFabrica: 33,
        alcancePorInfra: 120,
        custoFabrica: [180, 360, 720],
        custoInfra: [120, 240, 480],
        custoEducacao: [150, 300, 600],
      ),
    };
    for (final v in variantes.entries) {
      for (final ias in [3, 5]) {
        bateria('E6 ${v.key}', ias: ias, par: v.value);
      }
      duelo('E6 ${v.key}', a: EstrategiaIA.equilibrada, b: EstrategiaIA.nada, par: v.value);
    }
  });

  test('E7 sem alcance com economia (o que a economia faz sozinha)', () {
    for (final ias in [3, 5]) {
      bateria('E7 sem alcance, nada', ias: ias, par: semLimite, todas: EstrategiaIA.nada);
      bateria('E7 sem alcance, equilibrada', ias: ias, par: semLimite);
    }
    duelo('E7 sem alcance', a: EstrategiaIA.equilibrada, b: EstrategiaIA.nada, par: semLimite);
    duelo('E7 sem alcance', a: EstrategiaIA.fabrica, b: EstrategiaIA.nada, par: semLimite);
    duelo('E7 sem alcance, 1800 s', a: EstrategiaIA.equilibrada, b: EstrategiaIA.nada, par: semLimite, segundos: 1800);
  });

  test('E8 regra do alcance', () {
    final variantes = <String, ParametrosEconomia>{
      'sem alcance': semLimite,
      'origem 255': const ParametrosEconomia(),
      'origem 350': const ParametrosEconomia(alcanceMinimo: 350),
      'origem 450': const ParametrosEconomia(alcanceMinimo: 450),
      'fronteira 255': const ParametrosEconomia(alcanceDeFronteira: true),
      'fronteira 255 infra+100': const ParametrosEconomia(
        alcanceDeFronteira: true,
        alcancePorInfra: 100,
      ),
    };
    for (final v in variantes.entries) {
      for (final ias in [3, 5, 14]) {
        bateria('E8 ${v.key}', ias: ias, par: v.value);
      }
      bateria('E8 ${v.key} ninguem investe', ias: 5, par: v.value, todas: EstrategiaIA.nada);
      duelo('E8 ${v.key}', a: EstrategiaIA.equilibrada, b: EstrategiaIA.nada, par: v.value);
      duelo('E8 ${v.key}', a: EstrategiaIA.fabrica, b: EstrategiaIA.nada, par: v.value);
      duelo('E8 ${v.key}', a: EstrategiaIA.educacao, b: EstrategiaIA.nada, par: v.value);
    }
  });

  test('E9 infraestrutura acelera o voo', () {
    final variantes = <String, ParametrosEconomia>{
      'sem alcance, infra voo +25%': const ParametrosEconomia(
        alcanceMinimo: 1e9,
        velocidadePorInfra: 0.25,
      ),
      'sem alcance, infra voo +25%, custos x2': const ParametrosEconomia(
        alcanceMinimo: 1e9,
        velocidadePorInfra: 0.25,
        custoFabrica: [120, 240, 480],
        custoInfra: [80, 160, 320],
        custoEducacao: [100, 200, 400],
      ),
      'fronteira 255, infra voo +25% e alcance': const ParametrosEconomia(
        alcanceDeFronteira: true,
        velocidadePorInfra: 0.25,
      ),
    };
    for (final v in variantes.entries) {
      for (final ias in [3, 5, 14]) {
        bateria('E9 ${v.key}', ias: ias, par: v.value);
      }
      for (final e in [
        EstrategiaIA.equilibrada,
        EstrategiaIA.fabrica,
        EstrategiaIA.educacao,
        EstrategiaIA.infra,
      ]) {
        duelo('E9 ${v.key}', a: e, b: EstrategiaIA.nada, par: v.value);
      }
      duelo('E9 ${v.key}', a: EstrategiaIA.equilibrada, b: EstrategiaIA.equilibrada, emprestimoB: false, par: v.value);
    }
  });

  test('E10 proposta: sem alcance, infra acelera, custos x2', () {
    const a = ParametrosEconomia(
      alcanceMinimo: 1e9,
      velocidadePorInfra: 0.25,
      custoFabrica: [120, 240, 480],
      custoInfra: [80, 160, 320],
      custoEducacao: [100, 200, 400],
    );
    const eduForte = ParametrosEconomia(
      alcanceMinimo: 1e9,
      velocidadePorInfra: 0.25,
      custoFabrica: [120, 240, 480],
      custoInfra: [80, 160, 320],
      custoEducacao: [100, 200, 400],
      rendaPorEducacao: 0.8,
      rampaEducacao: 30,
    );
    const custo15 = ParametrosEconomia(
      alcanceMinimo: 1e9,
      velocidadePorInfra: 0.25,
      custoFabrica: [90, 180, 360],
      custoInfra: [60, 120, 240],
      custoEducacao: [75, 150, 300],
    );
    for (final ias in [3, 5, 14]) {
      bateria('E10 proposta', ias: ias, par: a, jogos: 24);
    }
    bateria('E10 proposta', ias: 5, par: a, nivel: Dificuldade.facil, jogos: 24);
    bateria('E10 proposta', ias: 5, par: a, nivel: Dificuldade.dificil, jogos: 24);
    bateria('E10 proposta', ias: 14, par: a, nivel: Dificuldade.dificil, jogos: 24);
    for (final f in [1.0, 0.2]) {
      bateria('E10 proposta, povo fica ${(f * 100).round()}%', ias: 5, jogos: 24,
          par: ParametrosEconomia(
            alcanceMinimo: 1e9,
            velocidadePorInfra: 0.25,
            custoFabrica: const [120, 240, 480],
            custoInfra: const [80, 160, 320],
            custoEducacao: const [100, 200, 400],
            povoNaConquista: f,
          ));
    }
    duelo('E10 proposta', a: EstrategiaIA.equilibrada, b: EstrategiaIA.nada, par: a, jogos: 24);
    duelo('E10 proposta', a: EstrategiaIA.educacao, b: EstrategiaIA.nada, par: a, jogos: 24);
    duelo('E10 educacao forte', a: EstrategiaIA.educacao, b: EstrategiaIA.nada, par: eduForte, jogos: 24);
    duelo('E10 educacao forte', a: EstrategiaIA.equilibrada, b: EstrategiaIA.nada, par: eduForte, jogos: 24);
    duelo('E10 custos x1,5', a: EstrategiaIA.equilibrada, b: EstrategiaIA.nada, par: custo15, jogos: 24);
    for (final ias in [3, 5]) {
      bateria('E10 custos x1,5', ias: ias, par: custo15, jogos: 24);
    }
    for (final d in Dificuldade.values) {
      duelo('E10 proposta', a: EstrategiaIA.equilibrada, b: EstrategiaIA.equilibrada,
          emprestimoB: false, par: a, jogos: 24, nivel: d);
    }
  });

  test('E5 povo na conquista', () {
    for (final f in [1.0, 0.5, 0.2]) {
      bateria(
        'E5 povo fica ${(f * 100).round()}%',
        ias: 5,
        par: ParametrosEconomia(povoNaConquista: f),
      );
    }
  });
}
