import 'package:conquista_mundo/features/jogo/jogo_screen.dart';
import 'package:conquista_mundo/features/jogo/mapa_painter.dart';
import 'package:conquista_mundo/game/partida.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ajuda.dart';

void main() {
  final mundo = carregarMundoDeTeste();
  final bra = idx(mundo, 'BRA'), arg = idx(mundo, 'ARG');

  Future<JogoScreenState> abrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 800);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: JogoScreen(mundo: mundo, config: const Config(semente: 3))));
    await tester.pump(const Duration(milliseconds: 100));
    return tester.state<JogoScreenState>(find.byType(JogoScreen));
  }

  testWidgets('tocar num país antes de começar escolhe o ponto de partida', (tester) async {
    final s = await abrir(tester);
    expect(s.partida.iniciada, isFalse);
    await tester.tapAt(s.telaDe(bra));
    await tester.pump(const Duration(milliseconds: 100));
    expect(s.partida.iniciada, isTrue);
    expect(s.partida.estado[bra].dono, kJogador);
  });

  testWidgets('arrastar de um país seu até outro manda os aviões', (tester) async {
    final s = await abrir(tester);
    s.partida.iniciar(bra);
    await tester.pump(const Duration(milliseconds: 100));
    final de = s.telaDe(bra), para = s.telaDe(arg);
    final g = await tester.startGesture(de);
    await g.moveTo(Offset.lerp(de, para, 0.5)!);
    await g.moveTo(para);
    await tester.pump(const Duration(milliseconds: 50));
    await g.up();
    await tester.pump(const Duration(milliseconds: 50));
    expect(s.partida.esquadroes.length, 1);
    expect(s.partida.esquadroes.single.destino, arg);
    expect(s.partida.estado[bra].inteiras, 0);
  });

  testWidgets('soltar fora de qualquer país não manda nada', (tester) async {
    final s = await abrir(tester);
    s.partida.iniciar(bra);
    await tester.pump(const Duration(milliseconds: 100));
    final de = s.telaDe(bra);
    final g = await tester.startGesture(de);
    await g.moveTo(Offset.lerp(de, const Offset(40, 300), 0.5)!);
    await g.moveTo(const Offset(40, 300)); // Pacífico, longe de qualquer país
    await g.up();
    await tester.pump(const Duration(milliseconds: 50));
    expect(s.partida.esquadroes, isEmpty);
    expect(s.partida.estado[bra].inteiras, greaterThanOrEqualTo(kTropasIniciais));
  });

  testWidgets('arrastar a partir do vazio move o mapa, sem mandar tropa', (tester) async {
    final s = await abrir(tester);
    s.partida.iniciar(bra);
    await tester.pump(const Duration(milliseconds: 100));
    final antes = s.camera.desloc;
    final g = await tester.startGesture(const Offset(30, 250)); // oceano, longe dos botões do topo
    await g.moveTo(const Offset(90, 290));
    await g.moveTo(const Offset(130, 310));
    await g.up();
    await tester.pump(const Duration(milliseconds: 50));
    expect(s.camera.desloc, isNot(antes));
    expect(s.partida.esquadroes, isEmpty);
  });

  testWidgets('depois de escolher o país o mapa continua ocupando a tela inteira e dá para arrastar', (tester) async {
    final s = await abrir(tester);
    final mapa = find.byWidgetPredicate((w) => w is CustomPaint && w.painter is MapaPainter);
    expect(tester.getSize(mapa), const Size(800, 400));
    await tester.tapAt(s.telaDe(bra)); // o caminho real: o aviso "toque no país" some e o layout muda
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getSize(mapa), const Size(800, 400), reason: 'o mapa encolheu para a faixa do topo');
    final de = s.telaDe(bra), para = s.telaDe(arg);
    final g = await tester.startGesture(de);
    await g.moveTo(Offset.lerp(de, para, 0.5)!);
    await g.moveTo(para);
    await g.up();
    await tester.pump(const Duration(milliseconds: 50));
    expect(s.partida.esquadroes.length, 1);
  });

  testWidgets('o menu de velocidade oferece 0,25× 0,5× 1× 1,5× 2× 3× e a escolha muda o ritmo da produção', (tester) async {
    final s = await abrir(tester);
    await tester.tapAt(s.telaDe(bra));
    await tester.pump(const Duration(milliseconds: 50));
    expect(s.velocidade, 1);

    Future<double> ganhoEm1s() async {
      final antes = s.partida.estado[bra].tropas;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      return s.partida.estado[bra].tropas - antes;
    }

    Future<void> escolher(String rotulo) async {
      await tester.tap(find.byKey(const Key('velocidade')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text(rotulo).last);
      await tester.pump(const Duration(milliseconds: 300));
    }

    final normal = await ganhoEm1s();
    await tester.tap(find.byKey(const Key('velocidade')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    for (final r in ['0,25×', '0,5×', '1×', '1,5×', '2×', '3×']) {
      expect(find.text(r), findsWidgets, reason: r);
    }
    await tester.tap(find.text('3×').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(s.velocidade, 3);
    expect(await ganhoEm1s(), closeTo(normal * 3, 0.3));

    await escolher('0,25×');
    expect(s.velocidade, 0.25);
    expect(await ganhoEm1s(), closeTo(normal * 0.25, 0.1));
  });

  testWidgets('a barra do topo fica no topo, sem cobrir o meio do mapa', (tester) async {
    final s = await abrir(tester);
    await tester.tapAt(s.telaDe(bra));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getTopLeft(find.byKey(const Key('velocidade'))).dy, lessThan(80));
  });
}
