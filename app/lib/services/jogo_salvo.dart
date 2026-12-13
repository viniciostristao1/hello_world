import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// O jogo em andamento (um só), guardado em `shared_preferences` para o botão Retomar do menu.
/// Toda falha de leitura ou escrita é engolida: sem isso o jogo funciona, só não retoma.
class JogoSalvo {
  static const chave = 'jogo_salvo_v1';

  /// O mapa salvo (o que `Partida.toJson` montou, mais `jogado` em segundos, `dom` de 0 a 1 e `vel`),
  /// ou nulo se não há jogo salvo.
  static Future<Map<String, dynamic>?> carregar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final s = prefs.getString(chave);
      if (s == null) return null;
      final m = jsonDecode(s);
      return m is Map<String, dynamic> ? m : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> salvar(Map<String, dynamic> jogo) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(chave, jsonEncode(jogo));
    } catch (_) {}
  }

  static Future<void> apagar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(chave);
    } catch (_) {}
  }

  /// "12 min jogados · 34% do mundo", o resumo do cartão Retomar.
  static String resumo(Map<String, dynamic> j) {
    final min = (((j['jogado'] as num?) ?? 0) / 60).floor();
    final pct = (((j['dom'] as num?) ?? 0) * 100).toDouble();
    final tempo = min < 1 ? 'menos de 1 min' : '$min min';
    final mundo = pct > 0 && pct < 1 ? '<1%' : '${pct.round()}%';
    return '$tempo jogados · $mundo do mundo';
  }
}
