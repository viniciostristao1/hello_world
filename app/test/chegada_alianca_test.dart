import 'dart:convert';

import 'package:conquista_mundo/features/jogo/desenho.dart';
import 'package:conquista_mundo/features/jogo/estilo_jogo.dart';
import 'package:conquista_mundo/features/jogo/jogadores_panel.dart';
import 'package:conquista_mundo/features/jogo/mapa_painter.dart';
import 'package:conquista_mundo/game/partida.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ajuda.dart';

/// Aviões que pousam um a um (v0.33.0) e aba Alianças do painel (v0.30.0).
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

  group('chegada avião por avião (v0.33.0)', () {
    /// [n] aviões do Brasil contra a Argentina com [defesa].
    (Partida, Esquadrao) ataque(int n, double defesa) {
      final p = nova();
      p.estado[arg].tropas = defesa;
      p.estado[bra].tropas = n.toDouble();
      p.enviar([bra], arg, kJogador);
      return (p, p.esquadroes.single);
    }

    test('cada avião que pousa tira exatamente 1, um de cada vez', () {
      for (final n in [5, 40, 99]) {
        final (p, s) = ataque(n, 120);
        var antes = 120.0, quedas = 0;
        while (p.esquadroes.isNotEmpty) {
          p.avancar(1 / 60);
          final caiu = antes - p.estado[arg].tropas;
          expect(caiu, anyOf(0, 1), reason: '$n aviões');
          if (caiu == 1) quedas++;
          antes = p.estado[arg].tropas;
          // o número acompanha os aviões que faltam, sem sobra para o fim
          expect(antes, 120 - n + s.quantidade);
        }
        expect(quedas, n);
        expect(p.estado[arg].tropas, 120 - n);
      }
    });

    test('nada cai antes de o primeiro avião chegar; a queda é uniforme', () {
      final (p, s) = ataque(40, 60);
      p.avancar(s.duracao - 0.01);
      expect(p.estado[arg].tropas, 60);
      p.avancar(0.02);
      expect(p.estado[arg].tropas, 59);
      p.avancar((s.fim - s.duracao) / 2);
      expect(p.estado[arg].tropas, closeTo(40, 1), reason: 'metade na metade');
    });

    test(
      'a fila pousa em até 16 s com 96 aviões; maior que isso, 6 por segundo',
      () {
        for (final n in [1, 18, 66, 99, 150]) {
          final (_, s) = ataque(n, 60);
          expect(
            s.fim - s.duracao,
            lessThanOrEqualTo((n > 96 ? n * kPassoAviaoMin : kFilaMax) + 1e-9),
          );
          expect(s.passo, inInclusiveRange(kPassoAviaoMin, kPassoAviao));
        }
      },
    );

    test('conquista no avião que passa da defesa; os seguintes somam', () {
      final (p, s) = ataque(30, 5);
      p.producaoVivo = 0;
      while (p.estado[arg].dono != kJogador) {
        p.avancar(1 / 60);
      }
      expect(s.fora, 6);
      expect(p.estado[arg].tropas, 1);
      while (p.esquadroes.isNotEmpty) {
        p.avancar(1 / 60);
      }
      expect(p.estado[arg].tropas, 25);
    });

    test('passo grande de tempo dá o mesmo resultado', () {
      final (p, s) = ataque(30, 5);
      p.producaoVivo = 0;
      p.avancar(s.fim + 0.01);
      expect(p.esquadroes, isEmpty);
      expect(p.estado[arg].dono, kJogador);
      expect(p.estado[arg].tropas, 25);
    });

    test(
      'grupos que se cruzam se anulam avião por avião, e só o saldo pousa',
      () {
        final p = nova();
        p.producaoVivo = 0;
        p.estado[bra].tropas = 40;
        p.estado[arg]
          ..dono = 1
          ..tropas = 25;
        p.enviar([bra], arg, kJogador);
        p.enviar([arg], bra, 1);
        final a = p.esquadroes.first, b = p.esquadroes.last;
        var maior = 0;
        while (p.esquadroes.contains(b)) {
          final antes = b.quantidade;
          p.avancar(1 / 60);
          maior = maior > antes - b.quantidade ? maior : antes - b.quantidade;
          expect(40 - a.quantidade, 25 - b.quantidade);
        }
        expect(maior, 1, reason: 'um par por vez');
        expect(p.estado[bra].tropas, 0, reason: 'nenhum dos 25 pousou');
        while (p.esquadroes.isNotEmpty) {
          p.avancar(1 / 60);
        }
        expect(p.estado[arg].dono, kJogador);
        expect(p.estado[arg].tropas, 15);
      },
    );

    test('jogo salvo no meio do pouso continua do mesmo avião', () {
      final (p, s) = ataque(40, 60);
      p.avancar(s.duracao + 1);
      final q = Partida.deJson(
        mundo,
        jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>,
      )!;
      final t = q.esquadroes.single;
      expect((t.total, t.fora, t.passo), (s.total, s.fora, s.passo));
      expect(t.fora, greaterThan(0));
      q.iaAtiva = q.diplomaciaAtiva = false;
      q.avancar(20);
      expect(q.estado[arg].tropas, 20);
    });

    test('jogo salvo da v0.32.0 (sem o total) abre', () {
      final (p, s) = ataque(40, 60);
      p.avancar(1);
      final j = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
      (j['esq'] as List)[0] = ((j['esq'] as List)[0] as List).sublist(0, 6);
      final t = Partida.deJson(mundo, j)!.esquadroes.single;
      expect((t.total, t.fora, t.decorrido), (40, 0, s.decorrido));
    });

    test(
      'o número na tela acompanha os pousos, sem atraso acumulado',
      () async {
        final (p, s) = ataque(60, 120);
        final ef = Efeitos()..numero(p, arg);
        p.avancar(s.duracao - 0.01);
        while (p.esquadroes.isNotEmpty) {
          await Future<void>.delayed(const Duration(milliseconds: 16));
          p.avancar(0.016);
          ef.passo(p);
          expect(
            ef.numero(p, arg) - p.estado[arg].tropas,
            inInclusiveRange(0, 2),
          );
        }
      },
    );

    test(
      'as fileiras abrem do centro para os lados, no máximo 3 lado a lado',
      () {
        expect(
          [for (var k = 0; k < 7; k++) colunaDoAviao(k)],
          [0, -1, 1, 0, -1, 1, 0],
          reason: 'simétrica: a fila voa em cima da linha entre os dois países',
        );
      },
    );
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

    testWidgets('trocar de aba não muda a altura da janela, com ou sem aliança '
        '(pedido do dono, 01/01/2027)', (t) async {
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (final tela in const [
        Size(834, 375),
        Size(640, 360),
        Size(1600, 900),
      ]) {
        for (final rivais in const [3, kMaxAdversarios]) {
          for (final aliado in const [false, true]) {
            t.view.physicalSize = tela;
            final p = Partida.nova(
              mundo,
              Config(adversarios: rivais, semente: 3),
            )..iniciar(bra);
            if (aliado) {
              p.exigeAvioesForcado = 0;
              expect(p.propor(kJogador, 1), RespostaAlianca.aceitou);
            }
            await t.pumpWidget(const SizedBox());
            await t.pumpWidget(app(p));
            final janela = find.descendant(
              of: find.byType(JanelaJogo),
              matching: find.byType(ConstrainedBox),
            );
            final placar = t.getRect(janela.first);
            await t.tap(find.byKey(const Key('aba_aliancas')));
            await t.pump();
            final caso = '$tela, $rivais rivais, aliado: $aliado';
            expect(t.getRect(janela.first), placar, reason: caso);
            expect(
              find.byKey(const Key('sem_aliancas')),
              aliado ? findsNothing : findsOneWidget,
              reason: caso,
            );
            expect(t.takeException(), isNull, reason: caso);
          }
        }
      }
    });
  });
}
