import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/services.dart' show rootBundle;

import 'continente.dart';

/// Um país do mapa. Coordenadas em "unidades de mapa" (projeção Natural Earth, ~1781 de largura).
class Territorio {
  Territorio({
    required this.indice,
    required this.id,
    required this.nome,
    required this.continente,
    required this.jogavel,
    required this.ancora,
    required this.aneis,
    this.membros = const [],
  });

  final int indice;
  final String id;
  final String nome;
  final String continente;

  /// Países pequenos demais para tocar ficam no desenho, mas sem dono.
  final bool jogavel;

  /// Ponto interno onde ficam o emblema e a contagem de tropas.
  final Offset ancora;
  final List<List<Offset>> aneis;

  /// Ids de todos os países juntados neste território (o `id` é o do maior deles).
  final List<String> membros;

  late final List<Rect> _caixasAneis = [for (final r in aneis) _caixaDe(r)];
  late final Rect caixa = _caixasAneis.reduce((a, b) => a.expandToInclude(b));

  /// Caixas de cada anel; a primeira é a do maior (o corpo do país, sem as ilhas).
  List<Rect> get caixasAneis => _caixasAneis;

  /// Área do maior anel (decide quantas tropas a defesa neutra começa tendo).
  late final double area = _areaDe(aneis.first);
  late final Path caminho = _montaCaminho();

  bool contem(Offset p) {
    if (!caixa.contains(p)) return false;
    for (var k = 0; k < aneis.length; k++) {
      if (_caixasAneis[k].contains(p) && _dentro(aneis[k], p)) return true;
    }
    return false;
  }

  Path _montaCaminho() {
    final path = Path();
    for (final r in aneis) {
      path.addPolygon(r, true);
    }
    return path;
  }

  static Rect _caixaDe(List<Offset> r) {
    var x0 = r.first.dx, x1 = x0, y0 = r.first.dy, y1 = y0;
    for (final p in r) {
      x0 = math.min(x0, p.dx);
      x1 = math.max(x1, p.dx);
      y0 = math.min(y0, p.dy);
      y1 = math.max(y1, p.dy);
    }
    return Rect.fromLTRB(x0, y0, x1, y1);
  }

  static double _areaDe(List<Offset> r) {
    var s = 0.0;
    for (var i = 0; i < r.length; i++) {
      final a = r[i], b = r[(i + 1) % r.length];
      s += a.dx * b.dy - b.dx * a.dy;
    }
    return s.abs() / 2;
  }

  static bool _dentro(List<Offset> r, Offset p) {
    var c = false;
    var j = r.length - 1;
    for (var i = 0; i < r.length; i++) {
      final a = r[i], b = r[j];
      if ((a.dy > p.dy) != (b.dy > p.dy) &&
          p.dx < (b.dx - a.dx) * (p.dy - a.dy) / (b.dy - a.dy) + a.dx) {
        c = !c;
      }
      j = i;
    }
    return c;
  }
}

/// Mapa do modo Economia: o de `assets/mundo.json` com Rússia em 3 e EUA, Canadá, Brasil, Austrália
/// e China em 2 (44 territórios; dono, 16/12/2026: "os países você pode dividir apenas no modo
/// economia"; `docs/DIVISAO_PAISES_PLANO.md`). Gerado por `scripts/gerar_mapa.py --dividir`.
const kMapaEconomia = 'assets/mundo_economia.json';

/// O mapa-múndi inteiro, carregado de `assets/mundo.json` (gerado por `scripts/gerar_mapa.py`).
class Mundo {
  Mundo._(
    this.largura,
    this.altura,
    this.territorios,
    this.vistas, {
    double? areaRef,
  }) {
    jogaveis = [
      for (final t in territorios)
        if (t.jogavel) t.indice,
    ];
    areaMax = jogaveis.map((i) => territorios[i].area).reduce(math.max);
    this.areaRef = areaRef ?? areaMax;
    ordemDesenho = [for (final t in territorios) t.indice]
      ..sort((a, b) => territorios[b].area.compareTo(territorios[a].area));
    _porId = {
      for (final t in territorios) ...{
        for (final m in t.membros) m: t.indice,
        t.id: t.indice,
      },
    };
  }

  final double largura;
  final double altura;
  final List<Territorio> territorios;

  /// Janela do mapa que cada continente enquadra (zoom e miniatura), em unidades de mapa.
  final Map<Continente, Rect> vistas;

