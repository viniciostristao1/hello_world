import 'dart:convert';

import 'package:conquista_mundo/features/jogo/jogo_screen.dart';
import 'package:conquista_mundo/features/menu/menu_screen.dart';
import 'package:conquista_mundo/game/campanha.dart';
import 'package:conquista_mundo/game/partida.dart';
import 'package:conquista_mundo/services/progresso_campanha.dart';
import 'package:conquista_mundo/services/som.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ajuda.dart';

void main() {
  final mundo = carregarMundoDeTeste();
  final bra = idx(mundo, 'BRA');

  Partida nova(int missao) {
    final p = Partida.nova(mundo, configDaMissao(missao));
    p.iaAtiva = false;
    p.diplomaciaAtiva = false;
    p.iniciar(bra);
    return p;
  }

  group('missões', () {
    test('todo país das missões existe e é jogável; o mundo todo tem 37', () {
      for (final m in kMissoes) {
        for (final id in m.paises) {
          final i = mundo.indiceDe(id);
          expect(i, isNotNull, reason: id);
          expect(mundo.territorios[i!].jogavel, isTrue, reason: id);
        }
      }
      expect(nova(0).alvos.length, 5);
      expect(nova(6).alvos.length, mundo.jogaveis.length);
      expect(kMissoes.length, 7);
    });

    test('vence quando o jogador tem sozinho todos os alvos', () {
      final p = nova(0);
      for (final i in p.alvos) {
        p.estado[i].dono = kJogador;
      }
      p.avancar(0.1);
      expect(p.resultado, Resultado.vitoria);
      expect(p.missaoCompleta, isTrue);
    });

    test('um alvo na mão de aliado não basta: a missão pede guerra a ele', () {
      final p = nova(0);
      final arg = idx(mundo, 'ARG');
      for (final i in p.alvos) {
        p.estado[i].dono = kJogador;
      }
      p.estado[arg].dono = 1;
      p.aliancas.add({kJogador, 1});
      p.avancar(0.1);
      expect(p.resultado, Resultado.andamento);
      expect(p.missaoPedeGuerra, isTrue);
      // a IA 2 ficou com ele: não é aliada, então ainda não é só a guerra que falta
      p.aliancas.clear();
      p.avancar(0.1);
      expect(p.missaoPedeGuerra, isFalse);
    });

    test(
      'a vitória por "nenhum inimigo vivo" do jogo livre não vale na missão',
      () {
        final p = nova(0);
        for (final i in mundo.jogaveis) {
          p.estado[i].dono = i == bra ? kJogador : 1;
        }
        p.aliancas.add({for (var f = 0; f < p.faccoes; f++) f});
        p.avancar(0.1);
        expect(p.resultado, Resultado.andamento);
      },
    );

    test('estourar o tempo é derrota, mesmo sendo o maior do mundo', () {
      final p = nova(0);
      p.estado[bra].tropas = 50;
      p.avancar(kMissoes[0].limite + 1);
      expect(p.resultado, Resultado.derrota);
      expect(p.tempoEsgotado, isTrue);
    });

    test('estrelas: 3 até 1/3 do tempo, 2 até 2/3, 1 depois', () {
      final m = kMissoes[0];
      expect(estrelasDaVitoria(m, 100), 3);
      expect(estrelasDaVitoria(m, 200), 2);
      expect(estrelasDaVitoria(m, 300), 1);
    });

    test('a missão vai e volta no jogo salvo', () {
      final p = nova(3);
      final j = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
      final q = Partida.deJson(mundo, j)!;
      expect(q.config.missao, 3);
      expect(q.missao!.nome, 'África');
      expect(q.alvos.length, 13);
    });
  });

  group('progresso', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('guarda a melhor nota e abre a missão seguinte ao vencer', () async {
      var e = await ProgressoCampanha.carregar();
      expect(e, everyElement(0));
      expect(ProgressoCampanha.aberta(e, 0), isTrue);
      expect(ProgressoCampanha.aberta(e, 1), isFalse);
      await ProgressoCampanha.registrar(0, 2);
      await ProgressoCampanha.registrar(0, 1);
      e = await ProgressoCampanha.carregar();
      expect(e[0], 2, reason: 'nota menor não substitui');
      expect(ProgressoCampanha.aberta(e, 1), isTrue);
      expect(ProgressoCampanha.aberta(e, 2), isFalse);
    });
  });

  group('telas', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets(
      'o menu mostra a campanha com a 1ª aberta e as outras trancadas',
      (tester) async {
        tester.view.physicalSize = const Size(1600, 720);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(const MaterialApp(home: MenuScreen()));
        for (
          var i = 0;
          i < 20 && find.text('NOVO JOGO').evaluate().isEmpty;
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 250)),
          );
          await tester.pump();
        }
        await tester.tap(find.byKey(const Key('campanha')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byKey(const Key('missao_0')), findsOneWidget);
        expect(
          tester.widget<ListTile>(find.byKey(const Key('missao_0'))).enabled,
          isTrue,
        );
        expect(
          tester.widget<ListTile>(find.byKey(const Key('missao_1'))).enabled,
          isFalse,
        );
        await tester.tap(find.byKey(const Key('missao_0')));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 600));
        final jogo = tester.widget<JogoScreen>(find.byType(JogoScreen));
        expect(jogo.config.missao, 0);
        expect(jogo.config.adversarios, 2);
      },
    );

    testWidgets(
      'na missão só vale começar num país dela; o botão Jogadores pulsa quando só falta a guerra',
      (tester) async {
        tester.view.physicalSize = const Size(1600, 800);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            home: JogoScreen(mundo: mundo, config: configDaMissao(0)),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        final s = tester.state<JogoScreenState>(find.byType(JogoScreen));
        await tester.tapAt(s.telaDe(idx(mundo, 'CHN')));
        await tester.pump(const Duration(milliseconds: 100));
        expect(s.candidatoInicio, isNull, reason: 'a China não é da missão');
        await tester.tapAt(s.telaDe(bra));
        await tester.pump(const Duration(milliseconds: 100));
        expect(s.candidatoInicio, bra);
        await tester.tap(find.byKey(const Key('comecar')));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byKey(const Key('missao_progresso')), findsOneWidget);
        expect(find.textContaining('Só falta tirar dos aliados'), findsNothing);
        // todos os alvos ficam com o jogador e um aliado, menos a Argentina
        final p = s.partida;
        p.iaAtiva = false;
        p.diplomaciaAtiva = false;
        for (final i in p.alvos) {
          p.estado[i].dono = kJogador;
        }
        p.estado[idx(mundo, 'ARG')].dono = 1;
        p.aliancas.add({kJogador, 1});
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          find.textContaining('Só falta tirar dos aliados'),
          findsOneWidget,
        );
        expect(p.missaoPedeGuerra, isTrue);
        // a guerra ao aliado e a conquista do último país terminam a missão com estrelas
        p.estado[idx(mundo, 'ARG')].dono = kJogador;
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump(const Duration(milliseconds: 200));
        expect(p.resultado, Resultado.vitoria);
        expect(find.byKey(const Key('estrelas_missao')), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 500));
      },
    );
  });

  group('missão só dentro da região', () {
    test('as IAs nascem dentro da região e nunca saem dela', () {
      for (var m = 0; m < kMissoes.length; m++) {
        final p = Partida.nova(mundo, configDaMissao(m));
        final alvos = p.alvos.toSet();
        p.iniciar(p.alvos.first);
        for (var f = 1; f < p.faccoes; f++) {
          expect(
            [
              for (final i in alvos)
                if (p.estado[i].dono == f) i,
            ],
            isNotEmpty,
            reason: 'missão $m: a IA $f nasce na região',
          );
        }
        for (var t = 0; t < 600; t++) {
          p.avancar(0.5);
        }
        for (final i in mundo.jogaveis) {
          if (alvos.contains(i)) continue;
          expect(
            p.estado[i].dono,
            kNeutro,
            reason: 'missão $m: ${mundo.territorios[i].id} fora da região',
          );
        }
      }
    });
  });

  group('sons e vibração', () {
    setUp(() {
      Som.ligado = true;
      Som.historico.clear();
      SharedPreferences.setMockInitialValues({});
    });

    test('as ondas são WAV válidos e diferentes', () {
      for (final e in Efeito.values) {
        final w = Som.onda(e);
        expect(String.fromCharCodes(w.sublist(0, 4)), 'RIFF');
        expect(String.fromCharCodes(w.sublist(8, 12)), 'WAVE');
        expect(w.length, greaterThan(2000));
      }
      expect(Som.onda(Efeito.vitoria), isNot(Som.onda(Efeito.derrota)));
    });

    test('desligado não toca nada', () async {
      await Som.definir(false);
      Som.historico.clear();
      Som.tocar(Efeito.alerta);
      expect(Som.historico, isEmpty);
      await Som.definir(true);
      Som.tocar(Efeito.alerta);
      expect(Som.historico, contains(Efeito.alerta));
    });

    testWidgets('o jogo pede som ao conquistar, ao perder e ao fim', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1600, 800);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: JogoScreen(mundo: mundo, config: const Config(semente: 3)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final s = tester.state<JogoScreenState>(find.byType(JogoScreen));
      s.partida.iniciar(bra);
      s.partida.iaAtiva = false;
      s.partida.diplomaciaAtiva = false;
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      Som.historico.clear();
      s.partida.estado[idx(mundo, 'ARG')].dono = kJogador;
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(Som.historico, contains(Efeito.conquista));
      s.partida.estado[idx(mundo, 'ARG')].dono = 1;
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(Som.historico, contains(Efeito.perda));
      for (final i in mundo.jogaveis) {
        s.partida.estado[i].dono = 1;
      }
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(Som.historico, contains(Efeito.derrota));
      await tester.pump(const Duration(milliseconds: 500));
    });

    testWidgets('começar e retomar a partida não tocam o som de conquista', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1600, 800);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: JogoScreen(mundo: mundo, config: const Config(semente: 3)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final s = tester.state<JogoScreenState>(find.byType(JogoScreen));
      Som.historico.clear();
      await tester.tapAt(s.telaDe(bra));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const Key('comecar')));
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(s.partida.iniciada, isTrue);
      expect(
        Som.historico,
        isNot(contains(Efeito.conquista)),
        reason: 'o país inicial não é uma conquista',
      );

      // retomar: o jogo abre pausado e, ao continuar, os países que já eram seus não tocam nada
      final salvo = Partida.deJson(mundo, s.partida.toJson())!;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          home: JogoScreen(mundo: mundo, config: salvo.config, retomada: salvo),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      Som.historico.clear();
      await tester.tap(find.byKey(const Key('pausar')));
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        Som.historico,
        isNot(contains(Efeito.conquista)),
        reason: 'retomar não é conquistar',
      );
      await tester.pump(const Duration(milliseconds: 500));
    });
  });
}
