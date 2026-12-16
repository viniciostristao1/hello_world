import 'dart:convert';
import 'dart:io';

import 'package:conquista_mundo/models/mundo.dart';

/// Carrega o mapa direto do arquivo (o teste roda com a pasta `app/` como diretório atual).
Mundo carregarMundoDeTeste() => Mundo.fromJson(
  jsonDecode(File('assets/mundo.json').readAsStringSync())
      as Map<String, dynamic>,
);

/// O mapa dividido do Economia (`kMapaEconomia`).
Mundo carregarMundoEconomiaDeTeste() => Mundo.fromJson(
  jsonDecode(File('assets/mundo_economia.json').readAsStringSync())
      as Map<String, dynamic>,
);

int idx(Mundo m, String id) => m.indiceDe(id)!;
