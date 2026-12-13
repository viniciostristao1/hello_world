import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../game/partida.dart';
import '../../models/mundo.dart';
import '../../theme/cores.dart';
import 'camera.dart';
import 'desenho.dart';

/// Arrasto em andamento: de onde saem os aviões e para onde apontam.
class GestoSeta {
  GestoSeta(int origem) : origens = [origem];

  final List<int> origens;

  /// Posição do dedo em coordenadas de mapa.
  Offset dedo = Offset.zero;

  /// Território alvo sob o dedo (nunca uma das origens).
  int? alvo;

  /// O alvo é seu ou de aliado: os aviões reforçam em vez de atacar.
  bool reforco = false;
}

class MapaPainter extends CustomPainter {
  MapaPainter({
    required this.partida,
    required this.camera,
    required this.gesto,
    required this.selecao,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final Partida partida;
  final Camera camera;
  final GestoSeta? Function() gesto;

  /// Territórios seus marcados por toque (primeiro passo do ataque por toque).
  final Set<int> Function() selecao;

  Mundo get mundo => partida.mundo;

  static final Map<int, TextPainter> _numeros = {};

  /// Número de tropas em [fonte] px (cache por número e tamanho: o painter repinta todo quadro).
  static TextPainter _numero(int n, double fonte) =>
      _numeros.putIfAbsent(n * 100 + fonte.round(), () {
        return TextPainter(
          text: TextSpan(
            text: '$n',
            style: TextStyle(
              color: Cores.texto,
              fontSize: fonte.roundToDouble(),
              fontWeight: FontWeight.w900,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
      });

  /// Raio do emblema em pixels para a escala atual da câmera: pequeno no mundo inteiro (169 países
  /// disputam espaço), cheio de perto.
  double raioEmblema() => (camera.escala * 11).clamp(4.5, 15.0);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Cores.oceano);
    final s = camera.escala;

    canvas.save();
    canvas.translate(camera.desloc.dx, camera.desloc.dy);
    canvas.scale(s);
    final fill = Paint();
    final borda = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1 / s
      ..strokeJoin = StrokeJoin.round
      ..color = Cores.borda;
    for (final i in mundo.ordemDesenho) {
      final t = mundo.territorios[i];
      Color c;
      if (!t.jogavel) {
        c = Cores.terraMorta;
      } else {
        final e = partida.estado[i];
        c = e.dono == kNeutro ? Cores.neutro : Cores.faccoes[e.dono];
        final dt = partida.tempo - e.mudouEm;
        if (dt >= 0 && dt < 0.5) c = Color.lerp(Colors.white, c, dt / 0.5)!;
      }
      fill.color = c;
      canvas.drawPath(t.caminho, fill);
      canvas.drawPath(t.caminho, borda);
    }
    canvas.restore();

    _emblemasETropas(canvas, size);
    _selecionados(canvas);
    _avioes(canvas);
    _seta(canvas);
  }

  void _emblemasETropas(Canvas canvas, Size size) {
    final r = raioEmblema();
    final tela = Offset.zero & size;
    for (final i in mundo.jogaveis) {
      final t = mundo.territorios[i];
      final e = partida.estado[i];
      final pos = camera.paraTela(t.ancora);
      if (!tela.inflate(30).contains(pos)) continue;
      final lado = math.sqrt(t.area) * camera.escala;
      if (lado < 5) {
        if (e.dono != kNeutro) {
          canvas.drawCircle(pos, 2.2, Paint()..color = Cores.emblemas[e.dono]);
        }
        continue;
      }
      desenharEmblema(
        canvas,
        pos,
        r,
        e.dono,
        e.dono == kNeutro ? Colors.white : Cores.emblemas[e.dono],
      );
      final tp = _numero(e.inteiras, (r * 1.3).clamp(8.0, 18.0));
      tp.paint(canvas, pos + Offset(-tp.width / 2, r));
    }
  }

  void _selecionados(Canvas canvas) {
    final r = raioEmblema() + 6;
    for (final i in selecao()) {
      final pos = camera.paraTela(mundo.territorios[i].ancora);
      canvas.drawCircle(pos, r, Paint()..color = const Color(0x66FFFFFF));
      canvas.drawCircle(
        pos,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Colors.white,
      );
    }
  }

  void _avioes(Canvas canvas) {
    for (final s in partida.esquadroes) {
      final de = camera.paraTela(s.de), para = camera.paraTela(s.para);
      final v = para - de;
      final len = v.distance;
      if (len < 1) continue;
      final u = v / len;
      final n = Offset(-u.dy, u.dx);
      final ang = math.atan2(v.dy, v.dx);
      final qtd = math.min(s.quantidade, 18);
      final linhas = (qtd - 1) ~/ 3;
      final passo = 9 / len;
      final lider = s.progresso * (1 + linhas * passo);
      final p = Paint()..color = Cores.emblemas[s.dono];
      for (var k = 0; k < qtd; k++) {
        final tk = lider - (k ~/ 3) * passo;
        if (tk < 0 || tk > 1) continue;
        final lateral = ((k % 3) - 1) * 7.0;
        desenharAviao(canvas, de + v * tk + n * lateral, ang, 5.5, p);
      }
    }
  }

  void _seta(Canvas canvas) {
    final g = gesto();
    if (g == null) return;
    final alvoPos = g.alvo != null ? mundo.territorios[g.alvo!].ancora : g.dedo;
    final para = camera.paraTela(alvoPos);
    for (final o in g.origens) {
      desenharSeta(
        canvas,
        camera.paraTela(mundo.territorios[o].ancora),
        para,
        13,
        g.reforco ? Cores.setaAliada : Cores.seta,
      );
    }
    if (g.alvo != null) {
      final r = raioEmblema() + 7;
      canvas.drawCircle(para, r, Paint()..color = const Color(0x55FFFFFF));
      canvas.drawCircle(
        para,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = g.reforco ? Cores.setaAliada : Cores.seta,
      );
    }
  }

  @override
  bool shouldRepaint(MapaPainter old) => true;
}
