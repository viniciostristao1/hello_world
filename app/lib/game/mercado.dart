part of 'partida.dart';

// Mercado mundial do modo Economia (fase 3 do plano docs/ECONOMIA_PLANO.md §4; skill `mercado-mundial`).
// Regras do dono (15/12/2026): propostas abertas a quem não está em guerra com quem propõe; com aliado,
// troca direta de aviões, dinheiro e níveis de Fábrica e Infraestrutura; com neutro, só nível por
// dinheiro (nunca aviões); em guerra, nada; Educação nunca. Aviões trocados voam de verdade (e atacam
// se a aliança acaba no caminho; se o país de destino cai no caminho, seguem para outro país de quem
// comprou). Nível vale o custo real (`valorRecebido`, `valorDado`). Só roda com `Modo.economia`.

/// O que se troca no Mercado (a Educação nunca se negocia: decisão do dono).
enum ItemMercado {
  avioes('aviões'),
  dinheiro('dinheiro'),
  fabrica('nível de Fábrica'),
  infra('nível de Infraestrutura');

  const ItemMercado(this.nome);

  final String nome;

  /// Nível de evolução (só se troca de um em um).
  bool get nivel => this == fabrica || this == infra;

  Evolucao? get evolucao => switch (this) {
    ItemMercado.fabrica => Evolucao.fabrica,
    ItemMercado.infra => Evolucao.infra,
    _ => null,
  };
}

/// Um lado de uma proposta: tanto de um item.
class Oferta {
  const Oferta(this.item, this.qtd);

  final ItemMercado item;
  final int qtd;

  @override
  String toString() => switch (item) {
    ItemMercado.avioes => '$qtd aviões',
    ItemMercado.dinheiro => '\$$qtd',
    ItemMercado.fabrica => '1 nível de Fábrica',
    ItemMercado.infra => '1 nível de Infraestrutura',
  };
}

/// Proposta na mesa: [de] dá [da] e quer [quer] em troca. Qualquer facção que pode negociar com [de]
/// aceita (a primeira leva).
class Proposta {
  Proposta(this.id, this.de, this.da, this.quer, this.expira);

  final int id;
  final int de;
  final Oferta da;
  final Oferta quer;

  /// `Partida.tempo` em que sai da mesa.
  final double expira;
}

/// O que aconteceu ao publicar ou aceitar uma proposta.
enum RespostaMercado {
  publicada,
  trocou,

  /// os dois lados com o mesmo item
  mesmoItem,

  /// quantidade inválida (nível só de um em um)
  quantidade,

  /// a relação não deixa (guerra; neutro só nível por dinheiro)
  naoPode,

  /// quem publica ou aceita não tem o que daria
  semRecurso,

  /// quem publicou não tem mais o que prometeu (a proposta sai da mesa)
  outroSemRecurso,

  /// quem receberia o nível não tem país onde ele caiba
  semLugar,

  /// quem publicou não tem mais onde pôr o nível (a proposta sai da mesa)
  outroSemLugar,

  /// já tem o máximo de propostas abertas
  cheia,

  /// a mesma IA trocou com você há pouco
  aguarde,
  naoExiste,
  fimDeJogo,
}

/// Fato do Mercado para a tela avisar o jogador.
enum TipoEventoMercado {
  /// uma facção aceitou a proposta do jogador
  aceita,

  /// uma IA pôs na mesa uma proposta que o jogador pode aceitar
  nova,
}

class EventoMercado {
  EventoMercado(this.tipo, this.em, this.faccao, this.proposta);

  final TipoEventoMercado tipo;
  final double em;

  /// Quem aceitou (em [TipoEventoMercado.aceita]) ou quem publicou ([TipoEventoMercado.nova]).
  final int faccao;
  final Proposta proposta;
}

/// Regras do Mercado dentro da `Partida`.
extension RegrasMercado on Partida {
  EstadoEconomia get _em => eco!;

  /// [a] e [b] podem trocar [x] por [y] agora? (Regras do dono: guerra nada; neutro só nível por
  /// dinheiro; aliado tudo, item diferente do outro.)
  bool podeTrocar(int a, int b, ItemMercado x, ItemMercado y) {
    if (!economia || a == b || x == y || a < 0 || b < 0) return false;
    return switch (relacao(a, b)) {
      Relacao.guerra => false,
      Relacao.aliada => true,
      Relacao.neutra =>
        (x == ItemMercado.dinheiro && y.nivel) ||
            (y == ItemMercado.dinheiro && x.nivel),
    };
  }

