import 'dart:io';
import '../game/partida.dart';
import 'mercado_valor_sim.dart' show jeitos;
import 'mudar.dart';
import 'robo_mercado.dart';

/// mede_valor <numeros> <jeitos> <partidas> [rivais] [1a semente] [nivel]
void main(List<String> a) {
  mudar(a[0]);
  final n = int.parse(a[2]), r = a.length > 3 ? int.parse(a[3]) : 5, s = a.length > 4 ? int.parse(a[4]) : 1;
  final d = Dificuldade.values.byName(a.length > 5 ? a[5] : 'normal');
  final base = rodar(const Jeito('evolui'), n, rivais: r, de: s, nivel: d);
  stdout.writeln(base.linha());
  for (final q in a[1].split(',').where((q) => q.isNotEmpty)) {
    stdout.writeln(rodar(jeitos[q]!, n, rivais: r, de: s, nivel: d).linha(base));
  }
}
