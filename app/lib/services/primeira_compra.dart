import 'package:shared_preferences/shared_preferences.dart';

/// Se o jogador já comprou algum recurso na Bolsa neste aparelho (v0.34.0). Enquanto não, o jogo
/// chama para a primeira compra. Falha de leitura conta como já comprou (não incomoda).
abstract final class PrimeiraCompra {
  static const chave = 'bolsa_guiada_v1';

  static Future<bool> feita() async {
    try {
      final sp = await SharedPreferences.getInstance();
      return sp.getBool(chave) ?? false;
    } catch (_) {
      return true;
    }
  }

  static Future<void> marcar() async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool(chave, true);
    } catch (_) {}
  }
}