  /// Quanto vale [o] para a IA que **recebe**: dinheiro 1 por 1, avião `valorAviao` e nível pelo
  /// preço do 1º nível (o jeito mais barato de ter +1 nível é construir um 1º nível).
  ///
  /// Nível pelo custo real (decisão do dono, 15/12/2026), no lugar do preço fixo da v0.20.0. Com o
  /// preço fixo, construir uma Fábrica de 1º nível por $120 e vender por $156 dava lucro, e dava para
  /// repetir sem parar. Agora quem constrói para vender sempre perde: a IA paga no máximo
  /// $120 ÷ (1 + margem). E comprar da IA um nível que cai como o seu 2º ou 3º sai mais barato que
  /// construir: é a vantagem real da troca.
  double valorRecebido(Oferta o) => switch (o.item) {
    ItemMercado.dinheiro => o.qtd.toDouble(),
    ItemMercado.avioes => o.qtd * _em.p.valorAviao,
    _ => o.qtd * _em.p.custos(o.item.evolucao!).first.toDouble(),
  };

  /// Quanto vale [o] para [f] **dar**: o nível vale o custo de reconstruir o que [f] perde (o país
  /// de nível mais baixo, `_paisQuePerde`), do 1º ao 3º nível. Dinheiro e avião valem como em
  /// [valorRecebido].
  double valorDado(int f, Oferta o) {
    if (!o.item.nivel) return valorRecebido(o);
    final e = o.item.evolucao!;
    final c = _em.p.custos(e);
    final i = _paisQuePerde(f, e);
    return o.qtd * (i == null ? c.first : c[_em.nivel(e, i) - 1]).toDouble();
  }

  /// Quanto a IA [f] quer ganhar numa troca (o fácil é o mais generoso).
  double margemMercado(int f) => switch (nivel(f)) {
    Dificuldade.facil => _em.p.margemMercado.facil,
    Dificuldade.normal => _em.p.margemMercado.normal,
    Dificuldade.dificil => _em.p.margemMercado.dificil,
  };

  /// Aviões que [f] pode dar agora: os dos países sem ataque a caminho (v0.21.1: antes o jogador dava
  /// também os de país sob ataque e podia esvaziar a defesa sem ver). A IA, além disso, só o que
  /// sobra, como no reforço: até a fração `reforcoAliado` do nível.
  int avioesParaTroca(int f) {
    var total = 0, livres = 0;
    for (final i in _palco) {
      if (estado[i].dono != f) continue;
      total += estado[i].inteiras;
      if (_hostilIndo(f, i) == 0) livres += estado[i].inteiras;
    }
    if (f == kJogador) return livres;
    return math.min(livres, (total * nivel(f).reforcoAliado).floor());
  }

  /// Dinheiro que [f] pode dar agora (a IA guarda o da dívida que está para vencer).
  double dinheiroParaTroca(int f) =>
      _em.dinheiro[f] - (f == kJogador ? 0 : _reservaDivida(f));

  /// País de [f] que perde o nível de [e] numa troca: o de nível mais baixo (o mais barato de perder).
  int? _paisQuePerde(int f, Evolucao e) {
    int? m;
    for (final i in _palco) {
      if (estado[i].dono != f || _em.nivel(e, i) == 0) continue;
      if (m == null || _em.nivel(e, i) < _em.nivel(e, m)) m = i;
    }
    return m;
  }

  /// País de [f] que ganha o nível de [e] numa troca, como a IA escolhe para comprar: Fábrica no que
  /// mais produz e não está cheio (senão em qualquer um que caiba); Infraestrutura na maior base.
  int? paisQueGanha(int f, Evolucao e) {
    int? m;
    var nota = -double.infinity;
    for (final i in _palco) {
      if (estado[i].dono != f || _em.custo(e, i) == null) continue;
      final v = e == Evolucao.fabrica
          ? _producaoEm(i) +
                (estado[i].tropas < tetoDe(i) - 10
                    ? 1000
                    : 0) // cheio não produz
          : estado[i].tropas;
      if (v > nota) {
        nota = v;
        m = i;
      }
    }
    return m;
  }

  /// [f] tem [o] para dar agora (aviões livres, dinheiro sem a reserva da dívida, um nível)?
  bool temParaTrocar(int f, Oferta o) => _temOferta(f, o);

