import 'package:shared_preferences/shared_preferences.dart';

/// A última velocidade do jogo escolhida (no passo 4 do NOVO JOGO ou no botão do topo do jogo),
/// guardada no aparelho: a próxima partida começa nela (pedido do dono, 15/12/2026). Vale para
/// todos os modos. Falha de leitura ou gravação é engolida (volta a 1×).
abstract final class VelocidadeSalva {
  static const chave = 'velocidade_v1';

  /// A velocidade guardada, se for uma das [validas]; senão nula.
  static Future<double?> carregar(List<double> validas) async {
    try {
      final sp = await SharedPreferences.getInstance();
      final v = sp.getDouble(chave);
      return v != null && validas.contains(v) ? v : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> guardar(double v) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setDouble(chave, v);
    } catch (_) {}
  }
}
