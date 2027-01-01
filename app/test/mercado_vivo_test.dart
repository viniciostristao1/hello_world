import 'package:conquista_mundo/features/jogo/jogo_screen.dart';
import 'package:conquista_mundo/game/partida.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ajuda.dart';

/// O Mercado com a partida andando (v0.39.0): a janela não congela o jogo, e o que muda se vê sem nada
/// trocar de lugar embaixo do dedo.
void main() {
  final mundo = carregarMundoDeTeste();
  final bra = idx(mundo, 'BRA'), sau = idx(mundo, 'SAU');
  // já comprou uma vez: o Mercado não para o jogo para explicar
  setUp(
    () => SharedPreferences.setMockInitialValues({'bolsa_guiada_v1': true}),
  );

  Future<void> correr(WidgetTester tester, double segundos) async {
    for (var t = 0.0; t < segundos - 1e-9; t += 0.05) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<JogoScreenState> noMercado(WidgetTester tester, {String? aba}) async {
    tester.view.physicalSize = const Size(1668, 750);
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
    await correr(tester, 0.2);
    final s = tester.state<JogoScreenState>(find.byType(JogoScreen));
    s.partida
      ..iaAtiva = false
      ..diplomaciaAtiva = false;
    await tester.tapAt(s.telaDe(bra));
    await correr(tester, 0.1);
    await tester.tap(find.byKey(const Key('comecar')));
    await correr(tester, 0.1);
    await tester.tap(find.byKey(const Key('mercado')));
    await correr(tester, 0.6);
    if (aba != null) {
      await tester.tap(find.byKey(Key(aba)));
      await correr(tester, 0.2);
    }
    return s;
  }

  Finder k(String chave) => find.byKey(Key(chave));
  Finder comPrefixo(String p) => find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key as ValueKey<String>).value.startsWith(p),
  );

  testWidgets(
    'abre com o jogo andando, o ⏸ de dentro para tudo, e fechar deixa como estava',
    (tester) async {
      final s = await noMercado(tester), p = s.partida;
      expect(s.pausado, isFalse);
      final t = p.tempo;
      await correr(tester, 1);
      expect(p.tempo, closeTo(t + 1, 0.15));
      await tester.tap(k('mercado_pausar'));
      await correr(tester, 0.2);
      expect(s.pausado, isTrue);
      final parado = p.tempo;
      await correr(tester, 1);
      expect(p.tempo, parado);
      await tester.tap(k('fechar_mercado'));
      await correr(tester, 0.5);
      expect(s.pausado, isTrue, reason: 'pausou, fica pausado');
      await tester.tap(k('mercado'));
      await correr(tester, 0.5);
      await tester.tap(k('mercado_pausar'));
      await tester.tap(k('fechar_mercado'));
      await correr(tester, 0.5);
      expect(s.pausado, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a primeira compra espera com o jogo parado, e depois ele volta a andar',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final s = await noMercado(tester);
      expect(s.pausado, isTrue);
      expect(find.textContaining('Primeira compra'), findsOneWidget);
      s.partida.eco!.dinheiro[kJogador] = 500;
      await tester.tap(k('comprar_petroleo'));
      await correr(tester, 0.2);
      await tester.tap(k('fechar_mercado'));
      await correr(tester, 0.5);
      expect(s.pausado, isFalse);
    },
  );

  testWidgets(
    'comprar e vender: o dinheiro que sai e o que entra aparecem ao lado do total, e a venda '
    'conta o lucro',
    (tester) async {
      final s = await noMercado(tester), p = s.partida;
      p.eco!.dinheiro[kJogador] = 500;
      String texto(String chave) => tester.widget<Text>(k(chave)).data!;
      await tester.tap(k('comprar_petroleo'));
      await correr(tester, 0.2);
      expect(texto('dinheiro_mexeu'), startsWith('−\$6'));
      await correr(tester, 2);
      expect(k('dinheiro_mexeu'), findsNothing, reason: 'some sozinho');
      // o preço dobra antes da venda
      p.bolsa.oferta[Recurso.petroleo.index] = 2;
      await tester.tap(k('vender_petroleo'));
      await correr(tester, 0.2);
      expect(texto('dinheiro_mexeu'), startsWith('+\$1'));
      expect(
        texto('bolsa_msg'),
        matches(r'^Vendeu 10 de petróleo por \$\d+: lucro de \$\d+\.$'),
      );
      // a resposta sai da frente do letreiro depois de lida
      await correr(tester, 5);
      expect(k('bolsa_msg'), findsNothing);
    },
  );

  testWidgets(
    'o letreiro conta o que houve, o toque explica, e com o jogo parado ele para',
    (tester) async {
      final s = await noMercado(tester), p = s.partida;
      p.bolsa.noticias.add(
        Noticia(
          TipoNoticia.conquista,
          p.tempo + 0.01,
          recurso: Recurso.petroleo,
          territorio: sau,
          faccao: 1,
          valor: 0.18,
        ),
      );
      for (
        var i = 0;
        i < 200 && !tester.any(comPrefixo('letreiro_conquista'));
        i++
      ) {
        await correr(tester, 0.1);
      }
      final fato = comPrefixo('letreiro_conquista');
      expect(fato, findsOneWidget);
      await correr(tester, 3);
      final antes = tester.getTopLeft(fato).dx;
      await correr(tester, 1);
      expect(
        tester.getTopLeft(fato).dx,
        closeTo(antes - LetreiroDaBolsa.velocidade, 6),
      );
      await tester.tap(k('mercado_pausar'));
      await correr(tester, 0.2);
      final parado = tester.getTopLeft(fato).dx;
      await correr(tester, 1);
      expect(tester.getTopLeft(fato).dx, parado);
      await tester.tapAt(tester.getTopLeft(fato) + const Offset(20, 16));
      await correr(tester, 0.2);
      expect(
        tester.widget<Text>(k('bolsa_msg')).data,
        contains('tomaram Arábia Saudita: petróleo +18%'),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('tocar no gráfico diz o que está mexendo no preço', (
    tester,
  ) async {
    final s = await noMercado(tester), p = s.partida;
    await tester.tap(k('mercado_pausar'));
    await tester.tap(k('grafico_petroleo'));
    await correr(tester, 0.2);
    String texto() => tester.widget<Text>(k('bolsa_msg')).data!;
    expect(texto(), 'Petróleo (normal: \$6): nada mexe no preço agora.');
    p.bolsa.oferta[Recurso.petroleo.index] = 1.3;
    await tester.tap(k('grafico_petroleo'));
    await correr(tester, 0.2);
    expect(texto(), 'Petróleo (normal: \$6): guerra nos produtores +30%.');
  });

  testWidgets(
    'o escudo conta os segundos do ataque e leva ao mapa; em paz, só explica',
    (tester) async {
      final s = await noMercado(tester), p = s.partida;
      await tester.tap(k('mercado_ataque'));
      await correr(tester, 0.2);
      expect(find.textContaining('Nenhum ataque'), findsOneWidget);
      // um rival manda aviões ao Brasil
      final dele = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
      p.estado[dele].tropas = 30;
      p.enviar([dele], bra, 1);
      await correr(tester, 0.3);
      final falta = p.ataquesA(kJogador).first.restante.ceil();
      expect(
        find.descendant(of: k('mercado_ataque'), matching: find.text('$falta')),
        findsOneWidget,
      );
      await tester.tap(k('mercado_ataque'));
      await correr(tester, 0.5);
      expect(k('fechar_mercado'), findsNothing);
    },
  );

  testWidgets(
    'Trocas: quem sai da mesa deixa o lugar apagado, as outras linhas não se mexem, e a '
    'próxima entra nele',
    (tester) async {
      final s = await noMercado(tester, aba: 'aba_trocas');
      final p = s.partida, eco = p.eco!;
      for (final f in [1, 2, 3]) {
        eco.dinheiro[f] = 900;
      }
      int poe(int f, int paga) {
        expect(
          p.publicarProposta(
            f,
            Oferta(ItemMercado.dinheiro, paga),
            const Oferta(ItemMercado.fabrica, 1),
          ),
          RespostaMercado.publicada,
        );
        return eco.propostas.last.id;
      }

      final a = poe(1, 60), b = poe(2, 61);
      await correr(tester, 1.5);
      final lugarA = tester.getRect(k('proposta_$a')),
          lugarB = tester.getRect(k('proposta_$b'));
      expect(lugarB.top, greaterThan(lugarA.top));
      // a de cima sai da mesa
      p.retirarProposta(a, 1);
      await correr(tester, 0.3);
      expect(k('proposta_$a'), findsNothing);
      expect(find.text('saiu da mesa'), findsOneWidget);
      expect(tester.getRect(k('proposta_$b')), lugarB);
      // enquanto está apagada, quem chega vai para o fim
      final c = poe(3, 62);
      await correr(tester, 0.3);
      expect(tester.getRect(k('proposta_$c')).top, greaterThan(lugarB.top));
      await correr(tester, 3);
      expect(tester.getRect(k('proposta_$b')), lugarB);
      // depois, o lugar é de quem vier
      final d = poe(1, 63);
      await correr(tester, 0.3);
      expect(tester.getRect(k('proposta_$d')), lugarA);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a troca que os outros fecham aparece como fechada no lugar dela',
    (tester) async {
      final s = await noMercado(tester, aba: 'aba_trocas');
      final p = s.partida, eco = p.eco!;
      eco.dinheiro[1] = eco.dinheiro[2] = 900;
      final dela = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 2);
      expect(p.evoluir(dela, Evolucao.fabrica, 2), isTrue);
      eco.nivelEm[Evolucao.fabrica]![dela] =
          -100; // um nível novo espera 60 s para mudar de mãos
      p.publicarProposta(
        1,
        const Oferta(ItemMercado.dinheiro, 120),
        const Oferta(ItemMercado.fabrica, 1),
      );
      final x = eco.propostas.single.id;
      await correr(tester, 0.3);
      expect(p.aceitarProposta(x, 2), RespostaMercado.trocou);
      await correr(tester, 0.3);
      expect(find.text('fechada'), findsOneWidget);
      expect(eco.fechadas.single.com, 2);
    },
  );

  testWidgets('Investir: os dividendos juntam à vista e caem na conta', (
    tester,
  ) async {
    final s = await noMercado(tester, aba: 'aba_investir');
    final p = s.partida;
    p.eco!.dinheiro[kJogador] = 2000;
    for (var i = 0; i < 4; i++) {
      await tester.tap(k('comprar_acoes_petroleira'));
      await correr(tester, 0.1);
    }
    expect(k('dividendos'), findsOneWidget);
    final falta = p.bolsa.proximoDividendo - p.tempo;
    expect(falta, inInclusiveRange(50, 60));
    await tester.tap(k('dividendos'));
    await correr(tester, 0.2);
    expect(
      find.textContaining('Os dividendos caem na conta em 0:5'),
      findsOneWidget,
    );
    p.bolsa.proximoDividendo = p.tempo + 1;
    await correr(tester, 1.3);
    expect(p.bolsa.noticias.last.tipo, TipoNoticia.dividendos);
    expect(tester.widget<Text>(k('dinheiro_mexeu')).data, startsWith('+\$'));
  });

  testWidgets(
    'convite de aliança aparece por cima do Mercado; responder volta a andar',
    (tester) async {
      final s = await noMercado(tester), p = s.partida;
      p.pedido = PedidoAlianca(1, p.tempo + 20);
      await correr(tester, 0.5);
      expect(s.pausado, isTrue);
      expect(find.text('Recusar').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Recusar'));
      await correr(tester, 0.5);
      expect(p.pedido, isNull);
      expect(s.pausado, isFalse);
      expect(k('fechar_mercado'), findsOneWidget, reason: 'segue no Mercado');
    },
  );

  testWidgets(
    'a partida que acaba com o Mercado aberto fecha a janela e mostra o placar',
    (tester) async {
      final s = await noMercado(tester), p = s.partida;
      for (final i in mundo.jogaveis) {
        p.estado[i].dono = kJogador;
      }
      p.recontarParaTeste();
      await correr(tester, 1.5);
      expect(p.acabou, isTrue);
      expect(k('fechar_mercado'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    },
  );

  testWidgets(
    'com o Mercado aberto, as notícias ficam no letreiro: nada espera na linha do mapa',
    (tester) async {
      final s = await noMercado(tester), p = s.partida;
      p.bolsa.noticias.add(
        Noticia(
          TipoNoticia.conquista,
          p.tempo + 0.01,
          recurso: Recurso.petroleo,
          territorio: sau,
          faccao: 1,
          valor: 0.3,
        ),
      );
      await correr(tester, 1);
      await tester.tap(k('fechar_mercado'));
      await correr(tester, 3);
      expect(k('noticia'), findsNothing);
    },
  );
}