  bool _temOferta(int f, Oferta o) => switch (o.item) {
    ItemMercado.avioes => avioesParaTroca(f) >= o.qtd,
    ItemMercado.dinheiro => dinheiroParaTroca(f) >= o.qtd,
    _ => _paisQuePerde(f, o.item.evolucao!) != null,
  };

  bool _cabeOferta(int f, Oferta o) =>
      !o.item.nivel || paisQueGanha(f, o.item.evolucao!) != null;

  /// Segundos até [a] e [b] poderem trocar de novo (0 = já podem).
  double esperaMercado(int a, int b) =>
      math.max(0, (_em.mercadoAte[Partida._chave(a, b)] ?? 0) - tempo);

  /// [de] põe uma proposta na mesa: dá [da], quer [quer]. Confere só o que é dele (ter o que dá e
  /// lugar para o nível que quer); quem pode aceitar se vê na hora de aceitar.
  RespostaMercado publicarProposta(int de, Oferta da, Oferta quer) {
    if (!economia || !iniciada || acabou) return RespostaMercado.fimDeJogo;
    if (da.item == quer.item) return RespostaMercado.mesmoItem;
    if (da.qtd < 1 ||
        quer.qtd < 1 ||
        (da.item.nivel && da.qtd != 1) ||
        (quer.item.nivel && quer.qtd != 1)) {
      return RespostaMercado.quantidade;
    }
    final limite = de == kJogador ? _em.p.propostasDoJogador : 1;
    if (_em.propostas.where((p) => p.de == de).length >= limite) {
      return RespostaMercado.cheia;
    }
    if (!_temOferta(de, da)) return RespostaMercado.semRecurso;
    if (!_cabeOferta(de, quer)) return RespostaMercado.semLugar;
    _em.propostas.add(
      Proposta(
        _em.proximaProposta++,
        de,
        da,
        quer,
        tempo + _em.p.prazoProposta,
      ),
    );
    return RespostaMercado.publicada;
  }

  /// Prévia de uma proposta do jogador (dá [da], quer [quer]) como as IAs a veriam agora, sem a
  /// espera de 30 s: quem aceitaria; se ninguém, quanto pede a IA mais barata que poderia trocar
  /// ([minimo], no valor que a IA dá ao que recebe) e, para aviões, quantos o aliado com mais
  /// sobra dá ([maxAvioes]). [podem] = IAs com quem a troca é possível (relação, item e lugar).
  /// Conferência pedida pelo dono (v0.21.1): a tela avisa antes de pôr na mesa uma proposta que
  /// ninguém aceita.
  ({List<int> aceitam, List<int> podem, double? minimo, int maxAvioes})
  previaProposta(Oferta da, Oferta quer) {
    final aceitam = <int>[], podem = <int>[];
    double? minimo;
    var maxAvioes = 0;
    for (var f = 1; f < faccoes; f++) {
      if (!viva(f) || !podeTrocar(kJogador, f, da.item, quer.item)) continue;
      if (quer.item == ItemMercado.avioes) {
        maxAvioes = math.max(maxAvioes, avioesParaTroca(f));
      }
      if (!_temOferta(f, quer) || !_cabeOferta(f, da)) continue;
      podem.add(f);
      final pede = valorDado(f, quer) * (1 + margemMercado(f));
      if (minimo == null || pede < minimo) minimo = pede;
      if (valorRecebido(da) >= pede) aceitam.add(f);
    }
    return (
      aceitam: aceitam,
      podem: podem,
      minimo: minimo,
      maxAvioes: maxAvioes,
    );
  }

  /// [f] tira da mesa a proposta [id] dele. Devolve se tirou.
  bool retirarProposta(int id, int f) {
    final n = _em.propostas.length;
    _em.propostas.removeWhere((p) => p.id == id && p.de == f);
    return _em.propostas.length < n;
  }

  /// O que aconteceria se [f] aceitasse [p] agora (sem trocar nada).
  RespostaMercado podeAceitar(Proposta p, int f) {
    if (!economia || !iniciada || acabou) return RespostaMercado.fimDeJogo;
    if (!_em.propostas.contains(p)) return RespostaMercado.naoExiste;
    if (p.de == f ||
        !viva(p.de) ||
        !podeTrocar(p.de, f, p.da.item, p.quer.item)) {
      return RespostaMercado.naoPode;
    }
    if (esperaMercado(p.de, f) > 0) return RespostaMercado.aguarde;
    if (!_temOferta(f, p.quer)) return RespostaMercado.semRecurso;
    if (!_cabeOferta(f, p.da)) return RespostaMercado.semLugar;
    if (!_temOferta(p.de, p.da)) return RespostaMercado.outroSemRecurso;
    if (!_cabeOferta(p.de, p.quer)) return RespostaMercado.outroSemLugar;
    return RespostaMercado.trocou;
  }

