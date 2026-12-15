import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Um jogo guardado pelo disquete do jogo: quando e o jogo em si (o mesmo mapa do `JogoSalvo`:
/// `Partida.toJson` mais `jogado`, `dom` e `vel`).
class JogoGuardado {
  const JogoGuardado({
    required this.id,
    required this.data,
    required this.jogo,
  });

  /// Identifica o jogo na lista (milissegundos da hora em que foi salvo).
  final int id;
  final DateTime data;
  final Map<String, dynamic> jogo;

  Map<String, dynamic> toJson() => {
    'id': id,
    'data': data.toIso8601String(),
    'jogo': jogo,
  };

  static JogoGuardado? deJson(Object? j) {
    if (j is! Map<String, dynamic>) return null;
    final id = j['id'],
        data = DateTime.tryParse('${j['data']}'),
        jogo = j['jogo'];
    if (id is! int || data == null || jogo is! Map<String, dynamic>) {
      return null;
    }
    return JogoGuardado(id: id, data: data, jogo: jogo);
  }
}

/// Os jogos salvos pelo disquete do jogo (pedido do dono, v0.22.0): cada toque guarda uma cópia do
/// jogo naquele momento, e o menu lista todos em JOGOS SALVOS, do mais novo ao mais velho. Até
/// [maximo]: passou disso, o mais velho sai. É separado do `JogoSalvo` (o jogo em andamento do
/// botão Retomar, salvo sozinho a cada 5 s), que um jogo novo apaga; estes ficam até o jogador
/// apagar. Toda falha de leitura ou escrita é engolida (a lista vem vazia; salvar devolve falso).
class JogosSalvos {
  static const chave = 'jogos_salvos_v1';
  static const maximo = 20;

  static Future<List<JogoGuardado>> carregar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final s = prefs.getString(chave);
      if (s == null) return [];
      final l = jsonDecode(s);
      if (l is! List) return [];
      return [for (final x in l) ?JogoGuardado.deJson(x)]
        ..sort((a, b) => b.id.compareTo(a.id));
    } catch (_) {
      return [];
    }
  }

  /// Guarda [jogo] no topo da lista. [ok] = gravou; [saiu] = a lista estava cheia e o mais velho
  /// saiu.
  static Future<({bool ok, bool saiu})> salvar(
    Map<String, dynamic> jogo, {
    DateTime? agora,
  }) async {
    try {
      final quando = agora ?? DateTime.now();
      final lista = await carregar();
      var id = quando.millisecondsSinceEpoch;
      // dois toques no mesmo milissegundo (ou o relógio voltou): o id continua único
      if (lista.isNotEmpty && lista.first.id >= id) id = lista.first.id + 1;
      lista.insert(0, JogoGuardado(id: id, data: quando, jogo: jogo));
      final saiu = lista.length > maximo;
      if (saiu) lista.removeRange(maximo, lista.length);
      final prefs = await SharedPreferences.getInstance();
      final ok = await prefs.setString(
        chave,
        jsonEncode([for (final g in lista) g.toJson()]),
      );
      return (ok: ok, saiu: ok && saiu);
    } catch (_) {
      return (ok: false, saiu: false);
    }
  }

  /// Tira da lista o jogo [id].
  static Future<void> apagar(int id) async {
    try {
      final lista = await carregar()
        ..removeWhere((g) => g.id == id);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        chave,
        jsonEncode([for (final g in lista) g.toJson()]),
      );
    } catch (_) {}
  }

  /// "15/12 18:42", a data do jogo salvo na lista.
  static String quando(DateTime d) {
    String dois(int n) => n.toString().padLeft(2, '0');
    return '${dois(d.day)}/${dois(d.month)} ${dois(d.hour)}:${dois(d.minute)}';
  }

  /// "Economia · Normal · 6 jogadores" (ou "Campanha: missão 3"; "Desafio do dia"), o tipo do jogo.
  static String tipo(Map<String, dynamic> j) {
    final mis = j['mis'];
    if (mis is int) return 'Campanha: missão ${mis + 1}';
    final modo = switch (j['modo']) {
      'realista' => 'Realista',
      'economia' => 'Economia',
      _ => 'Simples',
    };
    final nivel = switch (j['dif']) {
      'facil' => 'Fácil',
      'dificil' => 'Difícil',
      _ => 'Normal',
    };
    final adv = j['adv'];
    return [
      if (j['des'] != null) 'Desafio do dia',
      modo,
      nivel,
      if (adv is int) '${adv + 1} jogadores',
    ].join(' · ');
  }
}
