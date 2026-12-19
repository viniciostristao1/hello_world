import 'package:flutter/widgets.dart';

/// Cronômetro da sessão (pedido do dono, 15/12/2026): quanto tempo faz que o app foi aberto agora,
/// não o tempo da partida. Conta tudo: pausas, menu e janelas. Zera quando o app abre de novo e
/// também quando volta depois de [zeraApos] ou mais fora (em segundo plano), para quem retoma em
/// outro dia começar do zero mesmo com o app ainda aberto no celular.
///
/// Também guarda o **tempo de jogo programado** (o coração do canto): "quero jogar 5 minutos" a
/// partir de agora. Um minuto antes vem o aviso "Falta 1 minuto"; no fim, só um aviso: o jogo não
/// para nem fecha (pedido do dono).
abstract final class TempoSessao {
  static const zeraApos = Duration(minutes: 30);

  /// Os tempos de jogo que dá para programar, em minutos.
  static const opcoesMinutos = [5, 10, 15, 20, 30, 45, 60];

  /// O relógio; os testes trocam por um falso.
  static DateTime Function() agora = DateTime.now;

  static DateTime? _inicio;
  static DateTime? _saiu;
  static DateTime? _fimMeta;
  static Duration? _meta;
  static _Observador? _observador;

  /// Começa a contar e passa a ouvir saída e volta do app. Chamado no `main`, ao abrir o app.
  /// Usa um observador simples (não o `AppLifecycleListener`, que reclama de saltos de estado).
  static void iniciar() {
    _inicio = agora();
    _saiu = null;
    programar(null);
    if (_observador == null) {
      _observador = _Observador();
      WidgetsBinding.instance.addObserver(_observador!);
    }
  }

  /// O app saiu da tela ou voltou para ela. Voltar depois de [zeraApos] fora zera a sessão e
  /// desliga o tempo programado (era de outra sessão).
  static void mudou(AppLifecycleState estado) {
    if (estado == AppLifecycleState.resumed) {
      final saiu = _saiu;
      _saiu = null;
      if (saiu != null && agora().difference(saiu) >= zeraApos) {
        _inicio = agora();
        programar(null);
      }
    } else {
      _saiu ??= agora();
    }
  }

  /// Quanto tempo faz que a sessão começou (sem `iniciar`, começa na primeira leitura).
  static Duration get decorrido {
    final ini = _inicio ??= agora();
    final d = agora().difference(ini);
    return d.isNegative ? Duration.zero : d;
  }

  static bool _prorrogou = false;

  /// Programa o tempo de jogo a partir de agora; nulo desliga. Um tempo novo libera de novo o
  /// "+1 min" do aviso do fim.
  static void programar(Duration? d) {
    _meta = d;
    _fimMeta = d == null ? null : agora().add(d);
    _prorrogou = false;
  }

  /// O "+1 min" do aviso "Terminou seu tempo" (pedido do dono, 19/12/2026): vale uma vez só por
  /// tempo programado; na segunda vez que o tempo acaba, o aviso não oferece mais.
  static bool get podeProrrogar => !_prorrogou;

  /// Dá mais 1 minuto a partir de agora. Falso se já foi usado.
  static bool prorrogar() {
    if (_prorrogou) return false;
    _meta = const Duration(minutes: 1);
    _fimMeta = agora().add(const Duration(minutes: 1));
    _prorrogou = true;
    return true;
  }

  /// O tempo programado (nulo: nenhum).
  static Duration? get meta => _meta;

  /// Quando o tempo programado acaba (nulo: nenhum).
  static DateTime? get fimMeta => _fimMeta;

  /// Quanto falta do tempo programado (zero: acabou; nulo: nenhum).
  static Duration? get falta {
    final f = _fimMeta;
    if (f == null) return null;
    final r = f.difference(agora());
    return r.isNegative ? Duration.zero : r;
  }

  /// "0:07", "12:05" e, de uma hora para cima, "1:02:05".
  static String texto(Duration d) {
    final s = d.inSeconds;
    String dois(int n) => n.toString().padLeft(2, '0');
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    return h > 0 ? '$h:${dois(m)}:${dois(s % 60)}' : '$m:${dois(s % 60)}';
  }

  /// A hora de Brasília (BRT, UTC−3, sem horário de verão desde 2019) de [t], em "20:05", seja qual
  /// for o fuso do celular (pedido do dono: "que horas em BRT vai terminar").
  static String horaBrt(DateTime t) {
    final b = t.toUtc().subtract(const Duration(hours: 3));
    String dois(int n) => n.toString().padLeft(2, '0');
    return '${dois(b.hour)}:${dois(b.minute)}';
  }

  /// A hora de Brasília em que terminaria um tempo de [minutos] começado agora.
  static String terminaAs(int minutos) =>
      horaBrt(agora().add(Duration(minutes: minutos)));

  @visibleForTesting
  static void zerar() {
    _inicio = null;
    _saiu = null;
    programar(null);
  }
}

class _Observador with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      TempoSessao.mudou(state);
}
