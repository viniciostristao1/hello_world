part of 'partida.dart';

// Modo Economia (plano em docs/ECONOMIA_PLANO.md; skill `modo-economia`). Só vale com
// `Modo.economia`: nada aqui roda no Simples nem no Realista. Tudo conta em segundos de jogo, então
// o botão de velocidade acelera a economia junto com os aviões.

/// Evoluções de um território no Economia (as melhorias do Realista não existem aqui).
enum Evolucao {
  fabrica('Fábrica', 'mais aviões e um pouco de dinheiro'),
  infra('Infraestrutura', 'aviões voam mais longe'),
  educacao('Educação', 'o povo rende mais (efeito lento)');

  const Evolucao(this.nome, this.efeito);

  final String nome;
  final String efeito;
}

/// Como uma IA gasta o dinheiro (as simulações comparam estratégias; no jogo todas usam a equilibrada).
enum EstrategiaIA { equilibrada, nada, fabrica, educacao, infra }

/// Números do modo Economia. Pontos de partida acertados por simulação (`test/sim/economia_sim.dart`).
class ParametrosEconomia {
  const ParametrosEconomia({
    this.alcanceMinimo = 255,
    this.alcancePorInfra = 70,
    this.alcanceDeFronteira = false,
    this.velocidadePorInfra = 0,
    this.rendaPotencia = 1.5,
    this.rendaComum = 1.0,
    this.rendaRemoto = 0.5,
    this.producaoPorFabrica = 0.25,
    this.tetoPorFabrica = 0,
    this.rendaPorFabrica = 0.2,
    this.rendaPorEducacao = 0.35,
    this.rampaEducacao = 60,
    this.custoFabrica = const [60, 120, 240],
    this.custoInfra = const [40, 80, 160],
    this.custoEducacao = const [50, 100, 200],
    this.povoNaConquista = 0.5,
    this.recuperacaoPovo = 1 / 90,
    this.dinheiroInicial = 0,
    this.prazoDivida = 120,
    this.jurosIniciais = 0.2,
    this.jurosPorRenovacao = 0.2,
    this.faltasFimDeJogo = 3,
    this.minutosDeRenda = 1,
    this.iaUsaEmprestimo = true,
    this.iaInvesteNaGraca = false,
  });

  /// Alcance de um país sem Infraestrutura, em unidades de mapa entre as âncoras (decisão do dono:
  /// 255 é o mínimo que deixa o mundo ligado; Brasil–Mali está a 254,6).
  final double alcanceMinimo;
  final double alcancePorInfra;

  /// Alcance de fronteira: o alvo precisa estar ao alcance de ALGUM país seu, e então qualquer país
  /// seu pode mandar aviões (eles cruzam o seu território). Sem isso, cada origem precisa alcançar o
  /// alvo sozinha. Para país seu, sempre alcança.
  final bool alcanceDeFronteira;

  /// Cada nível de Infraestrutura deixa os aviões que saem do país tanto mais rápidos (0,25 = +25%).
  final double velocidadePorInfra;

  /// Dinheiro por segundo de um país com povo cheio, sem educação nem fábrica, por tipo.
  final double rendaPotencia;
  final double rendaComum;
  final double rendaRemoto;

  /// Cada nível de Fábrica soma isto à produção de aviões (0,25 = +25%) e à renda ($/s).
  final double producaoPorFabrica;
  final double rendaPorFabrica;

  /// Cada nível de Fábrica sobe o limite de aviões do país (99) em tanto (0 = não sobe).
  final double tetoPorFabrica;

  /// Cada nível de Educação multiplica a renda do país por (1 + isto), chegando aos poucos em
  /// [rampaEducacao] segundos.
  final double rendaPorEducacao;
  final double rampaEducacao;

  /// Custo de cada nível, em ordem (o tamanho da lista é o nível máximo).
  final List<int> custoFabrica;
  final List<int> custoInfra;
  final List<int> custoEducacao;

  /// Fração do povo que fica quando o país é conquistado (a revolta) e quanto volta por segundo.
  final double povoNaConquista;
  final double recuperacaoPovo;

  final double dinheiroInicial;

