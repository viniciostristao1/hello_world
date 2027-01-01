import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../models/mundo.dart';
import 'campanha.dart';
import 'tipos.dart';

export 'tipos.dart';

part 'economia.dart';
part 'mercado.dart';
part 'bolsa.dart';

/// Dono de um território sem facção.
const int kNeutro = -1;

/// Facção do jogador. As IAs são 1..adversarios.
const int kJogador = 0;

const double kProducaoPorSeg = 1.0;
const double kTetoProducao = 99;

/// Aeroporto: os aviões que saem do território voam nesta vez mais rápido.
const double kBonusAeroporto = 1.5;

/// Guarda do último território (v0.29.0, pedido do dono, 18/12/2026: "o que faria as IAs sobreviverem
/// por mais tempo é criar uma regra do 1 território"; vale para todos, você também, em todos os modos).
/// Quem fica com um território só tem nele, além dos aviões, até [kGuardaMax] aviões de guarda: só
/// defendem (nunca saem para atacar), caem primeiro quando o país é atacado e se refazem
/// [kGuardaPorSeg] por segundo (vezes a velocidade dos aviões novos), também enquanto o dono tem mais
/// territórios, mas só valem quando ele tem um só. No lugar da capital ×3 (v0.21.2 a v0.28.0), que
/// crescia com os aviões do dono; a guarda é fixa, e o mapa a mostra num escudo.
const double kGuardaMax = 50;
const double kGuardaPorSeg = 1;

/// Enquanto tem menos territórios que isto, a IA só ataca neutros (pedido do dono, 18/12/2026: "afinal
/// neutros não atacam"), a não ser quem a está atacando; sem neutro no palco, ataca como antes.
const int kExpansaoIA = 3;

/// Fração dos aviões que a IA deixa em casa ao atacar (pedido do dono, 18/12/2026: "para o país de
/// origem não ficar vazio"). O jogador continua mandando tudo (como no State.io).
const double kReservaIA = 0.25;

const double kVelocidadeAviao =
    16.25; // unidades de mapa por segundo (a v0.10.0 cortou a metade: era 32.5)
const int kTropasIniciais = 25;

/// Máximo de facções controladas pela IA (18 jogadores no total, contando o jogador; eram 15 até a
/// v0.37.0).
const int kMaxAdversarios = 17;

/// Máximo de jogadores numa mesma aliança.
const int kMaxAlianca = 3;

/// Nível do jogo: define a inteligência e o ritmo das IAs e como elas negociam.
///
/// Combate (ver a skill `niveis-ia`):
/// - fácil: devagar (decide a cada ~9 s), produz 60%, hesita (40% das jogadas não fazem nada),
///   escolhe alvo quase ao acaso e ataca só com a maior base e sem folga (margem 0);
/// - normal: decide a cada ~5 s, hesita em 20%, produz 80%, ataca o alvo mais barato e perto juntando
///   origens, folga de 3 (era mais rápido até a v0.7.0; o dono achou duro demais);
/// - difícil: decide a cada ~1,3 s, escolhe o alvo quase sem ruído, folga de 2 e **defende**: reforça o
///   território que vai ser atacado antes de o ataque chegar, não esvazia um território ameaçado para
///   atacar e prefere como alvo quem a está atacando (é o que o faz vencer o normal).
///
/// Diplomacia: no fácil as IAs convidam o jogador cedo e aceitam quase tudo; no difícil convidam
/// tarde e raramente, e quase sempre exigem que o proponente tenha mais aviões.
enum Dificuldade {
  facil(
    intervaloIA: 9,
    producao: 0.6,
    margem: 0,
    ruido: 14,
    passividade: 0.4,
    multiOrigem: false,
    defende: false,
    reforcoAliado: 0.5,
    graca: 20,
    pedidoDesde: 8,
    diploMin: 12,
    diploMax: 25,
    chancePedido: 0.7,
    exigeAvioes: 0.4,
  ),
  normal(
    intervaloIA: 5,
    producao: 0.8,
    margem: 3,
    ruido: 6,
    passividade: 0.2,
    multiOrigem: true,
    defende: false,
    reforcoAliado: 0.4,
    graca: 15,
    pedidoDesde: 25,
    diploMin: 25,
    diploMax: 50,
    chancePedido: 0.5,
    exigeAvioes: 0.6,
  ),
  dificil(
    intervaloIA: 1.3,
    producao: 1.0,
    margem: 2,
    ruido: 0.8,
    passividade: 0,
    multiOrigem: true,
    defende: true,
    reforcoAliado: 0.3,
    graca: 8,
    pedidoDesde: 60,
    diploMin: 40,
    diploMax: 80,
    chancePedido: 0.25,
    exigeAvioes: 0.8,
  );

  const Dificuldade({
    required this.intervaloIA,
    required this.producao,
    required this.margem,
    required this.ruido,
    required this.passividade,
    required this.multiOrigem,
    required this.defende,
    required this.reforcoAliado,
    required this.graca,
    required this.pedidoDesde,
    required this.diploMin,
    required this.diploMax,
    required this.chancePedido,
    required this.exigeAvioes,
  });

  /// Segundos médios entre duas jogadas de combate de cada IA.
  final double intervaloIA;

  /// Fração da produção normal (1 aviões/s por território) que as IAs deste nível produzem.
  final double producao;

  /// Aviões a mais que a IA exige ter, além da defesa, para atacar (0 = ataca com 1 a mais).
  final double margem;

  /// Quanto a escolha de alvo é embaralhada ao acaso (pontos somados à nota de cada alvo).
  final double ruido;

  /// Chance de a IA não fazer nada numa jogada (hesitação).
  final double passividade;

  /// Junta vários territórios no mesmo ataque (senão só a maior base ataca).
  final bool multiOrigem;

  /// Defende: reforça o território que vai ser atacado antes de o ataque chegar, não usa como origem
  /// um território ameaçado e prefere como alvo quem a está atacando.
  final bool defende;

  /// Fração dos aviões parados que esta IA manda quando um aliado pede reforços (o fácil é generoso).
  final double reforcoAliado;

  /// Segundos de jogo em que a IA ainda não joga (não ataca nem negocia): o jogador se organiza.
  /// Era 30 s para todas (v0.18.3); fácil 30, normal 25 e difícil 20 na v0.21.3 (pedido do dono:
  /// "senão vira muita vantagem para mim"); fácil 20, normal 15 e difícil 8 desde a v0.29.0 (pedido do
  /// dono, 18/12/2026), junto com a guarda e as IAs que começam pelos neutros.
  final double graca;

  /// Segundos de jogo antes de uma IA poder convidar o jogador para uma aliança.
  final double pedidoDesde;

  /// Intervalo (segundos de jogo) entre duas rodadas de diplomacia de cada IA.
  final double diploMin;
  final double diploMax;

  /// Chance de uma rodada de diplomacia que sorteou o jogador virar convite a ele.
  final double chancePedido;

  /// Chance de a IA exigir que o proponente tenha mais aviões que ela para aceitar uma aliança.
  /// Nas demais (1 menos isto) ela aceita mesmo sendo mais forte que o proponente.
  final double exigeAvioes;
}

enum Resultado { andamento, vitoria, derrota }

enum Relacao { neutra, aliada, guerra }

/// O que aconteceu quando alguém propôs uma aliança.
enum RespostaAlianca { aceitou, recusou, cheia, jaAliados, eliminado, aguarde }

/// Chance de uma IA aliada trair a aliança numa rodada de diplomacia (modo realista).
extension TraicaoPorNivel on Dificuldade {
  double get chanceTraicao => switch (this) {
    Dificuldade.facil => 0.01,
    Dificuldade.normal => 0.025,
    Dificuldade.dificil => 0.05,
  };
}

/// Chance de a IA gastar a jogada comprando uma melhoria (só no modo realista).
extension MelhoriaPorNivel on Dificuldade {
  double get chanceMelhorar => switch (this) {
    Dificuldade.facil => 0.25,
    Dificuldade.normal => 0.5,
    Dificuldade.dificil => 0.9,
  };
}

enum TipoAviso { alianca, guerra, saiu }

/// O que aconteceu quando alguém tentou comprar uma melhoria.
enum RespostaMelhoria { comprou, modoSimples, naoEhSeu, jaTem, semAvioes }

/// O que aconteceu quando o jogador pediu reforços aos aliados.
enum RespostaReforco { enviou, aguarde, semAvioes, semDestino, semAliados }

