import 'dart:math' as math;
import 'dart:ui';

/// Soma a [p] um aviãozinho de tamanho [tam] em [c], apontando para o vetor unitário [u].
void somarAviao(Path p, Offset c, Offset u, double tam) {
  final f = u * tam, l = Offset(-u.dy, u.dx) * (tam * 0.75);
  final cauda = c - f * 0.7;
  p.addPolygon([c + f, cauda - l, c - f * 0.3, cauda + l], true);
}

/// Aviões lado a lado numa fileira, no máximo (pedido do dono, 31/12/2026: eram 5, depois 4, agora 3).
const int kColunasAviao = 3;

/// Lugar do avião [k] na fileira, para formar um V: o do meio na frente, depois os dos lados (0, −1, 1).
double colunaDoAviao(int k) => const [0.0, -1.0, 1.0][k % kColunasAviao];

/// Seta grossa e translúcida de [de] até [para] (coordenadas de tela), como a do State.io.
void desenharSeta(Canvas c, Offset de, Offset para, double largura, Color cor) {
  final v = para - de;
  final len = v.distance;
  if (len < 6) return;
  final u = v / len;
  final n = Offset(-u.dy, u.dx);
  final cabeca = math.min(len * 0.55, largura * 2.4);
  final base = para - u * cabeca;
  final w = largura / 2, hw = largura * 0.9;
  final path = Path()
    ..moveTo(de.dx + n.dx * w, de.dy + n.dy * w)
    ..lineTo(base.dx + n.dx * w, base.dy + n.dy * w)
    ..lineTo(base.dx + n.dx * hw, base.dy + n.dy * hw)
    ..lineTo(para.dx, para.dy)
    ..lineTo(base.dx - n.dx * hw, base.dy - n.dy * hw)
    ..lineTo(base.dx - n.dx * w, base.dy - n.dy * w)
    ..lineTo(de.dx - n.dx * w, de.dy - n.dy * w)
    ..close();
  c.drawPath(path, Paint()..color = cor);
}

/// Emblema da facção [f] (-1 = neutro: círculo branco) centrado em [centro] com raio [r].
void desenharEmblema(Canvas c, Offset centro, double r, int f, Color cor) {
  final p = Paint()..color = cor;
  if (f < 0) {
    c.drawCircle(centro, r, Paint()..color = const Color(0xFFFFFFFF));
    return;
  }
  c.save();
  c.translate(centro.dx, centro.dy);
  c.scale(r);
  c.drawPath(_emblemas[f % _emblemas.length], p);
  c.restore();
}

final List<Path> _emblemas = [
  // escudo
  Path()
    ..moveTo(-0.85, -0.8)
    ..lineTo(0.85, -0.8)
    ..lineTo(0.85, 0.1)
    ..quadraticBezierTo(0.8, 0.7, 0, 1)
    ..quadraticBezierTo(-0.8, 0.7, -0.85, 0.1)
    ..close(),
  // asas
  Path()
    ..moveTo(-1, -0.7)
    ..lineTo(0, 0.1)
    ..lineTo(1, -0.7)
    ..lineTo(0.65, 0.4)
    ..lineTo(0, 0.95)
    ..lineTo(-0.65, 0.4)
    ..close(),
  // coração
  Path()
    ..moveTo(0, 0.95)
    ..cubicTo(-1.5, -0.1, -0.9, -1, 0, -0.35)
    ..cubicTo(0.9, -1, 1.5, -0.1, 0, 0.95)
    ..close(),
  // estrela
  _poligonoEstrela(5, 1, 0.45),
  // triângulo
  _poligono(3, 1),
  // hexágono
  _poligono(6, 1),
  // losango
  _poligono(4, 1),
  // cruz
  Path()
    ..moveTo(-0.3, -1)
    ..lineTo(0.3, -1)
    ..lineTo(0.3, -0.3)
    ..lineTo(1, -0.3)
    ..lineTo(1, 0.3)
    ..lineTo(0.3, 0.3)
    ..lineTo(0.3, 1)
    ..lineTo(-0.3, 1)
    ..lineTo(-0.3, 0.3)
    ..lineTo(-1, 0.3)
    ..lineTo(-1, -0.3)
    ..lineTo(-0.3, -0.3)
    ..close(),
  // meia-lua
  Path()
    ..moveTo(0.35, -1)
    ..cubicTo(-1.1, -0.9, -1.1, 0.9, 0.35, 1)
    ..cubicTo(-0.45, 0.55, -0.45, -0.55, 0.35, -1)
    ..close(),
  // raio
  Path()
    ..moveTo(0.35, -1)
    ..lineTo(-0.6, 0.15)
    ..lineTo(-0.05, 0.15)
    ..lineTo(-0.35, 1)
    ..lineTo(0.65, -0.2)
    ..lineTo(0.05, -0.2)
    ..close(),
  // seta para cima
  Path()
    ..moveTo(0, -1)
    ..lineTo(0.95, 0.1)
    ..lineTo(0.4, 0.1)
    ..lineTo(0.4, 1)
    ..lineTo(-0.4, 1)
    ..lineTo(-0.4, 0.1)
    ..lineTo(-0.95, 0.1)
    ..close(),
  // pentágono
  _poligono(5, 1),
  // octógono
  _poligono(8, 1),
  // gota
  Path()
    ..moveTo(0, -1)
    ..cubicTo(0.3, -0.5, 0.85, -0.1, 0.85, 0.4)
    ..cubicTo(0.85, 0.85, 0.45, 1, 0, 1)
    ..cubicTo(-0.45, 1, -0.85, 0.85, -0.85, 0.4)
    ..cubicTo(-0.85, -0.1, -0.3, -0.5, 0, -1)
    ..close(),
  // quadrado
  Path()..addRect(const Rect.fromLTRB(-0.8, -0.8, 0.8, 0.8)),
  // coroa
  Path()
    ..moveTo(-1, -0.65)
    ..lineTo(-0.45, 0)
    ..lineTo(0, -0.95)
    ..lineTo(0.45, 0)
    ..lineTo(1, -0.65)
    ..lineTo(0.8, 0.8)
    ..lineTo(-0.8, 0.8)
    ..close(),
  // ampulheta
  Path()
    ..moveTo(-0.85, -0.95)
    ..lineTo(0.85, -0.95)
    ..lineTo(0.2, 0)
    ..lineTo(0.85, 0.95)
    ..lineTo(-0.85, 0.95)
    ..lineTo(-0.2, 0)
    ..close(),
  // argola
  Path()
    ..fillType = PathFillType.evenOdd
    ..addOval(const Rect.fromLTRB(-1, -1, 1, 1))
    ..addOval(const Rect.fromLTRB(-0.45, -0.45, 0.45, 0.45)),
];

Path _poligono(int lados, double raio) {
  final p = Path();
  for (var i = 0; i < lados; i++) {
    final a = -math.pi / 2 + i * 2 * math.pi / lados;
    final x = math.cos(a) * raio, y = math.sin(a) * raio;
    i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
  }
  return p..close();
}

Path _poligonoEstrela(int pontas, double ext, double inte) {
  final p = Path();
  for (var i = 0; i < pontas * 2; i++) {
    final a = -math.pi / 2 + i * math.pi / pontas;
    final r = i.isEven ? ext : inte;
    final x = math.cos(a) * r, y = math.sin(a) * r;
    i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
  }
  return p..close();
}