  /// Índices dos territórios que entram no jogo.
  late final List<int> jogaveis;
  late final double areaMax;

  /// Régua dos aviões neutros iniciais: a maior área jogável do mapa de hoje. No mapa dividido do
  /// Economia vem do arquivo (`ar`): com a maior parte como régua, todos os neutros do mundo
  /// ganhariam aviões, e as partidas encurtavam (`docs/DIVISAO_PAISES_PLANO.md` §5).
  late final double areaRef;

  /// Do maior para o menor: o pequeno (Lesoto) é desenhado por cima do grande (África do Sul).
  late final List<int> ordemDesenho;
  late final Map<String, int> _porId;

  /// Território que contém o país [id] (o próprio, ou o grupo em que ele foi juntado).
  int? indiceDe(String id) => _porId[id];

  /// Janela que enquadra os territórios [ids] (a região de uma missão): o maior anel de cada um e
  /// as ilhas a até [folga] unidades deles. Ilhas do outro lado do mapa ficam de fora: Fiji,
  /// Chukotka e as Aleutas cruzam a linha de data, e com elas a janela viraria o mundo inteiro.
  Rect caixaDaRegiao(Iterable<int> ids, {double folga = 150}) {
    final nucleo = ids
        .map((i) => territorios[i].caixasAneis.first)
        .reduce((a, b) => a.expandToInclude(b));
    final perto = nucleo.inflate(folga);
    var r = nucleo;
    for (final i in ids) {
      for (final c in territorios[i].caixasAneis) {
        if (perto.overlaps(c)) r = r.expandToInclude(c);
      }
    }
    return r;
  }

  factory Mundo.fromJson(Map<String, dynamic> j) {
    final lista = (j['t'] as List).cast<Map<String, dynamic>>();
    final ts = <Territorio>[];
    for (var i = 0; i < lista.length; i++) {
      final m = lista[i];
      final a = (m['a'] as List).cast<num>();
      ts.add(
        Territorio(
          indice: i,
          id: m['id'] as String,
          nome: m['n'] as String,
          continente: m['c'] as String,
          jogavel: m['j'] == 1,
          ancora: Offset(a[0] / 10, a[1] / 10),
          aneis: [
            for (final p in m['p'] as List) _anel((p as List).cast<num>()),
          ],
          membros: [for (final x in (m['m'] as List? ?? const [])) x as String],
        ),
      );
    }
    final cv = j['cv'] as Map<String, dynamic>;
    final vistas = {
      for (final c in Continente.values)
        c: () {
          final r = (cv[c.chave] as List).cast<num>();
          return Rect.fromLTRB(r[0] / 10, r[1] / 10, r[2] / 10, r[3] / 10);
        }(),
    };
    return Mundo._(
      (j['w'] as num) / 10,
      (j['h'] as num) / 10,
      ts,
      vistas,
      areaRef: (j['ar'] as num?)?.toDouble(),
    );
  }

  static Future<Mundo> carregar([String arquivo = 'assets/mundo.json']) async =>
      // sem cache: o rootBundle guardaria a string de ~700 KB para sempre (e, nos testes, um Future de outra zona de tempo)
      Mundo.fromJson(
        jsonDecode(await rootBundle.loadString(arquivo, cache: false))
            as Map<String, dynamic>,
      );

  static List<Offset> _anel(List<num> v) => [
    for (var i = 0; i < v.length; i += 2) Offset(v[i] / 10, v[i + 1] / 10),
  ];

  /// Território jogável sob o ponto [p] (coordenadas de mapa). O menor que contém o ponto vence.
  /// Sem acerto direto, aceita a âncora mais próxima dentro de [tolerancia] (dedo em país pequeno).
  int? ondeToca(Offset p, {double tolerancia = 0}) {
    int? melhor;
    var areaMelhor = double.infinity;
    for (final i in jogaveis) {
      final t = territorios[i];
      if (t.area < areaMelhor && t.contem(p)) {
        melhor = i;
        areaMelhor = t.area;
      }
    }
    if (melhor != null || tolerancia <= 0) return melhor;
    var d = tolerancia;
    for (final i in jogaveis) {
      final dd = (territorios[i].ancora - p).distance;
      if (dd < d) {
        d = dd;
        melhor = i;
      }
    }
    return melhor;
  }
}
