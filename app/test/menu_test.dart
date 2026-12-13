import 'package:conquista_mundo/features/jogo/jogo_screen.dart';
import 'package:conquista_mundo/features/menu/menu_screen.dart';
import 'package:conquista_mundo/game/partida.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> abrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 720);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: MenuScreen()));
    // o mapa carrega de forma assíncrona; espera até o botão deixar de dizer "CARREGANDO"
    for (var i = 0; i < 20 && find.text('JOGAR').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
      await tester.pump();
    }
    expect(find.text('JOGAR'), findsOneWidget, reason: 'o mapa não terminou de carregar');
  }

  testWidgets('o menu mostra título, rivais, nível e Jogar sem estourar a tela, e as escolhas chegam na partida', (tester) async {
    await abrir(tester);
    expect(find.text('JOGAR'), findsOneWidget);
    for (final n in [2, 3, 4, 6, 9, 12]) {
      expect(find.byKey(Key('jogadores_$n')), findsOneWidget);
    }
    for (final d in Dificuldade.values) {
      expect(find.byKey(Key('nivel_${d.name}')), findsOneWidget);
    }
    expect(find.text('HELLO'), findsWidgets);
    expect(tester.takeException(), isNull);

    // (no mesmo teste: o rootBundle guarda em cache o carregamento do mapa, e um 2º teste
    // herdaria um Future de outra zona de tempo falso, que nunca completa)
    await tester.tap(find.byKey(const Key('jogadores_12')));
    await tester.tap(find.byKey(const Key('nivel_dificil')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('jogar')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 600));
    final jogo = tester.widget<JogoScreen>(find.byType(JogoScreen));
    expect(jogo.config.adversarios, 11, reason: '12 jogadores = você + 11 rivais');
    expect(jogo.config.dificuldade, Dificuldade.dificil);
  });
}
