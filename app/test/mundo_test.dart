import 'package:flutter_test/flutter_test.dart';

import 'ajuda.dart';

void main() {
  final mundo = carregarMundoDeTeste();

  test('o mapa tem o mundo todo: muitos países jogáveis, ids únicos, continentes', () {
    expect(mundo.jogaveis.length, greaterThanOrEqualTo(150));
    expect(mundo.territorios.map((t) => t.id).toSet().length, mundo.territorios.length);
    for (final id in ['BRA', 'USA', 'RUS', 'CHN', 'AUS', 'ZAF', 'EGY', 'IND']) {
      expect(mundo.indiceDe(id), isNotNull, reason: id);
      expect(mundo.territorios[mundo.indiceDe(id)!].jogavel, isTrue, reason: id);
    }
    final continentes = mundo.territorios.map((t) => t.continente).toSet();
    expect(continentes, containsAll(['Africa', 'Asia', 'Europe', 'North America', 'South America', 'Oceania']));
    expect(mundo.territorios.any((t) => t.id == 'ATA'), isFalse, reason: 'sem Antártida');
  });

  test('a âncora de todo território jogável está dentro do próprio país', () {
    final fora = [for (final i in mundo.jogaveis) if (!mundo.territorios[i].contem(mundo.territorios[i].ancora)) mundo.territorios[i].id];
    expect(fora, isEmpty);
  });

  test('ondeToca acerta o país certo, o pequeno vence o grande e o oceano não é nada', () {
    final bra = idx(mundo, 'BRA');
    expect(mundo.ondeToca(mundo.territorios[bra].ancora), bra);
    final lso = idx(mundo, 'LSO');
    if (mundo.territorios[lso].jogavel) {
      expect(mundo.ondeToca(mundo.territorios[lso].ancora), lso, reason: 'Lesoto dentro da África do Sul');
    }
    expect(mundo.ondeToca(const Offset(5, 5)), isNull);
    // perto de um país pequeno, a tolerância acha a âncora
    final perto = mundo.territorios[bra].ancora + const Offset(2, 2);
    expect(mundo.ondeToca(perto, tolerancia: 10), bra);
  });
}
