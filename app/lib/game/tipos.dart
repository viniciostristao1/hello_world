/// Modo de jogo escolhido no menu (passo 3 do NOVO JOGO): "Simples" (clássico) ou "Realista".
///
/// - clássico: todos os territórios iguais, sem tratados nem traição (o jogo de sempre);
/// - realista: cada território tem um **tipo** (produz mais ou menos, defende melhor ou pior) e a
///   diplomacia ganha **tratados de paz** com prazo e **traição** (ver a skill `modo-realista`).
enum Modo { classico, realista }

/// Tipo de território no modo realista. `producao` multiplica os aviões novos por segundo; `defesa`
/// multiplica os aviões que ficam de pé quando o território é atacado (cada atacante só derruba
/// `1/defesa` defensor).
enum TipoTerritorio {
  metropole('Metrópole', 'M', 1.8, 1.0),
  industrial('Industrial', 'I', 1.4, 1.0),
  planicie('Planície', '', 1.0, 1.0),
  fortaleza('Fortaleza', 'F', 0.7, 1.5),
  deserto('Deserto', 'D', 0.4, 0.9);

  const TipoTerritorio(this.nome, this.letra, this.producao, this.defesa);

  final String nome;

  /// Letra do selo no mapa (vazia na planície: o tipo comum não leva selo).
  final String letra;
  final double producao;
  final double defesa;
}

/// Tipo fixo do território [id]: o mesmo mapa dá sempre os mesmos tipos (não muda de partida para
/// partida). Hash do código do país, sem dado real de economia ou relevo: é uma regra do jogo.
/// Proporção: 12% metrópole, 20% industrial, 30% planície, 20% fortaleza, 18% deserto.
TipoTerritorio tipoPorId(String id) {
  var h = 0x811C9DC5;
  for (final c in id.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xFFFFFFFF;
  }
  final x = (h % 10007) / 10007;
  if (x < 0.12) return TipoTerritorio.metropole;
  if (x < 0.32) return TipoTerritorio.industrial;
  if (x < 0.62) return TipoTerritorio.planicie;
  if (x < 0.82) return TipoTerritorio.fortaleza;
  return TipoTerritorio.deserto;
}
