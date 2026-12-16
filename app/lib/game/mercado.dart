part of 'partida.dart';

// Mercado mundial do modo Economia (fase 3 do plano docs/ECONOMIA_PLANO.md §4; skill `mercado-mundial`).
// Regras do dono (15/12/2026): propostas abertas a quem não está em guerra com quem propõe; com aliado,
// troca direta de aviões, dinheiro e níveis de Fábrica e Infraestrutura; com neutro, só nível por
// dinheiro (nunca aviões); em guerra, nada; Educação nunca. Aviões trocados voam de verdade (e atacam
// se a aliança acaba no caminho; se o país de destino cai no caminho, seguem para outro país de quem
// comprou). Cada lado vale o custo de reposição para quem troca (`valorRecebido`, `valorDado`), e a IA
// só propõe o que serve aos dois (v0.21.2). As IAs aceitam propostas umas das outras quando dão lucro
// (medido em 16/12/2026: a IA atacada compra aviões da aliada). Só roda com `Modo.economia`.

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

  /// a proposta do jogador saiu da mesa sozinha (v0.26.0: ele passou a estar sob ataque e ela dava
  /// aviões); [EventoMercado.faccao] é o próprio jogador
  retirada,
}

class EventoMercado {
  EventoMercado(this.tipo, this.em, this.faccao, this.proposta);

  final TipoEventoMercado tipo;
  final double em;

  /// Quem aceitou (em [TipoEventoMercado.aceita]) ou quem publicou ([TipoEventoMercado.nova]).
  final int faccao;
  final Proposta proposta;
}

