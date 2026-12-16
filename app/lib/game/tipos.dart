/// Modo de jogo escolhido no menu (passo 3 do NOVO JOGO): "Simples" (clássico) ou "Realista".
///
/// - clássico: todos os territórios iguais (o jogo de sempre);
/// - realista: cada território tem um **tipo** (Potência, Comum ou Remoto) fixo por país, que muda
///   quanto produz e quão difícil é conquistar (ver a skill `modo-realista`);
/// - economia: nasce do realista (tipos, neblina), com dinheiro, evoluções e dívida (skill
///   `modo-economia`).
enum Modo { classico, realista, economia }

/// Tipo de território no modo realista. `producao` multiplica os aviões novos por segundo; `defesa`
/// multiplica a tropa de quem é atacado (cada atacante só derruba `1/defesa` defensor). A tela mostra
/// já o número que basta superar para conquistar (`tropas × defesa`).
enum TipoTerritorio {
  potencia('Potência', 1.3, 1.0),
  comum('Comum', 1.0, 1.0),
  remoto('Remoto', 0.6, 1.4);

  const TipoTerritorio(this.nome, this.producao, this.defesa);

  final String nome;
  final double producao;
  final double defesa;
}

/// Lista fixa (decisão do dono, 14/12/2026): países de economia grande.
const kPotencias = {'USA', 'CHN', 'DEU', 'FRA', 'IND', 'CAN', 'AUS'};

/// Lista fixa: países isolados, de montanha, deserto ou gelo (produzem pouco, são duros de tomar).
const kRemotos = {
  'GRL', 'MNG', 'BOL', 'AFG', 'TCD', 'NER', 'MLI', 'MRT', 'LBY', 'KAZ', //
  // partes do mapa dividido do Economia (v0.27.0; a parte que fica com o id do país mantém o tipo
  // dele; EUA Oeste e Brasil Norte são Comuns): gelo, deserto e montanha
  'CAN_N', 'RUS_SIB', 'RUS_ORI', 'CHN_O', 'AUS_O', //
};

/// Tipo fixo do território [id]; o que não está nas listas é Comum.
TipoTerritorio tipoPorId(String id) {
  if (kPotencias.contains(id)) return TipoTerritorio.potencia;
  if (kRemotos.contains(id)) return TipoTerritorio.remoto;
  return TipoTerritorio.comum;
}

/// Melhoria de um território no modo realista (comprada com aviões, pelo botão do topo).
/// As três primeiras custam 30, 60 e 100 na ordem em que são compradas no mesmo território; o
/// depósito custa sempre 150. Quando o território é conquistado, as melhorias se perdem.
enum Melhoria {
  fortaleza('Fortaleza', 'defesa ×1,5'),
  porto('Porto', 'produção ×1,5'),
  aeroporto('Aeroporto', 'aviões voam ×1,5 mais rápido'),
  deposito('Depósito', 'limite de aviões sobe de 99 para 150');

  const Melhoria(this.nome, this.efeito);

  final String nome;
  final String efeito;

  int get bit => 1 << index;
}

/// Custos das três primeiras melhorias, na ordem de compra no mesmo território.
const kCustosMelhoria = [30, 60, 100];

/// Custo do depósito (fixo).
const kCustoDeposito = 150;

/// Limite de aviões num território com depósito.
const double kTetoComDeposito = 150;