  /// Dívida (decisão do dono, 15/12/2026): prazo de 2 min, 20%, cada renovação soma 20 pontos, a
  /// 3ª falta termina o jogo; empréstimo de até 1 min da renda, um por vez.
  final double prazoDivida;
  final double jurosIniciais;
  final double jurosPorRenovacao;
  final int faltasFimDeJogo;
  final double minutosDeRenda;

  /// Simulação: a IA pega empréstimo para investir; a IA investe nos 30 s em que ainda não ataca.
  final bool iaUsaEmprestimo;
  final bool iaInvesteNaGraca;

  List<int> custos(Evolucao e) => switch (e) {
    Evolucao.fabrica => custoFabrica,
    Evolucao.infra => custoInfra,
    Evolucao.educacao => custoEducacao,
  };

  double rendaDoTipo(TipoTerritorio t) => switch (t) {
    TipoTerritorio.potencia => rendaPotencia,
    TipoTerritorio.comum => rendaComum,
    TipoTerritorio.remoto => rendaRemoto,
  };
}

/// A dívida aberta de uma facção (só uma por vez).
class Divida {
  Divida(this.devido, this.vence);

  /// Quanto se deve agora (principal mais juros).
  double devido;

  /// `Partida.tempo` do vencimento.
  double vence;

  /// Quantas vezes não pagou no vencimento (cada falta renova com juros maiores).
  int faltas = 0;

  /// O dono pediu para renovar em vez de pagar no próximo vencimento (conta como falta).
  bool renovar = false;
}

/// Estado da economia de uma partida: conta e dívida por facção; níveis e povo por território.
class EstadoEconomia {
  EstadoEconomia(int faccoes, int territorios)
    : dinheiro = List.filled(faccoes, 0.0),
      divida = List.filled(faccoes, null),
      niveis = {
        for (final e in Evolucao.values) e: List.filled(territorios, 0),
      },
      educacaoEfetiva = List.filled(territorios, 0.0),
      povo = List.filled(territorios, 1.0),
      gasto = List.filled(faccoes, 0.0),
      compras = List.generate(faccoes, (_) => {for (final e in Evolucao.values) e: 0}),
      emprestimos = List.filled(faccoes, 0),
      faltasTotais = List.filled(faccoes, 0),
      faliuEm = List.filled(faccoes, null),
      semAlvo = List.filled(faccoes, 0),
      faltouAlcance = List.filled(faccoes, 0);

  ParametrosEconomia p = const ParametrosEconomia();

  final List<double> dinheiro;
  final List<Divida?> divida;
  final Map<Evolucao, List<int>> niveis;

  /// Educação que já faz efeito (sobe até o nível comprado em `rampaEducacao` segundos).
  final List<double> educacaoEfetiva;

  /// Povo de cada território, de 0 a 1 (1 = cheio). Cai na conquista e volta aos poucos.
  final List<double> povo;

  /// Estratégia de cada IA (simulação); sem entrada, a equilibrada.
  final Map<int, EstrategiaIA> estrategia = {};

  /// IAs que não pegam empréstimo (simulação: comparar com e sem).
  final Set<int> semEmprestimo = {};

  // ---- medição (simulações) ----
  final List<double> gasto;
  final List<Map<Evolucao, int>> compras;
  final List<int> emprestimos;
  final List<int> faltasTotais;
  final List<double?> faliuEm;

  /// Jogadas de IA sem alvo nenhum por causa do alcance.
  final List<int> semAlvo;

  /// Ataques que a IA deixou de fazer só porque as bases estavam longe (o total venceria).
  final List<int> faltouAlcance;

  /// Último alvo que faltou alcance para atacar, e quando (a IA compra Infraestrutura para ele).
  final Map<int, (int alvo, double em)> alvoLonge = {};

  /// Quando a IA ficou sem alvo nenhum por causa do alcance pela última vez.
  final Map<int, double> semAlvoEm = {};

  /// O jogador saiu do jogo pela 3ª falta.
  bool jogadorFaliu = false;

  int nivel(Evolucao e, int i) => niveis[e]![i];

