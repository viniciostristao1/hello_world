import 'package:conquista_mundo/features/jogo/jogadores_panel.dart';
import 'package:conquista_mundo/game/partida.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ajuda.dart';

/// v0.30.0: aviões chegam em fila (o número do país desce aos poucos) e aba Alianças do painel.
void main() {
  final mundo = carregarMundoDeTeste();
  final bra = idx(mundo, 'BRA'), arg = idx(mundo, 'ARG');

  Partida nova() {
    final p = Partida.nova(mundo, Config(adversarios: 3, semente: 7));
    p.iaAtiva = false;
    p.diplomaciaAtiva = false;
    p.iniciar(bra);
    return p;
  }

  group('chegada ao vivo', () {
    test('a defesa desce aos poucos, sem pausa, enquanto os aviões chegam', () {
      final p = nova();
      p.estado[arg].tropas = 60;
      p.estado[bra].tropas = 40;
      p.enviar([bra], arg, kJogador);
      final s = p.esquadroes.single;
      final antes = <double>[];
      // vai até o começo da fila de chegada
      while (!s.pousando) {
        p.avancar(0.02);
      }
      var anterior = p.estado[arg].tropas;
      var passosComQueda = 0;
      var subiu = false;
      while (p.esquadroes.contains(s)) {
        p.avancar(0.02);
        final t = p.estado[arg].tropas;
        if (t < anterior - 1e-9) passosComQueda++;
        if (t > anterior + 0.2) subiu = true;
        anterior = t;
        antes.add(t);
      }
      expect(passosComQueda, greaterThan(8), reason: 'cai em vários passos');
      expect(subiu, isFalse);
      // 40 aviões contra 60 (+ produção): não conquista, só desgasta
      expect(p.estado[arg].dono, kNeutro);
    });

    test('o resultado final é o mesmo da chegada de uma vez só', () {
      final p = nova();
      p.estado[arg].tropas = 5;
      p.estado[bra].tropas = 30;
      p.enviar([bra], arg, kJogador);
      final s = p.esquadroes.single;
      var pousados = 0;
      while (p.esquadroes.contains(s)) {
        p.avancar(0.05);
        pousados = s.pousados;
      }
      expect(p.estado[arg].dono, kJogador);
      expect(pousados, lessThanOrEqualTo(30));
      expect(p.estado[arg].tropas, greaterThan(20));
    });

    test('passo grande de tempo também termina de pousar tudo', () {
      final p = nova();
      p.estado[arg].tropas = 5;
      p.estado[bra].tropas = 30;
      p.enviar([bra], arg, kJogador);
      p.avancar(p.esquadroes.single.duracao + 0.01);
      expect(p.esquadroes, isEmpty);
      expect(p.estado[arg].dono, kJogador);
    });

    test('esquadrão em fila de chegada não cruza com o outro', () {
      final p = nova();
      p.estado[bra].tropas = 30;
      p.enviar([bra], arg, kJogador);
      final s = p.esquadroes.single;
      while (!s.pousando) {
        p.avancar(0.02);
      }
      expect(s.visiveis, 18);
      expect(s.janela, greaterThan(0.3));
    });
  });

  group('aba Alianças', () {
    Widget app(Partida p) => MaterialApp(
      home: Scaffold(body: JogadoresPanel(partida: p)),
    );

    testWidgets('sem a legenda, com as abas; Alianças soma os membros', (
      t,
    ) async {
      t.view.physicalSize = const Size(1600, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final p = nova();
      p.propor(kJogador, 1);
      expect(p.aliados(kJogador, 1), isTrue);
      await t.pumpWidget(app(p));
      expect(find.text('seus aliados'), findsNothing);
      expect(find.byKey(const Key('aba_jogadores')), findsOneWidget);
      await t.tap(find.byKey(const Key('aba_aliancas')));
      await t.pump();
      expect(
        find.byKey(Key('alianca_${p.membrosAlianca(kJogador).first}')),
        findsOneWidget,
      );
      expect(find.text('Sua aliança'), findsOneWidget);
      final terr = p
          .membrosAlianca(kJogador)
          .fold(0, (a, x) => a + p.contagem[x]);
      expect(find.text('$terr'), findsWidgets);
      await t.tap(find.byKey(const Key('aba_jogadores')));
      await t.pump();
      expect(find.byKey(const Key('jogador_1')), findsOneWidget);
    });

    testWidgets('sem aliança nenhuma, avisa', (t) async {
      t.view.physicalSize = const Size(1600, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final p = nova();
      await t.pumpWidget(app(p));
      await t.tap(find.byKey(const Key('aba_aliancas')));
      await t.pump();
      expect(find.byKey(const Key('sem_aliancas')), findsOneWidget);
    });
  });
}
