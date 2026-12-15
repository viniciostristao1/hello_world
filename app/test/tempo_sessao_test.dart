import 'package:conquista_mundo/services/tempo_sessao.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // o iniciar() passa a ouvir o ciclo de vida do app, que precisa do binding
  TestWidgetsFlutterBinding.ensureInitialized();
  var agora = DateTime(2026, 12, 15, 10);
  setUp(() {
    agora = DateTime(2026, 12, 15, 10);
    TempoSessao.agora = () => agora;
    TempoSessao.zerar();
  });
  tearDown(() {
    TempoSessao.agora = DateTime.now;
    TempoSessao.zerar();
  });

  void passa(Duration d) => agora = agora.add(d);

  test(
    'o texto é minutos:segundos e, de uma hora para cima, horas:minutos:segundos',
    () {
      expect(TempoSessao.texto(Duration.zero), '0:00');
      expect(TempoSessao.texto(const Duration(seconds: 7)), '0:07');
      expect(
        TempoSessao.texto(const Duration(minutes: 12, seconds: 5)),
        '12:05',
      );
      expect(
        TempoSessao.texto(const Duration(minutes: 59, seconds: 59)),
        '59:59',
      );
      expect(
        TempoSessao.texto(const Duration(hours: 1, minutes: 2, seconds: 5)),
        '1:02:05',
      );
    },
  );

  test(
    'o celular avisa que o app saiu e voltou: depois de 30 min fora, zera',
    () {
      TempoSessao.iniciar();
      final binding = TestWidgetsFlutterBinding.instance;
      passa(const Duration(minutes: 2));
      binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      passa(const Duration(minutes: 31));
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(TempoSessao.decorrido, Duration.zero);
    },
  );

  test('conta desde que o app abriu, e abrir de novo zera', () {
    TempoSessao.iniciar();
    passa(const Duration(minutes: 3, seconds: 20));
    expect(TempoSessao.decorrido, const Duration(minutes: 3, seconds: 20));
    TempoSessao.iniciar();
    expect(TempoSessao.decorrido, Duration.zero);
  });

  test('sair do app por pouco tempo não zera; o tempo fora conta', () {
    TempoSessao.iniciar();
    passa(const Duration(minutes: 5));
    TempoSessao.mudou(AppLifecycleState.inactive);
    TempoSessao.mudou(AppLifecycleState.hidden);
    TempoSessao.mudou(AppLifecycleState.paused);
    passa(const Duration(minutes: 29));
    TempoSessao.mudou(AppLifecycleState.resumed);
    expect(TempoSessao.decorrido, const Duration(minutes: 34));
  });

  test(
    'voltar depois de 30 min ou mais fora (outro dia, app ainda aberto) começa do zero',
    () {
      TempoSessao.iniciar();
      passa(const Duration(minutes: 40));
      TempoSessao.mudou(AppLifecycleState.paused);
      passa(const Duration(hours: 14));
      TempoSessao.mudou(AppLifecycleState.resumed);
      expect(TempoSessao.decorrido, Duration.zero);
      passa(const Duration(seconds: 9));
      expect(TempoSessao.texto(TempoSessao.decorrido), '0:09');
    },
  );

  test(
    'tempo programado: conta a partir de agora, chega a zero e não fica negativo',
    () {
      TempoSessao.iniciar();
      passa(const Duration(minutes: 7));
      expect(TempoSessao.falta, isNull);
      TempoSessao.programar(const Duration(minutes: 5));
      expect(TempoSessao.meta, const Duration(minutes: 5));
      passa(const Duration(minutes: 4));
      expect(TempoSessao.falta, const Duration(minutes: 1));
      passa(const Duration(minutes: 3));
      expect(TempoSessao.falta, Duration.zero);
      expect(TempoSessao.decorrido, const Duration(minutes: 14));
      TempoSessao.programar(null);
      expect(TempoSessao.falta, isNull);
    },
  );

  test(
    'a hora de Brasília (UTC−3) vale qualquer que seja o fuso do celular',
    () {
      expect(TempoSessao.horaBrt(DateTime.utc(2026, 12, 15, 23)), '20:00');
      expect(TempoSessao.horaBrt(DateTime.utc(2026, 12, 16, 1, 7)), '22:07');
      expect(TempoSessao.horaBrt(DateTime.utc(2026, 7, 1, 2, 59)), '23:59');
      agora = DateTime.utc(2026, 12, 15, 23);
      expect(TempoSessao.terminaAs(5), '20:05');
      expect(TempoSessao.terminaAs(60), '21:00');
    },
  );

  test(
    'a sessão nova (app aberto de novo ou volta depois de 30 min) desliga o tempo programado',
    () {
      TempoSessao.iniciar();
      TempoSessao.programar(const Duration(minutes: 10));
      TempoSessao.mudou(AppLifecycleState.paused);
      passa(const Duration(minutes: 45));
      TempoSessao.mudou(AppLifecycleState.resumed);
      expect(TempoSessao.falta, isNull);
      TempoSessao.programar(const Duration(minutes: 10));
      TempoSessao.iniciar();
      expect(TempoSessao.falta, isNull);
    },
  );
}
