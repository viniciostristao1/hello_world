// Substituto mínimo do dart:ui, para rodar as regras do jogo sem o Flutter (scripts/sim_rapida).
import 'dart:math' as math;

const visibleForTesting = Object();

class Offset {
  const Offset(this.dx, this.dy);
  static const zero = Offset(0, 0);
  final double dx, dy;
  double get distance => math.sqrt(dx * dx + dy * dy);
  double get distanceSquared => dx * dx + dy * dy;
  Offset operator -(Offset o) => Offset(dx - o.dx, dy - o.dy);
  Offset operator +(Offset o) => Offset(dx + o.dx, dy + o.dy);
  Offset operator *(double k) => Offset(dx * k, dy * k);
  Offset operator /(double k) => Offset(dx / k, dy / k);
  static Offset? lerp(Offset? a, Offset? b, double t) => Offset(a!.dx + (b!.dx - a.dx) * t, a.dy + (b.dy - a.dy) * t);
}

class Rect {
  const Rect.fromLTRB(this.left, this.top, this.right, this.bottom);
  final double left, top, right, bottom;
  double get width => right - left;
  double get height => bottom - top;
  Offset get center => Offset((left + right) / 2, (top + bottom) / 2);
  bool contains(Offset p) => p.dx >= left && p.dx < right && p.dy >= top && p.dy < bottom;
  Rect expandToInclude(Rect o) => Rect.fromLTRB(math.min(left, o.left), math.min(top, o.top), math.max(right, o.right), math.max(bottom, o.bottom));
  Rect inflate(double d) => Rect.fromLTRB(left - d, top - d, right + d, bottom + d);
  bool overlaps(Rect o) => !(right <= o.left || o.right <= left || bottom <= o.top || o.bottom <= top);
}

class Path {
  void addPolygon(List<Offset> r, bool f) {}
}

class RootBundle {
  Future<String> loadString(String a, {bool cache = true}) async => throw UnimplementedError();
}

final rootBundle = RootBundle();
