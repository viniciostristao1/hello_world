import 'package:conquista_mundo/features/jogo/como_jogar_economia.dart';
import 'package:conquista_mundo/features/jogo/estilo_jogo.dart';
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

  /// Espera a linha de mensagens (v0.36.0) chegar na mensagem [chave].
  Future<void> esperarRecado(WidgetTester tester, String chave) async {
    for (var k = 0; k < 120 && !tester.any(find.byKey(Key(chave))); k++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(Key(chave)), findsOneWidget);
  }

  /// Abre o Economia e começa no Brasil, como o jogador faz.
  Future<JogoScreenState> comecar(
    WidgetTester tester, {
    Size tela = const Size(1600, 800),
  }) async {
    tester.view.physicalSize = tela;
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
      // nada cobre a linha (v0.38.1): o botão dela acende por 2 s
      Color borda() {
        final c = tester.widget<Container>(
          find.byKey(const Key('botao_fabrica')),
        );
        return ((c.decoration! as BoxDecoration).border! as Border).top.color;
      }

      expect(find.text('faltam \$94'), findsOneWidget, reason: 'no botão');
      expect(borda(), kLaranja);
      await tester.pump(const Duration(milliseconds: 2100));
      expect(borda(), isNot(kLaranja));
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
      expect(eco.dinheiro[kJogador], closeTo(500 - 144, 1e-9));
      expect(s.partida.estado[bra].tropas, tropas);
      expect(find.text('Fábrica nível 1 comprada!'), findsOneWidget);
      // v0.21.2: o nível num círculo à direita, e o preço diz de qual nível é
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
    },
  );

  testWidgets(
    'comprado um nível, a trilha anda e nada cobre a linha (pedido do dono, 01/01/2027); trocar '
    'de país com as setas não a faz andar',
    (tester) async {
      final s = await comecar(tester);
      final p = s.partida;
      final outro = p.mundo.jogaveis.firstWhere((i) => i != bra);
      p.estado[outro].dono = kJogador;
      p.recontarParaTeste();
      p.eco!.dinheiro[kJogador] = 900;
      await tester.tapAt(s.telaDe(bra));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(const Key('melhorar')));
      await bomba(tester);
      Finder na(Type tipo) => find.descendant(
        of: find.byKey(const Key('evolucao_fabrica')),
        matching: find.byType(tipo),
      );
      // quanto cada uma das duas ligações está cheia, e quantos níveis têm ✓
      List<double?> ligas() => [
        for (final f in tester.widgetList<FractionallySizedBox>(
          na(FractionallySizedBox),
        ))
          f.widthFactor,
      ];
      int feitos() => tester
          .widgetList<Icon>(na(Icon))
          .where((i) => i.icon == Icons.check)
          .length;
      expect(ligas(), [0, 0]);
      expect(feitos(), 0);
      await tester.tap(find.byKey(const Key('evolucao_fabrica')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(ligas().first, inExclusiveRange(0, 1), reason: 'no caminho');
      await tester.pump(const Duration(milliseconds: 500));
      expect(ligas(), [1, 0]);
      expect(feitos(), 1);
      expect(find.textContaining('Confirmado'), findsNothing);
      expect(find.text('Fábrica nível 1 comprada!'), findsOneWidget);
      await tester.tap(find.byKey(const Key('evoluir_proximo')));
      await tester.pump();
      expect(ligas(), [0, 0], reason: 'já no nível do outro país');
      await tester.tap(find.byKey(const Key('evoluir_proximo')));
      await tester.pump();
      expect(ligas(), [1, 0], reason: 'de volta');
    },
  );

  testWidgets(
    'Evoluir em trilha (v0.31.0): 3 níveis por evolução, o atual aceso, cabe numa tela '
    'pequena e o botão explica quanto falta',
    (tester) async {
      final s = await comecar(tester, tela: const Size(1280, 680));
      final eco = s.partida.eco!;
      eco.niveis[Evolucao.infra]![bra] = 1;
      eco.dinheiro[kJogador] = 150;
      await tester.tapAt(s.telaDe(bra));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(const Key('melhorar')));
      await bomba(tester);
      expect(tester.takeException(), isNull, reason: 'sem estouro de layout');
      // ganho acumulado de cada nível na trilha (25%, 50%, 75% na Fábrica)
      expect(find.text('+25%'), findsWidgets);
      expect(find.text('+75%'), findsWidgets);
      expect(
        find.text('+105%'),
        findsOneWidget,
        reason: 'Educação: 35% por nível',
      );
      expect(
        find.textContaining('pelo 2º nível', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.text('faltam \$42'),
        findsOneWidget,
        reason: 'Infra 2º nível custa 192',
      );
      expect(
        find.text('EVOLUIR'),
        findsNWidgets(2),
        reason: 'Fábrica (144) e Educação (120)',
      );
    },
  );

  testWidgets(
    'o 2º empréstimo (v0.25.0): com o 1º aberto, o banco oferece mais, a 40%; com os dois, cada '
    'um tem a sua linha, o cartão e o topo mostram o total, e o botão de pegar fica apagado e explica',
    (tester) async {
      final s = await comecar(tester);
      final p = s.partida, eco = p.eco!;
      await tester.tap(find.byKey(const Key('caixa')));
      await bomba(tester);
      expect(
        find.textContaining('Até 2 ao mesmo tempo', findRichText: true),
        findsOneWidget,
      );
      final l1 = p.limiteEmprestimo(kJogador);
      await tester.tap(find.byKey(const Key('pegar_emprestimo')));
      await bomba(tester);
      final l2 = p.limiteEmprestimo(kJogador);
      expect(l2, (p.rendaDe(kJogador) * 30).floorToDouble());
      expect(find.textContaining('PEGAR MAIS'), findsOneWidget);
      expect(find.textContaining('juros de 40%'), findsOneWidget);
      await tester.tap(find.byKey(const Key('pegar_segundo')));
      await bomba(tester);
      expect(eco.segunda[kJogador]!.devido, closeTo(l2 * 1.4, 1e-9));
      final total = l1 * 1.2 + l2 * 1.4;
      expect(p.devidoTotal(kJogador), closeTo(total, 1e-9));
      expect(find.byKey(const Key('banco_divida')), findsOneWidget);
      expect(find.byKey(const Key('banco_divida_2')), findsOneWidget);
      expect(find.textContaining('1º EMPRÉSTIMO'), findsOneWidget);
      expect(find.textContaining('2º EMPRÉSTIMO'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('cartao_banco')),
          matching: find.textContaining('DEVE'),
        ),
        findsOneWidget,
      );
      // com os dois: fica à vista, apagado, e tocado explica
      expect(find.text('MÁXIMO: 2 EMPRÉSTIMOS'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('pegar_segundo')));
      await tester.tap(find.byKey(const Key('pegar_segundo')));
      await bomba(tester);
      expect(find.textContaining('Já são 2 empréstimos'), findsOneWidget);
      expect(eco.emprestimos[kJogador], 2);
      // renovar e pagar cada um pelo seu botão
      await tester.ensureVisible(find.byKey(const Key('renovar_divida_2')));
      await tester.tap(find.byKey(const Key('renovar_divida_2')));
      await bomba(tester);
      expect(eco.segunda[kJogador]!.renovar, isTrue);
      expect(eco.divida[kJogador]!.renovar, isFalse);
      expect(find.byKey(const Key('vai_renovar_2')), findsOneWidget);
      eco.dinheiro[kJogador] = 1000;
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('pagar_divida_2')));
      await tester.tap(find.byKey(const Key('pagar_divida_2')));
      await bomba(tester);
      expect(eco.segunda[kJogador], isNull);
      expect(eco.divida[kJogador], isNotNull);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byIcon(Icons.close).last);
      await bomba(tester);
      // o topo: o que falta (só o 1º agora) e o vencimento
      expect(
        tester.widget<Text>(find.byKey(const Key('divida'))).data,
        startsWith('Deve \$${(l1 * 1.2).floor()}'),
      );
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
      await esperarRecado(tester, 'aviso_divida');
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

  testWidgets('Mercado (layout A do dono, v0.21.4; preço de mercado na v0.28.0): montar com os ícones, o '
      'selo contra o mercado, as IAs pelo símbolo, pôr na mesa, reservar, ajustar, ver de onde '
      'saem os aviões e retirar; o jogo pausa', (tester) async {
    final s = await comecar(tester);
    final p = s.partida, eco = p.eco!;
    eco.dinheiro[kJogador] = 500;
    await tester.tap(find.byKey(const Key('mercado')));
    await bomba(tester);
    await tester.tap(find.byKey(const Key('aba_trocas')));
    await bomba(tester);
    expect(s.pausado, isTrue);
    expect(find.textContaining('Nenhuma proposta agora'), findsOneWidget);
    Finder selo(String k) =>
        find.descendant(of: find.byKey(Key(k)), matching: find.byType(Text));
    String texto(Finder f) => tester.widget<Text>(f).data!;
    // padrão: dinheiro por 1 Fábrica, com o preço posto sozinho: sem Fábrica, ela vira o seu 1º
    // nível, que custaria $144 construir: no mercado, 144 × 0,85 = $122,40 → $123
    expect(find.text('\$123'), findsOneWidget);
    expect(texto(selo('ganho_proposta')), 'justo');
    expect(
      texto(find.byKey(const Key('detalhe_proposta'))),
      'vira o 1º nível em Brasil: \$21 a menos que construir',
    );
    expect(
      [
        for (final t in tester.widgetList<Text>(selo('precos_mercado'))) t.data,
      ],
      ['\$2,00', '85%', '85%'],
    );
    // o − e o + ficam na mesma linha dos ícones (pedido do dono, v0.25.0)
    for (final lado in ['da', 'quer']) {
      final yIcone = tester.getCenter(find.byKey(Key('${lado}_avioes'))).dy;
      final yQtd = tester.getCenter(find.byKey(Key('${lado}_qtd'))).dy;
      expect((yIcone - yQtd).abs(), lessThan(2), reason: lado);
    }
    final yMais = tester.getCenter(find.byKey(const Key('da_mais'))).dy;
    expect(
      (tester.getCenter(find.byKey(const Key('da_avioes'))).dy - yMais).abs(),
      lessThan(2),
    );
    eco.niveis[Evolucao.fabrica]![bra] = 1;
    await tester.tap(find.byKey(const Key('da_menos')));
    await tester.pump();
    // dá $113 por um nível que vale $244,80 no mercado (o seu 2º: 288 × 0,85)
    expect(texto(selo('ganho_proposta')), '54%');
    expect(find.byIcon(Icons.thumb_up), findsOneWidget);
    expect(
      texto(find.byKey(const Key('detalhe_proposta'))),
      'vira o 2º nível em Brasil: \$175 a menos que construir',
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
      'Ninguém tem 1 nível de Fábrica para dar agora.',
    );
    final ia = p.mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
    eco.niveis[Evolucao.fabrica]![ia] = 1;
    // $123 < $166 (ela perde o 1º dela: 144 × 1,15): a IA 1 aparece apagada com o preço dela
    await tester.tap(find.byKey(const Key('da_menos')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('da_mais')));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byKey(const Key('ia_1')),
        matching: find.text('\$166'),
      ),
      findsOneWidget,
    );
    // o toque nela põe o preço dela; o botão passa a trocar na hora (v0.35.0)
    expect(find.text('Pôr na mesa'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('ia_1')));
    await tester.tap(find.byKey(const Key('ia_1')));
    await tester.pump();
    expect(texto(find.byKey(const Key('da_qtd'))), '\$166');
    expect(find.text('Trocar agora'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('ia_1')),
        matching: find.text('aceita'),
      ),
      findsOneWidget,
    );
    eco.niveis[Evolucao.fabrica]![ia] = 0;
    await tester.ensureVisible(find.byKey(const Key('da_avioes')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('quer_avioes')));
    await tester.pump();
    expect(find.textContaining('Só um aliado faz essa troca'), findsOneWidget);
    // 20 aviões a $2 no mercado: o preço vai para $40
    expect(find.text('\$40'), findsOneWidget);
    await tester.tap(find.byKey(const Key('quer_fabrica')));
    await tester.pump();
    expect(find.text('\$123'), findsOneWidget);
    await tester.tap(find.byKey(const Key('da_mais')));
    await tester.pump();
    expect(find.text('\$133'), findsOneWidget);
    await tester.tap(find.byKey(const Key('publicar_proposta')));
    await bomba(tester);
    final x = eco.propostas.single;
    expect(
      (x.de, x.da.item, x.da.qtd, x.quer.item),
      (kJogador, ItemMercado.dinheiro, 133, ItemMercado.fabrica),
    );
    expect(find.byKey(Key('proposta_${x.id}')), findsOneWidget);
    expect(
      texto(selo('ganho_${x.id}')),
      '8%',
      reason: '133 por 122,40',
    );
    // cada proposta numa linha só: o ganho, o tempo e os botões lado a lado
    final altura = tester.getSize(find.byKey(Key('proposta_${x.id}'))).height;
    expect(altura, lessThan(56));
    expect(
      find.descendant(
        of: find.byKey(Key('ganho_${x.id}')),
        matching: find.byIcon(Icons.thumb_down),
      ),
      findsOneWidget,
    );
    expect(find.byKey(Key('prazo_${x.id}')), findsOneWidget);
    // o dinheiro fica reservado: sai do "livre" e aparece com o cadeado
    expect(
      find.descendant(
        of: find.byKey(const Key('mercado_reserva')),
        matching: find.text('\$133'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('\$367'),
      ),
      findsOneWidget,
      reason: 'o dinheiro livre, no alto da janela',
    );
    // ajustar: vai ao preço de mercado, com o mesmo prazo
    await tester.tap(find.byKey(Key('ajustar_${x.id}')));
    await tester.pump();
    expect(eco.propostas.single.da.qtd, 123);
    expect(eco.propostas.single.expira, x.expira);
    expect(texto(selo('ganho_${x.id}')), 'justo');
    expect(
      tester.widget<IconButton>(find.byKey(Key('ajustar_${x.id}'))).onPressed,
      isNull,
      reason: 'já no mercado: apagado',
    );
    await tester.tap(find.byKey(Key('retirar_${x.id}')));
    await bomba(tester);
    expect(eco.propostas, isEmpty);
    // aviões por dinheiro (o caso dos prints do dono): o preço acompanha os aviões, e o pedido
    // para no máximo que uma IA pagaria. Você pode dar a metade do país com mais aviões.
    p.estado[bra].tropas = 80;
    await tester.tap(find.byKey(const Key('quer_dinheiro')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('da_avioes')));
    await tester.pump();
    expect(find.text('20/40'), findsOneWidget, reason: 'dá 20 dos 40 que pode');
    expect(find.text('\$40'), findsOneWidget, reason: '20 aviões a \$2');
    expect(texto(selo('ganho_proposta')), 'justo');
    expect(
      texto(find.byKey(const Key('detalhe_proposta'))),
      'saem de Brasil 20',
    );
    await tester.tap(find.byKey(const Key('da_mais')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('da_mais')));
    await tester.pump();
    expect(find.text('\$80'), findsOneWidget, reason: '40 aviões a \$2');
    expect(texto(selo('ganho_proposta')), 'justo');
    // pedir mais: até 40 × $3 ÷ 1,05 = $114, e o + apaga
    for (var k = 0; k < 6; k++) {
      await tester.tap(find.byKey(const Key('quer_mais')));
      await tester.pump();
    }
    expect(find.text('\$114'), findsOneWidget);
    expect(
      tester.widget<IconButton>(find.byKey(const Key('quer_mais'))).onPressed,
      isNull,
    );
    expect(texto(selo('ganho_proposta')), '30%');
    // menos aviões: o preço volta para o justo deles
    await tester.tap(find.byKey(const Key('da_menos')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('da_menos')));
    await tester.pump();
    expect(find.text('\$40'), findsOneWidget);
    await tester.tap(find.byKey(const Key('publicar_proposta')));
    await bomba(tester);
    final y = eco.propostas.single;
    // o toque na linha conta o resto
    await tester.tapAt(
      tester.getTopLeft(find.byKey(Key('proposta_${y.id}'))) +
          const Offset(20, 20),
    );
    await tester.pump();
    expect(
      texto(find.byKey(const Key('bolsa_msg'))),
      'Preço de mercado · saem de Brasil 20',
    );
    // as regras ficam no ?
    await tester.tap(find.byKey(const Key('regras_mercado')));
    await bomba(tester);
    expect(find.byKey(const Key('regras_mercado_texto')), findsOneWidget);
    expect(
      find.textContaining('2 países com mais aviões', findRichText: true),
      findsWidgets,
    );
    expect(
      find.textContaining('o preço se põe sozinho', findRichText: true),
      findsWidgets,
    );
  });

  testWidgets(
    'Mercado: a proposta da IA aparece no número do botão e o jogador aceita; o aviso confirma',
    (tester) async {
      final s = await comecar(tester);
      final p = s.partida, eco = p.eco!;
      eco.p = const ParametrosEconomia(chanceProporIA: 1, inicioPropostasIA: 0);
      final ia = p.mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
      eco.niveis[Evolucao.infra]![ia] = 2;
      // o seu 2º nível: o próximo (o 3º, $384) é o que a Infraestrutura dela vira em Brasil
      eco.niveis[Evolucao.infra]![bra] = 2;
      eco.divida[1] = Divida(500, p.tempo + 100); // aperto: a IA vende nível
      eco.dinheiro[1] = 0;
      // a IA só propõe o que você tem para dar
      eco.dinheiro[kJogador] = 1000;
      p.mercadoIAParaTeste(1);
      final x = eco.propostas.single;
      expect(x.da.item, ItemMercado.infra);
      await esperarRecado(tester, 'aviso_mercado');
      expect(
        find.text('1'),
        findsWidgets,
        reason: 'número no botão do Mercado',
      );
      // ela tem pressa: para você, o 3º nível, 384 × 0,85 × 0,8 = $261,12 → $262
      expect(x.aMercado, isTrue);
      expect(p.querPara(x, kJogador).qtd, 262);
      await tester.tap(find.byKey(const Key('mercado')));
      await bomba(tester);
      await tester.tap(find.byKey(const Key('aba_trocas')));
      await bomba(tester);
      expect(
        find.descendant(
          of: find.byKey(Key('ganho_${x.id}')),
          matching: find.text('20%'),
        ),
        findsOneWidget,
      );
      expect(find.text('\$262'), findsWidgets);
      // o toque na linha diz a vantagem de verdade: 384 − 262
      await tester.tapAt(
        tester.getTopLeft(find.byKey(Key('proposta_${x.id}'))) +
            const Offset(20, 20),
      );
      await tester.pump();
      expect(
        find.text(
          '20% melhor que o mercado · vira o 3º nível em Brasil: \$122 a menos que construir',
        ),
        findsOneWidget,
      );
      final antes = eco.dinheiro[kJogador];
      await tester.tap(find.byKey(Key('aceitar_${x.id}')));
      await bomba(tester);
      expect(eco.nivel(Evolucao.infra, bra), 3);
      expect(eco.nivel(Evolucao.infra, ia), 1);
      expect(eco.dinheiro[kJogador], closeTo(antes - 262, 1e-6));
      // o mínimo dela: o 2º nível que perde ($192) × 1,15 = $220,80
      expect(x.quer.qtd, 221);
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
    // Fábrica 1 num Comum: 144 / (1 × 0,25 × 2,30 + 0,20) = 186 s (v0.25.0: +20%)
    expect(
      minutosParaSePagar(p, Evolucao.fabrica, TipoTerritorio.comum, 1),
      closeTo(3.10, 0.01),
    );
    // Educação 1 numa Potência: 120 / (1,5 × 0,35 + 1,3 × 0,10 × 2,30) + 30 s de rampa
    expect(
      minutosParaSePagar(p, Evolucao.educacao, TipoTerritorio.potencia, 1),
      closeTo(2.93, 0.01),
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

  testWidgets(
    'Mercado (v0.26.0): a caixa só fica verde se alguma IA aceita; senão diz quanto pede a mais barata',
    (tester) async {
      final s = await comecar(tester);
      final p = s.partida, eco = p.eco!;
      eco.dinheiro[kJogador] = 500;
      // a IA 1 tem uma Fábrica de 1º nível para vender: pede o custo dele mais a margem
      final ia1 = p.mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
      eco.niveis[Evolucao.fabrica]![ia1] = 1;
      await tester.tap(find.byKey(const Key('mercado')));
      await bomba(tester);
      await tester.tap(find.byKey(const Key('aba_trocas')));
      await bomba(tester);
      Color cor() =>
          ((tester
                      .widget<Container>(find.byKey(const Key('conferencia')))
                      .decoration!
                  as BoxDecoration)
              .color)!;
      const verde = kCaixaVerde;
      expect(
        find.text('\$123'),
        findsOneWidget,
        reason: 'o mercado: o seu 1º nível, 144 × 0,85 = 122,40',
      );
      expect(cor(), isNot(verde));
      final pede = (144 * (1 + eco.p.margemMercado.normal) - 1e-9).ceil();
      expect(
        tester.widget<Text>(find.byKey(const Key('ninguem_aceita'))).data,
        'Ninguém aceita: a mais barata pede \$$pede.',
      );
      int qtd() => int.parse(
        tester.widget<Text>(find.byKey(const Key('da_qtd'))).data!.substring(1),
      );
      for (var k = 0; k < 5 && qtd() < pede; k++) {
        await tester.tap(find.byKey(const Key('da_mais')));
        await tester.pump();
      }
      expect(qtd(), greaterThanOrEqualTo(pede));
      // agora a IA aceita, mas você paga mais do que custaria construir: laranja, sem a frase
      expect(find.byKey(const Key('ninguem_aceita')), findsNothing);
      expect(cor(), isNot(verde));
      // com uma Fábrica sua, o nível comprado vira o seu 2º: mercado 288 × 0,85 = $245, e a IA
      // vende por ele: verde
      eco.niveis[Evolucao.fabrica]![bra] = 1;
      await tester.tap(find.byKey(const Key('quer_infra')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('quer_fabrica')));
      await tester.pump();
      expect(qtd(), 245);
      expect(cor(), verde);
    },
  );

  testWidgets('Bolsa (v0.34.0): o botão mostra os preços; a notícia vem depois da dica, o toque abre o '
      'Mercado, comprar e vender funcionam e o botão apagado diz por quê', (tester) async {
    for (final tela in const [Size(1280, 720), Size(1810, 810), Size(1600, 800)]) {
      SharedPreferences.setMockInitialValues({});
      final s = await comecar(tester, tela: tela);
      final p = s.partida;
      p.eco!.dinheiro[kJogador] = 500;
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('\$6,00'), findsOneWidget);
      expect(find.byKey(const Key('dica')), findsOneWidget);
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
      await esperarRecado(tester, 'noticia');
      expect(find.byKey(const Key('dica')), findsNothing);
      expect(
        find.textContaining('tomaram Arábia Saudita: petróleo +18%'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('noticia')));
      await bomba(tester);
      expect(tester.takeException(), isNull, reason: '$tela');
      expect(s.pausado, isTrue);
      expect(find.textContaining('Primeira compra'), findsOneWidget);
      await tester.tap(find.byKey(const Key('comprar_petroleo')));
      await bomba(tester);
      expect(p.estoqueDe(kJogador, Recurso.petroleo), 10);
      expect(find.textContaining('Comprou 10 de petróleo'), findsOneWidget);
      await tester.tap(find.byKey(const Key('vender_minerios')));
      await bomba(tester);
      expect(find.text('Você não tem o bastante.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('vender_petroleo')));
      await bomba(tester);
      expect(p.bolsa.vendasDoJogador, 1);

      await tester.tap(find.byKey(const Key('aba_investir')));
      await bomba(tester);
      expect(tester.takeException(), isNull, reason: '$tela');
      // cinco empresas, os acordos e os botões cabem sem rolar
      for (final e in Empresa.values) {
        expect(
          find.byKey(Key('comprar_acoes_${e.name}')).hitTestable(),
          findsOneWidget,
          reason: '${e.nome} $tela',
        );
      }
      expect(
        find.byKey(const Key('acordos_quantos')).hitTestable(),
        findsOneWidget,
        reason: '$tela',
      );
      await tester.tap(find.text('Construtora'));
      await bomba(tester);
      expect(find.textContaining('quando os países evoluem mais'), findsOneWidget);
      await tester.tap(find.byKey(const Key('comprar_acoes_petroleira')));
      await bomba(tester);
      expect(p.bolsa.acoes[Empresa.petroleira.index][kJogador], 5);
      expect(find.textContaining('Comprou 5% da Petroleira'), findsOneWidget);
      expect(find.byKey(const Key('suas_petroleira')), findsOneWidget);
      await tester.tap(find.byKey(const Key('vender_acoes_aviacao')));
      await bomba(tester);
      expect(find.text('Você não tem o bastante.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('vender_acoes_petroleira')));
      await bomba(tester);
      expect(p.bolsa.acoes[Empresa.petroleira.index][kJogador], 0);
      await tester.tap(find.byKey(const Key('aba_trocas')));
      await bomba(tester);
      expect(tester.takeException(), isNull, reason: '$tela');
      expect(find.byKey(const Key('publicar_proposta')), findsOneWidget);
      await tester.tap(find.byKey(const Key('fechar_mercado')));
      await bomba(tester);
      final sp = await SharedPreferences.getInstance();
      expect(sp.getBool('bolsa_guiada_v1'), isTrue);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Bolsa (v0.35.0): vários lotes por toque; o que foi usado mostra quanto falta, e a '
      'mensagem diz o que falta para usar', (tester) async {
    final s = await comecar(tester);
    final p = s.partida;
    p.eco!.dinheiro[kJogador] = 100;
    await tester.tap(find.byKey(const Key('mercado')));
    await bomba(tester);
    // 5 lotes pedidos, mas o dinheiro só paga 1: o botão já diz
    await tester.tap(find.byKey(const Key('lotes_5')));
    await bomba(tester);
    expect(
      find.descendant(
        of: find.byKey(const Key('comprar_petroleo')),
        matching: find.text('Comprar 10'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('comprar_petroleo')));
    await bomba(tester);
    expect(p.estoqueDe(kJogador, Recurso.petroleo), 10);
    await tester.tap(find.byKey(const Key('usar_petroleo')));
    await bomba(tester);
    expect(
      find.textContaining('Usar gasta ${NumerosBolsa.gastoPetroleo}, e você tem 10'),
      findsOneWidget,
    );
    p.eco!.dinheiro[kJogador] = 1000;
    await tester.tap(find.byKey(const Key('lotes_999')));
    await bomba(tester);
    // comprar encarece, e o gráfico mostra na hora, com o jogo em pausa (v0.37.0)
    double noGrafico() => tester
        .widgetList<CustomPaint>(
          find.descendant(
            of: find.byKey(const Key('recurso_petroleo')),
            matching: find.byType(CustomPaint),
          ),
        )
        .map((x) => x.painter)
        .whereType<GraficoPreco>()
        .single
        .curva()
        .valor;
    final antes = noGrafico();
    await tester.tap(find.byKey(const Key('comprar_petroleo')));
    await bomba(tester);
    expect(p.estoqueDe(kJogador, Recurso.petroleo), 50, reason: 'o armazém');
    expect(noGrafico(), greaterThan(antes * 1.1));
    expect(noGrafico(), p.bolsa.indice(Recurso.petroleo));
    await tester.tap(find.byKey(const Key('usar_petroleo')));
    await bomba(tester);
    String tempo() =>
        tester.widget<Text>(find.byKey(const Key('tempo_petroleo'))).data!;
    expect(tempo(), '0:45', reason: 'valendo: conta o que falta');
    p.bolsa.combustivelAte[kJogador] = 0; // o efeito acabou no começo da partida
    await tester.tap(find.byKey(const Key('usar_petroleo')));
    await bomba(tester);
    expect(tempo(), '1:30', reason: 'a espera para usar de novo');
    await tester.tap(find.byKey(const Key('vender_petroleo')));
    await bomba(tester);
    expect(p.estoqueDe(kJogador, Recurso.petroleo), lessThan(10));
    expect(tester.takeException(), isNull);
  });

  testWidgets('barras (v0.38.0): tudo o que se toca em cima e embaixo tem a mesma altura e fica na mesma '
      'linha', (tester) async {
    final s = await comecar(tester, tela: const Size(1714, 770));
    // dinheiro grande e dívida: o texto encolhe, a pílula não
    s.partida.eco!.dinheiro[kJogador] = 123456;
    s.partida.eco!.divida[kJogador] = Divida(900, s.partida.tempo + 60);
    await tester.pump(const Duration(milliseconds: 100));
    // o que está pintado: no botão redondo, o Material de dentro; na pílula, ela mesma
    Rect pintado(Finder f) => tester.getRect(
      find.descendant(of: f, matching: find.byType(Material)).first,
    );
    Rect redondo(String k) => pintado(find.byKey(Key(k)));
    Rect pilula(String k) => tester.getRect(find.byKey(Key(k)));
    final cima = {
      'voltar': pintado(
        find.ancestor(
          of: find.byIcon(Icons.arrow_back),
          matching: find.byType(IconButton),
        ),
      ),
      for (final k in [
        'automatico', 'melhorar', 'continentes', 'jogadores', 'pausar', //
      ])
        k: redondo(k),
      for (final k in ['caixa', 'mercado', 'ritmo']) k: pilula(k),
    };
    final baixo = {
      for (final k in ['como_jogar', 'salvar_jogo']) k: redondo(k),
      for (final k in ['dica', 'coracao']) k: pilula(k),
    };
    for (final barra in [cima, baixo]) {
      final meio = barra.values.first.center.dy;
      for (final MapEntry(:key, :value) in barra.entries) {
        expect(value.height, kAlturaBarra, reason: key);
        expect(value.center.dy, closeTo(meio, 0.5), reason: key);
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Bolsa (v0.38.0): o cartão mostra o seu armazém e, na barra, o que há no mundo e de quem '
      'é; o toque explica, e a descoberta vira notícia', (tester) async {
    for (final tela in const [Size(1280, 720), Size(1714, 770)]) {
      SharedPreferences.setMockInitialValues({'bolsa_guiada_v1': true});
      final s = await comecar(tester, tela: tela);
      final p = s.partida;
      p.eco!.dinheiro[kJogador] = 500;
      p.descobrirParaTeste(Recurso.minerios);
      await tester.tap(find.byKey(const Key('mercado')));
      await bomba(tester);
      expect(find.textContaining('nova mina'), findsWidgets, reason: '$tela');
      String texto(String k) => tester.widget<Text>(find.byKey(Key(k))).data!;
      expect(texto('a_venda_petroleo'), '1.000');
      expect(texto('a_venda_minerios'), '1.081', reason: 'a mina nova');
      expect(texto('estoque_petroleo'), '0');
      await tester.tap(find.byKey(const Key('comprar_petroleo')));
      await bomba(tester);
      // 10 de mil: 1%, e não "1/5" (a capacidade do armazém não parece mais a parte do mundo)
      expect(texto('estoque_petroleo'), '10');
      expect(texto('a_venda_petroleo'), '990');
      await tester.tap(find.byKey(const Key('a_venda_petroleo')));
      await bomba(tester);
      expect(find.textContaining('Quem mais guarda: Você, 1%.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('estoque_petroleo')));
      await bomba(tester);
      expect(find.textContaining('Seu armazém: 10, e cabem'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: '$tela');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Encomenda (v0.35.0): aparece na linha de mensagens, o toque abre as Trocas, sem estoque '
      'explica o que falta e com estoque entrega', (tester) async {
    for (final tela in const [Size(1280, 720), Size(1600, 800)]) {
      final s = await comecar(tester, tela: tela);
      final p = s.partida;
      // a dica do começo termina (na letra dos testes, larga, ela corre por mais tempo)
      for (var k = 0; k < 200 && tester.any(find.byKey(const Key('dica'))); k++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byKey(const Key('faixa_encomenda')), findsNothing);
      p.bolsa.estoque[kJogador][Recurso.alimentos.index] = 0;
      p.bolsa.encomendas.add(
        Encomenda(1, Recurso.alimentos, 20, 120, p.tempo + 40),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('pagam \$120 por 20'), findsOneWidget);
      await tester.tap(find.byKey(const Key('faixa_encomenda')));
      await bomba(tester);
      expect(tester.takeException(), isNull, reason: '$tela');
      expect(find.byKey(const Key('encomenda_1')), findsOneWidget);
      await tester.tap(find.byKey(const Key('entregar_1')));
      await bomba(tester);
      expect(find.textContaining('Faltam 20 de alimentos'), findsOneWidget);
      p.bolsa.estoque[kJogador][Recurso.alimentos.index] = 25;
      final antes = p.eco!.dinheiro[kJogador];
      await tester.tap(find.byKey(const Key('entregar_1')));
      await bomba(tester);
      expect(p.eco!.dinheiro[kJogador], closeTo(antes + 120, 1e-6));
      expect(find.byKey(const Key('encomenda_1')), findsNothing);
      expect(find.textContaining('Entrega feita'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Trocas (v0.35.0): abre no melhor negócio de agora e fecha na hora', (tester) async {
    final s = await comecar(tester);
    final p = s.partida, eco = p.eco!;
    // você tem uma Fábrica, e a IA 1 também: o seu 1º nível seria o 2º dela ($288)
    final ia = p.mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
    eco.niveis[Evolucao.fabrica]![bra] = 1;
    eco.niveis[Evolucao.fabrica]![ia] = 1;
    eco.dinheiro[kJogador] = 0;
    eco.dinheiro[1] = 1000;
    await tester.tap(find.byKey(const Key('mercado')));
    await bomba(tester);
    await tester.tap(find.byKey(const Key('aba_trocas')));
    await bomba(tester);
    expect(find.textContaining('a mais que refazer'), findsOneWidget);
    expect(find.text('Trocar agora'), findsOneWidget);
    await tester.tap(find.byKey(const Key('publicar_proposta')));
    await bomba(tester);
    expect(find.textContaining('Troca feita com'), findsOneWidget);
    expect(eco.propostas, isEmpty);
    expect(eco.nivel(Evolucao.fabrica, bra), 0);
    expect(eco.dinheiro[kJogador], greaterThan(144), reason: 'mais que refazer');
  });

  testWidgets('Evoluir (v0.35.0): as setas passam para outro país seu, e os minérios se usam ali '
      'mesmo', (tester) async {
    final s = await comecar(tester);
    final p = s.partida;
    final outro = p.mundo.jogaveis.firstWhere((i) => p.estado[i].dono == kNeutro);
    p.estado[outro].dono = kJogador;
    p.recontarParaTeste();
    p.bolsa.estoque[kJogador][Recurso.minerios.index] = 9;
    await tester.tapAt(s.telaDe(bra));
    await tester.pump(const Duration(milliseconds: 100));
    s.abrirEvolucoes();
    await bomba(tester);
    expect(find.text('Evoluir Brasil'), findsOneWidget);
    await tester.tap(find.byKey(const Key('evoluir_proximo')));
    await bomba(tester);
    expect(
      find.text('Evoluir ${p.mundo.territorios[outro].nome}'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('evoluir_minerios')));
    await bomba(tester);
    expect(p.bolsa.desconto[kJogador], isTrue);
    expect(find.textContaining('Minérios usados'), findsWidgets);
    await tester.tap(find.byKey(const Key('evoluir_proximo')));
    await bomba(tester);
    expect(find.text('Evoluir Brasil'), findsOneWidget, reason: 'dá a volta');
    expect(tester.takeException(), isNull);
  });

  testWidgets('no fim da partida aparece o lucro no Mercado', (tester) async {
    final s = await comecar(tester);
    s.partida.bolsa.lucro = 230;
    s.partida.resultado = Resultado.vitoria;
    await tester.pump(const Duration(milliseconds: 100));
    await bomba(tester);
    expect(find.text('Mercado: lucro de \$230'), findsOneWidget);
  });
}
