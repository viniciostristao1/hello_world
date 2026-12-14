import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Uma partida terminada na tabela de recordes (só neste aparelho).
class Recorde {
  const Recorde({
    required this.pontos,
    required this.data,
    required this.vitoria,
    required this.nivel,
    required this.jogadores,
    required this.modo,
    required this.segundos,
    this.desafio,
  });

  final int pontos;
  final DateTime data;
  final bool vitoria;

  /// 'facil', 'normal' ou 'dificil'.
  final String nivel;
  final int jogadores;

  /// 'classico' ou 'realista'.
  final String modo;

  /// Tempo de jogo (segundos de jogo, já com a velocidade).
  final int segundos;

  /// Data do desafio do dia (AAAA-MM-DD), se foi um.
  final String? desafio;

  Map<String, dynamic> toJson() => {
    'p': pontos,
    'd': data.millisecondsSinceEpoch,
    'v': vitoria,
    'n': nivel,
    'j': jogadores,
    'm': modo,
    's': segundos,
    if (desafio != null) 'x': desafio,
  };

  static Recorde? deJson(Object? j) {
    try {
      final m = j as Map<String, dynamic>;
      return Recorde(
        pontos: m['p'] as int,
        data: DateTime.fromMillisecondsSinceEpoch(m['d'] as int),
        vitoria: m['v'] as bool,
        nivel: m['n'] as String,
        jogadores: m['j'] as int,
        modo: m['m'] as String,
        segundos: m['s'] as int,
        desafio: m['x'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Tabela dos 10 melhores resultados, guardada no aparelho.
abstract final class Recordes {
  static const chave = 'recordes_v1';
  static const maximo = 10;

  static Future<List<Recorde>> carregar() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final s = sp.getString(chave);
      if (s == null) return [];
      return [for (final j in jsonDecode(s) as List) ?Recorde.deJson(j)];
    } catch (_) {
      return [];
    }
  }

  /// Registra [r]; devolve a posição (1 = novo recorde) ou nulo se não entrou nos 10 melhores.
  static Future<int?> registrar(Recorde r) async {
    try {
      final lista = await carregar();
      lista.add(r);
      lista.sort((a, b) => b.pontos.compareTo(a.pontos));
      final top = lista.take(maximo).toList();
      final sp = await SharedPreferences.getInstance();
      await sp.setString(chave, jsonEncode([for (final x in top) x.toJson()]));
      final i = top.indexWhere((x) => x.data == r.data && x.pontos == r.pontos);
      return i < 0 ? null : i + 1;
    } catch (_) {
      return null;
    }
  }

  static Future<void> apagar() async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.remove(chave);
    } catch (_) {}
  }
}
