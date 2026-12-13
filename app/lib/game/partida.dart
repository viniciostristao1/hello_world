import 'dart:math' as math;
import 'dart:ui';

import '../models/mundo.dart';

/// Dono de um território sem facção.
const int kNeutro = -1;

/// Facção do jogador. As IAs são 1..adversarios.
const int kJogador = 0;

const double kProducaoPorSeg = 1.0;
const double kTetoProducao = 99;
const double kVelocidadeAviao = 65; // unidades de mapa por segundo (1/4 da v0.1; pedido do dono)
const int kTropasIniciais = 25;

enum Dificuldade {
  facil(3.6),
  normal(2.2),
  dificil(1.3);

  const Dificuldade(this.intervaloIA);

  /// Segundos médios entre duas jogadas de cada IA.
  final double intervaloIA;
}

enum Resultado { andamento, vitoria, derrota }

class Config {
  const Config({this.adversarios = 3, this.dificuldade = Dificuldade.normal, this.semente = 1});

  /// De 1 a 6 facções controladas pela IA.
  final int adversarios;
  final Dificuldade dificuldade;
  final int semente;
}

class EstadoTerritorio {
  EstadoTerritorio(this.dono, this.tropas);

  int dono;

  /// Fracionário por causa da produção contínua; a tela mostra o piso.
  double tropas;

  /// `Partida.tempo` da última troca de dono (a tela faz o clarão da conquista).
  double mudouEm = -100;

  int get inteiras => tropas.floor();
}

/// Um grupo de aviões em voo entre dois territórios.
class Esquadrao {
  Esquadrao({
    required this.origem,
    required this.destino,
    required this.dono,
    required this.quantidade,
    required this.de,
    required this.para,
  }) : duracao = math.max(0.7, (para - de).distance / kVelocidadeAviao);

  final int origem;
  final int destino;
  final int dono;
  final int quantidade;
  final Offset de;
  final Offset para;
  final double duracao;
  double decorrido = 0;

  double get progresso => (decorrido / duracao).clamp(0.0, 1.0);
}

/// Regras do jogo, sem nada de tela: dá para testar e rodar sem Flutter.
class Partida {
  Partida._(this.mundo, this.config, this._rng, this.estado)
      : _relogioIA = List.filled(config.adversarios + 1, 0.0);