  /// Custo do próximo nível de [e] em [i] (nulo se já está no máximo).
  int? custo(Evolucao e, int i) {
    final c = p.custos(e);
    final n = nivel(e, i);
    return n < c.length ? c[n] : null;
  }

  /// Conquista = revolta do povo (decisão do dono): o país perde todas as evoluções e parte do povo.
  void revolta(int i) {
    for (final e in Evolucao.values) {
      niveis[e]![i] = 0;
    }
    educacaoEfetiva[i] = 0;
    povo[i] = math.max(0.05, povo[i] * p.povoNaConquista);
  }
}

/// Regras do Economia dentro da `Partida` (acessam o estado privado; ver `partida.dart`).
extension RegrasEconomia on Partida {
  EstadoEconomia get _eco => eco!;

  /// Alcance dos aviões que saem de [i] (mínimo mais a Infraestrutura).
  double alcanceDe(int i) =>
      _eco.p.alcanceMinimo +
      _eco.p.alcancePorInfra * _eco.nivel(Evolucao.infra, i);

  double _dist(int a, int b) =>
      (mundo.territorios[a].ancora - mundo.territorios[b].ancora).distance;

  /// Um avião de [origem] chega a [destino]? Fora do Economia, sempre.
  bool alcanca(int origem, int destino) {
    if (!economia) return true;
    if (!_eco.p.alcanceDeFronteira) {
      return _dist(origem, destino) <= alcanceDe(origem);
    }
    final f = estado[origem].dono;
    return estado[destino].dono == f || _naFronteira(f, destino);
  }

  /// Algum país de [f] alcança [destino] (regra do alcance de fronteira)?
  bool _naFronteira(int f, int destino) {
    for (final k in mundo.jogaveis) {
      if (estado[k].dono == f && _dist(k, destino) <= alcanceDe(k)) return true;
    }
    return false;
  }

  /// Dinheiro por segundo do território [i] para o dono dele. Segue o mesmo multiplicador da produção
  /// de aviões (nível da IA e botão de produção), como os aviões.
  double rendaEm(int i) {
    final d = estado[i].dono;
    if (d == kNeutro) return 0;
    final p = _eco.p;
    final base =
        p.rendaDoTipo(tipo(i)) *
            _eco.povo[i] *
            (1 + p.rendaPorEducacao * _eco.educacaoEfetiva[i]) +
        p.rendaPorFabrica * _eco.nivel(Evolucao.fabrica, i);
    return base * _producaoDe(d);
  }

  /// Renda total da facção [f] por segundo.
  double rendaDe(int f) {
    var s = 0.0;
    for (final i in mundo.jogaveis) {
      if (estado[i].dono == f) s += rendaEm(i);
    }
    return s;
  }

  /// Fator da Infraestrutura na velocidade dos aviões que saem de [i].
  double _fatorVoo(int i) =>
      1 + _eco.p.velocidadePorInfra * _eco.nivel(Evolucao.infra, i);

  /// Fator da Fábrica na produção de aviões de [i].
  double _fatorFabrica(int i) =>
      1 + _eco.p.producaoPorFabrica * _eco.nivel(Evolucao.fabrica, i);

  /// Compra o próximo nível de [e] em [i] para [f]. Devolve se comprou.
  bool evoluir(int i, Evolucao e, int f) {
    if (!economia || !iniciada || acabou || estado[i].dono != f) return false;
    final c = _eco.custo(e, i);
    if (c == null || _eco.dinheiro[f] < c) return false;
    _eco.dinheiro[f] -= c;
    _eco.niveis[e]![i]++;
    _eco.gasto[f] += c;
    _eco.compras[f][e] = _eco.compras[f][e]! + 1;
    return true;
  }

  /// Quanto [f] pode pegar emprestado agora (até `minutosDeRenda` da renda; 0 com dívida aberta).
  double limiteEmprestimo(int f) => _eco.divida[f] != null
      ? 0
      : (rendaDe(f) * 60 * _eco.p.minutosDeRenda).floorToDouble();

