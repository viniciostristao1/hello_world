import 'package:conquista_mundo/services/recordes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Recorde r(int pontos, {String? desafio}) => Recorde(
  pontos: pontos,
  data: DateTime.fromMillisecondsSinceEpoch(1700000000000 + pontos),
  vitoria: true,
  nivel: 'normal',
  jogadores: 4,
  modo: 'classico',
  segundos: 600,
  desafio: desafio,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'registra em ordem, devolve a posição e guarda só os 10 melhores',
    () async {
      expect(await Recordes.carregar(), isEmpty);
      expect(await Recordes.registrar(r(500)), 1);
      expect(await Recordes.registrar(r(900)), 1);
      expect(await Recordes.registrar(r(700)), 2);
      for (var k = 1; k <= 12; k++) {
        await Recordes.registrar(r(1000 + k));
      }
      final lista = await Recordes.carregar();
      expect(lista.length, 10);
      expect(lista.first.pontos, 1012);
      expect(lista.last.pontos, 1003);
      expect(
        await Recordes.registrar(r(10)),
        isNull,
        reason: 'fora dos 10 melhores',
      );
    },
  );

  test('o desafio do dia e o resto do recorde voltam do disco', () async {
    await Recordes.registrar(r(800, desafio: '2026-12-14'));
    final x = (await Recordes.carregar()).single;
    expect(x.desafio, '2026-12-14');
    expect(x.pontos, 800);
    expect(x.vitoria, isTrue);
    expect(x.segundos, 600);
  });

  test('dado corrompido não derruba: a tabela volta vazia', () async {
    SharedPreferences.setMockInitialValues({Recordes.chave: '{não é lista'});
    expect(await Recordes.carregar(), isEmpty);
  });
}