/// Fato diplomático para a tela mostrar ("Azuis + Verdes: aliança formada").
class Aviso {
  Aviso(this.tipo, this.a, this.b, this.em);

  final TipoAviso tipo;
  final int a;
  final int b;

  /// `Partida.tempo` em que aconteceu.
  final double em;
}

/// Uma IA pede aliança ao jogador; some sozinho se ele não responder até [expira].
class PedidoAlianca {
  PedidoAlianca(this.de, this.expira);

  final int de;
  final double expira;
}

class Config {
  const Config({
    this.adversarios = 3,
    this.dificuldade = Dificuldade.normal,
    this.semente = 1,
    this.bonusAvioes = 0,
    this.producao = 1.0,
    this.cor = 0,
    this.modo = Modo.classico,
    this.limite = 0,
    this.desafio,
    this.neblina = false,
    this.missao,
  });

  /// De 1 a 17 facções controladas pela IA (no menu, de 3 a 17).
  final int adversarios;
  final Dificuldade dificuldade;
  final int semente;

  /// Aviões a mais no país inicial do jogador (escolha do menu: 10, 20, 30 ou 50).
  final int bonusAvioes;

  /// Velocidade com que os aviões novos surgem, para todos (0,25x a 2,5x; 1 = 1 por segundo).
  final double producao;

  /// Identidade (cor e emblema) do jogador, de 0 a 17.
  final int cor;

  /// Clássico ou realista (tipos de território, tipos fixos por país).
  final Modo modo;

  /// Duração máxima em segundos de jogo (0 = sem limite). No fim, vence quem tem mais mundo.
  final double limite;

  /// Neblina de guerra (só no modo realista): o número dos países longe dos seus e dos aliados some
  /// (sem "?", decisão do dono).
  final bool neblina;

  /// Data (AAAA-MM-DD) se for o desafio do dia: mesma semente e regras para todo mundo.
  final String? desafio;

  /// Índice em `kMissoes` se a partida é uma missão da campanha.
  final int? missao;

  /// O desafio do dia de [d]: 6 jogadores, normal, 10 minutos, semente da data.
  factory Config.doDia(DateTime d) => Config(
    adversarios: 5,
    dificuldade: Dificuldade.normal,
    semente: d.year * 10000 + d.month * 100 + d.day,
    bonusAvioes: 10,
    limite: 600,
    desafio:
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
  );
}

class EstadoTerritorio {
  EstadoTerritorio(this.dono, this.tropas);

  int dono;

  /// Fracionário por causa da produção contínua; a tela mostra o piso.
  double tropas;

  /// `Partida.tempo` da última troca de dono (a tela faz o clarão da conquista).
  double mudouEm = -100;

  /// Melhorias compradas (bits de `Melhoria.bit`); somem quando o território é conquistado.
  int melhorias = 0;

  bool tem(Melhoria m) => melhorias & m.bit != 0;

  int get inteiras => tropas.floor();
}

/// Intervalo (s) entre um avião e o seguinte do mesmo grupo: 0,2 s, menor nos grupos grandes para a fila
/// inteira caber em [kFilaMax] s, nunca abaixo de 1/6 s (6 por segundo): com no máximo 3 lado a lado
/// (pedido do dono, 31/12/2026), mais rápido que isso vira borrão (99 aviões: 16 s; 300: 50 s).
const double kPassoAviao = 0.2;
const double kPassoAviaoMin = 1 / 6;
const double kFilaMax = 16;

/// Um grupo de aviões em voo entre dois territórios. Cada avião vale 1 e tem a sua posição: saem em
/// fila, um a cada [passo] segundos, voam todos à mesma velocidade e chegam um a um (v0.33.0).
class Esquadrao {
  Esquadrao({
    required this.origem,
    required this.destino,
    required this.dono,
    required int quantidade,
    required this.de,
    required this.para,
    this.velocidade = kVelocidadeAviao,
    this.entrega,
    int? total,
  }) : total = math.max(total ?? quantidade, quantidade),
       duracao = math.max(0.7, (para - de).distance / velocidade) {
    fora = this.total - quantidade;
  }

  final int origem;
  final int destino;
  final int dono;

  /// Economia: aviões vendidos no Mercado a esta facção (nulo nos voos comuns). Se o país de
  /// destino não é mais dela na chegada, seguem para outro país dela.
  final int? entrega;

  /// Aviões que o grupo tinha ao sair (não muda).
  final int total;

  /// Quantos já saíram do grupo, sempre os da frente: pousaram ou caíram no cruzamento. O avião [k]
  /// ainda voa se `k >= fora`.
  late int fora;

  /// Quantos aviões ainda voam.
  int get quantidade => total - fora;

  final Offset de;
  final Offset para;
  final double velocidade;

  /// Tempo de voo (s) de um avião: é quando o primeiro do grupo chega.
  final double duracao;
  double decorrido = 0;

  /// Segundos entre um avião e o seguinte.
  late final double passo = (kFilaMax / total).clamp(
    kPassoAviaoMin,
    kPassoAviao,
  );

  /// Instante (s) em que o último avião do grupo chega.
  double get fim => duracao + (total - 1) * passo;

  /// Segundos até o próximo avião do grupo chegar.
  double get restante => math.max(0, duracao + fora * passo - decorrido);

  /// Fração do caminho feita pelo avião [k]: negativa antes de decolar, 1 ao chegar.
  double progressoDe(int k) => (decorrido - k * passo) / duracao;

  /// Quantos aviões chegaram ao destino e ainda não foram contados. Chamar depois de somar o tempo.
  int pousoPendente() {
    if (decorrido < duracao) return 0;
    final chegaram = ((decorrido - duracao) / passo + 1e-9).floor() + 1;
    return math.max(0, math.min(chegaram, total) - fora);
  }
}

/// Regras do jogo, sem nada de tela: dá para testar e rodar sem Flutter.
class Partida {
  Partida._(this.mundo, this.config, this._rng, this.estado)
    : producaoVivo = config.producao,
      _relogioIA = List.filled(config.adversarios + 1, 0.0),
      _relogioDiplo = List.filled(config.adversarios + 1, 0.0),
      guarda = List.filled(config.adversarios + 1, kGuardaMax),
      _tipos = [
        for (final t in mundo.territorios)
          t.jogavel ? tipoPorId(t.id) : TipoTerritorio.comum,
      ];

  factory Partida.nova(Mundo mundo, Config config) {
    final rng = math.Random(config.semente);
    final estado = [
      for (final t in mundo.territorios)
        EstadoTerritorio(
          kNeutro,
          t.jogavel
              ? (8 + 22 * math.pow(t.area / mundo.areaRef, 0.4)).roundToDouble()
              : 0,
        ),
    ];
    return Partida._(mundo, config, rng, estado);
  }

  final Mundo mundo;
  final Config config;
  final math.Random _rng;
  final List<EstadoTerritorio> estado;
  final List<Esquadrao> esquadroes = [];
  final List<double> _relogioIA;
  final List<double> _relogioDiplo;
  final List<TipoTerritorio> _tipos;

  /// Aviões de guarda de cada facção ([kGuardaMax]): só valem no território de quem tem um só.
  final List<double> guarda;

  /// Velocidade com que os aviões novos surgem, para todos (0,25× a 2,5×); o jogador muda no jogo.
  double producaoVivo;

  bool get realista => config.modo == Modo.realista;

  /// Modo Economia (nasce do Realista: tipos, neblina e número com defesa; sem as melhorias).
  bool get economia => config.modo == Modo.economia;

  /// Tipos de território, neblina e número com defesa: Realista e Economia.
  bool get _herdaTipos => realista || economia;

  /// O que cada território produz (Economia).
  late final List<Recurso> _recursos = [
    for (final t in mundo.territorios) recursoPorId(t.id),
  ];

  /// Os grandes produtores da Bolsa ([kGrandesProdutores]).
  late final List<bool> _grandes = [
    for (final t in mundo.territorios) kGrandesProdutores.contains(t.id),
  ];

  /// Economia da partida (nula fora do modo Economia).
  late final EstadoEconomia? eco = economia
      ? EstadoEconomia(faccoes, estado.length)
      : null;

  /// Neblina de guerra ligada (só vale no Realista e no Economia).
  bool get neblina => _herdaTipos && config.neblina;

  /// Alcance da visão com neblina, em unidades de mapa (o mapa tem ~1781 de largura).
  static const double kAlcanceVisao = 330;

