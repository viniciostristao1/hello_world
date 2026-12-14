import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../game/campanha.dart';

/// Estrelas (0 a 3) de cada missão da campanha, guardadas no aparelho. Toda falha é engolida.
abstract final class ProgressoCampanha {
  static const chave = 'campanha_v1';

  static Future<List<int>> carregar() async {
    final vazio = List.filled(kMissoes.length, 0);
    try {
      final sp = await SharedPreferences.getInstance();
      final s = sp.getString(chave);
      if (s == null) return vazio;
      final l = (jsonDecode(s) as List).cast<int>();
      for (var i = 0; i < vazio.length && i < l.length; i++) {
        vazio[i] = l[i].clamp(0, 3);
      }
      return vazio;
    } catch (_) {
      return vazio;
    }
  }

  /// Guarda [estrelas] na missão [i] se for melhor que as que já tinha.
  static Future<void> registrar(int i, int estrelas) async {
    try {
      final l = await carregar();
      if (estrelas <= l[i]) return;
      l[i] = estrelas;
      final sp = await SharedPreferences.getInstance();
      await sp.setString(chave, jsonEncode(l));
    } catch (_) {}
  }

  /// A missão [i] está aberta: a primeira sempre; as outras depois de vencer a anterior.
  static bool aberta(List<int> estrelas, int i) =>
      i == 0 || estrelas[i - 1] > 0;
}
