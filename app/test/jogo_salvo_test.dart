import 'package:conquista_mundo/services/jogo_salvo.dart';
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
}