  /// O número de aviões do território [i] aparece para o jogador? Sempre, sem neblina e nos países
  /// dele e de aliados; com neblina, nos outros só se algum país do jogador ou de aliado está ao
  /// alcance da visão.
  bool numeroVisivel(int i) {
    if (!neblina) return true;
    final d = estado[i].dono;
    if (d != kNeutro && aliados(kJogador, d)) return true;
    final a = mundo.territorios[i].ancora;
    for (final j in mundo.jogaveis) {
      final dj = estado[j].dono;
      if (dj == kNeutro || !aliados(kJogador, dj)) continue;
      if ((mundo.territorios[j].ancora - a).distance <= kAlcanceVisao) {
        return true;
      }
    }
    return false;
  }

  /// Tipo do território [i]: no modo clássico todos são planície (nada muda).
  TipoTerritorio tipo(int i) => _herdaTipos ? _tipos[i] : TipoTerritorio.comum;

  /// Defesa do território [i]: a do tipo vezes 1,5 se tem Fortaleza. É o que multiplica a tropa (e a
  /// guarda) de quem é atacado.
  double defesaDe(int i) =>
      tipo(i).defesa * (estado[i].tem(Melhoria.fortaleza) ? 1.5 : 1.0);

  /// Aviões de guarda no território [i]: os do dono, se é o último território dele; senão 0.
  double guardaEm(int i) => _ehCapital(i) ? guarda[estado[i].dono] : 0;

  /// O máximo da guarda agora: [kGuardaMax]; no Economia, vezes `ParametrosEconomia.capitalNoComeco`
  /// até `comecoAte` (desligado: 1).
  double get guardaMaxima {
    final e = eco;
    return kGuardaMax *
        (e == null || tempo >= e.p.comecoAte ? 1.0 : e.p.capitalNoComeco);
  }

  /// Quantos aviões de ataque derrubam o território [i] agora: (tropa + guarda) × defesa. É o número
  /// que o mapa mostra a quem atacaria.
  double forcaDefesa(int i) => (estado[i].tropas + guardaEm(i)) * defesaDe(i);

  /// O último território de uma facção, onde vale a guarda ([kGuardaMax]).
  bool ehCapital(int i) => _ehCapital(i);

  bool _ehCapital(int i) {
    final d = estado[i].dono;
    return d != kNeutro && d < contagem.length && contagem[d] == 1;
  }

  /// Limite de aviões do território [i] (99, ou 150 com Depósito).
  double tetoDe(int i) =>
      estado[i].tem(Melhoria.deposito) ? kTetoComDeposito : kTetoProducao;

  /// Quantas das três primeiras melhorias o território [i] já tem.
  int _compradas(int i) => [
    Melhoria.fortaleza,
    Melhoria.porto,
    Melhoria.aeroporto,
  ].where(estado[i].tem).length;

  /// Custo de comprar [m] em [i] agora (nulo se já tem ou não há mais o que comprar).
  int? custoMelhoria(int i, Melhoria m) {
    if (estado[i].tem(m)) return null;
    if (m == Melhoria.deposito) return kCustoDeposito;
    return kCustosMelhoria[_compradas(i)];
  }

  /// Aviões inteiros do dono [f] somados em todos os territórios dele.
  int _totalDe(int f) => [
    for (final i in mundo.jogaveis)
      if (estado[i].dono == f) estado[i].inteiras,
  ].fold(0, (a, b) => a + b);

  /// Compra a melhoria [m] no território [i] para [dono]. O custo é dividido por igual entre todos
  /// os territórios do dono (decisão do dono, 14/12/2026). Só no modo realista.
  RespostaMelhoria melhorar(int i, Melhoria m, int dono) {
    if (!realista) return RespostaMelhoria.modoSimples;
    if (!iniciada || acabou || estado[i].dono != dono) {
      return RespostaMelhoria.naoEhSeu;
    }
    final custo = custoMelhoria(i, m);
    if (custo == null) return RespostaMelhoria.jaTem;
    if (_totalDe(dono) < custo) return RespostaMelhoria.semAvioes;
    // o custo é dividido por igual entre todos os territórios do dono (como um império); quem não
    // tem a parte dele paga o que tem e o resto é redividido entre os demais. Sobras do
    // arredondamento ficam com os mais cheios.
    var falta = custo;
    while (falta > 0) {
      final ativos = [
        for (final j in mundo.jogaveis)
          if (estado[j].dono == dono && estado[j].inteiras > 0) j,
      ]..sort((a, b) => estado[b].tropas.compareTo(estado[a].tropas));
      if (ativos.isEmpty) break;
      final base = falta ~/ ativos.length;
      final extra = falta % ativos.length;
      for (var k = 0; k < ativos.length; k++) {
        final paga = base + (k < extra ? 1 : 0);
        final tira = math.min(paga, estado[ativos[k]].inteiras);
        estado[ativos[k]].tropas -= tira;
        falta -= tira;
      }
    }
    estado[i].melhorias |= m.bit;
    return RespostaMelhoria.comprou;
  }

  /// Alianças vigentes (2 ou 3 facções cada). Quem está fora de todas está sozinho.
  final List<Set<int>> aliancas = [];
  final Set<int> _guerras = {};
  final List<Aviso> avisos = [];
  PedidoAlianca? pedido;

  double tempo = 0;

  /// Desliga as jogadas das IAs (testes que precisam de um alvo que ninguém mais ataque).
  bool iaAtiva = true;

  /// Nível de cada IA que não é o da partida (os testes põem IAs de níveis diferentes para se enfrentarem).
  @visibleForTesting
  final Map<int, Dificuldade> nivelPorFaccao = {};

  /// Nível da facção [f] (o da partida, salvo `nivelPorFaccao`).
  Dificuldade nivel(int f) => nivelPorFaccao[f] ?? config.dificuldade;

  /// Testes: força a chance de a IA exigir mais aviões (1 = sempre exige, 0 = nunca).
  @visibleForTesting
  double? exigeAvioesForcado;

  /// Desliga só a diplomacia das IAs (aliar-se entre elas e pedir aliança ao jogador).
  bool diplomaciaAtiva = true;
  bool iniciada = false;
  Resultado resultado = Resultado.andamento;

  /// Territórios de cada facção (índice = facção). Atualizado a cada `avancar`.
  late List<int> contagem = List.filled(config.adversarios + 1, 0);

  /// Missão da campanha em curso (nulo no jogo livre).
  Missao? get missao => config.missao == null ? null : kMissoes[config.missao!];

  /// Territórios que a missão manda conquistar (os do mundo todo se a lista é vazia).
  late final List<int> alvos = () {
    final m = missao;
    if (m == null) return const <int>[];
    if (m.paises.isEmpty) return mundo.jogaveis.toList();
    return [for (final id in m.paises) ?mundo.indiceDe(id)];
  }();

  /// Onde o jogo acontece: na missão, só a região dela (IAs e jogador); no jogo livre, o mundo todo.
  Iterable<int> get _palco => missao == null ? mundo.jogaveis : alvos;

  /// Países que aparecem no mapa quando a missão é um pedaço do mundo (pedido do dono, 14/12/2026:
  /// a tela abre enquadrada na região e o resto nem aparece). Nulo no jogo livre e na missão do
  /// mundo todo.
  late final Set<int>? regiao = missao == null || missao!.paises.isEmpty
      ? null
      : alvos.toSet();

  /// O território [i] é desenhado? (fora da região da missão, não)
  bool aparece(int i) => regiao?.contains(i) ?? true;

  /// O território [i] é jogável e, na missão, é da região? Só esses recebem aviões.
  bool naRegiao(int i) =>
      i >= 0 &&
      i < estado.length &&
      mundo.territorios[i].jogavel &&
      (missao == null || alvos.contains(i));

  /// Quantos alvos da missão são do jogador.
  int get alvosMeus => alvos.where((i) => estado[i].dono == kJogador).length;

  bool get missaoCompleta =>
      missao != null &&
      alvos.isNotEmpty &&
      alvos.every((i) => estado[i].dono == kJogador);

  /// O jogador e os aliados já têm todos os alvos, mas a missão só vale com tudo dele: falta declarar guerra a um aliado.
  bool get missaoPedeGuerra =>
      missao != null &&
      !acabou &&
      !missaoCompleta &&
      alvos.every((i) => aliados(kJogador, estado[i].dono));

