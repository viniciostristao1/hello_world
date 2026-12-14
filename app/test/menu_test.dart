import 'dart:convert';

import 'package:conquista_mundo/features/jogo/jogo_screen.dart';
import 'package:conquista_mundo/features/menu/menu_screen.dart';
import 'package:conquista_mundo/game/partida.dart';
import 'package:conquista_mundo/models/mundo.dart';
import 'package:conquista_mundo/services/jogo_salvo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ajuda.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> abrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 720);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: MenuScreen()));
    // o mapa carrega de forma assíncrona; espera até o botão deixar de dizer "CARREGANDO"
    for (var i = 0; i < 20 && find.text('NOVO JOGO').evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)),
      );
      await tester.pump();
    }
    expect(
      find.text('NOVO JOGO'),
      findsOneWidget,
      reason: 'o mapa não terminou de carregar',
    );
  }

  testWidgets(
    'o menu mostra título, rivais, nível e Jogar sem estourar a tela, e as escolhas chegam na partida',
    (tester) async {
      await abrir(tester);
      expect(find.text('NOVO JOGO'), findsOneWidget);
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
      expect(find.byKey(const Key('bonus_10')), findsOneWidget);
      for (final b in [10, 20, 30, 50]) {
        expect(find.byKey(Key('bonus_$b')), findsOneWidget);
      }
      await tester.tap(find.byKey(const Key('bonus_30')));
      await tester.tap(find.byKey(const Key('jogadores_12')));
      await tester.tap(find.byKey(const Key('nivel_dificil')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('novo_jogo')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 600));
      final jogo = tester.widget<JogoScreen>(find.byType(JogoScreen));
      expect(
        jogo.config.adversarios,
        11,
        reason: '12 jogadores = você + 11 rivais',
      );
      expect(jogo.config.bonusAvioes, 30);
      expect(jogo.config.dificuldade, Dificuldade.dificil);
    },
  );

  /// Um jogo em andamento já salvo, como a tela do jogo deixaria no disco.
  Map<String, dynamic> jogoSalvo(
    Mundo mundo, {
    double jogado = 12 * 60 + 20.0,
    double dom = 0.34,
  }) {
    final p = Partida.nova(mundo, const Config(adversarios: 5, semente: 3))
      ..iniciar(mundo.indiceDe('BRA')!);
    p.estado[mundo.indiceDe('BRA')!].tropas = 77;
    return jsonDecode(
          jsonEncode({...p.toJson(), 'jogado': jogado, 'dom': dom, 'vel': 2.0}),
        )
        as Map<String, dynamic>;
  }

  testWidgets('sem jogo salvo não há botão Retomar', (tester) async {
    await abrir(tester);
    expect(find.byKey(const Key('retomar')), findsNothing);
  });

  testWidgets(
    'com jogo salvo o cartão Retomar mostra os minutos jogados e o percentual do mundo',
    (tester) async {
      final mundo = carregarMundoDeTeste();
      SharedPreferences.setMockInitialValues({
        JogoSalvo.chave: jsonEncode(jogoSalvo(mundo)),
      });
      await abrir(tester);
      expect(find.byKey(const Key('retomar')), findsOneWidget);
      expect(find.text('RETOMAR'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('resumo_retomar'))).data,
        '12 min jogados · 34% do mundo',
      );
    },
  );

  testWidgets(
    'Retomar abre o jogo salvo de onde parou (tropas, tempo, velocidade, tempo jogado)',
    (tester) async {
      final mundo = carregarMundoDeTeste();
      SharedPreferences.setMockInitialValues({
        JogoSalvo.chave: jsonEncode(jogoSalvo(mundo)),
      });
      await abrir(tester);
      await tester.tap(find.byKey(const Key('retomar')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 600));
      final tela = tester.state<JogoScreenState>(find.byType(JogoScreen));
      expect(tela.partida.iniciada, isTrue);
      expect(tela.partida.config.adversarios, 5);
      expect(
        tela.partida.estado[mundo.indiceDe('BRA')!].tropas,
        closeTo(77, 0.5),
      );
      expect(tela.velocidade, 2);
      expect(tela.jogado, closeTo(740, 1));
      expect(tela.pausado, isTrue, reason: 'o jogo retomado começa pausado');
      final t0 = tela.partida.tempo;
      await tester.pump(const Duration(milliseconds: 500));
      expect(tela.partida.tempo, t0);
      await tester.tap(find.byKey(const Key('pausar')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tela.partida.tempo, greaterThan(t0));
    },
  );

  testWidgets(
    'NOVO JOGO com jogo salvo pergunta antes; cancelar mantém o salvo e confirmar o apaga',
    (tester) async {
      final mundo = carregarMundoDeTeste();
      SharedPreferences.setMockInitialValues({
        JogoSalvo.chave: jsonEncode(jogoSalvo(mundo)),
      });
      await abrir(tester);
      await tester.tap(find.byKey(const Key('novo_jogo')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Começar um jogo novo?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('cancelar_novo')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(JogoScreen), findsNothing);
      expect(find.byKey(const Key('retomar')), findsOneWidget);

      await tester.tap(find.byKey(const Key('novo_jogo')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const Key('confirmar_novo')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(JogoScreen), findsOneWidget);
      final salvo = await tester.runAsync(JogoSalvo.carregar);
      expect(salvo, isNull, reason: 'o jogo novo apagou o salvo');
    },
  );

  testWidgets(
    'um salvo de outro mapa (índices que mudaram) nem aparece como Retomar: o menu o descarta',
    (tester) async {
      final mundo = carregarMundoDeTeste();
      SharedPreferences.setMockInitialValues({
        JogoSalvo.chave: jsonEncode({
          ...jogoSalvo(mundo),
          'sig': 'mapa-antigo',
        }),
      });
      await abrir(tester);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('retomar')), findsNothing);
      expect(find.byType(JogoScreen), findsNothing);
      expect(
        await tester.runAsync(JogoSalvo.carregar),
        isNull,
        reason: 'o salvo inválido foi apagado',
      );
    },
  );
}
