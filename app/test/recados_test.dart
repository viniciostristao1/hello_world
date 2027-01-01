import 'dart:ui' as ui;

import 'package:conquista_mundo/features/jogo/jogo_screen.dart';
import 'package:conquista_mundo/features/jogo/recados.dart';
import 'package:conquista_mundo/game/partida.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ajuda.dart';

/// A linha de mensagens (v0.36.0): tudo o que o jogo diz passa por um lugar só, embaixo, ao lado do
/// disquete; e a linha do alto com os preços no botão do Mercado.
void main() {
  group('fila de mensagens', () {
    void correr(
      FilaDeRecados f,
      double segundos, {
      Recado? resposta,
      List<Recado> fixos = const [],
    }) {
      for (var t = 0.0; t < segundos - 1e-9; t += 0.1) {
        f.passar(0.1, resposta: resposta, fixos: fixos);
      }
    }

    test('um fato por vez, cada um pelo seu tempo', () {
      final f = FilaDeRecados()
        ..por(const Recado('a', segundos: 3))
        ..por(const Recado('b', segundos: 5));
      correr(f, 1);
      expect(f.atual!.texto, 'a');
      correr(f, 3);
      expect(f.atual!.texto, 'b');
      correr(f, 4);
      expect(f.atual!.texto, 'b');
      correr(f, 2);
      expect(f.atual, isNull);
    });

    test('o mais importante passa na frente; cheia, cai o mais velho dos menos '
        'importantes', () {
      final f = FilaDeRecados();
      for (final (t, vez) in [
        ('outros 1', Vez.outros),
        ('outros 2', Vez.outros),
        ('seu', Vez.seu),
        ('urgente', Vez.urgente),
      ]) {
        f.por(Recado(t, vez: vez, segundos: 1));
      }
      final vistos = <String>{};
      for (var k = 0; k < 60; k++) {
        f.passar(0.1);
        if (f.atual != null) vistos.add(f.atual!.texto);
      }
      expect(vistos.toList(), ['urgente', 'seu', 'outros 2']);
    });

    test(
      'fato que esperou demais não é mais novidade; o urgente não vence',
      () {
        final f = FilaDeRecados()
          ..por(const Recado('longo', vez: Vez.urgente, segundos: 20))
          ..por(const Recado('velho', vez: Vez.seu))
          ..por(const Recado('dívida', vez: Vez.urgente));
        correr(f, 21);
        expect(f.atual!.texto, 'dívida');
        correr(f, 5);
        expect(f.atual, isNull);
      },
    );

    test('um mais importante não espera o outro terminar', () {
      final f = FilaDeRecados()..por(const Recado('outros', segundos: 5));
      correr(f, 1);
      f.por(const Recado('guerra', vez: Vez.urgente));
      correr(f, 0.3);
      expect(f.atual!.texto, 'outros', reason: 'dá tempo de ver que mudou');
      correr(f, 0.5);
      expect(f.atual!.texto, 'guerra');
    });

    test('o que deixou de valer sai na hora', () {
      var naMesa = true;
      final f = FilaDeRecados()
        ..por(Recado('encomenda', segundos: 6, vale: () => naMesa));
      correr(f, 1);
      expect(f.atual!.texto, 'encomenda');
      naMesa = false;
      correr(f, 0.1);
      expect(f.atual, isNull);
    });

    test('a resposta ao toque interrompe, e o fato volta para terminar', () {
      final f = FilaDeRecados()..por(const Recado('fato', segundos: 5));
      correr(f, 2);
      correr(f, 3, resposta: const Recado('resposta'));
      expect(f.atual!.texto, 'resposta');
      correr(f, 2);
      expect(f.atual!.texto, 'fato');
      correr(f, 2);
      expect(f.atual, isNull);
    });

    test('o que continua valendo reveza, e cede a vez a um fato', () {
      const fixos = [Recado('pausado'), Recado('encomenda')];
      final f = FilaDeRecados();
      correr(f, 4, fixos: fixos);
      expect(f.atual!.texto, 'pausado');
      correr(f, 3, fixos: fixos);
      expect(f.atual!.texto, 'encomenda');
      f.por(const Recado('fato', segundos: 3));
      correr(f, 1, fixos: fixos);
      expect(f.atual!.texto, 'fato');
      correr(f, 4, fixos: fixos);
      expect(f.atual!.texto, 'encomenda');
      correr(f, 5, fixos: fixos);
      expect(f.atual!.texto, 'pausado');
      // um só: fica sempre
      correr(f, 30, fixos: const [Recado('encomenda')]);
      expect(f.atual!.texto, 'encomenda');
    });

    test('o fato que corre fica até o fim do texto', () {
      final f = FilaDeRecados()..por(const Recado('comprido', segundos: 3));
      correr(f, 0.1);
      f.letreiro = 8;
      correr(f, 6);
      expect(f.atual!.texto, 'comprido');
      correr(f, 3);
      expect(f.atual, isNull);
    });
  });

  test('o letreiro para no começo, corre até o fim, para e recomeça', () {
    const sobra = 160.0; // 2 s correndo
    final total = tempoDoLetreiro(sobra);
    expect(total, closeTo(2 * kLetreiroParado + 2, 1e-9));
    expect(deslocamentoDoLetreiro(0.5, sobra), 0);
    expect(deslocamentoDoLetreiro(kLetreiroParado + 1, sobra), closeTo(80, 1));
    expect(deslocamentoDoLetreiro(total - 0.1, sobra), sobra);
    expect(deslocamentoDoLetreiro(total + 0.1, sobra), 0);
    expect(tempoDoLetreiro(0), 0);
    expect(deslocamentoDoLetreiro(9, 0), 0);
  });

  testWidgets('a mensagem que não cabe corre sozinha; a que cabe fica parada', (
    tester,
  ) async {
    final fila = FilaDeRecados();
    final quadro = ValueNotifier(0);
    var tocou = 0;
    Future<void> passa(double dt, Recado r) async {
      fila.passar(dt, resposta: r);
      quadro.value++;
      await tester.pump();
    }

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 300,
            height: 48,
            child: LinhaDeRecados(fila: fila, repaint: quadro),
          ),
        ),
      ),
    );
    double rolou() => tester
        .widget<SingleChildScrollView>(find.byType(SingleChildScrollView))
        .controller!
        .offset;

    const curta = Recado('Jogo pausado');
    await passa(0.1, curta);
    for (var k = 0; k < 40; k++) {
      await passa(0.1, curta);
    }
    expect(rolou(), 0);
    expect(fila.letreiro, 0);

    final longa = Recado(
      'Uma mensagem bem comprida, que não cabe em trezentos pixels de jeito '
      'nenhum',
      aoTocar: () => tocou++,
    );
    await passa(0.1, longa);
    await passa(0.1, longa);
    expect(rolou(), 0, reason: 'primeiro dá para ler o começo');
    expect(fila.letreiro, greaterThan(2 * kLetreiroParado));
    for (var k = 0; k < 20; k++) {
      await passa(0.1, longa);
    }
    final noMeio = rolou();
    expect(noMeio, greaterThan(20));
    while (fila.ha < fila.letreiro - 0.3) {
      await passa(0.1, longa);
    }
    expect(rolou(), greaterThan(noMeio));
    expect(
      rolou(),
      tester
          .widget<SingleChildScrollView>(find.byType(SingleChildScrollView))
          .controller!
          .position
          .maxScrollExtent,
      reason: 'o fim da frase aparece',
    );
    await tester.tap(find.byType(LinhaDeRecados));
    expect(tocou, 1);
    expect(tester.takeException(), isNull);
  });

  group('na tela', () {
    final mundo = carregarMundoDeTeste();
    setUp(() => SharedPreferences.setMockInitialValues({}));
    final bra = idx(mundo, 'BRA');

    /// A tela do celular do dono: 834×375 (medida nas fotos dele), com a câmera no meio da esquerda e
    /// 42 px de margem dela.
    Future<JogoScreenState> comecar(
      WidgetTester tester, {
      Size tela = const Size(1668, 750),
      Rect? furo = const Rect.fromLTRB(10, 166, 42, 208),
    }) async {
      tester.view.physicalSize = tela;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      tester.view.padding = const FakeViewPadding(left: 84);
      tester.view.viewPadding = const FakeViewPadding(left: 84);
      if (furo != null) {
        tester.view.displayFeatures = [
          ui.DisplayFeature(
            bounds: furo,
            type: ui.DisplayFeatureType.cutout,
            state: ui.DisplayFeatureState.unknown,
          ),
        ];
      }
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
      s.partida.iaAtiva = false;
      s.partida.diplomaciaAtiva = false;
      await tester.tapAt(s.telaDe(bra));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const Key('comecar')));
      await tester.pump(const Duration(milliseconds: 100));
      return s;
    }

    Rect de(WidgetTester tester, String chave) =>
        tester.getRect(find.byKey(Key(chave)));
    Rect voltar(WidgetTester tester) => tester.getRect(find.byTooltip('Menu'));

    testWidgets(
      'no celular do dono: voltar no canto e, na mesma linha, dinheiro, preços '
      'e botões; embaixo, a mensagem entre o disquete e o coração',
      (tester) async {
        final s = await comecar(tester);
        final p = s.partida;
        p.eco!.dinheiro[kJogador] = 12345;
        p.eco!.divida[kJogador] = Divida(2688, p.tempo + 100)..faltas = 2;
        for (final r in Recurso.values) {
          p.bolsa.estoque[kJogador][r.index] = 110;
          expect(p.usarRecurso(kJogador, r), RespostaBolsa.feito);
        }
        await tester.pump(const Duration(milliseconds: 100));
        expect(voltar(tester).left, lessThan(14), reason: 'canto livre');
        final linha = [
          voltar(tester),
          de(tester, 'caixa'),
          de(tester, 'mercado'),
          for (final k in [
            'automatico',
            'melhorar',
            'continentes',
            'jogadores',
            'ritmo',
            'pausar',
          ])
            de(tester, k),
        ];
        for (var i = 0; i < linha.length; i++) {
          expect(linha[i].center.dy, closeTo(linha.first.center.dy, 2));
          expect(linha[i].right, lessThanOrEqualTo(834));
          if (i > 0) {
            expect(linha[i].left, greaterThanOrEqualTo(linha[i - 1].right));
          }
        }
        // os três usados e o armazém, dentro do botão
        for (final k in [
          for (final r in Recurso.values) 'valendo_${r.name}',
          'faixa_armazem',
        ]) {
          expect(de(tester, 'mercado').contains(de(tester, k).center), isTrue);
        }
        final dica = de(tester, 'dica');
        expect(dica.left, greaterThan(de(tester, 'salvar_jogo').right));
        expect(dica.right, lessThan(de(tester, 'coracao').left));
        expect(dica.center.dy, closeTo(de(tester, 'salvar_jogo').center.dy, 1));
        expect(
          de(tester, 'coracao').center.dy,
          closeTo(de(tester, 'salvar_jogo').center.dy, 1),
        );
        // o mapa abre com todos os países entre as duas linhas
        for (final i in mundo.jogaveis) {
          expect(s.telaDe(i).dy, inInclusiveRange(64, dica.top - 8));
        }
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 10));
      },
    );

    testWidgets('câmera no canto: os botões do alto continuam desviando', (
      tester,
    ) async {
      await comecar(tester, furo: const Rect.fromLTRB(8, 12, 40, 44));
      expect(voltar(tester).left, greaterThanOrEqualTo(42));
      expect(
        de(tester, 'como_jogar').left,
        lessThan(14),
        reason: 'embaixo não há furo',
      );
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('margem sem câmera (barra do aparelho): respeitada', (
      tester,
    ) async {
      await comecar(tester, furo: null);
      expect(voltar(tester).left, greaterThanOrEqualTo(42));
      expect(de(tester, 'como_jogar').left, greaterThanOrEqualTo(42));
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets(
      'a notícia aparece uma vez, a instrução do toque passa na frente, e o '
      'relógio das mensagens espera quem abriu uma janela',
      (tester) async {
        final s = await comecar(tester);
        final p = s.partida;
        Future<void> passa(double segundos) async {
          for (var t = 0.0; t < segundos; t += 0.1) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }

        await passa(12); // a dica do começo termina
        p.bolsa.noticias.clear();
        await passa(12);
        final noticia = find.textContaining('tomaram Arábia Saudita');
        expect(noticia, findsNothing);
        p.bolsa.noticias.add(
          Noticia(
            TipoNoticia.conquista,
            p.tempo,
            recurso: Recurso.petroleo,
            territorio: idx(mundo, 'SAU'),
            faccao: 1,
            valor: 0.18,
          ),
        );
        await passa(0.2);
        expect(noticia, findsOneWidget);
        await tester.tapAt(s.telaDe(bra));
        await passa(0.2);
        expect(find.textContaining('Agora toque no destino'), findsOneWidget);
        expect(noticia, findsNothing);
        await tester.tapAt(s.telaDe(bra));
        await tester.tapAt(s.telaDe(bra));
        await passa(0.2);
        expect(s.selecao, isEmpty);
        expect(noticia, findsOneWidget, reason: 'volta para terminar');
        await tester.tap(find.byKey(const Key('caixa')));
        await passa(9);
        expect(noticia, findsOneWidget, reason: 'espera com o banco aberto');
        await tester.tap(find.byIcon(Icons.close).last);
        await passa(9);
        expect(noticia, findsNothing);
        expect(find.textContaining('Jogo pausado'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
      },
    );

    testWidgets('a mensagem que só informa deixa o toque passar para o mapa', (
      tester,
    ) async {
      final s = await comecar(tester);
      await tester.tap(find.byKey(const Key('pausar')));
      s.partida.bolsa.noticias.clear();
      for (var k = 0; k < 130; k++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final onde = tester.getCenter(find.textContaining('Jogo pausado'));
      // traz o Brasil para baixo da mensagem
      s.camera.desloc += onde - s.telaDe(bra);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(onde);
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.selecao, {bra});
      await tester.pump(const Duration(seconds: 5));
    });
  });
}