  /// Parte do mapa (em área) que a facção [f] domina, de 0 a 1. É o "percentual do mundo".
  double dominio(int f) {
    var total = 0.0, meu = 0.0;
    for (final i in mundo.jogaveis) {
      final a = mundo.territorios[i].area;
      total += a;
      if (estado[i].dono == f) meu += a;
    }
    return total == 0 ? 0 : meu / total;
  }

  int get faccoes => config.adversarios + 1;
  int get totalJogaveis => mundo.jogaveis.length;
  bool get acabou => resultado != Resultado.andamento;

  /// A partida acabou por tempo (modo com limite), não por território.
  bool tempoEsgotado = false;

  /// Segundos de jogo que faltam (nulo se a partida não tem limite).
  double? get restante =>
      config.limite > 0 ? math.max(0, config.limite - tempo) : null;

  double _dominioDoGrupo(int f) =>
      membrosAlianca(f).fold(0.0, (s, m) => s + dominio(m));

  /// Fixa o país do jogador e espalha as IAs pelo mundo (cada uma bem longe das anteriores).
  void iniciar(int inicioJogador) {
    assert(mundo.territorios[inicioJogador].jogavel);
    assert(config.adversarios >= 1 && config.adversarios <= kMaxAdversarios);
    final escolhidos = <int>[inicioJogador];
    _tomar(inicioJogador, kJogador);
    estado[inicioJogador].tropas += config.bonusAvioes;
    for (var f = 1; f < faccoes; f++) {
      final candidatos = <(double, int)>[];
      for (final i in _palco) {
        if (escolhidos.contains(i)) continue;
        final d = escolhidos
            .map(
              (e) => (mundo.territorios[e].ancora - mundo.territorios[i].ancora)
                  .distance,
            )
            .reduce(math.min);
        candidatos.add((d, i));
      }
      candidatos.sort((a, b) => b.$1.compareTo(a.$1));
      final i = candidatos[_rng.nextInt(math.min(5, candidatos.length))].$2;
      escolhidos.add(i);
      _tomar(i, f);
      if (missao != null) {
        estado[i].tropas = missao!.avioesDosRivais.toDouble();
      }
      _relogioIA[f] = nivel(f).intervaloIA * (1 + _rng.nextDouble());
      _relogioDiplo[f] = _rng.nextDouble() * config.dificuldade.diploMax;
    }
    if (economia) {
      for (var f = 0; f < faccoes; f++) {
        eco!.dinheiro[f] = eco!.p.dinheiroInicial;
      }
    }
    iniciada = true;
    _recontar();
  }

  void _tomar(int i, int dono) {
    estado[i]
      ..dono = dono
      ..tropas = kTropasIniciais.toDouble()
      ..mudouEm = tempo;
  }

  /// Manda todas as tropas de cada origem de [dono] para [destino] (como no State.io).
  /// Devolve quantos esquadrões saíram. Na missão, só países da região recebem aviões (pedido do
  /// dono, 14/12/2026): fora dela nenhuma IA ataca, e ali o jogador produziria em paz.
  /// [reserva]: fração que fica em cada origem (a IA guarda [kReservaIA]).
  int enviar(
    Iterable<int> origens,
    int destino,
    int dono, {
    double fracao = 1,
    double reserva = 0,
  }) {
    if (!iniciada || acabou) return 0;
    if (!naRegiao(destino)) return 0;
    var n = 0;
    for (final o in origens.toSet()) {
      if (o == destino) continue;
      final e = estado[o];
      if (e.dono != dono || e.inteiras < 1) continue;
      final q = reserva > 0
          ? _paraAtacar(o, reserva)
          : fracao >= 1
          ? e.inteiras
          : math.max(1, (e.inteiras * fracao).floor());
      if (q < 1) continue;
      _decolar(o, destino, q);
      n++;
    }
    return n;
  }

  /// Modo automático (pedido do dono, 14/12/2026: ajuda quando há muitos países e alguns com aviões
  /// demais): divide os aviões de [origem] em duas metades para os 2 países de [dono] com menos
  /// aviões, contando os dele já a caminho deles (assim tocar de novo espalha, em vez de encher os
  /// mesmos dois). O avião ímpar vai para o mais fraco; com um só outro país, vai tudo para ele.
  /// Devolve os destinos que receberam aviões, do mais fraco para o outro.
  List<int> distribuir(int origem, int dono) {
    if (!iniciada || acabou) return const [];
    final total = estado[origem].dono == dono ? estado[origem].inteiras : 0;
    if (total < 1) return const [];
    final aCaminho = <int, int>{};
    for (final s in esquadroes) {
      if (s.dono == dono) {
        aCaminho[s.destino] = (aCaminho[s.destino] ?? 0) + s.quantidade;
      }
    }
    double forca(int i) => estado[i].tropas + (aCaminho[i] ?? 0);
    final meus =
        [
          for (final i in _palco)
            if (i != origem && estado[i].dono == dono) i,
        ]..sort((a, b) {
          final c = forca(a).compareTo(forca(b));
          return c != 0 ? c : a.compareTo(b);
        });
    if (meus.isEmpty) return const [];
    final partes = meus.length == 1
        ? [total]
        : [total - total ~/ 2, total ~/ 2];
    final destinos = <int>[];
    for (var k = 0; k < partes.length; k++) {
      if (partes[k] < 1) continue;
      _decolar(origem, meus[k], partes[k]);
      destinos.add(meus[k]);
    }
    return destinos;
  }

  /// Tira [quantidade] aviões de [origem] e os põe no ar rumo a [destino], em nome do dono dela.
  /// [entrega]: aviões vendidos no Mercado a essa facção (ver `Esquadrao.entrega`).
  void _decolar(int origem, int destino, int quantidade, {int? entrega}) {
    final e = estado[origem];
    e.tropas -= quantidade;
    if (economia) _ataqueContra(e.dono, estado[destino].dono);
    esquadroes.add(
      Esquadrao(
        origem: origem,
        destino: destino,
        dono: e.dono,
        quantidade: quantidade,
        de: mundo.territorios[origem].ancora,
        para: mundo.territorios[destino].ancora,
        velocidade:
            (e.tem(Melhoria.aeroporto)
                ? kVelocidadeAviao * kBonusAeroporto
                : kVelocidadeAviao) *
            (economia ? _fatorVoo(origem) : 1.0),
        entrega: entrega,
      ),
    );
  }

  /// Dois esquadrões inimigos indo em sentidos contrários entre os mesmos dois países se encontram no
  /// ar e se anulam avião por avião, a partir dos da frente; quem ainda não decolou é pego na origem.
  /// Assim, dois países que mandam tudo um contra o outro não trocam de dono: só o saldo ataca
  /// (pedido do dono, 14/12/2026).
  void _cruzamentos() {
    for (var i = 0; i < esquadroes.length; i++) {
      final a = esquadroes[i];
      for (var j = i + 1; j < esquadroes.length; j++) {
        final b = esquadroes[j];
        if (a.origem != b.destino || a.destino != b.origem) continue;
        if (aliados(a.dono, b.dono)) continue;
        while (a.quantidade > 0 &&
            b.quantidade > 0 &&
            math.max(0, a.progressoDe(a.fora)) +
                    math.max(0, b.progressoDe(b.fora)) >=
                1) {
          a.fora++;
          b.fora++;
          eco?.bolsa.guerra.soma(2);
        }
      }
    }
    esquadroes.removeWhere((s) => s.quantidade <= 0);
  }

  void avancar(double dt) {
    if (!iniciada || acabou) return;
    tempo += dt;
    while (tempo >= _proxAmostra) {
      historico.add(List.of(contagem));
      _proxAmostra += kIntervaloHistorico;
    }
    for (final i in mundo.jogaveis) {
      final e = estado[i];
      final teto = tetoDe(i);
      if (e.dono != kNeutro && e.tropas < teto) {
        e.tropas = math.min(teto, e.tropas + _producaoEm(i) * dt);
      }
    }
    final gMax = guardaMaxima;
    for (var f = 0; f < faccoes; f++) {
      if (guarda[f] < gMax) {
        guarda[f] = math.min(
          gMax,
          guarda[f] + kGuardaPorSeg * producaoVivo * dt,
        );
      }
    }
    for (final s in esquadroes) {
      s.decorrido += dt;
    }
    _cruzamentos();
    for (final s in List.of(esquadroes)) {
      final n = s.pousoPendente();
      if (n == 0) continue;
      if (_desviaEntrega(s)) continue;
      s.fora += n;
      _chegada(s, n);
      if (s.quantidade <= 0) esquadroes.remove(s);
    }
    if (economia) _economiaAvancar(dt);
    for (var f = 1; iaAtiva && f < faccoes; f++) {
      if (tempo < nivel(f).graca) continue;
      _relogioIA[f] -= dt;
      if (_relogioIA[f] <= 0) {
        _relogioIA[f] += nivel(f).intervaloIA * (0.7 + 0.6 * _rng.nextDouble());
        _jogadaIA(f);
      }
    }
    if (diplomaciaAtiva) {
      for (var f = 1; f < faccoes; f++) {
        _relogioDiplo[f] -= dt;
        if (_relogioDiplo[f] <= 0) {
          _relogioDiplo[f] += _proximaDiplomacia();
          _diplomaciaIA(f);
        }
      }
    }
    final p = pedido;
    if (p != null &&
        (tempo > p.expira ||
            !viva(p.de) ||
            aliados(p.de, kJogador) ||
            membrosAlianca(p.de).any((m) => emGuerra(m, kJogador)))) {
      pedido = null;
    }
    _recontar();
  }

