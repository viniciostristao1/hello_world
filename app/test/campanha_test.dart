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
import 'sim/robo_campanha.dart';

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

    test('toda missão tem pelo menos 4 jogadores (pedido do dono)', () {
      for (final m in kMissoes) {
        expect(
          m.adversarios + 1,
          inInclusiveRange(4, kMaxAdversarios + 1),
          reason: m.nome,
        );
      }
    });

    test(
      'nas três primeiras, os rivais começam só com a guarda e o jogador com mais aviões',
      () {
        for (var m = 0; m < kMissoes.length; m++) {
          final p = Partida.nova(mundo, configDaMissao(m));
          final meu = p.alvos.first;
          p.iniciar(meu);
          expect(p.estado[meu].tropas, 25 + kMissoes[m].bonus);
          for (final i in p.alvos) {
            if (p.estado[i].dono <= 0) continue;
            expect(p.estado[i].tropas, m < 3 ? 0 : 25, reason: '$m');
            expect(p.guardaEm(i), kGuardaMax, reason: 'a regra é a mesma');
          }
        }
      },
    );

    // da v0.29.0 (guarda do último país) à v0.38.1, a 2ª e a 3ª não se venciam sem aliança: 4 países
    // para 4 jogadores, ninguém conseguia atacar ninguém, e nenhum teste avisou
    test('as três primeiras missões se vencem sem aliança', () {
      for (final (m, minimo) in const [(0, 32), (1, 28), (2, 22)]) {
        var venceu = 0;
        for (var k = 0; k < 40; k++) {
          if (jogarMissao(mundo, m, k).venceu) venceu++;
        }
        expect(
          venceu,
          greaterThanOrEqualTo(minimo),
          reason: '${kMissoes[m].nome}: venceu $venceu de 40',
        );
      }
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
        expect(jogo.config.adversarios, 3);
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
        // a dica do começo, na linha de mensagens, e depois ela sai
        expect(find.textContaining('Ataque logo'), findsOneWidget);
        for (var k = 0; k < 80; k++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.textContaining('Ataque logo'), findsNothing);
        // o progresso fica ao lado do disquete do canto, sem ficar embaixo dele
        expect(
          tester
              .getRect(find.byKey(const Key('missao_progresso')))
              .overlaps(tester.getRect(find.byKey(const Key('salvar_jogo')))),
          isFalse,
        );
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

  group('o mapa da missão mostra só a região', () {
    test(
      'a janela de cada região cobre os países dela e não vira o mundo inteiro',
      () {
        for (var m = 0; m < kMissoes.length; m++) {
          final p = Partida.nova(mundo, configDaMissao(m));
          if (kMissoes[m].paises.isEmpty) {
            expect(p.regiao, isNull, reason: 'a missão do mundo mostra tudo');
            continue;
          }
          expect(p.regiao, p.alvos.toSet());
          final caixa = mundo.caixaDaRegiao(p.regiao!);
          for (final i in p.alvos) {
            expect(
              caixa.contains(mundo.territorios[i].ancora),
              isTrue,
              reason: '${kMissoes[m].nome}: ${mundo.territorios[i].id}',
            );
          }
          // Fiji, Chukotka e Aleutas cruzam a linha de data: sem cortá-las, Europa e Ásia
          // enquadrariam o mapa inteiro
          expect(
            caixa.width,
            lessThan(mundo.largura / 2),
            reason: '${kMissoes[m].nome}: ${caixa.width}',
          );
        }
        final sul = Partida.nova(mundo, configDaMissao(0));
        expect(sul.aparece(idx(mundo, 'USA')), isFalse);
        expect(sul.aparece(bra), isTrue);
        final livre = Partida.nova(mundo, const Config());
        expect(livre.regiao, isNull);
        expect(livre.aparece(idx(mundo, 'USA')), isTrue);
      },
    );

    testWidgets(
      'a missão abre enquadrada na região e sem o botão de continentes',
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
        final tela = Offset.zero & const Size(800, 400);
        for (final id in ['BRA', 'ARG', 'COL', 'PER', 'BOL']) {
          expect(
            tela.contains(s.telaDe(idx(mundo, id))),
            isTrue,
            reason: '$id na tela',
          );
        }
        expect(tela.contains(s.telaDe(idx(mundo, 'USA'))), isFalse);
        expect(find.byKey(const Key('continentes')), findsNothing);
        await tester.pump(const Duration(milliseconds: 300));
      },
    );
  });

  group('missão só dentro da região', () {
    test(
      'o jogador só manda aviões para países da região (pedido do dono)',
      () {
        final p = nova(0); // América do Sul
        p.estado[bra].tropas = 50;
        final chn = idx(mundo, 'CHN'), arg = idx(mundo, 'ARG');
        expect(p.enviar([bra], chn, kJogador), 0, reason: 'a China é de fora');
        expect(p.esquadroes, isEmpty);
        expect(p.estado[bra].inteiras, 50, reason: 'nada saiu');
        expect(p.enviar([bra], arg, kJogador), 1);
        // no jogo livre continua valendo o mundo todo
        final livre = Partida.nova(mundo, const Config(semente: 2))
          ..iaAtiva = false
          ..diplomaciaAtiva = false;
        livre.iniciar(bra);
        expect(livre.enviar([bra], chn, kJogador), 1);
      },
    );

    testWidgets(
      'na tela da missão, país de fora não recebe aviões nem por toque nem por arrasto',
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
        await tester.tapAt(s.telaDe(bra));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byKey(const Key('comecar')));
        await tester.pump(const Duration(milliseconds: 100));
        final p = s.partida
          ..iaAtiva = false
          ..diplomaciaAtiva = false;
        p.estado[bra].tropas = 40;
        final usa = idx(mundo, 'USA');
        // toque: marca o Brasil e toca nos EUA (fora da região)
        await tester.tapAt(s.telaDe(bra));
        await tester.pump(const Duration(milliseconds: 100));
        expect(s.selecao, {bra});
        await tester.tapAt(s.telaDe(usa));
        await tester.pump(const Duration(milliseconds: 100));
        expect(p.esquadroes, isEmpty, reason: 'toque fora da região');
        // arrasto do Brasil até os EUA
        final g = await tester.startGesture(s.telaDe(bra));
        await g.moveBy(const Offset(0, -20));
        await tester.pump(const Duration(milliseconds: 50));
        await g.moveTo(s.telaDe(usa));
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          s.gestoAtual?.alvo,
          isNull,
          reason: 'a seta não aponta para fora',
        );
        await g.up();
        await tester.pump(const Duration(milliseconds: 100));
        expect(p.esquadroes, isEmpty, reason: 'arrasto fora da região');
        await tester.pump(const Duration(milliseconds: 500));
      },
    );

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

  group('aviões que se cruzam', () {
    Partida duelo() {
      final p = Partida.nova(mundo, const Config(adversarios: 1, semente: 3));
      p.iaAtiva = false;
      p.diplomaciaAtiva = false;
      p.iniciar(bra);
      final arg = idx(mundo, 'ARG');
      p.estado[arg]
        ..dono = 1
        ..tropas = 0;
      p.estado[bra].tropas = 0;
      return p;
    }

    test(
      'dois países que mandam tudo um contra o outro não trocam de dono: só o saldo ataca',
      () {
        // sem aviões novos: o que a Argentina produzisse no voo entraria na conta
        final p = duelo()..producaoVivo = 0;
        final arg = idx(mundo, 'ARG');
        p.estado[bra].tropas = 30;
        p.estado[arg].tropas = 20;
        p.enviar([bra], arg, kJogador);
        p.enviar([arg], bra, 1);
        expect(p.esquadroes.length, 2);
        for (var t = 0; t < 40; t++) {
          p.avancar(0.5);
        }
        expect(
          p.esquadroes.where((e) => e.dono == 1),
          isEmpty,
          reason: 'os 20 do menor foram anulados pelos 20 do maior',
        );
        // 10 de saldo chegam em Argentina (que está vazia): conquista, sem perder o Brasil
        expect(p.estado[bra].dono, kJogador);
        expect(p.estado[arg].dono, kJogador);
      },
    );

    test('empate: os dois grupos somem e cada país continua do seu dono', () {
      final p = duelo();
      final arg = idx(mundo, 'ARG');
      p.estado[bra].tropas = 15;
      p.estado[arg].tropas = 15;
      p.enviar([bra], arg, kJogador);
      p.enviar([arg], bra, 1);
      for (var t = 0; t < 40; t++) {
        p.avancar(0.5);
      }
      expect(p.esquadroes, isEmpty);
      expect(p.estado[bra].dono, kJogador);
      expect(p.estado[arg].dono, 1);
    });

    test('aliados se cruzam sem se anular', () {
      final p = duelo();
      final arg = idx(mundo, 'ARG');
      p.aliancas.add({kJogador, 1});
      p.estado[bra].tropas = 15;
      p.estado[arg].tropas = 15;
      p.enviar([bra], arg, kJogador);
      p.enviar([arg], bra, 1);
      final d = p.esquadroes.first.duracao;
      p.avancar(d * 0.6);
      expect(p.esquadroes.length, 2);
      expect(p.esquadroes.map((e) => e.quantidade), everyElement(15));
    });
  });

  group('avisos de aliança', () {
    testWidgets(
      'um de cada vez: 3 s (entre IAs) ou 5 s (com o jogador), que passa na frente',
      (tester) async {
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
        await tester.tapAt(s.telaDe(bra));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byKey(const Key('comecar')));
        s.partida.iaAtiva = false;
        s.partida.diplomaciaAtiva = false;
        await tester.pump(const Duration(milliseconds: 100));
        final t = s.partida.tempo;
        s.partida.avisos
          ..add(Aviso(TipoAviso.alianca, 1, 2, t))
          ..add(Aviso(TipoAviso.alianca, 2, 3, t))
          ..add(Aviso(TipoAviso.alianca, 1, 3, t));
        Future<void> passa(double segundos) async {
          for (var k = 0; k < segundos * 10; k++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }

        final alianca = find.textContaining('aliança formada');
        final guerra = find.textContaining('guerra contra');
        await passa(0.2);
        expect(alianca, findsOneWidget, reason: 'uma linha só');
        s.partida.avisos.add(Aviso(TipoAviso.guerra, kJogador, 1, t + 3));
        await passa(1.8);
        expect(guerra, findsOneWidget, reason: 'é com você: não espera');
        await passa(4);
        expect(guerra, findsOneWidget);
        await passa(1.5);
        expect(guerra, findsNothing);
        expect(alianca, findsOneWidget, reason: 'a próxima da fila');
        await passa(6);
        expect(alianca, findsNothing);
      },
    );
  });

  group('partida mais longa (v0.18.3)', () {
    test(
      'o último país de uma facção tem a guarda de 50 (v0.29.0; era a capital ×3); com 2 países, não',
      () {
        final p = Partida.nova(mundo, const Config(adversarios: 3, semente: 5))
          ..iaAtiva = false
          ..diplomaciaAtiva = false
          ..iniciar(bra);
        expect(p.contagem[kJogador], 1);
        expect(p.guardaEm(bra), kGuardaMax);
        expect(kGuardaMax, 50, reason: 'pedido do dono: 50 aviões de defesa');
        expect(p.defesaDe(bra), 1.0, reason: 'sem multiplicar: a guarda soma');
        expect(p.forcaDefesa(bra), p.estado[bra].tropas + 50);
        final outro = mundo.jogaveis.firstWhere(
          (i) => p.estado[i].dono == kNeutro,
        );
        p.estado[outro].dono = kJogador;
        p.avancar(0.1);
        expect(p.guardaEm(bra), 0);
        expect(p.guardaEm(outro), 0);
        // neutro nunca tem guarda
        final n = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == kNeutro);
        expect(p.guardaEm(n), 0);
      },
    );

    test(
      'a guarda cai primeiro e se refaz 1 por segundo; os aviões do dono ficam para jogar',
      () {
        final p = Partida.nova(mundo, const Config(adversarios: 3, semente: 5))
          ..iaAtiva = false
          ..diplomaciaAtiva = false
          ..iniciar(bra);
        p.estado[bra].tropas = 10;
        final ia = p.estado[bra].dono == 1 ? 2 : 1;
        final origem = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == ia);
        p.estado[origem].tropas = 15; // 15 > 10, mas a guarda soma 50
        p.enviar([origem], bra, ia);
        final voo = p.esquadroes.first.fim;
        p.avancar(voo + 0.01);
        expect(p.estado[bra].dono, kJogador);
        // a guarda levou os 15 (e se refez durante o voo, até o máximo)
        expect(p.guarda[kJogador], closeTo(kGuardaMax - 15 + 0.01, 0.05));
        expect(p.estado[bra].tropas, closeTo(10 + voo + 0.01, 0.05));
        p.avancar(5);
        expect(p.guarda[kJogador], closeTo(kGuardaMax - 15 + 5.01, 0.05));
        p.avancar(20);
        expect(p.guarda[kJogador], kGuardaMax, reason: 'para no máximo');
      },
    );

    test('um ataque maior que tropa + guarda derruba o último território', () {
      final p = Partida.nova(mundo, const Config(adversarios: 3, semente: 5))
        ..iaAtiva = false
        ..diplomaciaAtiva = false
        ..iniciar(bra);
      final ia = p.estado[bra].dono == 1 ? 2 : 1;
      final origem = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == ia);
      p.producaoVivo = 0; // ninguém produz no voo
      p.estado[origem].tropas = 99;
      p.estado[bra].tropas = 30; // 30 + 50 de guarda = 80 < 99
      p.enviar([origem], bra, ia);
      p.avancar(p.esquadroes.first.fim + 0.01);
      expect(p.estado[bra].dono, ia);
      expect(p.estado[bra].tropas, closeTo(99 - 80, 0.1));
    });

    test(
      'as IAs só atacam depois da graça do nível: fácil 20 s, normal 15, difícil 8 (v0.29.0)',
      () {
        expect(
          [for (final d in Dificuldade.values) d.graca],
          [20, 15, 8],
          reason: 'pedido do dono, 18/12/2026',
        );
        for (final d in Dificuldade.values) {
          final p =
              Partida.nova(
                  mundo,
                  Config(adversarios: 3, semente: 5, dificuldade: d),
                )
                ..diplomaciaAtiva = false
                ..iniciar(bra);
          // IAs fortes e neutros baratos: passada a graça, elas atacam (os neutros primeiro, v0.29.0)
          for (final i in mundo.jogaveis) {
            final dono = p.estado[i].dono;
            if (dono == kNeutro) p.estado[i].tropas = 20;
            if (dono != kNeutro && dono != kJogador) p.estado[i].tropas = 60;
          }
          for (var k = 0; k < d.graca - 1; k++) {
            p.avancar(1);
          }
          expect(p.esquadroes, isEmpty, reason: '${d.name}: ainda na graça');
          for (var k = 0; k < 40; k++) {
            p.avancar(1);
          }
          expect(p.esquadroes, isNotEmpty, reason: d.name);
        }
      },
    );
  });

  testWidgets('menu: Campanha, Desafio do dia e Recordes têm o mesmo tamanho', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2000);
    tester.view.devicePixelRatio = 2.75; // ~392 dp de largura, celular comum
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: MenuScreen()));
    final a = tester.getSize(find.byKey(const Key('campanha')));
    final b = tester.getSize(find.byKey(const Key('desafio_dia')));
    final c = tester.getSize(find.byKey(const Key('recordes')));
    expect(a, b);
    expect(b, c);
    expect(tester.takeException(), isNull);
  });
}
