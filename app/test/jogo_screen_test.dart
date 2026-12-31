import 'package:conquista_mundo/features/jogo/jogo_screen.dart';
import 'package:conquista_mundo/features/jogo/mapa_painter.dart';
import 'package:conquista_mundo/features/jogo/estilo_jogo.dart';
import 'package:conquista_mundo/features/jogo/relogio_sessao.dart';
import 'package:conquista_mundo/models/continente.dart';
import 'package:conquista_mundo/theme/cores.dart';
import 'package:conquista_mundo/game/partida.dart';
import 'package:conquista_mundo/services/jogos_salvos.dart';
import 'package:flutter/material.dart';
import 'package:conquista_mundo/services/jogo_salvo.dart';
import 'package:conquista_mundo/services/recordes.dart';
import 'package:conquista_mundo/services/som.dart';
import 'package:conquista_mundo/services/tempo_sessao.dart';
import 'package:conquista_mundo/services/velocidade_salva.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ajuda.dart';

void main() {
  final mundo = carregarMundoDeTeste();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final bra = idx(mundo, 'BRA'), arg = idx(mundo, 'ARG');

  /// Começa a partida como o jogador faz: toca no país e confirma em Começar.
  Future<void> comecarEm(
    WidgetTester tester,
    JogoScreenState s,
    int territorio,
  ) async {
    await tester.tapAt(s.telaDe(territorio));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const Key('comecar')));
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<JogoScreenState> abrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 800);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: JogoScreen(mundo: mundo, config: const Config(semente: 3)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    return tester.state<JogoScreenState>(find.byType(JogoScreen));
  }

  testWidgets('tocar num país antes de começar escolhe o ponto de partida', (
    tester,
  ) async {
    final s = await abrir(tester);
    expect(s.partida.iniciada, isFalse);
    await tester.tapAt(s.telaDe(bra));
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      s.partida.iniciada,
      isFalse,
      reason: 'o toque só marca o país: falta confirmar',
    );
    expect(s.candidatoInicio, bra);
    expect(find.byKey(const Key('confirma_inicio')), findsOneWidget);
    await tester.tap(find.byKey(const Key('comecar')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(s.partida.iniciada, isTrue);
    expect(s.partida.estado[bra].dono, kJogador);
  });

  testWidgets('arrastar de um país seu até outro manda os aviões', (
    tester,
  ) async {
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
    expect(
      s.partida.estado[bra].inteiras,
      greaterThanOrEqualTo(kTropasIniciais),
    );
  });

  testWidgets('arrastar a partir do vazio move o mapa, sem mandar tropa', (
    tester,
  ) async {
    final s = await abrir(tester);
    s.partida.iniciar(bra);
    await tester.pump(const Duration(milliseconds: 100));
    final antes = s.camera.desloc;
    final g = await tester.startGesture(
      const Offset(30, 250),
    ); // oceano, longe dos botões do topo
    await g.moveTo(const Offset(90, 290));
    await g.moveTo(const Offset(130, 310));
    await g.up();
    await tester.pump(const Duration(milliseconds: 50));
    expect(s.camera.desloc, isNot(antes));
    expect(s.partida.esquadroes, isEmpty);
  });

  testWidgets(
    'depois de escolher o país o mapa continua ocupando a tela inteira e dá para arrastar',
    (tester) async {
      final s = await abrir(tester);
      final mapa = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is MapaPainter,
      );
      expect(tester.getSize(mapa), const Size(800, 400));
      await comecarEm(
        tester,
        s,
        bra,
      ); // o caminho real: o aviso "toque no país" some e o layout muda
      expect(
        tester.getSize(mapa),
        const Size(800, 400),
        reason: 'o mapa encolheu para a faixa do topo',
      );
      final de = s.telaDe(bra), para = s.telaDe(arg);
      final g = await tester.startGesture(de);
      await g.moveTo(Offset.lerp(de, para, 0.5)!);
      await g.moveTo(para);
      await g.up();
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.partida.esquadroes.length, 1);
    },
  );

  testWidgets(
    'o painel Ritmo (um botão só no topo) oferece 0,25× 0,5× 1× 1,5× 2× 3× e a escolha muda o ritmo da produção',
    (tester) async {
      final s = await abrir(tester);
      await comecarEm(tester, s, bra);
      expect(s.velocidade, 1);

      Future<double> ganhoEm1s() async {
        final antes = s.partida.estado[bra].tropas;
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        return s.partida.estado[bra].tropas - antes;
      }

      Future<void> abrirRitmo() async {
        await tester.tap(find.byKey(const Key('ritmo')));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
      }

      Future<void> fecharRitmo() async {
        await tester.tap(find.byIcon(Icons.close).last);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
      }

      final normal = await ganhoEm1s();
      await abrirRitmo();
      expect(find.byKey(const Key('painel_ritmo')), findsOneWidget);
      for (final r in ['0,25×', '0,5×', '1×', '1,5×', '2×', '3×']) {
        expect(find.byKey(Key('velocidade_$r')), findsOneWidget, reason: r);
      }
      for (final r in ['0,25×', '0,5×', '1×', '1,5×', '2,5×']) {
        expect(find.byKey(Key('producao_$r')), findsOneWidget, reason: r);
      }
      await tester.tap(find.byKey(const Key('velocidade_3×')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(s.velocidade, 3);
      expect(
        find.byKey(const Key('painel_ritmo')),
        findsOneWidget,
        reason: 'escolher não fecha: dá para mudar as duas',
      );
      await fecharRitmo();
      expect(find.byKey(const Key('painel_ritmo')), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const Key('rotulo_velocidade'))).data,
        '3×',
      );
      final sp = await SharedPreferences.getInstance();
      expect(
        sp.getDouble(VelocidadeSalva.chave),
        3,
        reason: 'o próximo jogo começa nela',
      );
      expect(await ganhoEm1s(), closeTo(normal * 3, 0.3));

      await abrirRitmo();
      await tester.tap(find.byKey(const Key('velocidade_0,25×')));
      await tester.pump(const Duration(milliseconds: 300));
      await fecharRitmo();
      expect(s.velocidade, 0.25);
      expect(await ganhoEm1s(), closeTo(normal * 0.25, 0.1));
    },
  );

  testWidgets('a barra do topo fica no topo, sem cobrir o meio do mapa', (
    tester,
  ) async {
    final s = await abrir(tester);
    await comecarEm(tester, s, bra);
    expect(tester.getTopLeft(find.byKey(const Key('ritmo'))).dy, lessThan(80));
  });

  Future<JogoScreenState> comPartida(WidgetTester tester) async {
    final s = await abrir(tester);
    await comecarEm(tester, s, bra);
    return s;
  }

  Future<void> bomba(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> abrirPainel(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('jogadores')));
    await bomba(tester);
  }

  testWidgets(
    'o botão Jogadores só vale depois de começar; abrir o painel pausa o jogo e ele continua pausado ao fechar',
    (tester) async {
      final s = await abrir(tester);
      expect(
        tester.widget<IconButton>(find.byKey(const Key('jogadores'))).onPressed,
        isNull,
      );
      await comecarEm(tester, s, bra);
      expect(s.pausado, isFalse);
      await abrirPainel(tester);
      expect(s.pausado, isTrue, reason: 'abrir o painel pausa');
      for (var f = 1; f <= 3; f++) {
        expect(find.byKey(Key('jogador_$f')), findsOneWidget);
      }
      expect(find.byKey(const Key('jogador_4')), findsNothing);
      final t0 = s.partida.tempo;
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        s.partida.tempo,
        t0,
        reason: 'o jogo fica parado com o painel aberto',
      );
      await tester.tap(find.byIcon(Icons.close));
      await bomba(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        s.pausado,
        isTrue,
        reason: 'fechar o painel não volta o relógio sozinho',
      );
      expect(s.partida.tempo, t0);
      expect(find.textContaining('Jogo pausado'), findsOneWidget);
      await tester.tap(find.byKey(const Key('pausar')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(s.partida.tempo, greaterThan(t0));
    },
  );

  testWidgets(
    'placar: cada rival sozinho é "Neutro" e tem os botões Aliar-se e Guerra na própria linha; você aparece na lista',
    (tester) async {
      final s = await comPartida(tester);
      await abrirPainel(tester);
      expect(find.byKey(const Key('jogador_0')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('estado_0'))).data,
        'Você',
      );
      expect(find.byKey(const Key('aliar_0')), findsNothing);
      for (var f = 1; f <= 3; f++) {
        expect(find.byKey(Key('estado_$f')), findsOneWidget);
        expect(
          tester.widget<Text>(find.byKey(Key('estado_$f'))).data,
          'Neutro',
        );
        expect(find.byKey(Key('aliar_$f')), findsOneWidget);
        expect(find.byKey(Key('guerra_$f')), findsOneWidget);
      }
      expect(
        find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('reforcos'),
        ),
        findsNothing,
        reason: 'sem aliados, sem pedir reforços',
      );
      await tester.tap(find.byKey(const Key('guerra_1')));
      await bomba(tester);
      expect(s.partida.emGuerra(kJogador, 1), isTrue);
      expect(find.textContaining('Guerra declarada a Azuis'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('estado_1'))).data,
        'Em guerra',
      );
      // já em guerra: o botão Guerra fica no lugar, apagado, e tocado explica (botões fixos)
      expect(find.byKey(const Key('guerra_1')), findsOneWidget);
      expect(
        tester
            .widget<Opacity>(
              find
                  .ancestor(
                    of: find.byKey(const Key('guerra_1')),
                    matching: find.byType(Opacity),
                  )
                  .first,
            )
            .opacity,
        lessThan(1),
      );
      await tester.tap(find.byKey(const Key('guerra_1')));
      await bomba(tester);
      expect(
        find.textContaining('Você já está em guerra com Azuis'),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('aliar_1')),
        findsOneWidget,
        reason: 'dá para propor aliança a quem está em guerra',
      );
    },
  );

  testWidgets(
    'placar: as linhas vão do maior para o menor em territórios, você incluído',
    (tester) async {
      final s = await comPartida(tester);
      final p = s.partida;
      var dados = 0;
      for (final i in p.mundo.jogaveis) {
        if (p.estado[i].dono == kNeutro && dados < 3) {
          p.estado[i].dono = 2;
          dados++;
        }
      }
      p.avancar(0.05);
      expect(p.contagem[2], greaterThan(p.contagem[kJogador]));
      await abrirPainel(tester);
      final y2 = tester.getTopLeft(find.byKey(const Key('jogador_2'))).dy;
      final y0 = tester.getTopLeft(find.byKey(const Key('jogador_0'))).dy;
      expect(y2, lessThan(y0), reason: 'quem tem mais países fica em cima');
    },
  );

  testWidgets(
    'Aliar-se: aceita quando você tem mais aviões e recusa quando tem menos',
    (tester) async {
      final s = await comPartida(tester);
      s.partida.estado[bra].tropas = 90;
      await abrirPainel(tester);
      await tester.tap(find.byKey(const Key('aliar_1')));
      await bomba(tester);
      expect(s.partida.aliados(kJogador, 1), isTrue);
      expect(find.textContaining('Aliança fechada com Azuis'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('estado_1'))).data,
        'Aliado',
      );
      expect(find.byKey(const Key('reforcos_1')), findsOneWidget);

      s.partida.estado[bra].tropas = 1;
      s.partida.exigeAvioesForcado =
          1; // sem o sorteio do nível: a IA exige mais aviões
      for (final i in s.partida.mundo.jogaveis) {
        if (s.partida.estado[i].dono == 2) s.partida.estado[i].tropas = 90;
      }
      await tester.tap(find.byKey(const Key('aliar_2')));
      await bomba(tester);
      expect(s.partida.aliados(kJogador, 2), isFalse);
      expect(find.textContaining('pedido recusado'), findsOneWidget);
    },
  );

  testWidgets(
    'aliado eliminado sai da aliança e vai para o rodapé; a vaga fica livre',
    (tester) async {
      final s = await comPartida(tester);
      s.partida.estado[bra].tropas = 99;
      s.partida.exigeAvioesForcado = 0;
      expect(s.partida.propor(kJogador, 1), RespostaAlianca.aceitou);
      expect(s.partida.propor(kJogador, 2), RespostaAlianca.aceitou);
      expect(s.partida.cabeAlianca(kJogador, 3), isFalse, reason: 'cheia');
      for (final i in s.partida.mundo.jogaveis) {
        if (s.partida.estado[i].dono == 2) s.partida.estado[i].dono = 1;
      }
      s.partida.esquadroes.clear();
      s.partida.avancar(0.05);
      expect(s.partida.viva(2), isFalse);
      expect(s.partida.membrosAlianca(kJogador), {kJogador, 1});
      expect(s.partida.cabeAlianca(kJogador, 3), isTrue, reason: 'vaga livre');
      await abrirPainel(tester);
      // v0.21.2: o eliminado aparece apagado no rodapé "Eliminados", sem botões
      expect(
        find.descendant(
          of: find.byKey(const Key('eliminados')),
          matching: find.byKey(const Key('fora_2')),
        ),
        findsOneWidget,
      );
      expect(find.text('eliminado'), findsOneWidget);
      expect(find.byKey(const Key('guerra_2')), findsNothing);
      expect(find.byKey(const Key('reforcos_2')), findsNothing);
    },
  );

  testWidgets(
    'sem território, com aviões no ar: aparece apagado e com os botões apagados (não joga mais)',
    (tester) async {
      final s = await comPartida(tester);
      final p = s.partida;
      p.estado[bra].tropas = 99;
      p.exigeAvioesForcado = 0;
      expect(p.propor(kJogador, 1), RespostaAlianca.aceitou);
      final ia = p.mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
      p.estado[ia].tropas = 30;
      final alvo = p.mundo.jogaveis.firstWhere(
        (i) => p.estado[i].dono == kNeutro,
      );
      p.enviar([ia], alvo, 1);
      for (final i in p.mundo.jogaveis) {
        if (p.estado[i].dono == 1) p.estado[i].dono = kNeutro;
      }
      p.avancar(0.05);
      expect(p.contagem[1], 0);
      expect(p.viva(1), isTrue, reason: 'aviões no ar');
      await abrirPainel(tester);
      expect(find.byKey(const Key('fora_1')), findsOneWidget);
      expect(find.text('só aviões no ar'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('estado_1'))).data,
        'Sem território',
      );
      // fixo e apagado: tocado, explica em vez de pedir
      await tester.tap(find.byKey(const Key('reforcos_1')));
      await bomba(tester);
      expect(find.textContaining('não tem mais território'), findsOneWidget);
      expect(
        p.esquadroes.where((e) => e.dono == 1 && e.destino == bra),
        isEmpty,
      );
    },
  );

  testWidgets(
    'os aliados ficam marcados pela borda verde, cada um com Reforços e Guerra; Guerra num aliado rompe a aliança toda',
    (tester) async {
      final s = await comPartida(tester);
      s.partida.estado[bra].tropas = 99;
      s.partida.exigeAvioesForcado = 0;
      expect(s.partida.propor(kJogador, 1), RespostaAlianca.aceitou);
      expect(s.partida.propor(kJogador, 2), RespostaAlianca.aceitou);
      await abrirPainel(tester);
      for (final f in [1, 2]) {
        final linha = tester.widget<Container>(find.byKey(Key('jogador_$f')));
        final borda = (linha.decoration! as BoxDecoration).border! as Border;
        expect(borda.left.color, kVerde, reason: 'aliado $f');
        expect(
          tester.widget<Text>(find.byKey(Key('estado_$f'))).data,
          'Aliado',
        );
        expect(find.byKey(Key('reforcos_$f')), findsOneWidget);
        expect(find.byKey(Key('aliar_$f')), findsNothing);
        expect(find.byKey(Key('guerra_$f')), findsOneWidget);
      }
      // o terceiro rival continua sozinho, sem borda
      expect(find.byKey(const Key('aliar_3')), findsOneWidget);
      final l3 = tester.widget<Container>(find.byKey(const Key('jogador_3')));
      expect(
        ((l3.decoration! as BoxDecoration).border! as Border).left.color,
        Colors.transparent,
      );
      expect(s.partida.membrosAlianca(kJogador), {kJogador, 1, 2});
      // Guerra num aliado rompe a aliança com os dois
      await tester.tap(find.byKey(const Key('guerra_1')));
      await bomba(tester);
      expect(s.partida.aliados(kJogador, 1), isFalse);
      expect(s.partida.aliados(kJogador, 2), isFalse);
      expect(
        s.partida.emGuerra(kJogador, 1) && s.partida.emGuerra(kJogador, 2),
        isTrue,
      );
      expect(find.textContaining('Aliança rompida'), findsOneWidget);
    },
  );

  testWidgets(
    'uma aliança de rivais fica marcada pela mesma borda, como "Inimigo", com Aliar-se e Guerra para os dois de uma vez',
    (tester) async {
      final s = await comPartida(tester);
      s.partida.exigeAvioesForcado = 0;
      for (final i in s.partida.mundo.jogaveis) {
        if (s.partida.estado[i].dono == 2) s.partida.estado[i].tropas = 90;
      }
      expect(s.partida.propor(2, 3), RespostaAlianca.aceitou);
      await abrirPainel(tester);
      Color borda(int f) =>
          ((tester.widget<Container>(find.byKey(Key('jogador_$f'))).decoration!
                          as BoxDecoration)
                      .border!
                  as Border)
              .left
              .color;
      expect(borda(2), borda(3));
      expect(borda(2), isNot(Colors.transparent));
      expect(borda(2), isNot(kVerde));
      for (final f in [2, 3]) {
        expect(
          tester.widget<Text>(find.byKey(Key('estado_$f'))).data,
          'Inimigo',
        );
      }
      expect(
        tester.widget<Text>(find.byKey(const Key('estado_1'))).data,
        'Neutro',
      );
      await tester.tap(find.byKey(const Key('guerra_2')));
      await bomba(tester);
      expect(s.partida.emGuerra(kJogador, 2), isTrue);
      expect(
        s.partida.emGuerra(kJogador, 3),
        isTrue,
        reason: 'a guerra vale para a aliança toda',
      );
      expect(
        find.textContaining('Guerra declarada a Marrons e Verdes'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Reforços: os aliados mandam aviões para o seu território mais fraco, e só atendem de novo depois de 30 s',
    (tester) async {
      final s = await comPartida(tester);
      s.partida.estado[bra].tropas = 99;
      s.partida.exigeAvioesForcado = 0;
      s.partida.propor(kJogador, 1);
      s.partida.estado[bra].tropas = 3;
      for (final i in s.partida.mundo.jogaveis) {
        if (s.partida.estado[i].dono == 1) s.partida.estado[i].tropas = 60;
      }
      await abrirPainel(tester);
      await tester.tap(find.byKey(const Key('reforcos_1')));
      await bomba(tester);
      expect(find.textContaining('Azuis mandaram'), findsOneWidget);
      final voando = s.partida.esquadroes.where((e) => e.dono == 1).toList();
      expect(voando, isNotEmpty);
      expect(
        voando.every((e) => e.destino == bra),
        isTrue,
        reason: 'o território mais fraco do jogador',
      );
      await tester.tap(find.byKey(const Key('reforcos_1')));
      await bomba(tester);
      expect(find.textContaining('já ajudaram há pouco'), findsOneWidget);
    },
  );

  testWidgets('pedido de aliança de uma IA aparece com Aceitar e Recusar', (
    tester,
  ) async {
    final s = await comPartida(tester);
    s.partida.pedido = PedidoAlianca(2, s.partida.tempo + 25);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('pedido')), findsOneWidget);
    await tester.tap(find.byKey(const Key('recusar')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('pedido')), findsNothing);
    expect(s.partida.aliados(kJogador, 2), isFalse);

    s.partida.pedido = PedidoAlianca(3, s.partida.tempo + 25);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const Key('aceitar')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(s.partida.aliados(kJogador, 3), isTrue);
    expect(find.textContaining('aliança formada'), findsOneWidget);
  });

  testWidgets(
    'com o jogo pausado dá para mandar aviões; eles só voam ao continuar',
    (tester) async {
      final s = await comPartida(tester);
      s.partida.estado[bra].tropas = 40;
      await tester.tap(find.byKey(const Key('pausar')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.pausado, isTrue);
      final t0 = s.partida.tempo;
      await tester.tapAt(s.telaDe(bra));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(s.telaDe(arg));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.partida.esquadroes, isNotEmpty, reason: 'a ordem vale parado');
      expect(find.textContaining('dar ordens'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
      expect(s.partida.tempo, t0);
      expect(
        s.partida.esquadroes.first.decorrido,
        0,
        reason: 'parados na origem',
      );
      await tester.tap(find.byKey(const Key('pausar')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(s.partida.esquadroes.first.decorrido, greaterThan(0));
    },
  );

  testWidgets(
    'modo realista: o painel tem a legenda dos tipos e não há botão Paz; o simples não',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 800);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: JogoScreen(
            mundo: mundo,
            config: const Config(semente: 3, modo: Modo.realista),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final s = tester.state<JogoScreenState>(find.byType(JogoScreen));
      await comecarEm(tester, s, bra);
      await abrirPainel(tester);
      expect(find.byKey(const Key('legenda_tipos')), findsOneWidget);
      expect(find.byKey(const Key('paz_1')), findsNothing);
    },
  );

  testWidgets(
    'modo realista: o ⬆ fica sempre no topo; sem país marcado dá a dica, com país marcado abre as melhorias e compra',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 800);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: JogoScreen(
            mundo: mundo,
            config: const Config(semente: 3, modo: Modo.realista),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final s = tester.state<JogoScreenState>(find.byType(JogoScreen));
      await comecarEm(tester, s, bra);
      // sempre à vista (pedido do dono): sem país marcado, só explica
      expect(find.byKey(const Key('melhorar')), findsOneWidget);
      await tester.tap(find.byKey(const Key('melhorar')));
      await bomba(tester);
      expect(find.byKey(const Key('melhoria_fortaleza')), findsNothing);
      expect(
        find.textContaining('Toque num país seu primeiro'),
        findsOneWidget,
      );
      await tester.tapAt(s.telaDe(bra));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key('melhorar')), findsOneWidget);
      s.partida.estado[bra].tropas = 80;
      await tester.tap(find.byKey(const Key('melhorar')));
      await bomba(tester);
      expect(find.byKey(const Key('melhoria_fortaleza')), findsOneWidget);
      await tester.tap(find.byKey(const Key('melhoria_porto')));
      await bomba(tester);
      expect(s.partida.estado[bra].tem(Melhoria.porto), isTrue);
      expect(find.text('Porto comprado(a)!'), findsOneWidget);
      expect(s.pausado, isTrue);
    },
  );

  testWidgets(
    'dois toques no mesmo país seu (duplo clique) escolhem 50%; o toque no destino manda a metade',
    (tester) async {
      final s = await comPartida(tester);
      s.partida
        ..iaAtiva = false
        ..diplomaciaAtiva = false;
      s.partida.estado[bra].tropas = 40;
      final alvo = s.partida.mundo.jogaveis.firstWhere(
        (i) => s.partida.estado[i].dono == kNeutro,
      );
      // duplo clique: os dois toques em seguida, sem esperar
      await tester.tapAt(s.telaDe(bra));
      await tester.tapAt(s.telaDe(bra));
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.selecao, {bra});
      expect(find.textContaining('50% dos aviões'), findsOneWidget);
      await tester.tapAt(s.telaDe(alvo));
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.partida.esquadroes.single.quantidade, 20);
      expect(s.selecao, isEmpty);
      // devagar também vale; e depois de mandar, o próximo toque marca de novo com 100%
      s.partida.estado[bra].tropas = 30;
      await tester.tapAt(s.telaDe(bra));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.textContaining('manda só 50%'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.tapAt(s.telaDe(bra));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(s.telaDe(alvo));
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.partida.esquadroes.last.quantidade, 15);
    },
  );

  testWidgets(
    'segurar o dedo num país seu só o marca (100%), sem menu; com o automático é como se marca',
    (tester) async {
      final s = await comPartida(tester);
      s.partida
        ..iaAtiva = false
        ..diplomaciaAtiva = false;
      await tester.tap(find.byKey(const Key('automatico')));
      await tester.pump(const Duration(milliseconds: 100));
      s.partida.estado[bra].tropas = 40;
      final dedo = await tester.startGesture(s.telaDe(bra));
      await tester.pump(const Duration(milliseconds: 600));
      expect(
        s.selecao,
        isEmpty,
        reason: '0,6 s ainda pode ser começo de arrasto',
      );
      await tester.pump(const Duration(milliseconds: 500));
      await dedo.up();
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.selecao, {bra});
      expect(s.partida.esquadroes, isEmpty, reason: 'segurar não divide');
      expect(find.byKey(const Key('painel_ritmo')), findsNothing);
      expect(find.textContaining('manda só 50%'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
    },
  );

  testWidgets(
    'alerta de ataque: aparece com aviões inimigos a caminho e some depois',
    (tester) async {
      final s = await comPartida(tester);
      expect(find.byKey(const Key('alerta_ataque')), findsNothing);
      final ia = s.partida.mundo.jogaveis.firstWhere(
        (i) => s.partida.estado[i].dono == 1,
      );
      s.partida.estado[ia].tropas = 30;
      s.partida.enviar([ia], bra, 1);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('alerta_ataque')), findsOneWidget);
      expect(find.textContaining('Sob ataque'), findsNothing);
      expect(find.textContaining('aviões'), findsNothing);
      s.partida.esquadroes.clear();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('alerta_ataque')), findsNothing);
    },
  );

  testWidgets(
    'cronômetro da sessão: coração no canto de baixo à direita, e conta também com o jogo pausado',
    (tester) async {
      var agora = DateTime(2026, 12, 15, 10);
      TempoSessao.agora = () => agora;
      TempoSessao.zerar();
      addTearDown(() {
        TempoSessao.agora = DateTime.now;
        TempoSessao.zerar();
      });
      final s = await comPartida(tester);
      final relogio = find.byKey(const Key('relogio_sessao'));
      expect(tester.widget<Text>(relogio).data, '0:00');
      final canto = tester.getRect(find.byKey(const Key('coracao')));
      expect(canto.right, closeTo(800 - 10, 1));
      // na linha do disquete e das mensagens (v0.36.0)
      expect(
        canto.center.dy,
        closeTo(tester.getCenter(find.byKey(const Key('salvar_jogo'))).dy, 1),
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('coracao')),
          matching: find.byType(CoracaoEcg),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('pausar')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.pausado, isTrue);
      agora = agora.add(const Duration(minutes: 1, seconds: 5));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.widget<Text>(relogio).data, '1:05');
      expect(
        s.jogado,
        lessThan(1),
        reason: 'o tempo da partida para; o da sessão não',
      );
    },
  );

  testWidgets(
    'tempo de jogo: o coração programa 5 min com a hora de Brasília; avisa "Falta 1 minuto" e, no fim, só avisa (o jogo não para)',
    (tester) async {
      // 23:00 UTC = 20:00 em Brasília
      var agora = DateTime.utc(2026, 12, 15, 23);
      TempoSessao.agora = () => agora;
      TempoSessao.zerar();
      addTearDown(() {
        TempoSessao.agora = DateTime.now;
        TempoSessao.zerar();
      });
      final s = await comPartida(tester);
      await tester.tap(find.byKey(const Key('coracao')));
      await bomba(tester);
      expect(s.pausado, isFalse, reason: 'a janela do coração não pausa');
      expect(find.text('até 20:05'), findsOneWidget);
      expect(
        find.text('Escolha os minutos para ver a que horas termina.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.descendant(
                of: find.byKey(const Key('avisar_tempo')),
                matching: find.byWidgetPredicate((w) => w is FilledButton),
              ),
            )
            .onPressed,
        isNull,
        reason: 'sem minutos escolhidos, AVISAR fica apagado',
      );
      await tester.tap(find.byKey(const Key('meta_5')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        tester.widget<Text>(find.byKey(const Key('termina_as'))).data,
        'Termina às 20:05 (horário de Brasília)',
      );
      await tester.tap(find.byKey(const Key('avisar_tempo')));
      await bomba(tester);
      expect(TempoSessao.falta, const Duration(minutes: 5));
      expect(
        tester.widget<Text>(find.byKey(const Key('falta_meta'))).data,
        'faltam 5:00',
      );
      expect(find.byKey(const Key('falta_1_min')), findsNothing);

      agora = agora.add(const Duration(minutes: 4, seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const Key('falta_1_min')), findsOneWidget);
      expect(find.text('Falta 1 minuto'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('contagem_final'))).data,
        '0:59',
      );
      expect(find.text('termina às 20:05'), findsOneWidget);

      agora = agora.add(const Duration(minutes: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const Key('falta_1_min')), findsNothing);
      expect(find.byKey(const Key('tempo_terminou')), findsOneWidget);
      expect(find.text('Terminou seu tempo'), findsOneWidget);
      expect(find.text('Bom descanso!'), findsOneWidget);
      expect(s.pausado, isFalse, reason: 'só um aviso: o jogo não para');
      final t0 = s.partida.tempo;
      await tester.pump(const Duration(milliseconds: 500));
      expect(s.partida.tempo, greaterThan(t0));
      // "+1 min" (v0.30.0): dá mais um minuto, uma vez só
      expect(find.byKey(const Key('mais_1_min')), findsOneWidget);
      await tester.tap(find.byKey(const Key('mais_1_min')));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const Key('tempo_terminou')), findsNothing);
      expect(find.byKey(const Key('falta_1_min')), findsOneWidget);
      expect(TempoSessao.falta, const Duration(minutes: 1));
      agora = agora.add(const Duration(minutes: 1, seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const Key('tempo_terminou')), findsOneWidget);
      expect(
        find.byKey(const Key('mais_1_min')),
        findsNothing,
        reason: 'na segunda vez não oferece mais',
      );
      await tester.tap(find.byKey(const Key('fechar_aviso_tempo')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('tempo_terminou')), findsNothing);
      expect(TempoSessao.falta, isNull);
    },
  );

  testWidgets('a velocidade dos aviões novos muda pelo painel Ritmo, no jogo', (
    tester,
  ) async {
    final s = await comPartida(tester);
    expect(s.partida.producaoVivo, 1);
    await tester.tap(find.byKey(const Key('ritmo')));
    await bomba(tester);
    await tester.tap(find.byKey(const Key('producao_2,5×')));
    await bomba(tester);
    expect(s.partida.producaoVivo, 2.5);
    await tester.tap(find.byIcon(Icons.close).last);
    await bomba(tester);
    expect(
      tester.widget<Text>(find.byKey(const Key('rotulo_producao'))).data,
      '2,5×',
    );
  });

  testWidgets('o resumo do fim da partida tem o gráfico e a duração', (
    tester,
  ) async {
    final s = await comPartida(tester);
    for (final i in s.partida.mundo.jogaveis) {
      if (s.partida.estado[i].dono != kJogador) {
        s.partida.estado[i].dono = kNeutro;
      }
    }
    s.partida.avancar(12);
    await tester.pump(const Duration(milliseconds: 100));
    expect(s.partida.acabou, isTrue);
    expect(find.byKey(const Key('grafico_resumo')), findsOneWidget);
    expect(find.byKey(const Key('resumo_texto')), findsOneWidget);
  });

  testWidgets('modo simples: nada de Paz nem de legenda de tipos', (
    tester,
  ) async {
    await comPartida(tester);
    await abrirPainel(tester);
    expect(find.byKey(const Key('paz_1')), findsNothing);
    expect(find.byKey(const Key('legenda_tipos')), findsNothing);
  });

  testWidgets(
    'partida com limite mostra o relógio; ao acabar mostra a pontuação e grava o recorde',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 800);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        MaterialApp(
          home: JogoScreen(
            mundo: mundo,
            config: const Config(semente: 3, limite: 20),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final s = tester.state<JogoScreenState>(find.byType(JogoScreen));
      expect(
        find.byKey(const Key('relogio')),
        findsNothing,
        reason: 'antes de começar',
      );
      await comecarEm(tester, s, bra);
      expect(find.byKey(const Key('relogio')), findsOneWidget);
      expect(find.text('0:20'), findsOneWidget);
      s.partida.avancar(25);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.partida.acabou, isTrue);
      expect(find.byKey(const Key('pontuacao')), findsOneWidget);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect((await tester.runAsync(Recordes.carregar))!.length, 1);
      expect(find.byKey(const Key('posicao_recorde')), findsOneWidget);
      expect(find.textContaining('Tempo esgotado'), findsOneWidget);
    },
  );

  testWidgets(
    'convite de aliança pausa o jogo até responder; depois o jogo volta',
    (tester) async {
      final s = await comPartida(tester);
      expect(s.pausado, isFalse);
      s.partida.pedido = PedidoAlianca(2, s.partida.tempo + 25);
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.pausado, isTrue, reason: 'o convite para o jogo');
      final t0 = s.partida.tempo;
      await tester.pump(const Duration(milliseconds: 500));
      expect(s.partida.tempo, t0, reason: 'o convite não expira parado');
      await tester.tap(find.byKey(const Key('recusar')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.pausado, isFalse, reason: 'respondeu: o jogo volta a correr');
    },
  );

  testWidgets(
    'se o jogador já tinha pausado, responder o convite não solta a pausa',
    (tester) async {
      final s = await comPartida(tester);
      await tester.tap(find.byKey(const Key('pausar')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.pausado, isTrue);
      s.partida.pedido = PedidoAlianca(2, s.partida.tempo + 25);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const Key('recusar')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.pausado, isTrue);
    },
  );

  test(
    'há cor, emblema e nome para os 18 jogadores, todas as cores diferentes',
    () {
      const n = kMaxAdversarios + 1;
      expect(n, 18);
      expect(Cores.faccoes.length, n);
      expect(Cores.emblemas.toSet().length, n);
      expect(Cores.nomesFaccoes.length, n);
      expect(Cores.faccoes.toSet().length, n);
      expect(Cores.nomesFaccoes.toSet().length, n);
    },
  );

  test(
    'a cor escolhida troca de lugar com a de quem a teria; o nome do jogador é Você',
    () {
      addTearDown(() => Cores.escolher(0));
      Cores.escolher(7);
      expect(Cores.cor(0), Cores.faccoes[7]);
      expect(Cores.cor(7), Cores.faccoes[0]);
      expect(Cores.cor(3), Cores.faccoes[3]);
      expect(Cores.nome(0), 'Você');
      expect(Cores.nome(7), 'Salmões');
      expect({for (var f = 0; f < 18; f++) Cores.cor(f)}.length, 18);
    },
  );

  /// Território do rival [f] que dê para tocar: fora dos botões do topo e longe do Brasil (>120 px,
  /// para o arrasto passar do limite de movimento). Nulo se aquele rival não tem nenhum assim.
  int? rivalOuNulo(JogoScreenState s, int f) {
    final bra = s.partida.mundo.indiceDe('BRA')!;
    for (final i in s.partida.mundo.jogaveis) {
      final p = s.telaDe(i);
      if (s.partida.estado[i].dono == f &&
          p.dy > 100 &&
          p.dy < 380 &&
          p.dx > 30 &&
          (p - s.telaDe(bra)).distance > 120) {
        return i;
      }
    }
    return null;
  }

  int rival(JogoScreenState s, int f) => rivalOuNulo(s, f)!;

  testWidgets(
    'ataque por toque: tocar no meu país e depois no inimigo manda os aviões',
    (tester) async {
      final s = await comPartida(tester);
      await tester.tapAt(s.telaDe(bra));
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.selecao, {bra});
      expect(find.textContaining('Agora toque no destino'), findsOneWidget);
      expect(
        s.partida.esquadroes,
        isEmpty,
        reason: 'só marcou; ainda não atacou',
      );
      await tester.tapAt(s.telaDe(arg));
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.partida.esquadroes.length, 1);
      expect(s.partida.esquadroes.single.origem, bra);
      expect(s.partida.esquadroes.single.destino, arg);
      expect(s.partida.estado[bra].inteiras, 0);
      expect(s.selecao, isEmpty);
      expect(find.textContaining('Agora toque no destino'), findsNothing);
    },
  );

  testWidgets(
    'o 3º toque no meu país desmarca; tocar no oceano limpa a seleção; sem seleção o toque no inimigo não faz nada',
    (tester) async {
      final s = await comPartida(tester);
      await tester.tapAt(s.telaDe(arg)); // sem seleção
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.partida.esquadroes, isEmpty);
      await tester.tapAt(s.telaDe(bra));
      await tester.tapAt(s.telaDe(bra)); // 2º toque: 50%
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.selecao, {bra});
      await tester.tapAt(s.telaDe(bra));
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.selecao, isEmpty);
      await tester.tapAt(s.telaDe(bra));
      await tester.tapAt(const Offset(40, 300)); // Pacífico
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.selecao, isEmpty);
      expect(s.partida.esquadroes, isEmpty);
    },
  );

  testWidgets(
    'remanejar por toque: tocar no meu país e depois em outro país meu manda os aviões para lá',
    (tester) async {
      final s = await comPartida(tester);
      final mex = idx(mundo, 'MEX');
      s.partida.estado[mex]
        ..dono = kJogador
        ..tropas = 12;
      await tester.tapAt(s.telaDe(bra));
      await tester.tapAt(s.telaDe(mex));
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.partida.esquadroes.single.origem, bra);
      expect(s.partida.esquadroes.single.destino, mex);
      expect(s.partida.estado[bra].inteiras, 0);
      expect(
        s.partida.estado[mex].inteiras,
        12,
        reason: 'o destino não perde as tropas dele',
      );
      expect(s.selecao, isEmpty);
      // quando chegam, somam no país de destino
      s.partida.iaAtiva = false;
      for (var i = 0; i < 4000 && s.partida.esquadroes.isNotEmpty; i++) {
        s.partida.avancar(0.05);
      }
      expect(s.partida.estado[mex].dono, kJogador);
      expect(s.partida.estado[mex].tropas, greaterThan(12 + kTropasIniciais));
    },
  );

  testWidgets(
    'remanejar por arrasto: arrastar de um país meu e soltar em outro país meu manda as tropas, com seta verde',
    (tester) async {
      final s = await comPartida(tester);
      final mex = idx(mundo, 'MEX');
      s.partida.estado[mex]
        ..dono = kJogador
        ..tropas = 12;
      final de = s.telaDe(bra), para = s.telaDe(mex);
      final g = await tester.startGesture(de);
      await g.moveTo(Offset.lerp(de, para, 0.5)!);
      await g.moveTo(para);
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.gestoAtual!.alvo, mex);
      expect(
        s.gestoAtual!.reforco,
        isTrue,
        reason: 'país meu como destino: seta verde de reforço',
      );
      expect(s.gestoAtual!.origens, [bra]);
      await g.up();
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.partida.esquadroes.single.origem, bra);
      expect(s.partida.esquadroes.single.destino, mex);
      expect(s.partida.estado[mex].inteiras, 12);
    },
  );

  testWidgets(
    'arrastar por vários países meus e soltar num de fora ataca com todos os que o dedo atravessou',
    (tester) async {
      final s = await comPartida(tester);
      final mex = idx(mundo, 'MEX'), col = idx(mundo, 'COL');
      s.partida.estado[mex]
        ..dono = kJogador
        ..tropas = 12;
      final pontos = [s.telaDe(bra), s.telaDe(mex), s.telaDe(arg)];
      final g = await tester.startGesture(pontos[0]);
      await g.moveTo(Offset.lerp(pontos[0], pontos[1], 0.5)!);
      await g.moveTo(pontos[1]);
      await tester.pump(const Duration(milliseconds: 50));
      await g.moveTo(Offset.lerp(pontos[1], pontos[2], 0.5)!);
      await g.moveTo(pontos[2]);
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.gestoAtual!.alvo, arg);
      expect(s.gestoAtual!.reforco, isFalse);
      expect(s.gestoAtual!.origens.toSet(), {
        bra,
        mex,
      }, reason: 'col=$col fora do caminho');
      await g.up();
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.partida.esquadroes.map((e) => e.origem).toSet(), {bra, mex});
      expect(s.partida.esquadroes.every((e) => e.destino == arg), isTrue);
    },
  );

  testWidgets(
    'o jogo pausa sozinho quando o app sai de cena, e continua pausado ao voltar até tocar em continuar',
    (tester) async {
      final s = await comPartida(tester);
      expect(s.pausado, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.pausado, isTrue);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.pausado, isTrue, reason: 'ao voltar, o jogo continua parado');
      expect(find.textContaining('Jogo pausado'), findsOneWidget);
      final t0 = s.partida.tempo;
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(s.partida.tempo, t0, reason: 'ninguém ataca nem produz');
      await tester.tap(find.byKey(const Key('pausar')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.pausado, isFalse);
      expect(find.textContaining('Jogo pausado'), findsNothing);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(s.partida.tempo, greaterThan(t0));
    },
  );

  testWidgets(
    'aliado: tocar no meu país e depois no do aliado manda os aviões, que reforçam',
    (tester) async {
      final s = await comPartida(tester);
      s.partida.estado[bra].tropas = 90;
      expect(s.partida.propor(kJogador, 1), RespostaAlianca.aceitou);
      final dele = rival(s, 1);
      final antes = s.partida.estado[dele].tropas;
      await tester.tapAt(s.telaDe(bra));
      await tester.tapAt(s.telaDe(dele));
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.partida.esquadroes.single.destino, dele);
      s.partida.iaAtiva = false;
      for (var i = 0; i < 4000 && s.partida.esquadroes.isNotEmpty; i++) {
        s.partida.avancar(0.05);
      }
      expect(
        s.partida.estado[dele].dono,
        1,
        reason: 'aliado não é conquistado',
      );
      expect(s.partida.estado[dele].tropas, greaterThan(antes + 80));
    },
  );

  testWidgets(
    'aliado: arrastar do meu país até o do aliado também manda, e a seta fica verde (reforço)',
    (tester) async {
      final s = await comPartida(tester);
      s.partida.estado[bra].tropas = 90;
      s.partida.propor(kJogador, 1);
      final dele = rival(s, 1);
      final de = s.telaDe(bra), para = s.telaDe(dele);
      final g = await tester.startGesture(de);
      await g.moveTo(Offset.lerp(de, para, 0.5)!);
      await g.moveTo(para);
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.gestoAtual!.alvo, dele);
      expect(s.gestoAtual!.reforco, isTrue);
      await g.up();
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.partida.esquadroes.single.destino, dele);

      // contra um rival que não é aliado a seta é de ataque
      final s2 = s;
      final inimigo = [
        2,
        3,
      ].map((f) => rivalOuNulo(s2, f)).whereType<int>().first;
      s2.partida.estado[bra].tropas = 30;
      final g2 = await tester.startGesture(de);
      await g2.moveTo(Offset.lerp(de, s2.telaDe(inimigo), 0.5)!);
      await g2.moveTo(s2.telaDe(inimigo));
      await tester.pump(const Duration(milliseconds: 50));
      expect(s2.gestoAtual!.reforco, isFalse);
      await g2.up();
    },
  );

  testWidgets('um arrasto descarta a seleção por toque', (tester) async {
    final s = await comPartida(tester);
    await tester.tapAt(s.telaDe(bra));
    await tester.pump(const Duration(milliseconds: 50));
    expect(s.selecao, isNotEmpty);
    final g = await tester.startGesture(const Offset(30, 250));
    await g.moveTo(const Offset(90, 290));
    await g.moveTo(const Offset(130, 310));
    await g.up();
    await tester.pump(const Duration(milliseconds: 50));
    expect(s.selecao, isEmpty);
  });

  testWidgets(
    'o jogo se salva sozinho a cada 5 s de jogo, com o tempo jogado e o percentual do mundo',
    (tester) async {
      final s = await comPartida(tester);
      expect(
        await tester.runAsync(JogoSalvo.carregar),
        isNull,
        reason: 'ainda não deu 5 s',
      );
      for (var i = 0; i < 110; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final m = (await tester.runAsync(JogoSalvo.carregar))!;
      expect(m['jogado'] as double, closeTo(5, 0.4));
      expect(m['dom'] as double, closeTo(s.partida.dominio(kJogador), 0.05));
      expect(JogoSalvo.resumo(m), startsWith('menos de 1 min jogados'));
    },
  );

  testWidgets(
    'o tempo jogado não conta com o jogo pausado nem com o painel aberto, e não depende da velocidade',
    (tester) async {
      final s = await comPartida(tester);
      final j0 = s.jogado;
      await tester.tap(find.byIcon(Icons.pause));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(s.jogado, j0, reason: 'pausado');
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pump(const Duration(milliseconds: 50));
      s.velocidade = 3;
      final j1 = s.jogado;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(
        s.jogado - j1,
        closeTo(1, 0.15),
        reason: '1 s de relógio, mesmo a 3×',
      );
    },
  );

  testWidgets(
    'sair da tela do jogo salva na hora; jogo acabado apaga o salvo',
    (tester) async {
      final s = await comPartida(tester);
      s.partida.estado[bra].tropas = 66;
      await tester.pumpWidget(const SizedBox()); // sai da tela: dispose salva
      final m = (await tester.runAsync(JogoSalvo.carregar))!;
      expect((m['estado'] as List)[bra][1] as num, closeTo(66, 1.5));

      final s2 = await comPartida(tester);
      await tester.runAsync(() => JogoSalvo.salvar({'qualquer': 1}));
      for (final i in s2.partida.mundo.jogaveis) {
        s2.partida.estado[i].dono = kJogador; // o mapa todo é dele: vitória
      }
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s2.partida.resultado, Resultado.vitoria);
      expect(await tester.runAsync(JogoSalvo.carregar), isNull);
    },
  );

  testWidgets(
    'o botão Continentes abre a barra com os 6 continentes; tocar num dá zoom animado nele',
    (tester) async {
      final s = await abrir(tester);
      for (final c in Continente.values) {
        expect(
          find.byKey(Key('continente_${c.chave}')),
          findsNothing,
          reason: 'barra fechada',
        );
      }
      await tester.tap(find.byKey(const Key('continentes')));
      await tester.pump(const Duration(milliseconds: 100));
      for (final c in Continente.values) {
        expect(
          find.byKey(Key('continente_${c.chave}')),
          findsOneWidget,
          reason: c.nome,
        );
        expect(find.text(c.nome), findsOneWidget);
      }
      final e0 = s.camera.escala;
      await tester.tap(find.byKey(const Key('continente_africa')));
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        find.byKey(const Key('continente_africa')),
        findsNothing,
        reason: 'a barra se fecha para o zoom usar a tela toda',
      );
      expect(
        s.camera.escala,
        lessThan(e0 * 1.5),
        reason: 'o zoom é animado, não pula',
      );
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(s.camera.escala, greaterThan(e0 * 1.7));
      final vista = mundo.vistas[Continente.africa]!;
      final centro = s.camera.paraTela(vista.center);
      expect(centro.dx, closeTo(400, 3));
      expect(
        centro.dy,
        closeTo((60 + 400 - 8) / 2, 3),
        reason: 'centrado na área abaixo dos botões do topo',
      );
      final nigeria = s.telaDe(idx(mundo, 'NGA'));
      expect(
        Rect.fromLTRB(0, 60, 800, 392).contains(nigeria),
        isTrue,
        reason: 'a Nigéria aparece na tela',
      );

      // outro continente: reabre a barra e a câmera vai para lá
      await tester.tap(find.byKey(const Key('continentes')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const Key('continente_oceania')));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(
        s.camera.paraTela(mundo.vistas[Continente.oceania]!.center).dx,
        closeTo(400, 3),
      );
      expect(s.telaDe(idx(mundo, 'AUS')).dx, inInclusiveRange(100, 700));

      // o botão também fecha a barra sem escolher nada
      await tester.tap(find.byKey(const Key('continentes')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('continente_africa')), findsOneWidget);
      await tester.tap(find.byKey(const Key('continentes')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('continente_africa')), findsNothing);
    },
  );

  testWidgets('um arrasto no mapa cancela o zoom automático em andamento', (
    tester,
  ) async {
    final s = await abrir(tester);
    await tester.tap(find.byKey(const Key('continentes')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const Key('continente_asia')));
    await tester.pump(const Duration(milliseconds: 200));
    final g = await tester.startGesture(const Offset(300, 200));
    await g.moveTo(const Offset(340, 210));
    await g.moveTo(const Offset(380, 220));
    await tester.pump(const Duration(milliseconds: 50));
    final parada = s.camera.escala;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(
      s.camera.escala,
      parada,
      reason: 'o zoom automático parou quando o dedo assumiu',
    );
    await g.up();
  });

  testWidgets(
    'o convite de uma dupla de IAs diz quem convida; o de uma IA sozinha, também',
    (tester) async {
      final s = await comPartida(tester);
      s.partida.pedido = PedidoAlianca(1, s.partida.tempo + 25);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Azuis convidam você para uma aliança'), findsOneWidget);

      s.partida.pedido = null;
      s.partida.exigeAvioesForcado =
          0; // aceitam: o teste é do texto, não do sorteio
      expect(s.partida.propor(1, 2), RespostaAlianca.aceitou);
      s.partida.pedido = PedidoAlianca(1, s.partida.tempo + 25);
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.text('Azuis e Marrons convidam você para a aliança deles'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('aceitar')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.partida.membrosAlianca(kJogador), {0, 1, 2});
    },
  );

  testWidgets('o painel diz a espera depois de recusar a proposta', (
    tester,
  ) async {
    final s = await comPartida(tester);
    s.partida.exigeAvioesForcado = 1;
    s.partida.estado[bra].tropas = 1;
    await abrirPainel(tester);
    await tester.tap(find.byKey(const Key('aliar_1')));
    await bomba(tester);
    expect(find.textContaining('pedido recusado'), findsOneWidget);
    expect(find.textContaining('Tente de novo em 20 s'), findsOneWidget);
    await tester.tap(find.byKey(const Key('aliar_1')));
    await bomba(tester);
    expect(find.textContaining('recusado há pouco'), findsOneWidget);
  });

  testWidgets(
    'toques soltos no mapa antes de começar não iniciam o jogo (o bug de escolher continente e o jogo começar sozinho)',
    (tester) async {
      final s = await abrir(tester);
      // o jogador mexe nas opções e toca no mapa sem querer, várias vezes
      await tester.tap(find.byKey(const Key('continentes')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const Key('continente_americaNorte')));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final onde = s.telaDe(idx(mundo, 'USA'));
      for (var k = 0; k < 4; k++) {
        await tester.tapAt(
          onde + Offset(k * 3.0, 0),
        ); // onde estavam os botões da barra, agora é mapa
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(
        s.partida.iniciada,
        isFalse,
        reason: 'só o botão Começar inicia o jogo',
      );
      expect(s.partida.contagem.every((c) => c == 0), isTrue);
      expect(s.partida.esquadroes, isEmpty);
      expect(find.byKey(const Key('comecar')), findsOneWidget);
    },
  );

  testWidgets(
    'Cancelar e tocar no mar descartam o país marcado; tocar em outro país troca o marcado',
    (tester) async {
      final s = await abrir(tester);
      await tester.tapAt(s.telaDe(bra));
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.candidatoInicio, bra);
      await tester.tap(find.byKey(const Key('cancelar_inicio')));
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.candidatoInicio, isNull);
      expect(s.partida.iniciada, isFalse);
      await tester.tapAt(s.telaDe(bra));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(s.telaDe(arg));
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        s.candidatoInicio,
        arg,
        reason: 'tocar em outro país troca o marcado',
      );
      await tester.tapAt(const Offset(40, 300)); // Pacífico
      await tester.pump(const Duration(milliseconds: 50));
      expect(s.candidatoInicio, isNull);
      expect(find.text('Toque no país onde você quer começar'), findsOneWidget);
    },
  );

  testWidgets(
    'a tela de fim de jogo diz se você venceu sozinho, venceu com os aliados ou foi derrotado',
    (tester) async {
      final s = await comPartida(tester);
      for (final i in s.partida.mundo.jogaveis) {
        s.partida.estado[i].dono = kJogador;
      }
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.partida.resultado, Resultado.vitoria);
      expect(find.text('Você conquistou o mundo!'), findsOneWidget);
      await tester.tap(find.text('Jogar de novo'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        s.partida.resultado,
        Resultado.andamento,
        reason: 'jogar de novo recomeça (escolher o país de novo)',
      );
    },
  );

  testWidgets('vitória com aliados e derrota têm textos próprios', (
    tester,
  ) async {
    final s = await comPartida(tester);
    s.partida.exigeAvioesForcado = 0;
    s.partida.estado[bra].tropas = 99;
    expect(s.partida.propor(kJogador, 1), RespostaAlianca.aceitou);
    for (final i in s.partida.mundo.jogaveis) {
      if (s.partida.estado[i].dono != kJogador) s.partida.estado[i].dono = 1;
    }
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.text('Você e seus aliados conquistaram o mundo!'),
      findsOneWidget,
    );

    await tester.pumpWidget(
      const SizedBox(),
    ); // descarta a tela anterior (senão o estado seria reaproveitado)
    final s2 = await comPartida(tester);
    for (final i in s2.partida.mundo.jogaveis) {
      s2.partida.estado[i].dono = 2;
    }
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(s2.partida.resultado, Resultado.derrota);
    expect(find.text('Você perdeu todos os seus territórios'), findsOneWidget);
  });

  testWidgets(
    'vitória sem aliados, com países neutros sobrando, é "Você conquistou o mundo!"',
    (tester) async {
      final s = await comPartida(tester);
      for (final i in s.partida.mundo.jogaveis) {
        if (s.partida.estado[i].dono != kJogador) {
          s.partida.estado[i].dono = kNeutro;
        }
      }
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.partida.resultado, Resultado.vitoria);
      expect(find.text('Você conquistou o mundo!'), findsOneWidget);
      expect(find.textContaining('seus aliados'), findsNothing);
    },
  );

  testWidgets(
    'país marcado que é conquistado sai da seleção e a mensagem some',
    (tester) async {
      final s = await comPartida(tester);
      s.partida
        ..iaAtiva = false
        ..diplomaciaAtiva = false;
      s.partida.estado[arg].dono = kJogador; // o jogador continua vivo
      await tester.tapAt(s.telaDe(bra));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.selecao, {bra});
      expect(find.textContaining('Agora toque no destino'), findsOneWidget);
      s.partida.estado[bra].dono = 1;
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.selecao, isEmpty);
      expect(find.textContaining('Agora toque no destino'), findsNothing);
    },
  );

  testWidgets(
    'o topo cabe num celular pequeno deitado (640×360) com todos os botões, automático incluído',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: JogoScreen(
            mundo: mundo,
            config: const Config(semente: 3, modo: Modo.realista, limite: 20),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final s = tester.state<JogoScreenState>(find.byType(JogoScreen));
      await comecarEm(tester, s, bra);
      await tester.tapAt(s.telaDe(bra)); // marcado: aparece o ⬆ de melhorias
      await tester.pump(const Duration(milliseconds: 100));
      for (final k in [
        'automatico',
        'melhorar',
        'continentes',
        'jogadores',
        'ritmo',
        'coracao',
        'pausar',
      ]) {
        expect(find.byKey(Key(k)), findsOneWidget, reason: k);
      }
      // estouro de layout vira exceção e derruba o teste
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('automatico')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      // some sozinha, depois de correr até o fim (a letra dos testes é mais larga)
      for (var k = 0; k < 200; k++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.textContaining('Modo automático ligado'), findsNothing);
    },
  );

  testWidgets(
    'Economia num celular pequeno deitado (640×360): topo inteiro e, embaixo do voltar, dinheiro e Mercado',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: JogoScreen(
            mundo: mundo,
            config: const Config(semente: 3, modo: Modo.economia),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final s = tester.state<JogoScreenState>(find.byType(JogoScreen));
      await comecarEm(tester, s, bra);
      s.partida.eco!.dinheiro[kJogador] = 12345;
      s.partida.eco!.divida[kJogador] = Divida(26880, s.partida.tempo + 100)
        ..faltas = 2;
      await tester.tapAt(s.telaDe(bra));
      await tester.pump(const Duration(milliseconds: 100));
      for (final k in [
        'automatico',
        'melhorar',
        'continentes',
        'jogadores',
        'ritmo',
        'coracao',
        'pausar',
        'caixa',
        'mercado',
      ]) {
        expect(find.byKey(Key(k)), findsOneWidget, reason: k);
      }
      expect(tester.takeException(), isNull);
      final caixa = tester.getRect(find.byKey(const Key('caixa')));
      expect(caixa.top, greaterThanOrEqualTo(60), reason: '2ª linha');
      expect(caixa.left, lessThan(20));
      await tester.pump(const Duration(seconds: 10));
    },
  );

  testWidgets(
    'Economia num celular comum deitado (900×400): dinheiro e Mercado na linha do topo, ? no canto de baixo',
    (tester) async {
      tester.view.physicalSize = const Size(1800, 800);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: JogoScreen(
            mundo: mundo,
            config: const Config(semente: 3, modo: Modo.economia),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final s = tester.state<JogoScreenState>(find.byType(JogoScreen));
      await comecarEm(tester, s, bra);
      s.partida.eco!.dinheiro[kJogador] = 12345;
      s.partida.eco!.divida[kJogador] = Divida(26880, s.partida.tempo + 100)
        ..faltas = 2;
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      final caixa = tester.getRect(find.byKey(const Key('caixa')));
      final mercado = tester.getRect(find.byKey(const Key('mercado')));
      final pausar = tester.getRect(find.byKey(const Key('pausar')));
      final automatico = tester.getRect(find.byKey(const Key('automatico')));
      expect(caixa.top, lessThan(20), reason: 'na linha do topo');
      expect(mercado.top, lessThan(20));
      expect(mercado.right, lessThan(automatico.left), reason: 'sem cobrir');
      expect(pausar.right, lessThanOrEqualTo(900));
      // sem o ícone do banco: só o dinheiro
      expect(
        find.descendant(
          of: find.byKey(const Key('caixa')),
          matching: find.byIcon(Icons.account_balance),
        ),
        findsNothing,
      );
      final ajuda = tester.getRect(find.byKey(const Key('como_jogar')));
      expect(ajuda.left, lessThan(20));
      expect(ajuda.bottom, greaterThan(400 - 20), reason: 'canto de baixo');
      // o disquete ao lado do ? (pedido do dono, v0.22.0)
      final disquete = tester.getRect(find.byKey(const Key('salvar_jogo')));
      expect(disquete.left, greaterThan(ajuda.right));
      expect(disquete.left - ajuda.right, lessThan(20));
      expect(disquete.center.dy, closeTo(ajuda.center.dy, 1));
      await tester.pump(const Duration(seconds: 10));
    },
  );

  testWidgets(
    'o disquete (v0.22.0) guarda o jogo daquele momento na lista JOGOS SALVOS; cada toque, uma cópia',
    (tester) async {
      final s = await abrir(tester);
      expect(
        find.byKey(const Key('salvar_jogo')),
        findsNothing,
        reason: 'antes de escolher o país não há o que salvar',
      );
      await comecarEm(tester, s, bra);
      s.partida.estado[bra].tropas = 42;
      await tester.tap(find.byKey(const Key('salvar_jogo')));
      for (var k = 0; k < 3; k++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.textContaining('Jogo salvo'), findsOneWidget);
      s.partida.estado[bra].tropas = 7;
      await tester.tap(find.byKey(const Key('salvar_jogo')));
      for (var k = 0; k < 3; k++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final l = (await tester.runAsync(JogosSalvos.carregar))!;
      expect(l, hasLength(2));
      expect(
        [for (final g in l) Partida.deJson(mundo, g.jogo)!.estado[bra].tropas],
        [closeTo(7, 1), closeTo(42, 1)],
        reason: 'o mais novo primeiro',
      );
    },
  );

  testWidgets(
    'no desafio do dia o disquete fica apagado e, tocado, explica que não se salva',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 800);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: JogoScreen(
            mundo: mundo,
            config: Config.doDia(DateTime(2026, 12, 15)),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final s = tester.state<JogoScreenState>(find.byType(JogoScreen));
      await comecarEm(tester, s, bra);
      await tester.tap(find.byKey(const Key('salvar_jogo')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.text('O desafio do dia não se salva: vale uma tentativa só'),
        findsOneWidget,
      );
      expect(await tester.runAsync(JogosSalvos.carregar), isEmpty);
    },
  );

  testWidgets(
    'modo automático: o botão do topo liga, e tocar num país seu divide os aviões entre os 2 mais fracos',
    (tester) async {
      final s = await comPartida(tester);
      s.partida
        ..iaAtiva = false
        ..diplomaciaAtiva = false;
      final col = idx(mundo, 'COL');
      for (final (i, t) in [(bra, 40.0), (arg, 5.0), (col, 10.0)]) {
        s.partida.estado[i]
          ..dono = kJogador
          ..tropas = t;
      }
      expect(s.automatico, isFalse);
      await tester.tap(find.byKey(const Key('automatico')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.automatico, isTrue);
      expect(find.textContaining('Modo automático ligado'), findsOneWidget);
      await tester.tapAt(s.telaDe(bra));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.selecao, isEmpty, reason: 'no automático o toque não marca');
      expect(
        {for (final e in s.partida.esquadroes) e.destino: e.quantidade},
        {arg: 20, col: 20},
      );
      // desligado, o toque volta a marcar
      await tester.tap(find.byKey(const Key('automatico')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.automatico, isFalse);
      await tester.tapAt(s.telaDe(col));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.selecao, {col});
      await tester.pump(const Duration(seconds: 3));
    },
  );

  testWidgets(
    'Jogar de novo começa do zero: tempo jogado e alerta de ataque da partida nova',
    (tester) async {
      Som.ligado = true;
      final s = await comPartida(tester);
      s.partida
        ..iaAtiva = false
        ..diplomaciaAtiva = false;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(s.jogado, greaterThan(1));
      // a partida chega aos 10 min, recebe um ataque (alerta) e termina
      s.partida.avancar(600);
      final ia = s.partida.mundo.jogaveis.firstWhere(
        (i) => s.partida.estado[i].dono == 1,
      );
      void ataque() => s.partida.esquadroes.add(
        Esquadrao(
          origem: ia,
          destino: bra,
          dono: 1,
          quantidade: 5,
          de: s.partida.mundo.territorios[ia].ancora,
          para: s.partida.mundo.territorios[bra].ancora,
        ),
      );
      ataque();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      for (final i in s.partida.mundo.jogaveis) {
        if (s.partida.estado[i].dono != kJogador) {
          s.partida.estado[i].dono = kNeutro;
        }
      }
      s.partida.esquadroes.clear();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.partida.acabou, isTrue);

      await tester.tap(find.text('Jogar de novo'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.jogado, 0, reason: 'o tempo da partida anterior não conta');
      await comecarEm(tester, s, bra);
      s.partida
        ..iaAtiva = false
        ..diplomaciaAtiva = false;
      Som.historico.clear();
      ataque();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        Som.historico,
        contains(Efeito.alerta),
        reason: 'o alerta não pode esperar o relógio da partida anterior',
      );
      expect(s.jogado, lessThan(1));
    },
  );
}