  /// Compra do Mercado cujo país de destino caiu no caminho: o que ainda voa segue para outro país de
  /// quem comprou, o que mais precisa (se ele não tem mais país, volta para quem vendeu). Devolve se
  /// desviou.
  bool _desviaEntrega(Esquadrao s) {
    final r = s.entrega;
    if (r == null || estado[s.destino].dono == r || !aliados(r, s.dono)) {
      return false;
    }
    final novo = destinoDeReforco(r) ?? destinoDeReforco(s.dono);
    if (novo == null || novo == s.destino) return false;
    esquadroes
      ..remove(s)
      ..add(
        Esquadrao(
          origem: s.destino,
          destino: novo,
          dono: s.dono,
          quantidade: s.quantidade,
          de: mundo.territorios[s.destino].ancora,
          para: mundo.territorios[novo].ancora,
          velocidade: s.velocidade,
          entrega: estado[novo].dono == r ? r : null,
        ),
      );
    return true;
  }

  /// [n] aviões de [s] tocam o destino: cada um soma 1 (seu ou de aliado) ou derruba 1 da defesa.
  void _chegada(Esquadrao s, int n) {
    final e = estado[s.destino];
    if (e.dono != kNeutro && aliados(e.dono, s.dono)) {
      e.tropas += n;
      return;
    }
    if (economia) _atingido(s.destino);
    // cada atacante derruba 1/defesa defensor (defesa = 1 fora do modo realista); no último território
    // do dono, a guarda cai primeiro
    final m = defesaDe(s.destino);
    final g = guardaEm(s.destino);
    final defesa = (e.tropas + g) * m;
    // dos dois lados: quem ataca perde o que gasta contra a defesa, e quem defende, o que cai
    eco?.bolsa.guerra.soma(math.min(n.toDouble(), defesa) * (1 + 1 / m));
    if (n > defesa) {
      if (g > 0) guarda[e.dono] = 0;
      e
        ..dono = s.dono
        ..tropas = n - defesa
        ..melhorias = 0
        ..mudouEm = tempo;
      if (economia) {
        eco!.revolta(s.destino);
        if (eco!.p.bolsaAtiva) _noticiaDeConquista(s.destino);
      }
    } else {
      final mortos = n / m;
      final daGuarda = math.min(g, mortos);
      if (g > 0) guarda[e.dono] = g - daGuarda;
      e.tropas = math.max(0, e.tropas - (mortos - daGuarda));
    }
  }

  /// Ataques a caminho de territórios de [dono] por aviões que não são dele nem de aliados,
  /// somados por território atacado (o mais urgente primeiro): aviões e segundos até chegar.
  List<({int destino, int quantidade, double restante})> ataquesA(int dono) {
    final por = <int, ({int quantidade, double restante})>{};
    for (final e in esquadroes) {
      if (estado[e.destino].dono != dono || aliados(dono, e.dono)) continue;
      final falta = e.restante;
      final a = por[e.destino];
      por[e.destino] = (
        quantidade: (a?.quantidade ?? 0) + e.quantidade,
        restante: a == null ? falta : math.min(a.restante, falta),
      );
    }
    return [
      for (final k in por.entries)
        (
          destino: k.key,
          quantidade: k.value.quantidade,
          restante: k.value.restante,
        ),
    ]..sort((a, b) => a.restante.compareTo(b.restante));
  }

  /// Amostras do mundo de cada facção (número de territórios) a cada [kIntervaloHistorico] s de
  /// jogo; a tela do fim da partida desenha o gráfico com elas.
  final List<List<int>> historico = [];
  double _proxAmostra = 0;
  static const double kIntervaloHistorico = 5;

  bool viva(int f) => contagem[f] > 0 || esquadroes.any((s) => s.dono == f);

  @visibleForTesting
  void recontarParaTeste() => _recontar();

  void _recontar() {
    final c = List.filled(faccoes, 0);
    for (final i in mundo.jogaveis) {
      final d = estado[i].dono;
      if (d != kNeutro) c[d]++;
    }
    contagem = c;
    if (eco?.jogadorFaliu ?? false) {
      resultado = Resultado.derrota;
      return;
    }
    // alianças são dinâmicas: quem foi eliminado sai delas e libera a vaga
    for (final g in aliancas.toList()) {
      g.removeWhere((m) => m != kJogador && !viva(m));
      if (g.length < 2) aliancas.remove(g);
    }
    if (missao != null) {
      // missão: vence quem tem sozinho todos os alvos; sem território ou sem tempo é derrota
      if (missaoCompleta) {
        resultado = Resultado.vitoria;
      } else if (contagem[kJogador] == 0) {
        resultado = Resultado.derrota;
      } else if (config.limite > 0 && tempo >= config.limite) {
        tempoEsgotado = true;
        resultado = Resultado.derrota;
      }
      return;
    }
    // Fim do jogo: vitória quando não resta inimigo vivo (ver abaixo); derrota quando o jogador fica sem território (aviões
    // em voo não contam). A vitória vem primeiro: se os aliados têm tudo, vale, mesmo sem território seu.
    // (pedido do dono, 14/12/2026) Basta não restar nenhum inimigo vivo: se só o jogador e os
    // aliados têm território (ou aviões em voo), o jogo acaba, mesmo com territórios neutros livres.
    final tudoDeles =
        [
          for (var f = 0; f < faccoes; f++) f,
        ].every((f) => !viva(f) || aliados(kJogador, f)) &&
        contagem.any((n) => n > 0);
    if (tudoDeles) {
      resultado = Resultado.vitoria;
    } else if (contagem[kJogador] == 0) {
      resultado = Resultado.derrota;
    } else if (config.limite > 0 && tempo >= config.limite) {
      // tempo esgotado: vence se o grupo do jogador tem mais mundo que qualquer outro
      tempoEsgotado = true;
      final meu = _dominioDoGrupo(kJogador);
      var melhor = 0.0;
      for (var f = 1; f < faccoes; f++) {
        if (aliados(kJogador, f)) continue;
        melhor = math.max(melhor, _dominioDoGrupo(f));
      }
      resultado = meu > melhor ? Resultado.vitoria : Resultado.derrota;
    }
  }

  // ---- diplomacia ----

  /// Alianças valem entre quem está no mesmo conjunto; cada um é aliado de si mesmo.
  Set<int> membrosAlianca(int f) {
    for (final a in aliancas) {
      if (a.contains(f)) return a;
    }
    return {f};
  }

  bool aliados(int a, int b) =>
      a == b || (a >= 0 && b >= 0 && membrosAlianca(a).contains(b));

  static int _chave(int a, int b) => a < b ? a * 100 + b : b * 100 + a;

  bool emGuerra(int a, int b) => a != b && _guerras.contains(_chave(a, b));

  Relacao relacao(int a, int b) => aliados(a, b)
      ? Relacao.aliada
      : (emGuerra(a, b) ? Relacao.guerra : Relacao.neutra);

  /// Força de uma facção: aviões parados nos territórios mais os que estão voando.
  double forca(int f) {
    var s = 0.0;
    for (final i in mundo.jogaveis) {
      if (estado[i].dono == f) s += estado[i].inteiras;
    }
    for (final e in esquadroes) {
      if (e.dono == f) s += e.quantidade;
    }
    return s;
  }

  /// As duas alianças juntas ainda cabem no limite de [kMaxAlianca]?
  bool cabeAlianca(int a, int b) =>
      {...membrosAlianca(a), ...membrosAlianca(b)}.length <= kMaxAlianca;