/// Onde fica o preço numa proposta que dá [da] e quer [quer]: no dinheiro, se há; senão nos aviões
/// contra um nível. true = no que se quer; false = no que se dá; null = nível por nível (ou o mesmo
/// item): sem preço. A tela do Mercado põe esse lado sozinha (v0.25.0).
bool? precoNoQuero(ItemMercado da, ItemMercado quer) {
  if (da == quer) return null;
  if (quer == ItemMercado.dinheiro) return true;
  if (da == ItemMercado.dinheiro) return false;
  if (quer == ItemMercado.avioes) return true;
  if (da == ItemMercado.avioes) return false;
  return null;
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

  /// [f] está sob ataque: algum país dele tem aviões inimigos a caminho (o mesmo critério que tira
  /// os aviões desse país da troca, em [avioesParaTroca]).
  bool sobAtaque(int f) =>
      _palco.any((i) => estado[i].dono == f && _hostilIndo(f, i) > 0);

  /// Quanto vale um avião para [f]: `valorAviao`, e `urgenciaAviao` a mais sob ataque.
  double valorAviaoPara(int f) =>
      _em.p.valorAviao * (sobAtaque(f) ? 1 + _em.p.urgenciaAviao : 1);

  /// Quanto vale [o] para [f] **receber**, pelo custo de reposição: dinheiro 1 por 1, avião
  /// [valorAviaoPara] e nível pelo preço do próximo nível no país onde ele cai (`paisQueGanha`):
  /// o que [f] pagaria para construir aquele mesmo nível ali.
  ///
  /// História: a v0.20.0 tinha preço fixo (bomba de dinheiro); a v0.21.0 dava ao nível recebido o
  /// preço do 1º nível, e a IA oferecia $69 por uma Infraestrutura que custa $80 ("não faz sentido",
  /// o dono, v0.21.2). Agora cada lado vale o que custa a quem troca: a IA paga mais por um nível que
  /// vira o 2º ou 3º dela, e só propõe o que vale para os dois (`_propostasDaIA`). Construir para
  /// vender a quem já tem o nível dá lucro, mas o dinheiro sai da IA (que tem pouco) e ela fica
  /// mais forte: é comércio, não dinheiro do nada.
  double valorRecebido(int f, Oferta o) {
    switch (o.item) {
      case ItemMercado.dinheiro:
        return o.qtd.toDouble();
      case ItemMercado.avioes:
        return o.qtd * valorAviaoPara(f);
      case ItemMercado.fabrica:
      case ItemMercado.infra:
        final e = o.item.evolucao!;
        final alvo = paisQueGanha(f, e);
        final c = alvo == null ? null : _em.custo(e, alvo);
        return o.qtd * (c ?? _em.p.custos(e).first).toDouble();
    }
  }

  /// Quanto vale [o] para [f] **dar**: o nível vale o custo de reconstruir o que [f] perde (o país
  /// de nível mais baixo, `_paisQuePerde`), do 1º ao 3º nível. Dinheiro e avião valem como em
  /// [valorRecebido].
  double valorDado(int f, Oferta o) {
    if (!o.item.nivel) return valorRecebido(f, o);
    final e = o.item.evolucao!;
    final c = _em.p.custos(e);
    final i = _paisQuePerde(f, e);
    return o.qtd * (i == null ? c.first : c[_em.nivel(e, i) - 1]).toDouble();
  }

  /// Quanto [f] ganha (negativo: perde) dando [da] e recebendo [recebe], pelo custo de reposição.
  double ganhoDe(int f, {required Oferta da, required Oferta recebe}) =>
      valorRecebido(f, recebe) - valorDado(f, da);

  /// [f] ainda está no jogo para o Mercado: tem território (só com aviões no ar não troca).
  bool _noMercado(int f) => f >= 0 && f < contagem.length && contagem[f] > 0;

  /// Quanto a IA [f] quer ganhar numa troca (o fácil é o mais generoso).
  double margemMercado(int f) => switch (nivel(f)) {
    Dificuldade.facil => _em.p.margemMercado.facil,
    Dificuldade.normal => _em.p.margemMercado.normal,
    Dificuldade.dificil => _em.p.margemMercado.dificil,
  };

  /// Aviões que [f] pode dar agora: metade dos aviões de cada um dos 2 países dele com mais aviões e
  /// sem ataque a caminho (`origensDosAvioes`). A IA, além disso, só o que sobra, como no reforço:
  /// até a fração `reforcoAliado` do nível.
  ///
  /// História: até a v0.21.0 saíam também de país sob ataque; até a v0.21.3, dos países mais perto
  /// de quem comprava, e o mais perto podia ficar vazio. Pedido do dono (v0.21.4): "aviões vendidos
  /// não pode esvaziar país. Sugiro tirar 50% dos 2 países com mais aviões".
  int avioesParaTroca(int f) {
    var livres = 0;
    for (final i in _fontesDaTroca(f)) {
      livres += estado[i].inteiras ~/ 2;
    }
    if (f == kJogador) return livres;
    var total = 0;
    for (final i in _palco) {
      if (estado[i].dono == f) total += estado[i].inteiras;
    }
    return math.min(livres, (total * nivel(f).reforcoAliado).floor());
  }

  /// Os até 2 países de [f] com mais aviões e sem ataque a caminho (os que dão aviões numa troca).
  List<int> _fontesDaTroca(int f) {
    final l = [
      for (final i in _palco)
        if (estado[i].dono == f &&
            estado[i].inteiras >= 2 &&
            _hostilIndo(f, i) == 0)
          i,
    ];
    l.sort((a, b) {
      final c = estado[b].inteiras.compareTo(estado[a].inteiras);
      return c != 0 ? c : a.compareTo(b);
    });
    return l.take(2).toList();
  }

  /// De onde sairiam agora [qtd] aviões que [f] dá numa troca, como (país, aviões): dos 2 países
  /// dele com mais aviões, metade de cada, nunca mais que a metade dos aviões de um país (o outro
  /// completa o que faltar). Pedido do dono (v0.21.4): nenhum país fica vazio. A tela mostra isso
  /// antes de aceitar ("Brasil 20 · Argentina 10").
  List<(int, int)> origensDosAvioes(int f, int qtd) {
    final fontes = _fontesDaTroca(f);
    if (fontes.isEmpty || qtd < 1) return const [];
    final teto = [for (final i in fontes) estado[i].inteiras ~/ 2];
    final q = List.filled(fontes.length, 0);
    if (fontes.length == 1) {
      q[0] = math.min(qtd, teto[0]);
    } else {
      q[0] = math.min((qtd + 1) ~/ 2, teto[0]);
      q[1] = math.min(qtd - q[0], teto[1]);
      q[0] = math.min(qtd - q[1], teto[0]);
    }
    return [
      for (var k = 0; k < fontes.length; k++)
        if (q[k] > 0) (fontes[k], q[k]),
    ];
  }

  /// Dinheiro que [f] pode dar agora (a IA guarda o da dívida que está para vencer).
  double dinheiroParaTroca(int f) =>
      _em.dinheiro[f] - (f == kJogador ? 0 : _reservaDivida(f));

  /// País de [f] que perde o nível de [e] numa troca (para a tela dizer qual).
  int? paisQuePerde(int f, Evolucao e) => _paisQuePerde(f, e);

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
  /// espera de 30 s: quem aceitaria; se ninguém, a IA mais perto de aceitar ([maisPerto]), quanto
  /// ela pede ([pede], valor) e quanto vale para ela o que você dá ([vale]); para dinheiro e aviões,
  /// a quantidade com que ela aceitaria ([precisa]); para aviões pedidos, quantos o aliado com mais
  /// sobra dá ([maxAvioes]). [podem] = IAs com quem a troca é possível (relação, item e lugar).
  /// Conferência pedida pelo dono (v0.21.1): a tela avisa antes de pôr na mesa uma proposta que
  /// ninguém aceita. [porIA] (v0.21.4, a tela mostra cada IA pelo símbolo): para cada IA de [podem],
  /// se aceita e, se não, com quanto aceitaria: dando pelo menos [darPeloMenos] (você dá dinheiro ou
  /// aviões) ou pedindo até [receberAte] (você pede dinheiro ou aviões); nível por nível, nenhum dos dois.
  ({
    List<int> aceitam,
    List<int> podem,
    int? maisPerto,
    double pede,
    double vale,
    int? precisa,
    int maxAvioes,
    List<({int f, bool aceita, int? darPeloMenos, int? receberAte})> porIA,
  })
  previaProposta(Oferta da, Oferta quer) {
    final aceitam = <int>[], podem = <int>[];
    final porIA =
        <({int f, bool aceita, int? darPeloMenos, int? receberAte})>[];
    int? perto;
    var falta = double.infinity, pede = 0.0, vale = 0.0;
    var maxAvioes = 0;
    for (var f = 1; f < faccoes; f++) {
      if (!_noMercado(f) || !podeTrocar(kJogador, f, da.item, quer.item)) {
        continue;
      }
      if (quer.item == ItemMercado.avioes) {
        maxAvioes = math.max(maxAvioes, avioesParaTroca(f));
      }
      if (!_temOferta(f, quer) || !_cabeOferta(f, da)) continue;
      podem.add(f);
      final m = 1 + margemMercado(f);
      final p = valorDado(f, quer) * m;
      final v = valorRecebido(f, da);
      if (v >= p) aceitam.add(f);
      int? dar, ate;
      if (!da.item.nivel) {
        final u = da.item == ItemMercado.avioes ? valorAviaoPara(f) : 1.0;
        dar = (p / u - 1e-9).ceil();
      }
      if (!quer.item.nivel) {
        final u = valorDado(f, Oferta(quer.item, 1));
        final tem = quer.item == ItemMercado.avioes
            ? avioesParaTroca(f)
            : dinheiroParaTroca(f).floor();
        ate = math.min(tem, (v / (u * m) + 1e-9).floor());
      }
      porIA.add((f: f, aceita: v >= p, darPeloMenos: dar, receberAte: ate));
      if (p - v < falta) {
        falta = p - v;
        perto = f;
        pede = p;
        vale = v;
      }
    }
    int? precisa;
    if (perto != null && !da.item.nivel) {
      final unidade = da.item == ItemMercado.avioes
          ? valorAviaoPara(perto)
          : 1.0;
      precisa = (pede / unidade - 1e-9).ceil();
    }
    return (
      aceitam: aceitam,
      podem: podem,
      maisPerto: perto,
      pede: pede,
      vale: vale,
      precisa: precisa,
      maxAvioes: maxAvioes,
      porIA: porIA,
    );
  }

  /// O preço da proposta do jogador que dá [da] e quer [quer] (a quantidade do lado do preço,
  /// `precoNoQuero`, não conta). Pedido do dono (v0.25.0, com prints): "dou 20 aviões, ganho $60;
  /// dou 40 e ganho $20? Tem até valor negativo" e "10 aviões por $100!?": o pedido ficava em $100
  /// fosse quanto fosse o outro lado, e nada segurava um preço que nenhuma IA paga.
  /// - [justo]: o que o outro lado vale para você, pelo custo de reposição (nem lucro nem prejuízo).
  /// - [sugerido]: o que a tela põe sozinha: quando você recebe o preço, o maior entre o justo e o que
  ///   alguma IA paga agora; quando você paga, o menor entre o justo e o que alguma IA aceita agora.
  ///   Nunca uma troca que te faz perder.
  /// - [teto] (só quando você recebe o preço): acima disso nenhuma IA aceitaria nunca (o avião vale no
  ///   máximo [valorAviao] × (1 + [urgenciaAviao]) para ela e o nível no máximo o preço do último
  ///   nível, menos a margem da fácil). Nunca abaixo do justo.
  ({int justo, int sugerido, int? teto})? precoDaProposta(
    Oferta da,
    Oferta quer,
  ) {
    final noQuero = precoNoQuero(da.item, quer.item);
    if (noQuero == null) return null;
    final pe = _em.p;
    final vaJog = valorAviaoPara(kJogador);
    if (noQuero) {
      final unidade = quer.item == ItemMercado.dinheiro ? 1.0 : vaJog;
      final justo = math.max(
        1,
        (valorDado(kJogador, da) / unidade + 1e-9).round(),
      );
      var melhor = 0;
      for (var f = 1; f < faccoes; f++) {
        if (!_noMercado(f) ||
            !podeTrocar(kJogador, f, da.item, quer.item) ||
            !_cabeOferta(f, da)) {
          continue;
        }
        final u = quer.item == ItemMercado.dinheiro ? 1.0 : valorAviaoPara(f);
        final tem = quer.item == ItemMercado.dinheiro
            ? dinheiroParaTroca(f).floor()
            : avioesParaTroca(f);
        final ate = (valorRecebido(f, da) / (u * (1 + margemMercado(f))) + 1e-9)
            .floor();
        melhor = math.max(melhor, math.min(tem, ate));
      }
      final maxIA = switch (da.item) {
        ItemMercado.avioes => da.qtd * pe.valorAviao * (1 + pe.urgenciaAviao),
        ItemMercado.dinheiro => da.qtd.toDouble(),
        _ => pe.custos(da.item.evolucao!).last.toDouble(),
      };
      final menorUnidade = quer.item == ItemMercado.dinheiro
          ? 1.0
          : pe.valorAviao;
      final teto = math.max(
        justo,
        (maxIA / (menorUnidade * (1 + pe.margemMercado.facil)) + 1e-9).floor(),
      );
      return (
        justo: justo,
        sugerido: math.min(teto, math.max(justo, melhor)),
        teto: teto,
      );
    }
    final unidade = da.item == ItemMercado.dinheiro ? 1.0 : vaJog;
    final justo = math.max(
      1,
      (valorRecebido(kJogador, quer) / unidade + 1e-9).round(),
    );
    int? menor;
    for (var f = 1; f < faccoes; f++) {
      if (!_noMercado(f) ||
          !podeTrocar(kJogador, f, da.item, quer.item) ||
          !_temOferta(f, quer)) {
        continue;
      }
      final u = da.item == ItemMercado.dinheiro ? 1.0 : valorAviaoPara(f);
      final dar = (valorDado(f, quer) * (1 + margemMercado(f)) / u - 1e-9)
          .ceil();
      menor = menor == null ? dar : math.min(menor, dar);
    }
    return (
      justo: justo,
      sugerido: menor != null && menor < justo ? menor : justo,
      teto: null,
    );
  }

  /// A IA [f] ainda quer dar [da] por [quer] (lucro dela pela margem) e isso ainda vale para o
  /// jogador (ganho dele > 0)? Pelo custo de reposição de agora.
  bool _valeParaOsDois(int f, Oferta da, Oferta quer) =>
      valorRecebido(f, quer) >=
          valorDado(f, da) * (1 + margemMercado(f)) - 1e-6 &&
      ganhoDe(kJogador, da: quer, recebe: da) > 0;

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
        !_noMercado(p.de) ||
        !_noMercado(f) ||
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
  /// dos 2 países de [de] com mais aviões, no máximo metade de cada (`origensDosAvioes`), nunca de
  /// país com ataque a caminho. Levam a marca
  /// da entrega: se o país de destino não é mais de [para] quando chegam, seguem para outro país
  /// dele (`_chegada`).
  void _mandarAvioes(int de, int para, int qtd) {
    final destino = destinoDeReforco(para);
    if (destino == null) return;
    for (final (o, q) in origensDosAvioes(de, qtd)) {
      _decolar(o, destino, q, entrega: para);
    }
  }

  /// Tira da mesa as propostas vencidas e as de quem ficou sem território (v0.21.2: antes só saíam
  /// as de quem não tinha nem aviões no ar, e um aliado sem país seguia "pedindo 40 aviões").
  ///
  /// Com a mesa sem proposta de IA, a cada 1 s de jogo uma IA que tenha uma troca que sirva aos dois
  /// põe a sua, sem esperar a vez dela (~5 s). Pedido do dono (v0.21.2): as primeiras negociações
  /// até 1:30 no relógio a 0,5× (45 s de jogo); no começo só a IA atacada tem troca boa para os
  /// dois, e o 1º ataque a uma IA sai entre ~36 e ~45 s.
  void _mercadoAvancar(double dt) {
    _em.propostas.removeWhere((p) => tempo >= p.expira || !_noMercado(p.de));
    // uma vez por segundo de jogo: a proposta de IA que deixou de valer para os dois sai da mesa
    // (v0.25.0, pedido do dono: "tem até valor negativo": a IA pagava $23 por 10 aviões e, com você
    // sob ataque, cada avião seu passou a valer $3). Só as do jogador ficam até ele tirar.
    if ((tempo - dt).floor() != tempo.floor()) {
      _em.propostas.removeWhere(
        (p) => p.de != kJogador && !_valeParaOsDois(p.de, p.da, p.quer),
      );
      // v0.26.0 (plano §15.5a, "concordo com tudo" do dono): você passou a estar sob ataque, e a
      // sua proposta que dá aviões sai da mesa com aviso (a defesa vem primeiro). A publicada já sob
      // ataque fica: você sabia.
      final agora = sobAtaque(kJogador);
      if (agora && !_em.jogadorSobAtaque) {
        for (final p in _em.propostas.toList()) {
          if (p.de != kJogador || p.da.item != ItemMercado.avioes) continue;
          _em.propostas.remove(p);
          _em.eventosMercado.add(
            EventoMercado(TipoEventoMercado.retirada, tempo, kJogador, p),
          );
        }
      }
      _em.jogadorSobAtaque = agora;
    }
    if (!iaAtiva ||
        tempo < _em.p.inicioPropostasIA ||
        _em.propostas.any((p) => p.de != kJogador)) {
      _em.relogioMercado = 0;
      return;
    }
    _em.relogioMercado -= dt;
    if (_em.relogioMercado > 0) return;
    _em.relogioMercado = 1;
    final n = faccoes - 1;
    if (n < 1) return;
    // começa por uma IA diferente a cada segundo (sem sortear: não mexe no acaso da partida)
    final ini = tempo.floor() % n;
    for (var k = 0; k < n; k++) {
      if (_proporIA(1 + (ini + k) % n)) return;
    }
  }

  @visibleForTesting
  void mercadoIAParaTeste(int f) => _mercadoIA(f);

  /// Na jogada, a IA [f] aceita a primeira proposta da mesa que lhe dá lucro (pela margem do nível)
  /// e, sem proposta aberta, põe uma na mesa: a partir de `inicioPropostasIA`, com certeza se a mesa
  /// não tem proposta de IA, senão às vezes (`chanceProporIA`). A proposta pode ser de outra IA: elas
  /// fecham negócio entre si quando os valores diferem (a atacada paga $3 pelo avião que vale $2 para
  /// a aliada segura; medido em 16/12/2026, `docs/ECONOMIA_PLANO.md` §15.1).
  void _mercadoIA(int f) {
    if (!_noMercado(f)) return;
    final m = margemMercado(f);
    for (final p in List.of(_em.propostas)) {
      if (p.de == f) continue;
      if (valorRecebido(f, p.da) < valorDado(f, p.quer) * (1 + m)) continue;
      if (aceitarProposta(p.id, f) == RespostaMercado.trocou) return;
    }
    if (tempo < _em.p.inicioPropostasIA) return;
    final aberta = _em.propostas.where((p) => p.de == f).firstOrNull;
    if (aberta != null) {
      // a proposta que pede aliança não segura a vaga: se surge uma que o jogador pode aceitar já,
      // a IA troca uma pela outra
      if (podeTrocar(f, kJogador, aberta.da.item, aberta.quer.item)) return;
      if (!_propostasDaIA(
        f,
        m,
      ).any((o) => podeTrocar(f, kJogador, o.$1.item, o.$2.item))) {
        return;
      }
      _em.propostas.remove(aberta);
    } else {
      // mesa sem proposta de IA: a IA põe uma com certeza (pedido do dono, v0.21.1: as primeiras
      // negociações em até 1:30 de relógio a 0,5×; antes saíam com ~1:17 de jogo, 2:34 a 0,5×)
      final semIA = !_em.propostas.any((p) => p.de != kJogador);
      if (!semIA && _rng.nextDouble() >= _em.p.chanceProporIA) return;
    }
    _proporIA(f);
  }

  /// A IA [f] põe na mesa uma das propostas de [_propostasDaIA] (prefere a que o jogador aceita já).
  /// Devolve se pôs.
  bool _proporIA(int f) {
    if (!_noMercado(f) || _em.propostas.any((p) => p.de == f)) return false;
    final m = margemMercado(f);
    bool jaDa((Oferta, Oferta) o) =>
        podeTrocar(f, kJogador, o.$1.item, o.$2.item);
    final todas = _propostasDaIA(f, m);
    // prefere o que o jogador pode aceitar agora
    final opcoes = todas.any(jaDa) ? todas.where(jaDa).toList() : todas;
    if (opcoes.isEmpty) return false;
    // a que mais vale para você (sem sortear: não mexe no acaso da partida)
    var (da, quer) = opcoes.first;
    var melhor = ganhoDe(kJogador, da: quer, recebe: da);
    for (final (d, q) in opcoes.skip(1)) {
      final g = ganhoDe(kJogador, da: q, recebe: d);
      if (g > melhor) (da, quer, melhor) = (d, q, g);
    }
    // avisa a proposta que o jogador pode aceitar agora e, uma vez, a abertura do Mercado
    final abertura = !_em.eventosMercado.any(
      (e) => e.tipo == TipoEventoMercado.nova,
    );
    if (publicarProposta(f, da, quer) != RespostaMercado.publicada) {
      return false;
    }
    if (abertura || podeTrocar(f, kJogador, da.item, quer.item)) {
      _em.eventosMercado.add(
        EventoMercado(TipoEventoMercado.nova, tempo, f, _em.propostas.last),
      );
    }
    return true;
  }

  /// Propostas que a IA [f] faria agora, pensadas para o jogador (outra IA também pode aceitar).
  /// Só as que fazem sentido para os dois (pedido do dono, v0.21.2): pelo custo de reposição de
  /// cada um, a IA ganha pelo menos a margem dela, o jogador também ganha, e o jogador tem o que ela
  /// pede. O preço divide
  /// o ganho da troca ao meio entre o mínimo que serve à IA e o máximo que serve ao jogador (na sua
  /// própria proposta, você pode pedir mais: a IA aceita até o mínimo dela). Entram também as que
  /// pedem aliança (aviões com um neutro), com "só um aliado pode aceitar". Em guerra, nada.
  ///
  /// Quando cada uma aparece: sob ataque, a IA compra aviões (vale $3 para ela, $2 para você);
  /// segura e com aviões sobrando, vende a você quando você está sob ataque; com dinheiro, compra
  /// um nível que vira o 2º ou 3º dela; com a dívida apertando, vende um nível.
  List<(Oferta, Oferta)> _propostasDaIA(int f, double m) {
    if (emGuerra(f, kJogador) || !_noMercado(f) || !_noMercado(kJogador)) {
      return const [];
    }
    final p = _em.p;
    final out = <(Oferta, Oferta)>[];

    // a IA dá `da` e quer `quer`: entra se serve aos dois
    void se(Oferta da, Oferta quer) {
      if (_temOferta(f, da) &&
          _cabeOferta(f, quer) &&
          _temOferta(kJogador, quer) &&
          _cabeOferta(kJogador, da) &&
          _valeParaOsDois(f, da, quer)) {
        out.add((da, quer));
      }
    }

    int dez(double v) => math.max(10, (v / 10).floor() * 10);
    int meio(double a, double b) => ((a + b) / 2).round();
    final ameacada = sobAtaque(f);
    final livre = dinheiroParaTroca(f);
    final vaIA = valorAviaoPara(f), vaJog = valorAviaoPara(kJogador);
    // sob ataque: compra aviões (de aliado). Paga entre o que vale para você e o máximo dela. Pede
    // no máximo o que você pode dar (v0.21.4: metade dos seus 2 países com mais aviões).
    if (ameacada && livre >= 20) {
      final n = dez(
        math
            .min(
              math.min(p.avioesPorTroca, livre * (1 + m) / vaIA),
              avioesParaTroca(kJogador),
            )
            .toDouble(),
      );
      final preco = math.min(
        meio(n * vaJog, n * vaIA / (1 + m)),
        livre.floor(),
      );
      se(Oferta(ItemMercado.dinheiro, preco), Oferta(ItemMercado.avioes, n));
    }
    // segura e com aviões sobrando: vende (a aliado). Só serve a você se você está sob ataque.
    final sobra = avioesParaTroca(f);
    if (!ameacada && sobra >= 20) {
      final n = dez(math.min(sobra, p.avioesPorTroca).toDouble());
      se(
        Oferta(ItemMercado.avioes, n),
        Oferta(ItemMercado.dinheiro, meio(n * vaIA * (1 + m), n * vaJog)),
      );
    }
    // dinheiro sobrando: compra um nível; com a dívida apertando, vende um nível
    final aperto =
        _em.divida[f] != null && _em.dinheiro[f] < _em.divida[f]!.devido;
    for (final item in [ItemMercado.fabrica, ItemMercado.infra]) {
      final um = Oferta(item, 1);
      if (!aperto) {
        final preco = meio(
          valorDado(kJogador, um),
          valorRecebido(f, um) / (1 + m),
        );
        if (livre >= preco) se(Oferta(ItemMercado.dinheiro, preco), um);
      } else {
        se(
          um,
          Oferta(
            ItemMercado.dinheiro,
            meio(valorDado(f, um) * (1 + m), valorRecebido(kJogador, um)),
          ),
        );
      }
    }
    return out;
  }
}
