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
      Config(
        adversarios: ias,
        semente: semente,
        dificuldade: nivel,
        modo: modo,
      ),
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
}