  /// Pega o empréstimo inteiro que cabe. Devolve o valor (0 se não pôde).
  double pegarEmprestimo(int f) {
    if (!economia || acabou) return 0;
    final v = limiteEmprestimo(f);
    if (v < 1) return 0;
    _eco.dinheiro[f] += v;
    _eco.divida[f] = Divida(
      v * (1 + _eco.p.jurosIniciais),
      tempo + _eco.p.prazoDivida,
    );
    _eco.emprestimos[f]++;
    return v;
  }

  /// Paga a dívida antes do vencimento. Devolve se pagou.
  bool pagarDivida(int f) {
    final d = _eco.divida[f];
    if (d == null || _eco.dinheiro[f] < d.devido) return false;
    _eco.dinheiro[f] -= d.devido;
    _eco.divida[f] = null;
    return true;
  }

  /// Um passo da economia: renda, povo, educação chegando e vencimentos.
  void _economiaAvancar(double dt) {
    final e = _eco;
    for (final i in mundo.jogaveis) {
      final d = estado[i].dono;
      if (d == kNeutro) continue;
      e.dinheiro[d] += rendaEm(i) * dt;
      if (e.povo[i] < 1) e.povo[i] = math.min(1, e.povo[i] + e.p.recuperacaoPovo * dt);
      final alvo = e.nivel(Evolucao.educacao, i).toDouble();
      if (e.educacaoEfetiva[i] < alvo) {
        e.educacaoEfetiva[i] = math.min(alvo, e.educacaoEfetiva[i] + dt / e.p.rampaEducacao);
      }
    }
    for (var f = 0; f < faccoes; f++) {
      final d = e.divida[f];
      if (d == null || tempo < d.vence) continue;
      if (!d.renovar && e.dinheiro[f] >= d.devido) {
        e.dinheiro[f] -= d.devido;
        e.divida[f] = null;
        continue;
      }
      d.faltas++;
      e.faltasTotais[f]++;
      if (d.faltas >= e.p.faltasFimDeJogo) {
        _falir(f);
        continue;
      }
      // 1ª falta: +40%; 2ª: +60% (20% iniciais + 20 pontos por renovação)
      d.devido *= 1 + e.p.jurosIniciais + e.p.jurosPorRenovacao * d.faltas;
      d.vence += e.p.prazoDivida;
      d.renovar = false;
    }
  }

  /// 3ª falta (decisão do dono): o jogador perde; a IA sai do jogo e os países dela ficam neutros
  /// com os aviões que têm.
  void _falir(int f) {
    _eco.faliuEm[f] = tempo;
    _eco.divida[f] = null;
    _eco.dinheiro[f] = 0;
    if (f == kJogador) {
      _eco.jogadorFaliu = true;
      resultado = Resultado.derrota;
      return;
    }
    for (final i in mundo.jogaveis) {
      if (estado[i].dono != f) continue;
      estado[i]
        ..dono = kNeutro
        ..mudouEm = tempo;
      _eco.revolta(i);
    }
    esquadroes.removeWhere((s) => s.dono == f);
  }

  /// Territórios que não são de [f] nem de aliados e que algum país de [f] alcança.
  int _alvosAlcancaveis(int f, List<int> meus) {
    var n = 0;
    for (final j in _palco) {
      if (aliados(f, estado[j].dono)) continue;
      if (meus.any((o) => alcanca(o, j))) n++;
    }
    return n;
  }

  /// Quanto [f] guarda para a dívida: o devido, a partir de quando falta [janela] para vencer. O
  /// difícil guarda desde que pega (120 s), o normal nos últimos 90 s, o fácil nos últimos 75 s
  /// (pagar pede 1,2 min de renda em 2 min: guardando menos que 72 s de renda, não paga).
  double _reservaDivida(int f) {
    final d = _eco.divida[f];
    if (d == null) return 0;
    final janela = switch (nivel(f)) {
      Dificuldade.facil => 75.0,
      Dificuldade.normal => 90.0,
      Dificuldade.dificil => double.infinity,
    };
    return d.vence - tempo <= janela ? d.devido : 0;
  }