  /// Força da aliança inteira de [f] (ele sozinho, se não tem aliança): é ela que convence.
  double forcaGrupo(int f) =>
      membrosAlianca(f).fold(0.0, (s, m) => s + forca(m));

  /// Chance de a IA exigir mais aviões do proponente (a do nível, salvo `exigeAvioesForcado`).
  double get _exigeAvioes =>
      exigeAvioesForcado ?? config.dificuldade.exigeAvioes;

  /// Segundos de jogo até o jogador poder propor de novo a quem recusou.
  static const double kEsperaAposRecusa = 20;
  final Map<int, double> _esperaAte = {};

  /// Segundos que faltam para o jogador poder propor de novo a [f] (0 = já pode).
  double esperaPara(int f) => math.max(0, (_esperaAte[f] ?? 0) - tempo);

  double _proximaDiplomacia() {
    final d = config.dificuldade;
    return d.diploMin + _rng.nextDouble() * (d.diploMax - d.diploMin);
  }

  /// [de] propõe aliança a [para], em nome da aliança dele (a força que conta é a do grupo).
  /// Cada membro da aliança de [para] decide: se [de] é mais forte, aceita; se não é, só aceita
  /// quando não exige mais aviões (chance `1 - exigeAvioes` do nível: 60% no fácil, 40% no normal,
  /// 20% no difícil). Quem aceita sai da guerra com todos os novos aliados. Quando o jogador é
  /// recusado, espera [kEsperaAposRecusa] segundos de jogo para insistir com o mesmo.
  RespostaAlianca propor(int de, int para) {
    if (!viva(para)) return RespostaAlianca.eliminado;
    if (aliados(de, para)) return RespostaAlianca.jaAliados;
    if (!cabeAlianca(de, para)) return RespostaAlianca.cheia;
    if (de == kJogador && esperaPara(para) > 0) return RespostaAlianca.aguarde;
    final fd = forcaGrupo(de);
    for (final m in membrosAlianca(para)) {
      if (fd <= forca(m) && _rng.nextDouble() < _exigeAvioes) {
        if (de == kJogador) _esperaAte[para] = tempo + kEsperaAposRecusa;
        return RespostaAlianca.recusou;
      }
    }
    _unir(de, para);
    return RespostaAlianca.aceitou;
  }

  void _unir(int a, int b) {
    final novo = {...membrosAlianca(a), ...membrosAlianca(b)};
    aliancas.removeWhere((g) => g.any(novo.contains));
    aliancas.add(novo);
    for (final x in novo) {
      for (final y in novo) {
        if (x < y) _guerras.remove(_chave(x, y));
      }
    }
    avisos.add(Aviso(TipoAviso.alianca, a, b, tempo));
  }

  /// [de] declara guerra a [contra]. Se eram aliados, [de] sai da aliança (os outros seguem).
  /// A partir daí [contra] passa a priorizar [de] como alvo.
  void declararGuerra(int de, int contra) {
    if (de == contra || contra == kNeutro || de == kNeutro) return;
    if (aliados(de, contra)) {
      final g = membrosAlianca(de);
      g.remove(de);
      if (g.length < 2) aliancas.remove(g);
    }
    _guerras.add(_chave(de, contra));
    avisos.add(Aviso(TipoAviso.guerra, de, contra, tempo));
  }

  /// A IA [f] aliada trai um aliado mais fraco (só no modo realista, raramente).
  bool _traicaoDaIA(int f) {
    if (!_herdaTipos || nivel(f).chanceTraicao <= 0) return false;
    final vitimas = [
      for (final m in membrosAlianca(f))
        if (m != f && viva(m) && forca(f) > forca(m) * 1.2) m,
    ];
    if (vitimas.isEmpty || _rng.nextDouble() >= nivel(f).chanceTraicao) {
      return false;
    }
    declararGuerra(f, vitimas[_rng.nextInt(vitimas.length)]);
    return true;
  }

  /// O jogador responde ao pedido de aliança de uma IA (sem a regra dos aviões: a decisão é dele).
  void responderPedido(bool aceitar) {
    final p = pedido;
    pedido = null;
    if (p == null || !aceitar || !viva(p.de) || !cabeAlianca(p.de, kJogador)) {
      return;
    }
    _unir(p.de, kJogador);
  }

  @visibleForTesting
  void diplomaciaDaIAParaTeste(int f) => _diplomaciaIA(f);

  /// A IA [f] tenta uma aliança: com outra IA mais fraca (que aceita pela regra dos aviões) ou,
  /// pedindo ao jogador, que decide.
  void _diplomaciaIA(int f) {
    if (!viva(f)) return;
    if (_traicaoDaIA(f)) return;
    // de vez em quando a IA sai da aliança (poucas vezes: as alianças mudam, mas devagar)
    final minha = membrosAlianca(f);
    if (minha.length > 1 && _rng.nextDouble() < kChanceSairAlianca) {
      minha.remove(f);
      if (minha.length < 2) aliancas.remove(minha);
      avisos.add(Aviso(TipoAviso.saiu, f, f, tempo));
      return;
    }
    final cands = [
      for (var g = 0; g < faccoes; g++)
        if (g != f &&
            viva(g) &&
            !aliados(f, g) &&
            !emGuerra(f, g) &&
            cabeAlianca(f, g))
          g,
    ];
    if (cands.isEmpty) return;
    final g = cands[_rng.nextInt(cands.length)];
    if (g == kJogador) {
      // o convite vale em nome da aliança de [f]: ninguém da dupla pode estar em guerra com o jogador
      final d = config.dificuldade;
      final limpo = membrosAlianca(f).every((m) => !emGuerra(m, kJogador));
      if (pedido == null &&
          limpo &&
          tempo >= d.pedidoDesde &&
          _rng.nextDouble() < d.chancePedido) {
        pedido = PedidoAlianca(f, tempo + 25);
      }
    } else if (forcaGrupo(f) > forca(g) && _rng.nextDouble() < 0.5) {
      propor(f, g);
    }
  }

  /// Chance, a cada rodada de diplomacia, de uma IA aliada deixar a aliança.
  static const double kChanceSairAlianca = 0.04;

  // ---- reforços de aliados ----

  /// Segundos de jogo entre dois pedidos de reforço ao mesmo aliado.
  static const double kEsperaReforco = 30;
  final Map<int, double> _reforcoAte = {};

  /// Segundos que faltam para o aliado [a] atender outro pedido de reforço (0 = já pode).
  double esperaReforcoDe(int a) => math.max(0, (_reforcoAte[a] ?? 0) - tempo);

  /// Território de [de] que mais precisa de reforço: o que tem ataque hostil a caminho maior que a
  /// defesa (o de maior falta); sem ameaça, o de menos aviões.
  int? destinoDeReforco(int de) {
    int? pior;
    var falta = 0.0;
    int? fraco;
    for (final i in _palco) {
      if (estado[i].dono != de) continue;
      if (fraco == null || estado[i].tropas < estado[fraco].tropas) fraco = i;
      final f = _hostilIndo(de, i) - estado[i].tropas - _jaIndo(de, i);
      if (f > falta) {
        falta = f;
        pior = i;
      }
    }
    return pior ?? fraco;
  }

  /// Territórios do aliado [a] que mandariam aviões: os mais cheios e sem ataque a caminho, até somar
  /// a fração `reforcoAliado` do nível sobre todos os aviões parados dele. Vazio se sobra pouco (<8).
  List<int> _fontesDeReforco(int a) {
    var total = 0;
    for (final i in mundo.jogaveis) {
      if (estado[i].dono == a) total += estado[i].inteiras;
    }
    final alvo = (total * nivel(a).reforcoAliado).floor();
    if (alvo < 8) return [];
    final livres = [
      for (final i in mundo.jogaveis)
        if (estado[i].dono == a &&
            estado[i].inteiras >= 6 &&
            _hostilIndo(a, i) == 0)
          i,
    ]..sort((x, y) => estado[y].tropas.compareTo(estado[x].tropas));
    final usar = <int>[];
    var soma = 0;
    for (final i in livres) {
      usar.add(i);
      soma += estado[i].inteiras;
      if (soma >= alvo) break;
    }
    return soma >= 8 ? usar : [];
  }

