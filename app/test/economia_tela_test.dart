import 'package:conquista_mundo/features/jogo/como_jogar_economia.dart';
import 'package:conquista_mundo/features/jogo/jogo_screen.dart';
import 'package:conquista_mundo/game/partida.dart';
import 'package:conquista_mundo/services/recordes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ajuda.dart';

/// A tela do modo Economia (fases 1 e 2 do plano; skill `modo-economia`): dinheiro e dívida no topo,
/// banco, evoluções pelo botão ⬆, avisos da dívida, fim pela 3ª falta e painel de jogadores.
void main() {
  final mundo = carregarMundoDeTeste();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final bra = idx(mundo, 'BRA');

  Future<void> bomba(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Abre o Economia e começa no Brasil, como o jogador faz.
  Future<JogoScreenState> comecar(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 800);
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
    s.partida.iaAtiva = false;
    s.partida.diplomaciaAtiva = false;
    await tester.tapAt(s.telaDe(bra));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const Key('comecar')));
    await tester.pump(const Duration(milliseconds: 100));
    return s;
  }

  testWidgets(
    'o dinheiro aparece no topo; o toque abre o banco, que empresta e recebe',
    (tester) async {
      final s = await comecar(tester);
      final eco = s.partida.eco!;
      expect(find.byKey(const Key('dinheiro')), findsOneWidget);
      expect(find.byKey(const Key('divida')), findsNothing);
      await tester.tap(find.byKey(const Key('caixa')));
      await bomba(tester);
      expect(s.pausado, isTrue, reason: 'o banco pausa como as melhorias');
      final limite = s.partida.limiteEmprestimo(kJogador);
      expect(limite, greaterThan(0));
      await tester.tap(find.byKey(const Key('pegar_emprestimo')));
      await bomba(tester);
      expect(eco.divida[kJogador]!.devido, closeTo(limite * 1.2, 1e-9));
      expect(find.byKey(const Key('banco_divida')), findsOneWidget);
      await tester.tap(find.byKey(const Key('renovar_divida')));
      await bomba(tester);
      expect(eco.divida[kJogador]!.renovar, isTrue);
      expect(find.byKey(const Key('vai_renovar')), findsOneWidget);
      eco.dinheiro[kJogador] = 1000;
      await tester.tap(find.byKey(const Key('renovar_divida')));
      await bomba(tester);
      await tester.tap(find.byKey(const Key('pagar_divida')));
      await bomba(tester);
      expect(eco.divida[kJogador], isNull);
      expect(find.text('Dívida paga!'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close).last);
      await bomba(tester);
      expect(find.byKey(const Key('divida')), findsNothing);
    },
  );

  testWidgets(
    'com um país marcado, o ⬆ abre as evoluções e compra com dinheiro, não com aviões',
    (tester) async {
      final s = await comecar(tester);
      final eco = s.partida.eco!;
      await tester.tapAt(s.telaDe(bra));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(const Key('melhorar')));
      await bomba(tester);
      for (final ev in Evolucao.values) {
        expect(find.byKey(Key('evolucao_${ev.name}')), findsOneWidget);
      }
      expect(find.byKey(const Key('melhoria_fortaleza')), findsNothing);
      eco.dinheiro[kJogador] = 50;
      await tester.tap(find.byKey(const Key('evolucao_fabrica')));
      await bomba(tester);
      expect(find.textContaining('Dinheiro insuficiente'), findsOneWidget);
      expect(find.text('Faltam \$70'), findsOneWidget, reason: 'no cartão');
      expect(
        find.descendant(
          of: find.byKey(const Key('nivel_fabrica')),
          matching: find.text('0'),
        ),
        findsOneWidget,
      );
      eco.dinheiro[kJogador] = 500;
      final tropas = s.partida.estado[bra].tropas;
      await tester.tap(find.byKey(const Key('evolucao_fabrica')));
      await bomba(tester);
      expect(eco.nivel(Evolucao.fabrica, bra), 1);
      expect(eco.dinheiro[kJogador], closeTo(500 - 120, 1e-9));
      expect(s.partida.estado[bra].tropas, tropas);
      expect(find.text('Fábrica nível 1 comprada!'), findsOneWidget);
      // v0.21.2: o nível num círculo à direita, o preço diz de qual nível é, e o cartão confirma
      // por 2 s
      expect(
        find.descendant(
          of: find.byKey(const Key('nivel_fabrica')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('pelo 2º nível', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Confirmado: 1º nível'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2100));
      expect(find.byKey(const Key('confirmado_fabrica')), findsNothing);
      expect(find.byKey(const Key('evolucao_fabrica')), findsOneWidget);
    },
  );

  testWidgets(
    'sem dinheiro no vencimento a dívida renova com aviso; na 2ª falta avisa que é a última',
    (tester) async {
      final s = await comecar(tester);
      final eco = s.partida.eco!;
      eco.dinheiro[kJogador] = 0;
      eco.divida[kJogador] = Divida(120, s.partida.tempo + 0.2)..faltas = 1;
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(eco.divida[kJogador]!.faltas, 2);
      expect(eco.divida[kJogador]!.devido, closeTo(120 * 1.6, 1e-9));
      expect(find.byKey(const Key('aviso_divida')), findsOneWidget);
      expect(find.textContaining('Última chance'), findsOneWidget);
      expect(find.byKey(const Key('divida')), findsOneWidget);
    },
  );

  testWidgets(
    'a 3ª falta termina o jogo com "Dívida impagável" e entra nos recordes como Economia',
    (tester) async {
      final s = await comecar(tester);
      final eco = s.partida.eco!;
      eco.dinheiro[kJogador] = 0;
      eco.divida[kJogador] = Divida(268.8, s.partida.tempo + 0.2)..faltas = 2;
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(s.partida.resultado, Resultado.derrota);
      await bomba(tester);
      expect(find.text('Dívida impagável: você perdeu'), findsOneWidget);
      final recordes = (await tester.runAsync(Recordes.carregar))!;
      expect(recordes.single.modo, 'economia');
      expect(recordes.single.vitoria, isFalse);
    },
  );

  testWidgets(
    'o painel de jogadores mostra a legenda das evoluções e o dinheiro de cada um',
    (tester) async {
      final s = await comecar(tester);
      s.partida.eco!.dinheiro[1] = 321;
      await tester.tap(find.byKey(const Key('jogadores')));
      await bomba(tester);
      expect(find.byKey(const Key('legenda_tipos')), findsOneWidget);
      expect(find.textContaining('Evoluções:'), findsOneWidget);
      expect(find.textContaining('Fortaleza'), findsNothing);
      expect(find.byKey(const Key('dinheiro_1')), findsOneWidget);
      // no placar (J-B, v0.24.0) o $ é um ícone ao lado do número
      expect(find.textContaining('321 +'), findsOneWidget);
    },
  );

  testWidgets(
    'o ⬆ fica sempre no topo: sem país marcado dá a dica; marcado, abre as evoluções',
    (tester) async {
      final s = await comecar(tester);
      expect(
        find.byKey(const Key('dica')),
        findsOneWidget,
        reason: 'dica do começo',
      );
      expect(find.byKey(const Key('melhorar')), findsOneWidget);
      await tester.tap(find.byKey(const Key('melhorar')));
      await bomba(tester);
      expect(find.byKey(const Key('evolucao_fabrica')), findsNothing);
      expect(
        find.textContaining('Toque num país seu primeiro'),
        findsOneWidget,
      );
      await tester.tapAt(s.telaDe(bra));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(const Key('melhorar')));
      await bomba(tester);
      expect(find.byKey(const Key('evolucao_fabrica')), findsOneWidget);
    },
  );

  testWidgets(
    'Mercado (layout A do dono, v0.21.4): montar com os ícones, o seu ganho no selo, as IAs pelo '
    'símbolo, pôr na mesa, ver de onde saem os aviões e retirar; o jogo pausa',
    (tester) async {
      final s = await comecar(tester);
      final p = s.partida, eco = p.eco!;
      eco.dinheiro[kJogador] = 500;
      await tester.tap(find.byKey(const Key('mercado')));
      await bomba(tester);
      expect(s.pausado, isTrue);
      expect(find.textContaining('Nenhuma proposta agora'), findsOneWidget);
      Finder selo(String k) =>
          find.descendant(of: find.byKey(Key(k)), matching: find.byType(Text));
      String texto(Finder f) => tester.widget<Text>(f).data!;
      // padrão: dou $160, quero 1 Fábrica. Sem Fábrica, ela vira o seu 1º nível, que custaria $120
      // construir: perde $40 (custo de reposição)
      expect(texto(selo('ganho_proposta')), '−\$40');
      expect(
        texto(find.byKey(const Key('detalhe_proposta'))),
        'vira o 1º nível de Fábrica em Brasil',
      );
      eco.niveis[Evolucao.fabrica]![bra] = 1;
      await tester.tap(find.byKey(const Key('da_menos')));
      await tester.pump();
      // dá $140 por um nível que custaria $240
      expect(texto(selo('ganho_proposta')), '+\$100');
      expect(
        texto(find.byKey(const Key('detalhe_proposta'))),
        'vira o 2º nível de Fábrica em Brasil',
      );
      await tester.tap(find.byKey(const Key('da_mais')));
      await tester.pump();
      eco.niveis[Evolucao.fabrica]![bra] = 0;
      // conferência: nenhuma IA tem Fábrica ainda
      await tester.tap(find.byKey(const Key('da_menos')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('da_mais')));
      await tester.pump();
      expect(
        texto(find.byKey(const Key('quem_aceita'))),
        'Nenhuma IA tem 1 nível de Fábrica para dar agora.',
      );
      final ia = p.mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
      eco.niveis[Evolucao.fabrica]![ia] = 1;
      // $120 < $138 (120 × 1,15): a IA 1 aparece apagada com o preço dela
      for (var k = 0; k < 2; k++) {
        await tester.tap(find.byKey(const Key('da_menos')));
        await tester.pump();
      }
      expect(
        find.descendant(
          of: find.byKey(const Key('ia_1')),
          matching: find.text('\$138'),
        ),
        findsOneWidget,
      );
      for (var k = 0; k < 2; k++) {
        await tester.tap(find.byKey(const Key('da_mais')));
        await tester.pump();
      }
      expect(
        find.descendant(
          of: find.byKey(const Key('ia_1')),
          matching: find.text('aceita'),
        ),
        findsOneWidget,
      );
      eco.niveis[Evolucao.fabrica]![ia] = 0;
      await tester.tap(find.byKey(const Key('quer_avioes')));
      await tester.pump();
      expect(
        find.textContaining('Só um aliado faz essa troca'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('quer_fabrica')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('da_mais')));
      await tester.pump();
      expect(find.text('\$180'), findsOneWidget);
      await tester.tap(find.byKey(const Key('publicar_proposta')));
      await bomba(tester);
      final x = eco.propostas.single;
      expect(
        (x.de, x.da.item, x.da.qtd, x.quer.item),
        (kJogador, ItemMercado.dinheiro, 180, ItemMercado.fabrica),
      );
      expect(find.byKey(Key('proposta_${x.id}')), findsOneWidget);
      expect(texto(selo('ganho_${x.id}')), '−\$60', reason: '180 por 120');
      expect(find.byKey(Key('prazo_${x.id}')), findsOneWidget);
      await tester.tap(find.byKey(Key('retirar_${x.id}')));
      await bomba(tester);
      expect(eco.propostas, isEmpty);
      // aviões: você pode dar a metade do país com mais aviões; a tela diz de onde saem
      p.estado[bra].tropas = 40;
      await tester.tap(find.byKey(const Key('da_avioes')));
      await tester.pump();
      expect(
        find.descendant(
          of: find.byKey(const Key('mercado_avioes')),
          matching: find.text('20'),
        ),
        findsOneWidget,
      );
      expect(
        texto(find.byKey(const Key('detalhe_proposta'))),
        'vira o 1º nível de Fábrica em Brasil · saem de Brasil 20',
      );
      await tester.tap(find.byKey(const Key('publicar_proposta')));
      await bomba(tester);
      final y = eco.propostas.single;
      expect(
        find.descendant(
          of: find.byKey(Key('linha2_${y.id}')),
          matching: find.text('Brasil 20'),
        ),
        findsOneWidget,
      );
      // as regras ficam no ?
      await tester.tap(find.byKey(const Key('regras_mercado')));
      await bomba(tester);
      expect(find.byKey(const Key('regras_mercado_texto')), findsOneWidget);
      expect(
        find.textContaining('2 países com mais aviões', findRichText: true),
        findsWidgets,
      );
    },
  );

  testWidgets(
    'Mercado: a proposta da IA aparece no número do botão e o jogador aceita; o aviso confirma',
    (tester) async {
      final s = await comecar(tester);
      final p = s.partida, eco = p.eco!;
      eco.p = const ParametrosEconomia(chanceProporIA: 1, inicioPropostasIA: 0);
      final ia = p.mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
      eco.niveis[Evolucao.infra]![ia] = 2;
      // o seu 2º nível: o próximo (o 3º, $320) é o que a Infraestrutura dela vira em Brasil
      eco.niveis[Evolucao.infra]![bra] = 2;
      eco.divida[1] = Divida(500, p.tempo + 100); // aperto: a IA vende nível
      eco.dinheiro[1] = 0;
      // a IA só propõe o que você tem para dar
      eco.dinheiro[kJogador] = 1000;
      p.mercadoIAParaTeste(1);
      final x = eco.propostas.single;
      expect(x.da.item, ItemMercado.infra);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('aviso_mercado')), findsOneWidget);
      expect(
        find.text('1'),
        findsWidgets,
        reason: 'número no botão do Mercado',
      );
      await tester.tap(find.byKey(const Key('mercado')));
      await bomba(tester);
      expect(
        find.descendant(
          of: find.byKey(Key('ganho_${x.id}')),
          matching: find.text('+\$68'),
        ),
        findsOneWidget,
        reason: 'vale \$320 para você, paga \$252',
      );
      await tester.tap(find.byKey(Key('aceitar_${x.id}')));
      await bomba(tester);
      expect(eco.nivel(Evolucao.infra, bra), 3);
      expect(eco.nivel(Evolucao.infra, ia), 1);
      // + a renda dos poucos quadros antes do Mercado pausar
      expect(eco.dinheiro[kJogador], closeTo(1000 - x.quer.qtd, 1));
      // a IA perde o 2º nível ($160; pede no mínimo × 1,15 = $184) e para você ele vira o 3º
      // ($320): divide o ganho ao meio, $252
      expect(x.quer.qtd, 252);
      expect(find.textContaining('Troca feita'), findsOneWidget);
    },
  );

  testWidgets(
    'o ? abre o guia "Como jogar o Economia" (pausa o jogo) e o guia vai até o fim sem estourar',
    (tester) async {
      final s = await comecar(tester);
      await tester.tap(find.byKey(const Key('como_jogar')));
      await bomba(tester);
      expect(s.pausado, isTrue);
      expect(find.byKey(const Key('como_jogar_economia')), findsOneWidget);
      expect(find.text('O básico'), findsOneWidget);
      // números do guia vêm dos parâmetros, com vírgula e centavos (a lista só monta o que está
      // perto da tela: rolar até cada um)
      for (final t in ['×1,25, ×1,5, ×1,75', '\$2,10, \$2,30, \$2,60']) {
        final f = find.textContaining(t, findRichText: true);
        await tester.scrollUntilVisible(
          f,
          300,
          scrollable: find.byType(Scrollable).last,
        );
        expect(f, findsOneWidget);
      }
      await tester.scrollUntilVisible(
        find.text('Um roteiro para começar'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Um roteiro para começar'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await bomba(tester);
      expect(find.byKey(const Key('como_jogar')), findsOneWidget);
    },
  );

  test('tabela do guia: quanto tempo cada evolução leva para se pagar', () {
    const p = ParametrosEconomia();
    // Fábrica 1 num Comum: 120 / (1 × 0,25 × 2,30 + 0,20) = 155 s
    expect(
      minutosParaSePagar(p, Evolucao.fabrica, TipoTerritorio.comum, 1),
      closeTo(2.58, 0.01),
    );
    // Educação 1 numa Potência: 100 / (1,5 × 0,35 + 1,3 × 0,10 × 2,30) + 30 s de rampa
    expect(
      minutosParaSePagar(p, Evolucao.educacao, TipoTerritorio.potencia, 1),
      closeTo(2.52, 0.01),
    );
    // cada nível custa o dobro e rende o mesmo: leva o dobro
    expect(
      minutosParaSePagar(p, Evolucao.fabrica, TipoTerritorio.potencia, 3),
      closeTo(
        4 * minutosParaSePagar(p, Evolucao.fabrica, TipoTerritorio.potencia, 1),
        1e-9,
      ),
    );
  });
}