  /// Ataque da IA no Economia: os alvos que alguma origem alcança, na nota de `alvoDaIA`, e tenta
  /// os 4 melhores até um em que as origens que alcançam vençam a defesa mais a margem (com alcance,
  /// insistir só no melhor deixava a IA parada). [meus] vem do maior para o menor.
  ({int alvo, List<int> fontes})? _planoEco(int f, List<int> meus) {
    final n = nivel(f);
    final origens = n.multiOrigem
        ? [
            for (final i in meus)
              if (estado[i].inteiras >= 3 && !(n.defende && _hostilIndo(f, i) > 0)) i,
          ]
        : [meus.first];
    if (origens.isEmpty) return null;
    final base = mundo.territorios[meus.first].ancora;
    final notas = <(double, int)>[];
    var bloqueado = false;
    final fronteira = _eco.p.alcanceDeFronteira;
    for (final j in _palco) {
      final dono = estado[j].dono;
      if (aliados(f, dono)) continue;
      if (fronteira
          ? !meus.any((k) => _dist(k, j) <= alcanceDe(k))
          : !origens.any((o) => alcanca(o, j))) {
        bloqueado = true;
        continue;
      }
      final dist = (mundo.territorios[j].ancora - base).distance;
      var pts =
          estado[j].tropas * defesaDe(j) +
          dist / 50 +
          _rng.nextDouble() * n.ruido -
          (tipo(j).producao - 1) * 8;
      if (dono != kNeutro) {
        if (emGuerra(f, dono)) {
          pts -= 20;
        } else if (_aliadoDeInimigo(f, dono)) {
          pts -= 8;
        }
        if (n.defende && _agrideDe(dono, f)) pts -= 12;
      }
      notas.add((pts, j));
    }
    if (notas.isEmpty) {
      if (bloqueado) {
        _eco.semAlvo[f]++;
        _eco.semAlvoEm[f] = tempo;
      }
      return null;
    }
    notas.sort((a, b) => a.$1.compareTo(b.$1));
    final total = origens.fold(0, (s, i) => s + estado[i].inteiras);
    for (var k = 0; k < math.min(4, notas.length); k++) {
      final alvo = notas[k].$2;
      final pAlvo = mundo.territorios[alvo].ancora;
      final fontes = [
        for (final i in origens)
          if (fronteira || alcanca(i, alvo)) i,
      ]..sort(
          (a, b) => (mundo.territorios[a].ancora - pAlvo).distance.compareTo(
            (mundo.territorios[b].ancora - pAlvo).distance,
          ),
        );
      final precisa = estado[alvo].tropas * defesaDe(alvo) + n.margem;
      final usar = <int>[];
      var soma = 0.0;
      for (final i in fontes) {
        usar.add(i);
        soma += estado[i].inteiras;
        if (soma > precisa) break;
      }
      if (soma > precisa) return (alvo: alvo, fontes: usar);
      if (k == 0 && total > precisa) _faltouAlcance(f, alvo);
    }
    return null;
  }

  /// A IA [f] queria atacar [alvo] e o total dos aviões venceria, mas as bases que alcançam não.
  void _faltouAlcance(int f, int alvo) {
    _eco.faltouAlcance[f]++;
    _eco.alvoLonge[f] = (alvo, tempo);
  }

  /// A IA [f] escolhe uma evolução pela estratégia dela e compra (pegando empréstimo se precisa e
  /// pode). Devolve se comprou.
  bool _investirIA(int f) {
    final est = _eco.estrategia[f] ?? EstrategiaIA.equilibrada;
    if (est == EstrategiaIA.nada) return false;
    final meus = [
      for (final i in _palco)
        if (estado[i].dono == f) i,
    ];
    if (meus.isEmpty) return false;
    final escolha = _escolhaIA(f, est, meus);
    if (escolha == null) return false;
    final (i, ev) = escolha;
    final c = _eco.custo(ev, i)!;
    final livre = _eco.dinheiro[f] - _reservaDivida(f);
    if (livre < c) {
      // prudência: só pega com 3 países ou mais e sem ataque a caminho (perder país depois de
      // pegar pode levar à 3ª falta)
      if (!_eco.p.iaUsaEmprestimo ||
          _eco.semEmprestimo.contains(f) ||
          _eco.divida[f] != null ||
          meus.length < 3 ||
          meus.any((i) => _hostilIndo(f, i) > 0)) {
        return false;
      }
      if (livre + limiteEmprestimo(f) < c) return false;
      pegarEmprestimo(f);
    }
    return evoluir(i, ev, f);
  }