  /// O jogador [de] pede reforços a todos os aliados: cada um manda parte dos aviões parados para o
  /// território dele que mais precisa e só atende de novo depois de [kEsperaReforco] s. Devolve o que
  /// aconteceu, quantos aviões saíram, quais aliados ajudaram e para onde foram.
  ({
    RespostaReforco resposta,
    int avioes,
    List<int> quem,
    int? destino,
    double espera,
  })
  pedirReforcos(int de) {
    final aliadosDe = [
      for (final m in membrosAlianca(de))
        if (m != de && viva(m)) m,
    ];
    if (aliadosDe.isEmpty) {
      return (
        resposta: RespostaReforco.semAliados,
        avioes: 0,
        quem: <int>[],
        destino: null,
        espera: 0,
      );
    }
    final destino = destinoDeReforco(de);
    if (destino == null) {
      return (
        resposta: RespostaReforco.semDestino,
        avioes: 0,
        quem: <int>[],
        destino: null,
        espera: 0,
      );
    }
    var avioes = 0;
    var espera = 0.0;
    final quem = <int>[];
    for (final a in aliadosDe) {
      final w = esperaReforcoDe(a);
      if (w > 0) {
        espera = math.max(espera, w);
        continue;
      }
      final fontes = _fontesDeReforco(a);
      if (fontes.isEmpty) continue;
      final qtd = fontes.fold<int>(0, (s, i) => s + estado[i].inteiras);
      enviar(fontes, destino, a);
      _reforcoAte[a] = tempo + kEsperaReforco;
      avioes += qtd;
      quem.add(a);
    }
    final resposta = quem.isNotEmpty
        ? RespostaReforco.enviou
        : (espera > 0 ? RespostaReforco.aguarde : RespostaReforco.semAvioes);
    return (
      resposta: resposta,
      avioes: avioes,
      quem: quem,
      destino: destino,
      espera: espera,
    );
  }

  /// Aliado de alguém com quem [f] está em guerra.
  bool _aliadoDeInimigo(int f, int dono) =>
      membrosAlianca(dono).any((m) => m != dono && emGuerra(f, m));

  // ---- IA de combate ----

  /// Aviões produzidos por segundo num território de [dono] (as IAs seguem o `producao` do nível).
  /// Produção do território [i]: a do dono vezes o fator do tipo (modo realista).
  double _producaoEm(int i) =>
      _producaoDe(estado[i].dono) *
      tipo(i).producao *
      (estado[i].tem(Melhoria.porto) ? 1.5 : 1.0) *
      (economia ? _fatorProducao(i) : 1.0);

  double _producaoDe(int dono) {
    if (dono == kNeutro) return 0;
    return kProducaoPorSeg *
        producaoVivo *
        (dono == kJogador ? 1.0 : nivel(dono).producao);
  }

  /// Aviões de [f] e de aliados dele já a caminho do território [j].
  double _jaIndo(int f, int j) {
    var s = 0.0;
    for (final e in esquadroes) {
      if (e.destino == j && aliados(f, e.dono)) s += e.quantidade;
    }
    return s;
  }

  /// Aviões inimigos de [f] a caminho do território [i].
  double _hostilIndo(int f, int i) {
    var s = 0.0;
    for (final e in esquadroes) {
      if (e.destino == i && !aliados(f, e.dono)) s += e.quantidade;
    }
    return s;
  }

  /// Segundos até o primeiro esquadrão hostil a [i] chegar (nulo se nenhum vem).
  double? _chegadaHostil(int f, int i) {
    double? m;
    for (final e in esquadroes) {
      if (e.destino != i || aliados(f, e.dono)) continue;
      final falta = e.restante;
      if (m == null || falta < m) m = falta;
    }
    return m;
  }

  /// [a] tem aviões a caminho de um território de [f] (ou de aliado dele).
  bool _agrideDe(int a, int f) {
    if (aliados(a, f)) return false;
    for (final e in esquadroes) {
      if (e.dono == a && aliados(f, estado[e.destino].dono)) return true;
    }
    return false;
  }

  /// Alvo escolhido pela IA [f]: o território mais barato e mais perto da sua maior base, nunca de
  /// aliado; quem está em guerra com [f] (e, menos, os aliados dele) tem prioridade. O `ruido` do
  /// nível embaralha a nota; o nível que defende prefere também quem a está atacando.
  /// Com menos de [kExpansaoIA] territórios, só neutros, quem a está atacando e quem está em guerra
  /// com ela (v0.29.0); sem neutro no palco, qualquer um, como antes.
  @visibleForTesting
  int? alvoDaIA(int f) {
    final n = nivel(f);
    final meus = [
      for (final i in mundo.jogaveis)
        if (estado[i].dono == f) i,
    ];
    if (meus.isEmpty) return null;
    meus.sort((a, b) => estado[b].tropas.compareTo(estado[a].tropas));
    final base = mundo.territorios[meus.first].ancora;
    final soNeutros =
        meus.length < kExpansaoIA &&
        _palco.any((j) => estado[j].dono == kNeutro);
    int? alvo;
    var melhor = double.infinity;
    for (final j in _palco) {
      final dono = estado[j].dono;
      if (aliados(f, dono)) continue;
      if (soNeutros &&
          dono != kNeutro &&
          !emGuerra(f, dono) &&
          !_agrideDe(dono, f)) {
        continue;
      }
      final dist = (mundo.territorios[j].ancora - base).distance;
      var pts =
          forcaDefesa(j) +
          dist / 50 +
          _rng.nextDouble() * n.ruido -
          (tipo(j).producao - 1) * 8;
      if (dono != kNeutro) {
        if (emGuerra(f, dono)) {
          pts -= 20;
        } else if (_aliadoDeInimigo(f, dono)) {
          pts -= 8;
        }
        if (n.defende && _agrideDe(dono, f)) pts -= 12; // retalia quem a ataca
        // quem lucra com um acordo comercial prefere outro alvo (v0.34.0)
        if (economia && temAcordo(f, dono)) {
          pts += NumerosBolsa.evitaParceiro;
        }
      }
      if (pts < melhor) {
        melhor = pts;
        alvo = j;
      }
    }
    return alvo;
  }

  /// O ataque que a IA [f] faria agora: o [alvoDaIA] e as origens (das mais próximas do alvo) até
  /// somarem mais aviões que a defesa mais a margem do nível. Nulo se não há ataque que valha.
  @visibleForTesting
  ({int alvo, List<int> fontes})? planoDaIA(int f) {
    final n = nivel(f);
    final meus = [
      for (final i in mundo.jogaveis)
        if (estado[i].dono == f) i,
    ];
    if (meus.isEmpty) return null;
    meus.sort((a, b) => estado[b].tropas.compareTo(estado[a].tropas));
    if (estado[meus.first].inteiras < 6) return null;
    final alvo = alvoDaIA(f);
    if (alvo == null) return null;

    final pAlvo = mundo.territorios[alvo].ancora;
    var fontes =
        [
          for (final i in meus)
            if (_paraAtacar(i, kReservaIA) >= 2 &&
                !(n.defende && _hostilIndo(f, i) > 0))
              i,
        ]..sort(
          (a, b) => (mundo.territorios[a].ancora - pAlvo).distance.compareTo(
            (mundo.territorios[b].ancora - pAlvo).distance,
          ),
        );
    if (!n.multiOrigem) {
      fontes = [
        for (final i in fontes)
          if (i == meus.first) i,
      ];
    }
    if (fontes.isEmpty) return null;

    final precisa = forcaDefesa(alvo) + n.margem;
    final usar = <int>[];
    var soma = 0.0;
    for (final i in fontes) {
      usar.add(i);
      soma += _paraAtacar(i, kReservaIA);
      if (soma > precisa) break;
    }
    return soma > precisa ? (alvo: alvo, fontes: usar) : null;
  }

  /// Aviões que saem de [i] num ataque que deixa a fração [reserva] em casa.
  int _paraAtacar(int i, double reserva) =>
      (estado[i].inteiras * (1 - reserva)).floor();

  @visibleForTesting
  void jogadaIA(int f) => _jogadaIA(f);

  /// Uma jogada da IA [f]: defender o que vai ser atacado (difícil) ou atacar. O fácil ainda pode
  /// hesitar e não fazer nada.
  void _jogadaIA(int f) {
    final n = nivel(f);
    if (n.passividade > 0 && _rng.nextDouble() < n.passividade) return;
    if (n.defende && _defender(f)) return;
    if (realista && _rng.nextDouble() < n.chanceMelhorar && _melhorarIA(f)) {
      return;
    }
    if (economia) {
      if (_rng.nextDouble() < n.chanceMelhorar) _investirIA(f);
      _bolsaIA(f);
      _mercadoIA(f);
    }
    final plano = planoDaIA(f);
    if (plano != null) {
      enviar(plano.fontes, plano.alvo, f, reserva: kReservaIA);
    }
  }

