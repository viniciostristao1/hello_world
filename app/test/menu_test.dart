import 'dart:convert';

import 'package:conquista_mundo/features/jogo/jogo_screen.dart';
import 'package:conquista_mundo/features/menu/menu_screen.dart';
import 'package:conquista_mundo/game/campanha.dart';
import 'package:conquista_mundo/game/partida.dart';
import 'package:conquista_mundo/models/mundo.dart';
import 'package:conquista_mundo/services/jogo_salvo.dart';
import 'package:conquista_mundo/services/jogos_salvos.dart';
import 'package:conquista_mundo/services/progresso_campanha.dart';
import 'package:conquista_mundo/services/recordes.dart';
import 'package:conquista_mundo/services/velocidade_salva.dart';
import 'package:conquista_mundo/theme/cores.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ajuda.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> abrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 720);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: MenuScreen()));
    // o mapa carrega de forma assíncrona; espera até o botão deixar de dizer "CARREGANDO"
    for (var i = 0; i < 20 && find.text('NOVO JOGO').evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)),
      );
      await tester.pump();
    }
    expect(
      find.text('NOVO JOGO'),
      findsOneWidget,
      reason: 'o mapa não terminou de carregar',
    );
  }

  /// Passa pelos três passos do NOVO JOGO até o botão JOGAR.
  Future<void> ateOUltimoPasso(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('novo_jogo')));
    await tester.pump(const Duration(milliseconds: 200));
    for (var k = 0; k < 3; k++) {
      await tester.tap(find.byKey(const Key('proximo')));
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets(
    'o menu mostra título, rivais, nível e Jogar sem estourar a tela, e as escolhas chegam na partida',
    (tester) async {
      await abrir(tester);
      expect(find.text('NOVO JOGO'), findsOneWidget);
      expect(
        find.byKey(const Key('jogadores_12')),
        findsNothing,
        reason: 'as escolhas só aparecem depois de NOVO JOGO',
      );
      expect(find.text('HELLO'), findsWidgets);
      await tester.tap(find.byKey(const Key('novo_jogo')));
      await tester.pump(const Duration(milliseconds: 200));
      // passo 1 (layout B do dono, v0.23.0): o modo, em três cartazes com a explicação
      for (final m in Modo.values) {
        expect(find.byKey(Key('modo_${m.name}')), findsOneWidget);
      }
      expect(find.byKey(const Key('jogadores_4')), findsNothing);
      await tester.tap(find.byKey(const Key('modo_realista')));
      await tester.pump();
      expect(find.textContaining('3 tipos'), findsOneWidget);
      await tester.tap(find.byKey(const Key('proximo')));
      await tester.pump(const Duration(milliseconds: 200));
      // passo 2: jogadores e nível
      for (final n in [4, 6, 8, 10, 12, 15, 18]) {
        expect(find.byKey(Key('jogadores_$n')), findsOneWidget);
      }
      for (final n in [2, 3]) {
        expect(find.byKey(Key('jogadores_$n')), findsNothing, reason: 'mínimo 4');
      }
      for (final d in Dificuldade.values) {
        expect(find.byKey(Key('nivel_${d.name}')), findsOneWidget);
      }
      expect(find.byKey(const Key('bonus_25')), findsNothing);
      await tester.tap(find.byKey(const Key('jogadores_18')));
      await tester.tap(find.byKey(const Key('nivel_dificil')));
      await tester.pump();
      expect(find.text('você e 17 rivais'), findsOneWidget);
      await tester.tap(find.byKey(const Key('proximo')));
      await tester.pump(const Duration(milliseconds: 200));
      // passo 3: cor/ícone e bônus
      expect(find.byKey(const Key('cor_17')), findsOneWidget);
      // 9 + 9: os 18 símbolos em duas linhas
      final linhas = {
        for (var i = 0; i < 18; i++)
          tester.getTopLeft(find.byKey(Key('cor_$i'))).dy.round(),
      };
      expect(linhas, hasLength(2));
      for (final b in [0, 25, 50, 100]) {
        expect(find.byKey(Key('bonus_$b')), findsOneWidget);
      }
      await tester.tap(find.byKey(const Key('cor_7')));
      await tester.tap(find.byKey(const Key('bonus_50')));
      await tester.pump();
      expect(
        tester.widget<Text>(find.byKey(const Key('nome_cor'))).data,
        Cores.nomesFaccoes[7],
      );
      await tester.tap(find.byKey(const Key('proximo')));
      await tester.pump(const Duration(milliseconds: 200));
      // a coluna da esquerda mostra o que já foi escolhido
      for (final (k, t) in [
        (1, 'Realista'),
        (2, '18 jogadores · Difícil'),
        (3, '${Cores.nomesFaccoes[7]} · +50 aviões'),
      ]) {
        expect(
          find.descendant(
            of: find.byKey(Key('etapa_$k')),
            matching: find.text(t),
          ),
          findsOneWidget,
        );
      }
      // passo 4: neblina, duração e velocidade (a dos aviões novos fica no topo do jogo)
      expect(find.byKey(const Key('producao_2.5')), findsNothing);
      // neblina sem "?" (decisão do dono, v0.15.1): o texto do menu não pode prometer o "?"
      expect(find.textContaining('"?"'), findsNothing);
      expect(find.textContaining('ficam escondidos'), findsOneWidget);
      await tester.tap(find.byKey(const Key('neblina_sim')));
      await tester.pump();
      for (final d in [0, 600, 300]) {
        expect(find.byKey(Key('duracao_$d')), findsOneWidget);
      }
      for (final v in kVelocidades) {
        expect(find.byKey(Key('velocidade_$v')), findsOneWidget);
      }
      await tester.tap(find.byKey(const Key('duracao_300')));
      await tester.tap(find.byKey(const Key('velocidade_1.5')));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('jogar')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 600));
      final jogo = tester.widget<JogoScreen>(find.byType(JogoScreen));
      expect(
        jogo.mundo.jogaveis,
        hasLength(37),
        reason: 'fora do Economia, o mapa de hoje',
      );
      expect(
        jogo.config.adversarios,
        17,
        reason: '18 jogadores = você + 17 rivais',
      );
      expect(jogo.config.bonusAvioes, 50);
      expect(jogo.config.neblina, isTrue);
      expect(jogo.config.producao, 1.0);
      expect(jogo.config.cor, 7);
      expect(jogo.config.modo, Modo.realista);
      expect(jogo.config.limite, 300);
      expect(jogo.config.dificuldade, Dificuldade.dificil);
      expect(jogo.velocidadeInicial, 1.5);
      expect(
        tester.state<JogoScreenState>(find.byType(JogoScreen)).velocidade,
        1.5,
      );
      final sp = await SharedPreferences.getInstance();
      expect(
        sp.getDouble(VelocidadeSalva.chave),
        1.5,
        reason: 'lembra a última',
      );
    },
  );

  /// Opacidade da pílula de escolha [k]: 0,4 = apagada (não vale no modo escolhido).
  double opacidade(WidgetTester tester, String k) => tester
      .widget<Opacity>(
        find
            .descendant(of: find.byKey(Key(k)), matching: find.byType(Opacity))
            .first,
      )
      .opacity;

  Future<void> irAoPasso(WidgetTester tester, int n) async {
    await tester.tap(find.byKey(Key('etapa_$n')));
    await tester.pump(const Duration(milliseconds: 200));
  }

  testWidgets(
    'passo Ritmo: no Simples a neblina fica à vista e apagada; no Economia só vale "Sem limite" e a '
    'partida sai sem limite',
    (tester) async {
      await abrir(tester);
      await tester.tap(find.byKey(const Key('novo_jogo')));
      await tester.pump(const Duration(milliseconds: 200));
      // Simples: a neblina não some (pedido do dono: botão não some), fica apagada com o motivo
      await irAoPasso(tester, 4);
      expect(opacidade(tester, 'neblina_sim'), 0.4);
      expect(find.text('Só nos modos Realista e Economia.'), findsOneWidget);
      // escolhe um limite no Realista e depois troca para o Economia
      await irAoPasso(tester, 1);
      await tester.tap(find.byKey(const Key('modo_realista')));
      await irAoPasso(tester, 4);
      expect(opacidade(tester, 'neblina_sim'), 1);
      await tester.tap(find.byKey(const Key('duracao_300')));
      await irAoPasso(tester, 1);
      await tester.tap(find.byKey(const Key('modo_economia')));
      await tester.pump();
      expect(
        find.textContaining('A guerra mexe nos preços'),
        findsOneWidget,
      );
      await irAoPasso(tester, 4);
      await tester.tap(find.byKey(const Key('neblina_sim')));
      await tester.pump();
      expect(opacidade(tester, 'duracao_0'), 1);
      expect(opacidade(tester, 'duracao_300'), 0.4);
      expect(opacidade(tester, 'duracao_600'), 0.4);
      expect(
        find.text('No Economia a partida é sem limite de tempo.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('jogar')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 600));
      final jogo = tester.widget<JogoScreen>(find.byType(JogoScreen));
      expect(jogo.config.modo, Modo.economia);
      expect(
        jogo.mundo.jogaveis,
        hasLength(44),
        reason: 'o Economia joga no mapa dividido (v0.27.0)',
      );
      expect(jogo.config.limite, 0);
      expect(jogo.config.neblina, isTrue);
    },
  );

  testWidgets(
    'a velocidade guardada volta no próximo NOVO JOGO; valor estranho volta a 1×',
    (tester) async {
      for (final (guardada, esperada) in [(2.0, 2.0), (7.0, 1.0)]) {
        SharedPreferences.setMockInitialValues({
          VelocidadeSalva.chave: guardada,
        });
        await abrir(tester);
        await ateOUltimoPasso(tester);
        await tester.tap(find.byKey(const Key('jogar')));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 600));
        final jogo = tester.widget<JogoScreen>(find.byType(JogoScreen));
        expect(jogo.velocidadeInicial, esperada, reason: 'guardada $guardada');
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  /// Um jogo em andamento já salvo, como a tela do jogo deixaria no disco.
  Map<String, dynamic> jogoSalvo(
    Mundo mundo, {
    double jogado = 12 * 60 + 20.0,
    double dom = 0.34,
  }) {
    final p = Partida.nova(mundo, const Config(adversarios: 5, semente: 3))
      ..iniciar(mundo.indiceDe('BRA')!);
    p.estado[mundo.indiceDe('BRA')!].tropas = 77;
    return jsonDecode(
          jsonEncode({...p.toJson(), 'jogado': jogado, 'dom': dom, 'vel': 2.0}),
        )
        as Map<String, dynamic>;
  }

  testWidgets('sem jogo salvo não há botão Retomar', (tester) async {
    await abrir(tester);
    expect(find.byKey(const Key('retomar')), findsNothing);
  });

  testWidgets(
    'o início mostra as estrelas da campanha e o melhor recorde; o voltar do Android volta um passo',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        ProgressoCampanha.chave: jsonEncode([3, 2, 0, 0, 0, 0, 0]),
      });
      await tester.runAsync(
        () => Recordes.registrar(
          Recorde(
            pontos: 1234,
            data: DateTime(2026, 12, 15),
            vitoria: true,
            nivel: 'normal',
            jogadores: 4,
            modo: 'classico',
            segundos: 300,
          ),
        ),
      );
      await abrir(tester);
      expect(
        tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(const Key('estrelas_campanha')),
                matching: find.byType(Text),
              ),
            )
            .data,
        '5/${3 * kMissoes.length}',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('melhor_recorde'))).data,
        'melhor: 1.234 pontos',
      );
      expect(
        find.textContaining('use o disquete'),
        findsOneWidget,
        reason: 'sem jogos salvos, o item explica como salvar',
      );
      await tester.tap(find.byKey(const Key('novo_jogo')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byKey(const Key('proximo')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const Key('jogadores_4')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        find.byKey(const Key('modo_classico')),
        findsOneWidget,
        reason: 'voltou ao passo 1 em vez de fechar o app',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'com jogo salvo o cartão Retomar mostra os minutos jogados e o percentual do mundo',
    (tester) async {
      final mundo = carregarMundoDeTeste();
      SharedPreferences.setMockInitialValues({
        JogoSalvo.chave: jsonEncode(jogoSalvo(mundo)),
      });
      await abrir(tester);
      expect(find.byKey(const Key('retomar')), findsOneWidget);
      expect(find.text('RETOMAR'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('resumo_retomar'))).data,
        '12 min jogados · 34% do mundo',
      );
    },
  );

  testWidgets(
    'Retomar abre o jogo salvo de onde parou (tropas, tempo, velocidade, tempo jogado)',
    (tester) async {
      final mundo = carregarMundoDeTeste();
      SharedPreferences.setMockInitialValues({
        JogoSalvo.chave: jsonEncode(jogoSalvo(mundo)),
      });
      await abrir(tester);
      await tester.tap(find.byKey(const Key('retomar')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 600));
      final tela = tester.state<JogoScreenState>(find.byType(JogoScreen));
      expect(tela.partida.iniciada, isTrue);
      expect(tela.partida.config.adversarios, 5);
      expect(
        tela.partida.estado[mundo.indiceDe('BRA')!].tropas,
        closeTo(77, 0.5),
      );
      expect(tela.velocidade, 2);
      expect(tela.jogado, closeTo(740, 1));
      expect(tela.pausado, isTrue, reason: 'o jogo retomado começa pausado');
      final t0 = tela.partida.tempo;
      await tester.pump(const Duration(milliseconds: 500));
      expect(tela.partida.tempo, t0);
      await tester.tap(find.byKey(const Key('pausar')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tela.partida.tempo, greaterThan(t0));
    },
  );

  testWidgets(
    'NOVO JOGO com jogo salvo pergunta antes; cancelar mantém o salvo e confirmar o apaga',
    (tester) async {
      final mundo = carregarMundoDeTeste();
      SharedPreferences.setMockInitialValues({
        JogoSalvo.chave: jsonEncode(jogoSalvo(mundo)),
      });
      await abrir(tester);
      await ateOUltimoPasso(tester);
      await tester.tap(find.byKey(const Key('jogar')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Começar um jogo novo?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('cancelar_novo')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(JogoScreen), findsNothing);
      expect(
        await tester.runAsync(JogoSalvo.carregar),
        isNotNull,
        reason: 'cancelar mantém o jogo salvo',
      );
      // voltar ao início: o cartão Retomar continua lá
      for (var k = 0; k < 4; k++) {
        await tester.tap(find.byKey(const Key('voltar')));
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.byKey(const Key('retomar')), findsOneWidget);
      await ateOUltimoPasso(tester);
      await tester.tap(find.byKey(const Key('jogar')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const Key('confirmar_novo')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(JogoScreen), findsOneWidget);
      final salvo = await tester.runAsync(JogoSalvo.carregar);
      expect(salvo, isNull, reason: 'o jogo novo apagou o salvo');
    },
  );

  testWidgets(
    'um salvo de outro mapa (índices que mudaram) nem aparece como Retomar: o menu o descarta',
    (tester) async {
      final mundo = carregarMundoDeTeste();
      SharedPreferences.setMockInitialValues({
        JogoSalvo.chave: jsonEncode({
          ...jogoSalvo(mundo),
          'sig': 'mapa-antigo',
        }),
      });
      await abrir(tester);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('retomar')), findsNothing);
      expect(find.byType(JogoScreen), findsNothing);
      expect(
        await tester.runAsync(JogoSalvo.carregar),
        isNull,
        reason: 'o salvo inválido foi apagado',
      );
    },
  );

  /// Uma lista de jogos salvos pelo disquete, como o `JogosSalvos` grava.
  String guardados(List<(int, Map<String, dynamic>)> l) => jsonEncode([
    for (final (id, jogo) in l)
      {
        'id': id,
        'data': DateTime.fromMillisecondsSinceEpoch(id).toIso8601String(),
        'jogo': jogo,
      },
  ]);

  testWidgets(
    'JOGOS SALVOS (v0.22.0): sem jogos, explica o disquete; com jogos, lista, apaga com confirmação '
    'e abre o escolhido',
    (tester) async {
      await abrir(tester);
      await tester.tap(find.byKey(const Key('jogos_salvos')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('sem_jogos_salvos')), findsOneWidget);
      await tester.tap(find.text('Fechar'));
      await tester.pump(const Duration(milliseconds: 400));

      final mundo = carregarMundoDeTeste();
      final velho = DateTime(2026, 12, 14, 20, 5).millisecondsSinceEpoch;
      final novo = DateTime(2026, 12, 15, 18, 42).millisecondsSinceEpoch;
      SharedPreferences.setMockInitialValues({
        JogosSalvos.chave: guardados([
          (novo, jogoSalvo(mundo, jogado: 7 * 60.0, dom: 0.77)),
          (velho, {...jogoSalvo(mundo), 'sig': 'mapa-antigo'}),
        ]),
      });
      await tester.pumpWidget(const SizedBox());
      await abrir(tester);
      expect(
        tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(const Key('n_jogos_salvos')),
                matching: find.byType(Text),
              ),
            )
            .data,
        '2',
      );
      await tester.tap(find.byKey(const Key('jogos_salvos')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Simples · Normal · 6 jogadores'), findsNWidgets(2));
      expect(
        find.text('15/12 18:42 · 7 min jogados · 77% do mundo'),
        findsOneWidget,
      );
      expect(
        find.textContaining('não abre mais'),
        findsOneWidget,
        reason: 'o de outro mapa fica apagado',
      );
      // apagar pede um 2º toque (a lista rola: com a fonte de teste, as linhas ficam longas)
      await tester.ensureVisible(find.byKey(Key('apagar_$velho')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byKey(Key('apagar_$velho')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.ensureVisible(find.byKey(Key('confirmar_apagar_$velho')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byKey(Key('confirmar_apagar_$velho')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(Key('guardado_$velho')), findsNothing);
      expect((await tester.runAsync(JogosSalvos.carregar))!.single.id, novo);
      // abrir: o jogo volta de onde foi salvo, pausado
      await tester.tap(find.byKey(Key('guardado_$novo')));
      for (var k = 0; k < 4; k++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 300));
      }
      final tela = tester.state<JogoScreenState>(find.byType(JogoScreen));
      expect(
        tela.partida.estado[mundo.indiceDe('BRA')!].tropas,
        closeTo(77, 0.5),
      );
      expect(tela.jogado, closeTo(420, 1));
      expect(tela.pausado, isTrue);
      expect(
        (await tester.runAsync(JogosSalvos.carregar))!,
        hasLength(1),
        reason: 'abrir não tira o jogo da lista: dá para voltar a ele',
      );
    },
  );

  testWidgets(
    'abrir um jogo salvo com um jogo em andamento pergunta antes (o em andamento será apagado)',
    (tester) async {
      final mundo = carregarMundoDeTeste();
      final id = DateTime(2026, 12, 15, 9).millisecondsSinceEpoch;
      SharedPreferences.setMockInitialValues({
        JogoSalvo.chave: jsonEncode(jogoSalvo(mundo)),
        JogosSalvos.chave: guardados([(id, jogoSalvo(mundo, jogado: 60))]),
      });
      await abrir(tester);
      await tester.tap(find.byKey(const Key('jogos_salvos')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(Key('guardado_$id')));
      for (var k = 0; k < 3; k++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(find.text('Abrir o jogo salvo?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('cancelar_abrir')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(JogoScreen), findsNothing);
      expect(await tester.runAsync(JogoSalvo.carregar), isNotNull);
    },
  );

  testWidgets(
    'o início tem Desafio do dia e Recordes; o desafio abre a partida com as regras do dia',
    (tester) async {
      await abrir(tester);
      expect(find.byKey(const Key('recordes')), findsOneWidget);
      await tester.tap(find.byKey(const Key('desafio_dia')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 600));
      final jogo = tester.widget<JogoScreen>(find.byType(JogoScreen));
      expect(jogo.config.desafio, isNotNull);
      expect(jogo.config.limite, 600);
      expect(jogo.config.adversarios, 5);
    },
  );

  testWidgets('Recordes sem partidas diz isso; com partidas lista os pontos', (
    tester,
  ) async {
    await abrir(tester);
    await tester.tap(find.byKey(const Key('recordes')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('sem_recordes')), findsOneWidget);
    await tester.tap(find.text('Fechar'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(
      () => Recordes.registrar(
        Recorde(
          pontos: 1234,
          data: DateTime.now(),
          vitoria: true,
          nivel: 'dificil',
          jogadores: 6,
          modo: 'realista',
          segundos: 900,
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('recordes')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('1234 pontos'), findsOneWidget);
    expect(find.textContaining('Realista'), findsWidgets);
  });

  test(
    'o jogo salvo abre no mapa da assinatura dele: o Economia de antes da v0.27.0 continua no de 37',
    () {
      final m37 = carregarMundoDeTeste();
      final m44 = carregarMundoEconomiaDeTeste();
      Map<String, dynamic> salvo(Mundo m) =>
          jsonDecode(
                jsonEncode(
                  (Partida.nova(
                    m,
                    const Config(modo: Modo.economia),
                  )..iniciar(m.indiceDe('ARG')!)).toJson(),
                ),
              )
              as Map<String, dynamic>;
      expect(mapaDoJogo(salvo(m37), [m37, m44]), same(m37));
      expect(mapaDoJogo(salvo(m44), [m37, m44]), same(m44));
      expect(Partida.deJson(m44, salvo(m44)), isNotNull);
      expect(Partida.deJson(m37, salvo(m44)), isNull);
      expect(mapaDoJogo({...salvo(m44), 'sig': 'outro'}, [m37, m44]), isNull);
    },
  );

  testWidgets('quem já terminou uma partida abre o NOVO JOGO com o Economia marcado; o '
      'estreante, com o Simples', (tester) async {
    for (final jogou in [false, true]) {
      SharedPreferences.setMockInitialValues({});
      if (jogou) {
        await tester.runAsync(
          () => Recordes.registrar(
            Recorde(
              pontos: 10,
              data: DateTime(2026),
              vitoria: true,
              nivel: 'normal',
              jogadores: 4,
              modo: 'classico',
              segundos: 60,
            ),
          ),
        );
      }
      await tester.pumpWidget(const SizedBox());
      await abrir(tester);
      await tester.tap(find.byKey(const Key('novo_jogo')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('O MAIS COMPLETO'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(Key(jogou ? 'modo_economia' : 'modo_classico')),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
    }
  });
}
