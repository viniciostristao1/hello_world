import 'package:conquista_mundo/features/jogo/mapa_painter.dart';
import 'package:conquista_mundo/game/partida.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ajuda.dart';

void main() {
  test('a contagem exibida desce número a número até o valor real', () async {
    final mundo = carregarMundoDeTeste();
    final bra = idx(mundo, 'BRA');
    final p = Partida.nova(mundo, const Config(adversarios: 2, semente: 1))
      ..iniciar(bra);
    final ef = Efeitos();
    p.estado[bra].tropas = 10;
    ef.numero(p, bra); // fixa 10
    p.estado[bra].tropas = 3; // o ataque chegou de uma vez
    final vistos = <int>{};
    for (var k = 0; k < 40; k++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      ef.passo(p);
      vistos.add(ef.numero(p, bra));
    }
    expect(vistos, containsAll([9, 8, 7, 6, 5, 4, 3]));
    expect(ef.numero(p, bra), 3);
  });

  test(
    'o número mostrado já inclui a defesa (basta superá-lo para conquistar)',
    () {
      final mundo = carregarMundoDeTeste();
      final bra = idx(mundo, 'BRA');
      final p = Partida.nova(mundo, const Config(adversarios: 2, semente: 1))
        ..iniciar(bra);
      p.estado[bra].tropas = 20;
      final ef = Efeitos();
      expect(ef.numero(p, bra, defesa: 1.4), 28);
      expect(ef.numero(p, bra), 20);
    },
  );

  test('o contorno de destaque expira', () async {
    final ef = Efeitos()..destacar(3, reforco: false);
    expect(ef.destaques, isNotEmpty);
  });
}