  /// A IA [f] compra uma melhoria quando sobra bastante (guarda 30 aviões para atacar):
  /// Fortaleza no território ameaçado; Depósito no que está cheio; senão Porto no mais cheio.
  /// Devolve se comprou.
  bool _melhorarIA(int f) {
    final meus = [
      for (final i in mundo.jogaveis)
        if (estado[i].dono == f) i,
    ];
    if (meus.isEmpty) return false;
    final total = _totalDe(f);
    bool pode(int i, Melhoria m) {
      final c = custoMelhoria(i, m);
      return c != null && total >= c + 30;
    }

    for (final i in meus) {
      if (_hostilIndo(f, i) > 0 && pode(i, Melhoria.fortaleza)) {
        return melhorar(i, Melhoria.fortaleza, f) == RespostaMelhoria.comprou;
      }
    }
    meus.sort((a, b) => estado[b].tropas.compareTo(estado[a].tropas));
    final cheio = meus.first;
    if (estado[cheio].tropas < 40) return false;
    for (final m in [Melhoria.deposito, Melhoria.porto, Melhoria.fortaleza]) {
      if (m == Melhoria.deposito && estado[cheio].tropas < tetoDe(cheio) - 5) {
        continue;
      }
      if (pode(cheio, m)) {
        return melhorar(cheio, m, f) == RespostaMelhoria.comprou;
      }
    }
    return false;
  }

  /// Reforça cada território de [f] que vai cair (vêm mais aviões do que ele terá quando chegarem) com
  /// as bases mais próximas que ainda cheguem antes do ataque: defender mata atacantes um a um e
  /// mantém o produtor. Devolve se mandou algum reforço.
  bool _defender(int f) {
    var agiu = false;
    for (final i in mundo.jogaveis) {
      if (estado[i].dono != f) continue;
      final q = _hostilIndo(f, i);
      final t = _chegadaHostil(f, i);
      if (q <= 0 || t == null) continue;
      final defesa =
          math.min(tetoDe(i), estado[i].tropas + _producaoEm(i) * t) +
          guardaEm(i) +
          _jaIndo(f, i);
      if (defesa > q + 1) continue; // aguenta sozinho
      final falta = q + 2 - defesa;
      final bases =
          [
            for (final j in mundo.jogaveis)
              if (j != i &&
                  estado[j].dono == f &&
                  estado[j].inteiras >= 3 &&
                  _hostilIndo(f, j) == 0 &&
                  (mundo.territorios[j].ancora - mundo.territorios[i].ancora)
                              .distance /
                          kVelocidadeAviao <
                      t - 0.3)
                j,
          ]..sort(
            (a, b) =>
                (mundo.territorios[a].ancora - mundo.territorios[i].ancora)
                    .distance
                    .compareTo(
                      (mundo.territorios[b].ancora -
                              mundo.territorios[i].ancora)
                          .distance,
                    ),
          );
      final usar = <int>[];
      var soma = 0.0;
      for (final j in bases) {
        usar.add(j);
        soma += estado[j].inteiras;
        if (soma >= falta) break;
      }
      if (soma >= falta && usar.isNotEmpty) {
        enviar(usar, i, f);
        agiu = true;
      }
    }
    return agiu;
  }

  // ---- jogo salvo ----

  /// Identifica o mapa: um jogo salvo com outro `mundo.json` (índices diferentes) não pode ser retomado.
  static String assinaturaDe(Mundo m) =>
      '${m.territorios.length}:${m.jogaveis.length}:${m.territorios.last.id}';

  Map<String, dynamic> toJson() => {
    'v': 1,
    'sig': assinaturaDe(mundo),
    'adv': config.adversarios,
    'dif': config.dificuldade.name,
    'sem': config.semente,
    'bon': config.bonusAvioes,
    'prod': producaoVivo,
    if (config.neblina) 'neb': true,
    if (config.missao != null) 'mis': config.missao,
    'modo': config.modo.name,
    'lim': config.limite,
    if (config.desafio != null) 'des': config.desafio,
    'cor': config.cor,
    'tempo': tempo,
    'estado': [
      for (final e in estado) [e.dono, e.tropas, e.mudouEm, e.melhorias],
    ],
    'esq': [
      for (final s in esquadroes)
        [
          s.origem,
          s.destino,
          s.dono,
          s.quantidade,
          s.decorrido,
          s.velocidade,
          s.entrega,
          s.total,
        ],
    ],
    'aliancas': [for (final a in aliancas) a.toList()],
    'guerras': _guerras.toList(),
    'pedido': pedido == null ? null : [pedido!.de, pedido!.expira],
    'relIA': _relogioIA,
    'guarda': guarda,
    'relDiplo': _relogioDiplo,
    'hist': historico,
    'proxH': _proxAmostra,
    if (eco != null) 'eco': eco!.toJson(),
  };

  /// Reconstrói uma partida salva por [toJson]; devolve nulo se o arquivo não serve (outro mapa,
  /// versão antiga ou dado corrompido).
  static Partida? deJson(Mundo mundo, Map<String, dynamic> j) {
    try {
      if (j['v'] != 1 || j['sig'] != assinaturaDe(mundo)) return null;
      final config = Config(
        adversarios: j['adv'] as int,
        dificuldade: Dificuldade.values.byName(j['dif'] as String),
        semente: j['sem'] as int,
        bonusAvioes: (j['bon'] as int?) ?? 0,
        producao: ((j['prod'] as num?) ?? 1).toDouble(),
        cor: (j['cor'] as int?) ?? 0,
        modo: Modo.values.asNameMap()[j['modo']] ?? Modo.classico,
        limite: ((j['lim'] as num?) ?? 0).toDouble(),
        desafio: j['des'] as String?,
        neblina: j['neb'] == true,
        missao: j['mis'] as int?,
      );
      final p = Partida.nova(mundo, config);
      final est = j['estado'] as List;
      if (est.length != p.estado.length) return null;
      for (var i = 0; i < est.length; i++) {
        final e = est[i] as List;
        p.estado[i]
          ..dono = e[0] as int
          ..tropas = (e[1] as num).toDouble()
          ..mudouEm = (e[2] as num).toDouble()
          ..melhorias = e.length > 3 ? e[3] as int : 0;
      }
      p.tempo = (j['tempo'] as num).toDouble();
      for (final s in j['esq'] as List) {
        final e = s as List;
        p.esquadroes.add(
          Esquadrao(
            origem: e[0] as int,
            destino: e[1] as int,
            dono: e[2] as int,
            quantidade: e[3] as int,
            de: mundo.territorios[e[0] as int].ancora,
            para: mundo.territorios[e[1] as int].ancora,
            velocidade: e.length > 5
                ? (e[5] as num).toDouble()
                : kVelocidadeAviao,
            entrega: e.length > 6 ? e[6] as int? : null,
            total: e.length > 7 ? e[7] as int : null,
          )..decorrido = (e[4] as num).toDouble(),
        );
      }
      for (final a in j['aliancas'] as List) {
        p.aliancas.add({for (final f in a as List) f as int});
      }
      p._guerras.addAll([for (final g in j['guerras'] as List) g as int]);
      final ped = j['pedido'] as List?;
      if (ped != null) {
        p.pedido = PedidoAlianca(ped[0] as int, (ped[1] as num).toDouble());
      }
      final ria = j['relIA'] as List, rd = j['relDiplo'] as List;
      for (var f = 0; f < p._relogioIA.length; f++) {
        p._relogioIA[f] = (ria[f] as num).toDouble();
        p._relogioDiplo[f] = (rd[f] as num).toDouble();
      }
      final gs = j['guarda'] as List?;
      for (var f = 0; gs != null && f < p.guarda.length; f++) {
        p.guarda[f] = (gs[f] as num).toDouble();
      }
      for (final h in (j['hist'] as List?) ?? const []) {
        p.historico.add([for (final n in h as List) n as int]);
      }
      p._proxAmostra = ((j['proxH'] as num?) ?? p.tempo).toDouble();
      if (p.eco != null && j['eco'] != null) {
        p.eco!.carregar(j['eco'] as Map<String, dynamic>);
      }
      p.iniciada = true;
      p._recontar();
      return p;
    } catch (_) {
      return null;
    }
  }
}
