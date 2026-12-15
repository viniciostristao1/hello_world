import 'package:conquista_mundo/services/jogo_salvo.dart';
import 'package:conquista_mundo/services/jogos_salvos.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('salvar, carregar e apagar o jogo', () async {
    expect(await JogoSalvo.carregar(), isNull);
    await JogoSalvo.salvar({'jogado': 125.0, 'dom': 0.34});
    final m = await JogoSalvo.carregar();
    expect(m!['jogado'], 125.0);
    await JogoSalvo.apagar();
    expect(await JogoSalvo.carregar(), isNull);
  });

  test('um salvo corrompido vira "sem jogo salvo", sem estourar', () async {
    SharedPreferences.setMockInitialValues({
      JogoSalvo.chave: 'isto não é json',
    });
    expect(await JogoSalvo.carregar(), isNull);
    SharedPreferences.setMockInitialValues({JogoSalvo.chave: '[1,2]'});
    expect(await JogoSalvo.carregar(), isNull);
  });

  test('o resumo do cartão Retomar: minutos jogados e percentual do mundo', () {
    expect(
      JogoSalvo.resumo({'jogado': 12 * 60 + 40.0, 'dom': 0.344}),
      '12 min jogados · 34% do mundo',
    );
    expect(
      JogoSalvo.resumo({'jogado': 30.0, 'dom': 0.004}),
      'menos de 1 min jogados · <1% do mundo',
    );
    expect(
      JogoSalvo.resumo({'jogado': 3600.0, 'dom': 1.0}),
      '60 min jogados · 100% do mundo',
    );
    expect(JogoSalvo.resumo({}), 'menos de 1 min jogados · 0% do mundo');
  });

  group('jogos salvos pelo disquete (v0.22.0, pedido do dono)', () {
    test('cada salvar entra no topo; apagar tira só aquele', () async {
      expect(await JogosSalvos.carregar(), isEmpty);
      final a = DateTime(2026, 12, 15, 18, 42);
      expect((await JogosSalvos.salvar({'jogado': 60.0}, agora: a)).ok, isTrue);
      await JogosSalvos.salvar({
        'jogado': 120.0,
      }, agora: a.add(const Duration(minutes: 5)));
      var l = await JogosSalvos.carregar();
      expect(l.map((g) => g.jogo['jogado']), [120.0, 60.0]);
      expect(JogosSalvos.quando(l.last.data), '15/12 18:42');
      await JogosSalvos.apagar(l.first.id);
      l = await JogosSalvos.carregar();
      expect(l.single.jogo['jogado'], 60.0);
    });

    test(
      'cabem ${JogosSalvos.maximo}: o mais velho sai e salvar avisa',
      () async {
        final a = DateTime(2026, 12, 15);
        for (var k = 0; k < JogosSalvos.maximo; k++) {
          final r = await JogosSalvos.salvar({
            'k': k,
          }, agora: a.add(Duration(minutes: k)));
          expect(r.saiu, isFalse);
        }
        final r = await JogosSalvos.salvar({
          'k': 99,
        }, agora: a.add(const Duration(hours: 1)));
        expect(r, (ok: true, saiu: true));
        final l = await JogosSalvos.carregar();
        expect(l, hasLength(JogosSalvos.maximo));
        expect(l.first.jogo['k'], 99);
        expect(l.last.jogo['k'], 1, reason: 'o 0, mais velho, saiu');
      },
    );

    test('dois salvos no mesmo instante não se confundem', () async {
      final a = DateTime(2026, 12, 15, 9);
      await JogosSalvos.salvar({'k': 1}, agora: a);
      await JogosSalvos.salvar({'k': 2}, agora: a);
      final l = await JogosSalvos.carregar();
      expect(l.map((g) => g.jogo['k']), [2, 1]);
      expect(l.first.id, isNot(l.last.id));
    });

    test('lista corrompida vira lista vazia, sem estourar', () async {
      SharedPreferences.setMockInitialValues({JogosSalvos.chave: 'xyz'});
      expect(await JogosSalvos.carregar(), isEmpty);
      SharedPreferences.setMockInitialValues({
        JogosSalvos.chave:
            '[1, {"id": "a"}, {"id": 5, "data": "2026-12-15", "jogo": {}}]',
      });
      expect((await JogosSalvos.carregar()).single.id, 5);
    });

    test('o tipo do jogo na lista', () {
      expect(
        JogosSalvos.tipo({'modo': 'economia', 'dif': 'normal', 'adv': 5}),
        'Economia · Normal · 6 jogadores',
      );
      expect(
        JogosSalvos.tipo({'modo': 'classico', 'dif': 'dificil', 'adv': 1}),
        'Simples · Difícil · 2 jogadores',
      );
      expect(
        JogosSalvos.tipo({'mis': 2, 'modo': 'realista'}),
        'Campanha: missão 3',
      );
    });
  });
}