  /// [f] aceita a proposta [id]: as duas partes passam (dinheiro e níveis na hora; aviões voando).
  RespostaMercado aceitarProposta(int id, int f) {
    final i = _em.propostas.indexWhere((p) => p.id == id);
    if (i < 0) return RespostaMercado.naoExiste;
    final p = _em.propostas[i];
    final r = podeAceitar(p, f);
    if (r == RespostaMercado.outroSemRecurso ||
        r == RespostaMercado.outroSemLugar) {
      _em.propostas.remove(p); // quem prometeu não cumpre mais: sai da mesa
    }
    if (r != RespostaMercado.trocou) return r;
    _em.propostas.remove(p);
    _transferir(p.de, f, p.da);
    _transferir(f, p.de, p.quer);
    _em.mercadoAte[Partida._chave(p.de, f)] = tempo + _em.p.esperaMercado;
    _em.trocas[p.de]++;
    _em.trocas[f]++;
    if (p.de == kJogador) {
      _em.eventosMercado.add(
        EventoMercado(TipoEventoMercado.aceita, tempo, f, p),
      );
    }
    return RespostaMercado.trocou;
  }

  void _transferir(int de, int para, Oferta o) {
    switch (o.item) {
      case ItemMercado.dinheiro:
        _em.dinheiro[de] -= o.qtd;
        _em.dinheiro[para] += o.qtd;
      case ItemMercado.fabrica:
      case ItemMercado.infra:
        final e = o.item.evolucao!;
        _em.niveis[e]![_paisQuePerde(de, e)!]--;
        _em.niveis[e]![paisQueGanha(para, e)!]++;
      case ItemMercado.avioes:
        _mandarAvioes(de, para, o.qtd);
    }
  }

  /// Aviões da troca voam de verdade, como o reforço: para o país de [para] que mais precisa, saindo
  /// dos países de [de] mais perto dele, nunca de país com ataque a caminho. Levam a marca
  /// da entrega: se o país de destino não é mais de [para] quando chegam, seguem para outro país
  /// dele (`_chegada`).
  void _mandarAvioes(int de, int para, int qtd) {
    final destino = destinoDeReforco(para);
    if (destino == null) return;
    final alvo = mundo.territorios[destino].ancora;
    final fontes =
        [
          for (final i in _palco)
            if (estado[i].dono == de &&
                estado[i].inteiras >= 1 &&
                _hostilIndo(de, i) == 0)
              i,
        ]..sort((a, b) {
          final da = (mundo.territorios[a].ancora - alvo).distance;
          final db = (mundo.territorios[b].ancora - alvo).distance;
          return da.compareTo(db);
        });
    var falta = qtd;
    for (final o in fontes) {
      if (falta <= 0) break;
      final q = math.min(falta, estado[o].inteiras);
      if (q < 1) continue;
      _decolar(o, destino, q, entrega: para);
      falta -= q;
    }
  }

  /// Tira da mesa as propostas vencidas e as de quem saiu do jogo.
  void _mercadoAvancar() {
    _em.propostas.removeWhere((p) => tempo >= p.expira || !viva(p.de));
  }

  @visibleForTesting
  void mercadoIAParaTeste(int f) => _mercadoIA(f);

