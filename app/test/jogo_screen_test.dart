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

  testWidgets('o botão de velocidade alterna 1×, 2× e 0,5× e muda o ritmo da produção', (tester) async {
    final s = await abrir(tester);
    await tester.tapAt(s.telaDe(bra));
    await tester.pump(const Duration(milliseconds: 50));
    final t0 = s.partida.estado[bra].tropas;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final normal = s.partida.estado[bra].tropas - t0; // ~1 s a 1×
    await tester.tap(find.byKey(const Key('velocidade')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(s.velocidade, 2);
    final t1 = s.partida.estado[bra].tropas;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final dobro = s.partida.estado[bra].tropas - t1;
    expect(dobro, closeTo(normal * 2, 0.15));
    await tester.tap(find.byKey(const Key('velocidade')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(s.velocidade, 0.5);
    await tester.tap(find.byKey(const Key('velocidade')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(s.velocidade, 1);
  });

  testWidgets('a barra do topo fica no topo, sem cobrir o meio do mapa', (tester) async {
    final s = await abrir(tester);
    await tester.tapAt(s.telaDe(bra));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getTopLeft(find.byKey(const Key('velocidade'))).dy, lessThan(80));
  });
}
