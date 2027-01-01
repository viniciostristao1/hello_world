import 'partida.dart';

/// Uma missão da campanha: conquistar sozinho todos os países de uma região contra as IAs, dentro de
/// um tempo. Aliados não contam: só vale o que é do jogador (ver a skill `campanha`).
class Missao {
  const Missao({
    required this.nome,
    required this.paises,
    required this.adversarios,
    required this.dificuldade,
    required this.limite,
    this.modo = Modo.classico,
    this.bonus = 10,
    this.avioesDosRivais = kTropasIniciais,
  });

  final String nome;

  /// Ids dos países da missão (vazio = o mundo inteiro).
  final List<String> paises;
  final int adversarios;
  final Dificuldade dificuldade;

  /// Segundos de jogo para cumprir a missão.
  final double limite;
  final Modo modo;

  /// Aviões a mais no país do jogador, no começo.
  final int bonus;

  /// Aviões com que cada IA começa, fora a guarda do último país ([kGuardaMax]). Nas três primeiras
  /// missões é 0: com quase um país por jogador, todos começam no último país, e com 25 mais a guarda
  /// ninguém conseguia atacar ninguém (travou da v0.29.0 à v0.38.1; ver a skill `campanha`).
  final int avioesDosRivais;

  String get resumo {
    final alvo = paises.isEmpty ? 'o mundo todo' : '${paises.length} países';
    final nivel = switch (dificuldade) {
      Dificuldade.facil => 'fácil',
      Dificuldade.normal => 'normal',
      Dificuldade.dificil => 'difícil',
    };
    final ias = adversarios == 1 ? '1 IA' : '$adversarios IAs';
    return 'Conquiste $alvo · $ias ($nivel) · ${(limite / 60).round()} min'
        '${modo == Modo.realista ? ' · Realista' : ''}';
  }
}

const List<Missao> kMissoes = [
  Missao(
    nome: 'América do Sul',
    paises: ['ARG', 'BOL', 'BRA', 'COL', 'PER'],
    adversarios: 3,
    dificuldade: Dificuldade.facil,
    limite: 360,
    bonus: 50,
    avioesDosRivais: 0,
  ),
  Missao(
    nome: 'América do Norte',
    paises: ['CAN', 'GRL', 'MEX', 'USA'],
    adversarios: 3,
    dificuldade: Dificuldade.facil,
    limite: 480,
    bonus: 50,
    avioesDosRivais: 0,
  ),
  Missao(
    nome: 'Europa',
    paises: ['DEU', 'FRA', 'RUS', 'SWE'],
    adversarios: 3,
    dificuldade: Dificuldade.normal,
    limite: 480,
    bonus: 70,
    avioesDosRivais: 0,
  ),
  Missao(
    nome: 'África',
    paises: [
      'AGO',
      'COD',
      'DZA',
      'ETH',
      'LBY',
      'MLI',
      'MOZ',
      'MRT',
      'NER',
      'NGA',
      'SDN',
      'TCD',
      'ZAF',
    ],
    adversarios: 4,
    dificuldade: Dificuldade.normal,
    limite: 600,
  ),
  Missao(
    nome: 'Ásia',
    paises: [
      'AFG',
      'CHN',
      'IDN',
      'IND',
      'IRN',
      'KAZ',
      'MMR',
      'MNG',
      'SAU',
      'TUR',
    ],
    adversarios: 5,
    dificuldade: Dificuldade.normal,
    limite: 600,
  ),
  Missao(
    nome: 'Duas Américas',
    paises: ['ARG', 'BOL', 'BRA', 'COL', 'PER', 'CAN', 'GRL', 'MEX', 'USA'],
    adversarios: 5,
    dificuldade: Dificuldade.dificil,
    limite: 480,
  ),
  Missao(
    nome: 'O mundo em 15 minutos',
    paises: [],
    adversarios: 7,
    dificuldade: Dificuldade.dificil,
    limite: 900,
    modo: Modo.realista,
  ),
];

/// A configuração da partida da missão [i] (a mesma semente sempre: as estrelas medem o jogador).
Config configDaMissao(int i) {
  final m = kMissoes[i];
  return Config(
    adversarios: m.adversarios,
    dificuldade: m.dificuldade,
    limite: m.limite,
    modo: m.modo,
    semente: 7000 + i,
    bonusAvioes: m.bonus,
    missao: i,
  );
}

/// Estrelas de uma vitória em [tempo] segundos: 1 ao vencer, 2 em menos de 2/3 do tempo, 3 em menos de 1/3.
int estrelasDaVitoria(Missao m, double tempo) {
  if (tempo <= m.limite / 3) return 3;
  if (tempo <= m.limite * 2 / 3) return 2;
  return 1;
}