  /// Na jogada, a IA [f] aceita a primeira proposta da mesa que lhe dá lucro (pela margem do nível)
  /// e, sem proposta aberta, põe uma na mesa: a partir de `inicioPropostasIA`, com certeza se a mesa
  /// não tem proposta de IA, senão às vezes (`chanceProporIA`). As IAs não fecham negócio entre si:
  /// cada uma quer lucro, então uma não aceita a proposta da outra.
  void _mercadoIA(int f) {
    final m = margemMercado(f);
    for (final p in List.of(_em.propostas)) {
      if (p.de == f) continue;
      if (valorRecebido(p.da) < valorDado(f, p.quer) * (1 + m)) continue;
      if (aceitarProposta(p.id, f) == RespostaMercado.trocou) return;
    }
    if (tempo < _em.p.inicioPropostasIA) return;
    bool jaDa((Oferta, Oferta) o) =>
        podeTrocar(f, kJogador, o.$1.item, o.$2.item);
    final aberta = _em.propostas.where((p) => p.de == f).firstOrNull;
    if (aberta != null) {
      // a proposta que pede aliança não segura a vaga: se surge uma que o jogador pode aceitar já,
      // a IA troca uma pela outra
      if (podeTrocar(f, kJogador, aberta.da.item, aberta.quer.item)) return;
      if (!_propostasDaIA(f, m).any(jaDa)) return;
      _em.propostas.remove(aberta);
    } else {
      // mesa sem proposta de IA: a IA põe uma com certeza (pedido do dono, v0.21.1: as primeiras
      // negociações em até 1:30 de relógio a 0,5×; antes saíam com ~1:17 de jogo, 2:34 a 0,5×)
      final semIA = !_em.propostas.any((p) => p.de != kJogador);
      if (!semIA && _rng.nextDouble() >= _em.p.chanceProporIA) return;
    }
    final todas = _propostasDaIA(f, m);
    // prefere o que o jogador pode aceitar agora
    final opcoes = todas.any(jaDa) ? todas.where(jaDa).toList() : todas;
    if (opcoes.isEmpty) return;
    final (da, quer) = opcoes[_rng.nextInt(opcoes.length)];
    // avisa a proposta que o jogador pode aceitar agora e, uma vez, a abertura do Mercado
    final abertura = !_em.eventosMercado.any(
      (e) => e.tipo == TipoEventoMercado.nova,
    );
    if (publicarProposta(f, da, quer) == RespostaMercado.publicada &&
        (abertura || podeTrocar(f, kJogador, da.item, quer.item))) {
      _em.eventosMercado.add(
        EventoMercado(TipoEventoMercado.nova, tempo, f, _em.propostas.last),
      );
    }
  }

  /// Propostas que a IA [f] faria agora, todas com o lucro [m] dela, para o jogador (as IAs não
  /// negociam entre si). Desde a v0.21.1 entram também as que pedem aliança (aviões com um neutro):
  /// ficam na mesa com "só um aliado pode aceitar", e o Mercado tem o que mostrar logo no começo,
  /// quando ninguém tem nível. Com quem está em guerra com o jogador, nada.
  List<(Oferta, Oferta)> _propostasDaIA(int f, double m) {
    final p = _em.p;
    final out = <(Oferta, Oferta)>[];
    void se(Oferta da, Oferta quer) {
      if (!emGuerra(f, kJogador) && _temOferta(f, da) && _cabeOferta(f, quer)) {
        out.add((da, quer));
      }
    }

    int dez(double v) => math.max(10, (v / 10).floor() * 10);
    final meus = [
      for (final i in _palco)
        if (estado[i].dono == f) i,
    ];
    final ameacada = meus.any(
      (i) => _hostilIndo(f, i) > estado[i].tropas + _jaIndo(f, i),
    );
    final livre = dinheiroParaTroca(f);
    // sob ataque: compra aviões (só de aliado) com o dinheiro que tem
    if (ameacada && livre >= 20) {
      final n = dez(
        math.min(p.avioesPorTroca, livre * (1 + m) / p.valorAviao).toDouble(),
      );
      se(
        Oferta(ItemMercado.dinheiro, (n * p.valorAviao / (1 + m)).ceil()),
        Oferta(ItemMercado.avioes, n),
      );
    }
    // aviões sobrando: vende por dinheiro (só a aliado)
    final sobra = avioesParaTroca(f);
    if (!ameacada && sobra >= 20) {
      final n = dez(math.min(sobra, p.avioesPorTroca).toDouble());
      se(
        Oferta(ItemMercado.avioes, n),
        Oferta(ItemMercado.dinheiro, (n * p.valorAviao * (1 + m)).ceil()),
      );
    }
    // dinheiro sobrando: compra um nível; com dívida apertando, vende um nível
    final aperto =
        _em.divida[f] != null && _em.dinheiro[f] < _em.divida[f]!.devido;
    for (final item in [ItemMercado.fabrica, ItemMercado.infra]) {
      final compra = valorRecebido(Oferta(item, 1));
      if (!aperto && livre >= compra) {
        se(
          Oferta(ItemMercado.dinheiro, (compra / (1 + m)).floor()),
          Oferta(item, 1),
        );
      }
      if (aperto) {
        se(
          Oferta(item, 1),
          Oferta(
            ItemMercado.dinheiro,
            (valorDado(f, Oferta(item, 1)) * (1 + m)).ceil(),
          ),
        );
      }
    }
    return out;
  }
}
