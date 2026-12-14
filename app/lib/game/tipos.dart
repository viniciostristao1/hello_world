/// Modo de jogo escolhido no menu (passo 3 do NOVO JOGO): "Simples" (clássico) ou "Realista".
///
/// - clássico: todos os territórios iguais (o jogo de sempre);
/// - realista: cada território tem um **tipo** (Potência, Comum ou Remoto) fixo por país, que muda
///   quanto produz e quão difícil é conquistar (ver a skill `modo-realista`).
enum Modo { classico, realista }

/// Tipo de território no modo realista. `producao` multiplica os aviões novos por segundo; `defesa`
/// multiplica a tropa de quem é atacado (cada atacante só derruba `1/defesa` defensor). A tela mostra
/// já o número que basta superar para conquistar (`tropas × defesa`).
enum TipoTerritorio {
  potencia('Potência', 'P', 1.3, 1.0),
  comum('Comum', '', 1.0, 1.0),
  remoto('Remoto', 'R', 0.6, 1.4);

  const TipoTerritorio(this.nome, this.letra, this.producao, this.defesa);

  final String nome;

  /// Letra do selo no mapa (vazia no tipo Comum: não leva selo).
  final String letra;
  final double producao;
  final double defesa;
}

/// Lista fixa (decisão do dono, 14/12/2026): países de economia grande.
const kPotencias = {'USA', 'CHN', 'DEU', 'FRA', 'IND', 'CAN', 'AUS'};

/// Lista fixa: países isolados, de montanha, deserto ou gelo (produzem pouco, são duros de tomar).
const kRemotos = {
  'GRL', 'MNG', 'BOL', 'AFG', 'TCD', 'NER', 'MLI', 'MRT', 'LBY', 'KAZ', //
};

/// Tipo fixo do território [id]; o que não está nas listas é Comum.
TipoTerritorio tipoPorId(String id) {
  if (kPotencias.contains(id)) return TipoTerritorio.potencia;
  if (kRemotos.contains(id)) return TipoTerritorio.remoto;
  return TipoTerritorio.comum;
}