  (int, Evolucao)? _escolhaIA(int f, EstrategiaIA est, List<int> meus) {
    int? melhor(Evolucao ev, double Function(int) nota, {bool Function(int)? so}) {
      int? m;
      var mn = -double.infinity;
      for (final i in meus) {
        if (_eco.custo(ev, i) == null) continue;
        if (so != null && !so(i)) continue;
        final v = nota(i);
        if (v > mn) {
          mn = v;
          m = i;
        }
      }
      return m;
    }

    // Fábrica: no país que mais produz e ainda não está cheio (cheio não produz).
    int? fabrica() => melhor(
      Evolucao.fabrica,
      _producaoEm,
      so: (i) => estado[i].tropas < tetoDe(i) - 10,
    );
    // Educação: no país que mais rende e não está sendo atacado (a conquista apaga tudo).
    int? educacao() => melhor(
      Evolucao.educacao,
      rendaEm,
      so: (i) => _hostilIndo(f, i) == 0,
    );
    // Infraestrutura: na maior base que, com mais um nível, alcança o último alvo que ficou longe;
    // sem alvo longe recente, na maior base (é de onde saem os ataques).
    final longe = _eco.alvoLonge[f];
    final alvoLonge = longe != null && tempo - longe.$2 < 30 ? longe.$1 : null;
    int? infra() {
      if (alvoLonge != null) {
        final perto = melhor(
          Evolucao.infra,
          (i) => estado[i].tropas,
          so: (i) =>
              !alcanca(i, alvoLonge) &&
              (mundo.territorios[i].ancora - mundo.territorios[alvoLonge].ancora)
                      .distance <=
                  alcanceDe(i) + _eco.p.alcancePorInfra,
        );
        if (perto != null) return perto;
      }
      return melhor(Evolucao.infra, (i) => estado[i].tropas);
    }

    final travada =
        _alvosAlcancaveis(f, meus) == 0 ||
        tempo - (_eco.semAlvoEm[f] ?? -100) < 30;
    // travada: Infraestrutura no país seu mais perto de um alvo (é a fronteira que precisa ir longe)
    int? infraNaBeira() => melhor(Evolucao.infra, (i) {
      var m = double.infinity;
      for (final j in _palco) {
        if (!aliados(f, estado[j].dono)) m = math.min(m, _dist(i, j));
      }
      return -m;
    });
    switch (est) {
      case EstrategiaIA.nada:
        return null;
      case EstrategiaIA.fabrica:
        final i = fabrica();
        return i == null ? null : (i, Evolucao.fabrica);
      case EstrategiaIA.educacao:
        final i = educacao();
        return i == null ? null : (i, Evolucao.educacao);
      case EstrategiaIA.infra:
        final i = infra();
        return i == null ? null : (i, Evolucao.infra);
      case EstrategiaIA.equilibrada:
        if (travada) {
          final i = infraNaBeira();
          if (i != null) return (i, Evolucao.infra);
        }
        if (alvoLonge != null) {
          final i = infra();
          if (i != null) return (i, Evolucao.infra);
        }
        // pesos: 2 fábricas para cada educação (a educação só dá dinheiro; a fábrica vira aviões) e,
        // quando a Infraestrutura acelera o voo, 1 para ela; compra o tipo mais atrasado no peso
        final c = _eco.compras[f];
        final opcoes = <(Evolucao, int?, double)>[
          (Evolucao.fabrica, fabrica(), 2),
          (Evolucao.educacao, educacao(), 1),
          if (_eco.p.velocidadePorInfra > 0) (Evolucao.infra, infra(), 1),
        ];
        (Evolucao, int)? escolhida;
        var menor = double.infinity;
        for (final (ev, i, peso) in opcoes) {
          if (i == null) continue;
          final atraso = c[ev]! / peso;
          if (atraso < menor) {
            menor = atraso;
            escolhida = (ev, i);
          }
        }
        return escolhida == null ? null : (escolhida.$2, escolhida.$1);
    }
  }
}