  factory Partida.nova(Mundo mundo, Config config) {
    final rng = math.Random(config.semente);
    final estado = [
      for (final t in mundo.territorios)
        EstadoTerritorio(
          kNeutro,
          t.jogavel ? (8 + 22 * math.pow(t.area / mundo.areaMax, 0.4)).roundToDouble() : 0,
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

  double tempo = 0;

  /// Desliga as jogadas das IAs (testes que precisam de um alvo que ninguém mais ataque).
  bool iaAtiva = true;
  bool iniciada = false;
  Resultado resultado = Resultado.andamento;

  /// Territórios de cada facção (índice = facção). Atualizado a cada `avancar`.
  late List<int> contagem = List.filled(config.adversarios + 1, 0);

  int get faccoes => config.adversarios + 1;
  int get totalJogaveis => mundo.jogaveis.length;
  bool get acabou => resultado != Resultado.andamento;

  /// Fixa o país do jogador e espalha as IAs pelo mundo (cada uma bem longe das anteriores).
  void iniciar(int inicioJogador) {
    assert(mundo.territorios[inicioJogador].jogavel);
    final escolhidos = <int>[inicioJogador];
    _tomar(inicioJogador, kJogador);
    for (var f = 1; f < faccoes; f++) {
      final candidatos = <(double, int)>[];
      for (final i in mundo.jogaveis) {
        if (escolhidos.contains(i)) continue;
        final d = escolhidos
            .map((e) => (mundo.territorios[e].ancora - mundo.territorios[i].ancora).distance)
            .reduce(math.min);
        candidatos.add((d, i));
      }
      candidatos.sort((a, b) => b.$1.compareTo(a.$1));
      final i = candidatos[_rng.nextInt(math.min(5, candidatos.length))].$2;
      escolhidos.add(i);
      _tomar(i, f);
      _relogioIA[f] = config.dificuldade.intervaloIA * (1 + _rng.nextDouble());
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
  /// Devolve quantos esquadrões saíram.
  int enviar(Iterable<int> origens, int destino, int dono) {
    if (!iniciada || acabou) return 0;
    if (destino < 0 || destino >= estado.length || !mundo.territorios[destino].jogavel) return 0;
    var n = 0;
    for (final o in origens.toSet()) {
      if (o == destino) continue;
      final e = estado[o];
      if (e.dono != dono || e.inteiras < 1) continue;
      final q = e.inteiras;
      e.tropas -= q;
      esquadroes.add(Esquadrao(
        origem: o,
        destino: destino,
        dono: dono,
        quantidade: q,
        de: mundo.territorios[o].ancora,
        para: mundo.territorios[destino].ancora,
      ));
      n++;
    }
    return n;
  }

  void avancar(double dt) {
    if (!iniciada || acabou) return;
    tempo += dt;
    for (final i in mundo.jogaveis) {
      final e = estado[i];
      if (e.dono != kNeutro && e.tropas < kTetoProducao) {
        e.tropas = math.min(kTetoProducao, e.tropas + kProducaoPorSeg * dt);
      }
    }
    for (final s in List.of(esquadroes)) {
      s.decorrido += dt;
      if (s.decorrido >= s.duracao) {
        esquadroes.remove(s);
        _chegada(s);
      }
    }
    for (var f = 1; iaAtiva && f < faccoes; f++) {
      _relogioIA[f] -= dt;
      if (_relogioIA[f] <= 0) {
        _relogioIA[f] += config.dificuldade.intervaloIA * (0.7 + 0.6 * _rng.nextDouble());
        _jogadaIA(f);
      }
    }
    _recontar();
  }

  void _chegada(Esquadrao s) {
    final e = estado[s.destino];
    if (e.dono == s.dono) {
      e.tropas += s.quantidade;
      return;
    }
    final resto = e.tropas - s.quantidade;
    if (resto < 0) {
      e
        ..dono = s.dono
        ..tropas = -resto
        ..mudouEm = tempo;
    } else {
      e.tropas = resto;
    }
  }

  bool viva(int f) => contagem[f] > 0 || esquadroes.any((s) => s.dono == f);

  void _recontar() {
    final c = List.filled(faccoes, 0);
    for (final i in mundo.jogaveis) {
      final d = estado[i].dono;
      if (d != kNeutro) c[d]++;
    }
    contagem = c;
    if (!viva(kJogador)) {
      resultado = Resultado.derrota;
    } else if (List.generate(faccoes - 1, (k) => k + 1).every((f) => !viva(f))) {
      resultado = Resultado.vitoria;
    }
  }

  /// IA simples: escolhe o alvo mais barato e mais perto da sua maior base e junta as origens
  /// (das mais próximas do alvo) até somar mais tropas que a defesa.
  void _jogadaIA(int f) {
    final meus = [for (final i in mundo.jogaveis) if (estado[i].dono == f) i];
    if (meus.isEmpty) return;
    meus.sort((a, b) => estado[b].tropas.compareTo(estado[a].tropas));
    final base = mundo.territorios[meus.first].ancora;
    if (estado[meus.first].inteiras < 6) return;

    int? alvo;
    var melhor = double.infinity;
    for (final j in mundo.jogaveis) {
      if (estado[j].dono == f) continue;
      final pts = estado[j].tropas +
          (mundo.territorios[j].ancora - base).distance / 50 +
          _rng.nextDouble() * 3 -
          (estado[j].dono == kJogador ? 3 : 0);
      if (pts < melhor) {
        melhor = pts;
        alvo = j;
      }
    }
    if (alvo == null) return;

    final pAlvo = mundo.territorios[alvo].ancora;
    final fontes = [for (final i in meus) if (estado[i].inteiras >= 3) i]
      ..sort((a, b) => (mundo.territorios[a].ancora - pAlvo)
          .distance
          .compareTo((mundo.territorios[b].ancora - pAlvo).distance));
    final precisa = estado[alvo].tropas + 3;
    final usar = <int>[];
    var soma = 0.0;
    for (final i in fontes) {
      usar.add(i);
      soma += estado[i].inteiras;
      if (soma > precisa) break;
    }
    if (soma > precisa) enviar(usar, alvo, f);
  }
}
