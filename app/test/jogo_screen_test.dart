import 'package:conquista_mundo/features/jogo/jogo_screen.dart';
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
}
