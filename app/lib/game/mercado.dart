part of 'partida.dart';

// Mercado mundial do modo Economia (fase 3 do plano docs/ECONOMIA_PLANO.md §4; skill `mercado-mundial`).
// Regras do dono (15/12/2026): propostas abertas a quem não está em guerra com quem propõe; com aliado,
// troca direta de aviões, dinheiro e níveis de Fábrica e Infraestrutura; com neutro, só nível por
// dinheiro (nunca aviões); em guerra, nada; Educação nunca. Aviões trocados voam de verdade (e atacam
// se a aliança acaba no caminho; se o país de destino cai no caminho, seguem para outro país de quem
// comprou). Só roda com `Modo.economia`.
//
// Mercado vivo (v0.28.0, plano §15, "concordo com tudo" do dono): cada item (avião, Fábrica,
// Infraestrutura) tem um preço de mercado que sobe com a procura e desce com a oferta, um pouco a
// cada troca, e volta ao normal com o tempo (`indice`). O nível custa o do nível de destino (o que o
// país de quem recebe vai virar) × o índice: empilhar não compensa. As IAs propõem sem escolher para
// quem e negociam entre si; o dinheiro das propostas fica reservado; a proposta do jogador tem preço
// travado, selo contra o mercado e o botão "ajustar".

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

  /// Posição no índice de preços (`EstadoEconomia.indice`); o dinheiro não tem (-1).
  int get posicaoIndice => switch (this) {
    ItemMercado.avioes => 0,
    ItemMercado.fabrica => 1,
    ItemMercado.infra => 2,
    ItemMercado.dinheiro => -1,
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
  Proposta(
    this.id,
    this.de,
    this.da,
    this.quer,
    this.expira, {
    this.aMercado = false,
    this.ganho0 = 0,
  });

  final int id;
  final int de;
  final Oferta da;
  final Oferta quer;

  /// `Partida.tempo` em que sai da mesa.
  final double expira;

  /// IA que vende um nível "a preço de mercado": o dinheiro pedido é o preço de mercado para quem
  /// aceita (o nível de destino dele), nunca abaixo de [quer] (`querPara`).
  final bool aMercado;

  /// Do jogador: o ganho dele contra o mercado quando publicou. Se o mercado anda
  /// `retiradaMercado` (30%) contra ele, a proposta sai sozinha.
  final double ganho0;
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

  /// a proposta do jogador saiu sozinha: o mercado andou 30% ou mais contra ele (v0.28.0)
  mercadoContra,

  /// a proposta do jogador saiu sozinha: o dinheiro reservado foi para a dívida (v0.28.0)
  semDinheiro,
}

/// Uma troca que se fechou: [de] deu [da] a [com] e recebeu [quer].
class TrocaFechada {
  const TrocaFechada(this.id, this.de, this.com, this.da, this.quer, this.em);

  /// O `id` da proposta que saiu da mesa.
  final int id;
  final int de;
  final int com;
  final Oferta da;
  final Oferta quer;
  final double em;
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

  // ---- preço de mercado (v0.28.0) ----

  /// Índice de preço de [i] (1 = o preço de base do avião; nos níveis, a fração do custo de
  /// construir). Dinheiro: 1.
  double indiceDe(ItemMercado i) =>
      i == ItemMercado.dinheiro ? 1 : _em.indice[i.posicaoIndice];

  /// Preço de mercado de um avião (`valorAviao` × índice).
  double get precoAviao => _em.p.valorAviao * indiceDe(ItemMercado.avioes);

  /// Preço de mercado de um nível de [e] para [f] comprar (decisão 6 do dono): o custo do nível
  /// que o país dele vai virar (`paisQueGanha`) × o índice. Null se [f] não tem onde pô-lo.
  double? precoNivelPara(int f, Evolucao e) {
    final alvo = paisQueGanha(f, e);
    final c = alvo == null ? null : _em.custo(e, alvo);
    if (c == null) return null;
    return c *
        indiceDe(
          e == Evolucao.fabrica ? ItemMercado.fabrica : ItemMercado.infra,
        );
  }

  /// Quanto vale [o] a preço de mercado para [recebe] (dinheiro 1 por 1; avião [precoAviao]; nível
  /// pelo nível de destino em [recebe]; sem lugar, pelo 1º nível).
  double valorDeMercado(Oferta o, {required int recebe}) {
    switch (o.item) {
      case ItemMercado.dinheiro:
        return o.qtd.toDouble();
      case ItemMercado.avioes:
        return o.qtd * precoAviao;
      case ItemMercado.fabrica:
      case ItemMercado.infra:
        final e = o.item.evolucao!;
        return o.qtd *
            (precoNivelPara(recebe, e) ??
                _em.p.custos(e).first * indiceDe(o.item));
    }
  }

  /// Quanto vale a preço de mercado o que o jogador dá ([o]) a [para]; com [para] nulo (a proposta
  /// dele, que qualquer um aceita), um nível vale o que paga a IA que mais paga (decisão do dono:
  /// "ajustar" usa o da IA que mais paga).
  double _mercadoDoQueDa(Oferta o, {int? para}) {
    if (!o.item.nivel) return valorDeMercado(o, recebe: para ?? kJogador);
    if (para != null) return valorDeMercado(o, recebe: para);
    final e = o.item.evolucao!;
    double? melhor;
    for (var f = 1; f < faccoes; f++) {
      if (!_noMercado(f) ||
          !podeTrocar(kJogador, f, o.item, ItemMercado.dinheiro)) {
        continue;
      }
      final v = precoNivelPara(f, e);
      if (v != null && (melhor == null || v > melhor)) melhor = v;
    }
    return o.qtd * (melhor ?? _em.p.custos(e).first * indiceDe(o.item));
  }

  /// O ganho do jogador contra o mercado: recebe [recebe] e dá [da] (a [outro]; nulo = a quem
  /// aceitar). Positivo = melhor que o mercado. É o selo da tela (v0.28.0).
  double ganhoNoMercado({
    required Oferta da,
    required Oferta recebe,
    int? outro,
  }) =>
      valorDeMercado(recebe, recebe: kJogador) -
      _mercadoDoQueDa(da, para: outro);

  /// O ganho do jogador contra o mercado numa proposta da mesa (a dele ou a de uma IA).
  double ganhoMercadoDa(Proposta x) => x.de == kJogador
      ? ganhoNoMercado(da: x.da, recebe: x.quer)
      : ganhoNoMercado(da: querPara(x, kJogador), recebe: x.da, outro: x.de);

  /// O que [f] daria ao aceitar [x]: o [Proposta.quer], ou, na venda de nível "a preço de mercado",
  /// o preço de mercado para [f] com o desconto da pressa (nunca abaixo do pedido).
  Oferta querPara(Proposta x, int f) {
    if (!x.aMercado || !x.da.item.nivel) return x.quer;
    final m = precoNivelPara(f, x.da.item.evolucao!);
    return Oferta(
      ItemMercado.dinheiro,
      math.max(
        x.quer.qtd,
        m == null ? 0 : (m * (1 - _em.p.descontoPressa) - 1e-9).ceil(),
      ),
    );
  }

  /// Muda o índice de [i] por [fator] (1,03 = +3%), dentro dos limites.
  void _mudarIndice(ItemMercado i, double fator) {
    if (i == ItemMercado.dinheiro) return;
    final p = _em.p;
    final (lo, hi) = i == ItemMercado.avioes ? p.limitesAviao : p.limitesNivel;
    final k = i.posicaoIndice;
    _em.indice[k] = (_em.indice[k] * fator).clamp(lo, hi);
  }

  /// Valor de uma troca, a preço de mercado: o lado do dinheiro; sem dinheiro, os aviões; nível por
  /// nível, o 1º nível do que se dá.
  double _valorDaTroca(Oferta da, Oferta quer) {
    if (da.item == ItemMercado.dinheiro) return da.qtd.toDouble();
    if (quer.item == ItemMercado.dinheiro) return quer.qtd.toDouble();
    if (da.item == ItemMercado.avioes) return da.qtd * precoAviao;
    if (quer.item == ItemMercado.avioes) return quer.qtd * precoAviao;
    return _em.p.custos(da.item.evolucao!).first * indiceDe(da.item);
  }

  /// Uma troca (ou, com [fator] 0,5, uma proposta que venceu sem negócio) mexe o preço: o que o
  /// autor quis sobe (procura), o que ele deu desce (oferta), até `passoIndice` (4%), na proporção
  /// do valor da troca até `valorPassoIndice` ($100).
  void _moverIndice(Oferta da, Oferta quer, double fator) {
    final p = _em.p;
    final d =
        p.passoIndice *
        math.min(1.0, _valorDaTroca(da, quer) / p.valorPassoIndice) *
        fator;
    _mudarIndice(quer.item, 1 + d);
    _mudarIndice(da.item, 1 - d);
  }

  // ---- valores da IA (custo de reposição e mercado) ----

  /// Quanto vale um avião para [f]: o preço de mercado, e `urgenciaAviao` a mais sob ataque.
  double valorAviaoPara(int f) =>
      precoAviao * (sobAtaque(f) ? 1 + _em.p.urgenciaAviao : 1);

  /// Quanto vale [o] para a IA [f] **receber**: dinheiro 1 por 1, avião [valorAviaoPara] e nível
  /// pelo nível de destino no país dela, no máximo o preço de mercado e no máximo o custo de
  /// construir ÷ (1 + margem): ela só compra nível se sai mais barato que construir.
  ///
  /// História: a v0.20.0 tinha preço fixo (bomba de dinheiro); a v0.21.0 dava ao nível o preço do
  /// 1º nível; a v0.21.2 passou ao custo de reposição (o nível valia o custo cheio de construir, e
  /// a IA vendia o 1º nível dela por ~$166 a quem ele virava o 2º: a "vantagem da troca"). A
  /// v0.28.0 (decisão 6 do dono) põe o mercado no meio: nível = custo do nível de destino × índice.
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
        if (c == null) return 0;
        return o.qtd *
            math.min(
              c * indiceDe(o.item) * (1 + margemMercado(f)),
              c.toDouble(),
            );
    }
  }

  /// Quanto vale [o] para a IA [f] **dar** a [para]: o nível vale o custo de reconstruir o que [f]
  /// perde (o país de nível mais baixo, `_paisQuePerde`) e nunca menos que o preço de mercado para
  /// quem compra ÷ (1 + margem): ela não vende abaixo do mercado. Dinheiro e avião valem como em
  /// [valorRecebido].
  double valorDado(int f, Oferta o, {int? para}) {
    if (!o.item.nivel) return valorRecebido(f, o);
    final e = o.item.evolucao!;
    final c = _em.p.custos(e);
    final i = _paisQuePerde(f, e);
    final perde = (i == null ? c.first : c[_em.nivel(e, i) - 1]).toDouble();
    final mercado = para == null ? null : precoNivelPara(para, e);
    return o.qtd *
        math.max(perde, mercado == null ? 0 : mercado / (1 + margemMercado(f)));
  }

  /// Quanto [f] ganha (negativo: perde) dando [da] a [para] e recebendo [recebe], pelos valores dele.
  double ganhoDe(
    int f, {
    required Oferta da,
    required Oferta recebe,
    int? para,
  }) => valorRecebido(f, recebe) - valorDado(f, da, para: para);

  /// A IA [f] topa receber [recebe] e dar [da] a [outro]? Ganha pelo menos a margem dela.
  bool iaAceita(
    int f, {
    required Oferta recebe,
    required Oferta da,
    required int outro,
  }) =>
      valorRecebido(f, recebe) >=
      valorDado(f, da, para: outro) * (1 + margemMercado(f)) - 1e-6;

  /// [f] ainda está no jogo para o Mercado: tem território (só com aviões no ar não troca).
  bool _noMercado(int f) => f >= 0 && f < contagem.length && contagem[f] > 0;

  /// Quanto a IA [f] quer ganhar numa troca (o fácil é o mais generoso).
  double margemMercado(int f) => switch (nivel(f)) {
    Dificuldade.facil => _em.p.margemMercado.facil,
    Dificuldade.normal => _em.p.margemMercado.normal,
    Dificuldade.dificil => _em.p.margemMercado.dificil,
  };

  // ---- o que cada um pode dar (com a reserva das propostas, v0.28.0) ----

  /// Dinheiro que [f] tem reservado nas propostas dele na mesa (fora [exceto]).
  int reservadoDinheiro(int f, {Proposta? exceto}) => _em.propostas
      .where(
        (p) => p.de == f && p != exceto && p.da.item == ItemMercado.dinheiro,
      )
      .fold(0, (s, p) => s + p.da.qtd);

  /// Aviões que [f] prometeu nas propostas dele na mesa (fora [exceto]). Não ficam presos (a defesa
  /// vem primeiro): só não dá para prometer mais do que se pode dar agora.
  int avioesPrometidos(int f, {Proposta? exceto}) => _em.propostas
      .where((p) => p.de == f && p != exceto && p.da.item == ItemMercado.avioes)
      .fold(0, (s, p) => s + p.da.qtd);

  /// Dinheiro de [f] fora o reservado na mesa: o que dá para gastar em evolução.
  double dinheiroLivre(int f) => _em.dinheiro[f] - reservadoDinheiro(f);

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

  /// Dinheiro que [f] pode dar agora numa troca: o que tem, fora o reservado nas outras propostas
  /// dele (fora [exceto]) e, na IA, fora o que guarda para a dívida.
  double dinheiroParaTroca(int f, {Proposta? exceto}) =>
      _em.dinheiro[f] -
      reservadoDinheiro(f, exceto: exceto) -
      (f == kJogador ? 0 : _reservaDivida(f));

  /// País de [f] que perde o nível de [e] numa troca (para a tela dizer qual).
  int? paisQuePerde(int f, Evolucao e) => _paisQuePerde(f, e);

  /// País de [f] que perde o nível de [e] numa troca: o de nível mais baixo (o mais barato de perder),
  /// fora os que ganharam um nível há menos de `esperaRevenda` (60 s, v0.28.0).
  int? _paisQuePerde(int f, Evolucao e) {
    int? m;
    for (final i in _palco) {
      if (estado[i].dono != f ||
          _em.nivel(e, i) == 0 ||
          _esperaRevendaEm(e, i) > 0) {
        continue;
      }
      if (m == null || _em.nivel(e, i) < _em.nivel(e, m)) m = i;
    }
    return m;
  }

  double _esperaRevendaEm(Evolucao e, int i) {
    final t = _em.nivelEm[e]![i];
    return t == null ? 0 : math.max(0, t + _em.p.esperaRevenda - tempo);
  }

  /// Segundos até [f] poder vender um nível de [e] (0 = já pode, ou não tem nenhum): todos os
  /// países dele com o nível o ganharam há menos de 60 s (para a tela explicar).
  double esperaParaVender(int f, Evolucao e) {
    double? menor;
    for (final i in _palco) {
      if (estado[i].dono != f || _em.nivel(e, i) == 0) continue;
      final w = _esperaRevendaEm(e, i);
      if (w == 0) return 0;
      if (menor == null || w < menor) menor = w;
    }
    return menor ?? 0;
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

  /// [f] tem [o] para dar agora (aviões livres, dinheiro sem a reserva, um nível)?
  bool temParaTrocar(int f, Oferta o) => _temOferta(f, o);

  bool _temOferta(int f, Oferta o, {Proposta? exceto}) => switch (o.item) {
    ItemMercado.avioes =>
      avioesParaTroca(f) - avioesPrometidos(f, exceto: exceto) >= o.qtd,
    ItemMercado.dinheiro => dinheiroParaTroca(f, exceto: exceto) >= o.qtd,
    _ => _paisQuePerde(f, o.item.evolucao!) != null,
  };

  bool _cabeOferta(int f, Oferta o) =>
      !o.item.nivel || paisQueGanha(f, o.item.evolucao!) != null;

  /// Segundos até [a] e [b] poderem trocar de novo (0 = já podem).
  double esperaMercado(int a, int b) =>
      math.max(0, (_em.mercadoAte[Partida._chave(a, b)] ?? 0) - tempo);

  /// [de] põe uma proposta na mesa: dá [da], quer [quer]. Confere só o que é dele (ter o que dá,
  /// fora o que já está reservado na mesa, e lugar para o nível que quer); quem pode aceitar se vê
  /// na hora de aceitar.
  RespostaMercado publicarProposta(
    int de,
    Oferta da,
    Oferta quer, {
    bool aMercado = false,
  }) {
    if (!economia || !iniciada || acabou) return RespostaMercado.fimDeJogo;
    if (da.item == quer.item) return RespostaMercado.mesmoItem;
    if (da.qtd < 1 ||
        quer.qtd < 1 ||
        (da.item.nivel && da.qtd != 1) ||
        (quer.item.nivel && quer.qtd != 1)) {
      return RespostaMercado.quantidade;
    }
    final limite = de == kJogador
        ? _em.p.propostasDoJogador
        : _em.p.propostasPorIA;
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
        aMercado: aMercado,
        ganho0: de == kJogador ? ganhoNoMercado(da: da, recebe: quer) : 0,
      ),
    );
    return RespostaMercado.publicada;
  }

  /// "Ajustar ao mercado" (decisão 5 do dono, v0.28.0): a proposta [id] do jogador passa ao preço
  /// de mercado de agora (o lado do preço, `precoNoQuero`), com o mesmo prazo: a exposição continua
  /// limitada. Devolve se mudou.
  bool ajustarProposta(int id) {
    final i = _em.propostas.indexWhere((p) => p.id == id && p.de == kJogador);
    if (i < 0) return false;
    final x = _em.propostas[i];
    final noQuero = precoNoQuero(x.da.item, x.quer.item);
    final r = precoDaProposta(x.da, x.quer);
    if (noQuero == null || r == null) return false;
    final da = noQuero ? x.da : Oferta(x.da.item, r.sugerido);
    final quer = noQuero ? Oferta(x.quer.item, r.sugerido) : x.quer;
    if (da.qtd == x.da.qtd && quer.qtd == x.quer.qtd) return false;
    if (!_temOferta(kJogador, da, exceto: x)) return false;
    _em.propostas[i] = Proposta(
      x.id,
      x.de,
      da,
      quer,
      x.expira,
      ganho0: ganhoNoMercado(da: da, recebe: quer),
    );
    return true;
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
        maxAvioes = math.max(
          maxAvioes,
          avioesParaTroca(f) - avioesPrometidos(f),
        );
      }
      if (!_temOferta(f, quer) || !_cabeOferta(f, da)) continue;
      podem.add(f);
      final m = 1 + margemMercado(f);
      final p = valorDado(f, quer, para: kJogador) * m;
      final v = valorRecebido(f, da);
      final aceita = v >= p - 1e-6;
      if (aceita) aceitam.add(f);
      int? dar, ate;
      if (!da.item.nivel) {
        final u = da.item == ItemMercado.avioes ? valorAviaoPara(f) : 1.0;
        dar = (p / u - 1e-6).ceil();
      }
      if (!quer.item.nivel) {
        final u = valorDado(f, Oferta(quer.item, 1), para: kJogador);
        final tem = quer.item == ItemMercado.avioes
            ? avioesParaTroca(f) - avioesPrometidos(f)
            : dinheiroParaTroca(f).floor();
        ate = math.min(tem, (v / (u * m) + 1e-6).floor());
      }
      porIA.add((f: f, aceita: aceita, darPeloMenos: dar, receberAte: ate));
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
      precisa = (pede / unidade - 1e-6).ceil();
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
  /// dou 40 e ganho $20? Tem até valor negativo" e "10 aviões por $100!?".
  /// - [justo]: o preço de mercado do outro lado (v0.28.0; antes, o custo de reposição para você);
  ///   no nível que você vende, o da IA que mais paga.
  /// - [sugerido]: o que a tela põe sozinha e o "ajustar": o preço de mercado (decisões 4 e 5 do
  ///   dono, v0.28.0).
  /// - [teto] (só quando você recebe o preço): acima disso nenhuma IA aceitaria nunca (o avião vale no
  ///   máximo o preço de mercado × (1 + [urgenciaAviao]) para ela e o nível no máximo o preço do
  ///   último nível, menos a margem da fácil). Nunca abaixo do justo.
  ({int justo, int sugerido, int? teto})? precoDaProposta(
    Oferta da,
    Oferta quer,
  ) {
    final noQuero = precoNoQuero(da.item, quer.item);
    if (noQuero == null) return null;
    final pe = _em.p;
    // arredondado a favor do outro lado (quem recebe, para baixo; quem paga, para cima): a IA que
    // vende ou compra pelo mercado aceita o preço sugerido
    if (noQuero) {
      final unidade = quer.item == ItemMercado.dinheiro ? 1.0 : precoAviao;
      final justo = math.max(1, (_mercadoDoQueDa(da) / unidade + 1e-9).floor());
      final maxIA = switch (da.item) {
        ItemMercado.avioes => da.qtd * precoAviao * (1 + pe.urgenciaAviao),
        ItemMercado.dinheiro => da.qtd.toDouble(),
        _ => pe.custos(da.item.evolucao!).last.toDouble(),
      };
      final teto = math.max(
        justo,
        (maxIA / (unidade * (1 + pe.margemMercado.facil)) + 1e-9).floor(),
      );
      return (justo: justo, sugerido: justo, teto: teto);
    }
    final unidade = da.item == ItemMercado.dinheiro ? 1.0 : precoAviao;
    final justo = math.max(
      1,
      (valorDeMercado(quer, recebe: kJogador) / unidade - 1e-9).ceil(),
    );
    return (justo: justo, sugerido: justo, teto: null);
  }

  /// A IA [f] ainda faria a proposta dela [p] agora? (A venda "a preço de mercado" confere só o
  /// pedido mínimo, que cobre o nível que ela perde.)
  bool _aindaVale(Proposta p) =>
      valorRecebido(p.de, p.quer) >=
      valorDado(p.de, p.da) * (1 + margemMercado(p.de)) - 1e-6;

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
    if (!_temOferta(f, querPara(p, f))) return RespostaMercado.semRecurso;
    if (!_cabeOferta(f, p.da)) return RespostaMercado.semLugar;
    if (!_temOferta(p.de, p.da, exceto: p)) {
      return RespostaMercado.outroSemRecurso;
    }
    if (!_cabeOferta(p.de, p.quer)) return RespostaMercado.outroSemLugar;
    return RespostaMercado.trocou;
  }

  /// [f] aceita a proposta [id]: as duas partes passam (dinheiro e níveis na hora; aviões voando),
  /// e o preço de mercado anda (`_moverIndice`). [avisar]: a IA que aceita a do jogador vira aviso.
  RespostaMercado aceitarProposta(int id, int f, {bool avisar = true}) {
    final i = _em.propostas.indexWhere((p) => p.id == id);
    if (i < 0) return RespostaMercado.naoExiste;
    final p = _em.propostas[i];
    final r = podeAceitar(p, f);
    if (r == RespostaMercado.outroSemRecurso ||
        r == RespostaMercado.outroSemLugar) {
      _em.propostas.remove(p); // quem prometeu não cumpre mais: sai da mesa
    }
    if (r != RespostaMercado.trocou) return r;
    final quer = querPara(p, f);
    _em.propostas.remove(p);
    _transferir(p.de, f, p.da);
    _transferir(f, p.de, quer);
    _moverIndice(p.da, quer, 1);
    _em.mercadoAte[Partida._chave(p.de, f)] = tempo + _em.p.esperaMercado;
    _em.trocas[p.de]++;
    _em.trocas[f]++;
    _em.fechadas.add(TrocaFechada(p.id, p.de, f, p.da, quer, tempo));
    if (_em.fechadas.length > 20) _em.fechadas.removeAt(0);
    if (p.de == kJogador && avisar) {
      _em.eventosMercado.add(
        EventoMercado(TipoEventoMercado.aceita, tempo, f, p),
      );
    }
    return RespostaMercado.trocou;
  }

  /// A IA que fecharia já a troca em que o jogador dá [da] e recebe [quer] (v0.35.0); nulo = ninguém
  /// agora, e a proposta espera na mesa.
  int? quemFecha(Oferta da, Oferta quer) {
    for (final f in previaProposta(da, quer).aceitam) {
      if (esperaMercado(kJogador, f) == 0) return f;
    }
    return null;
  }

  /// Fecha na hora a proposta que o jogador acabou de pôr na mesa (antes, era esperar a vez da IA).
  /// Devolve com quem.
  int? fecharAgora() {
    final x = _em.propostas.lastWhere((p) => p.de == kJogador);
    final f = quemFecha(x.da, x.quer);
    return f != null &&
            aceitarProposta(x.id, f, avisar: false) == RespostaMercado.trocou
        ? f
        : null;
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
        final i = paisQueGanha(para, e)!;
        _em.niveis[e]![i]++;
        _em.nivelEm[e]![i] = tempo;
      case ItemMercado.avioes:
        _mandarAvioes(de, para, o.qtd);
    }
  }

  /// Aviões da troca voam de verdade, como o reforço: para o país de [para] que mais precisa, saindo
  /// dos 2 países de [de] com mais aviões, no máximo metade de cada (`origensDosAvioes`), nunca de
  /// país com ataque a caminho. Levam a marca da entrega: se o país de destino não é mais de [para]
  /// quando chegam, seguem para outro país dele (`_chegada`).
  void _mandarAvioes(int de, int para, int qtd) {
    final destino = destinoDeReforco(para);
    if (destino == null) return;
    for (final (o, q) in origensDosAvioes(de, qtd)) {
      _decolar(o, destino, q, entrega: para);
    }
  }

  void _tirarDoJogador(Proposta p, TipoEventoMercado motivo) {
    _em.propostas.remove(p);
    _em.eventosMercado.add(EventoMercado(motivo, tempo, kJogador, p));
  }

  /// O relógio da mesa: o preço volta ao normal (meia-vida `meiaVidaIndice`); proposta vencida sai
  /// e mexe meio passo no preço (procura sem vendedor sobe, oferta sem comprador desce); e as de
  /// quem ficou sem território saem (v0.21.2).
  ///
  /// Uma vez por segundo de jogo: a proposta de IA que ela não faria mais sai; as do jogador saem
  /// sozinhas, com aviso, quando o ataque começa e elas dão aviões (v0.26.0), quando o mercado anda
  /// 30% contra ele ou quando o dinheiro reservado vai para a dívida (v0.28.0); e, com menos de
  /// `mesaIA` propostas de IA, uma IA que tenha troca a fazer põe a sua (sem esperar a vez dela).
  void _mercadoAvancar(double dt) {
    final pe = _em.p;
    final volta = math.pow(0.5, dt / pe.meiaVidaIndice).toDouble();
    final base = [pe.baseAviao, pe.baseNivel, pe.baseNivel];
    for (var k = 0; k < 3; k++) {
      _em.indice[k] = base[k] + (_em.indice[k] - base[k]) * volta;
    }
    for (final p in _em.propostas.toList()) {
      if (tempo >= p.expira) {
        _em.propostas.remove(p);
        if (_noMercado(p.de)) _moverIndice(p.da, p.quer, 0.5);
      } else if (!_noMercado(p.de)) {
        _em.propostas.remove(p);
      }
    }
    if ((tempo - dt).floor() != tempo.floor()) {
      _em.propostas.removeWhere((p) => p.de != kJogador && !_aindaVale(p));
      // v0.26.0 (plano §15.5a): o ataque começa, e a sua proposta que dá aviões sai (a publicada
      // já sob ataque fica: você sabia)
      final agora = sobAtaque(kJogador);
      if (agora && !_em.jogadorSobAtaque) {
        for (final p in _em.propostas.toList()) {
          if (p.de == kJogador && p.da.item == ItemMercado.avioes) {
            _tirarDoJogador(p, TipoEventoMercado.retirada);
          }
        }
      }
      _em.jogadorSobAtaque = agora;
      // v0.28.0 (plano §15.5a ii): o mercado andou 30% ou mais contra a sua proposta
      for (final p in _em.propostas.toList()) {
        if (p.de != kJogador || precoNoQuero(p.da.item, p.quer.item) == null) {
          continue;
        }
        final valor = _valorDaTroca(p.da, p.quer);
        final g = ganhoNoMercado(da: p.da, recebe: p.quer);
        if (p.ganho0 - g >= pe.retiradaMercado * valor) {
          _tirarDoJogador(p, TipoEventoMercado.mercadoContra);
        }
      }
      // reserva (plano §15.5b): sem o dinheiro reservado (a dívida tem prioridade), a proposta
      // mais nova que dá dinheiro sai
      for (var f = 0; f < faccoes; f++) {
        while (reservadoDinheiro(f) > 0 &&
            _em.dinheiro[f] + 1e-6 < reservadoDinheiro(f)) {
          final p = _em.propostas.lastWhere(
            (x) => x.de == f && x.da.item == ItemMercado.dinheiro,
          );
          if (f == kJogador) {
            _tirarDoJogador(p, TipoEventoMercado.semDinheiro);
          } else {
            _em.propostas.remove(p);
          }
        }
      }
    }
    if (!iaAtiva ||
        tempo < pe.inicioPropostasIA ||
        _em.propostas.where((p) => p.de != kJogador).length >= pe.mesaIA) {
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

  /// Na jogada, a IA [f] aceita a primeira proposta da mesa que lhe dá lucro pelos valores dela (a
  /// do jogador ou a de outra IA: elas negociam entre si, decisão 2 do dono) e, com menos de
  /// `propostasPorIA` abertas, põe uma: a partir de `inicioPropostasIA`, com certeza se a mesa tem
  /// menos de `mesaIA` propostas de IA, senão às vezes (`chanceProporIA`).
  void _mercadoIA(int f) {
    if (!_noMercado(f)) return;
    for (final p in List.of(_em.propostas)) {
      if (p.de == f) continue;
      if (!iaAceita(f, recebe: p.da, da: querPara(p, f), outro: p.de)) {
        continue;
      }
      if (aceitarProposta(p.id, f) == RespostaMercado.trocou) return;
    }
    if (tempo < _em.p.inicioPropostasIA) return;
    if (_em.propostas.where((p) => p.de == f).length >= _em.p.propostasPorIA) {
      return;
    }
    final daIA = _em.propostas.where((p) => p.de != kJogador).length;
    if (daIA >= _em.p.mesaIA && _rng.nextDouble() >= _em.p.chanceProporIA) {
      return;
    }
    _proporIA(f);
  }

  /// A IA [f] põe na mesa a primeira de [_propostasDaIA] que ela ainda não tem (mesmos itens).
  /// Devolve se pôs.
  bool _proporIA(int f) {
    if (!_noMercado(f)) return false;
    final minhas = _em.propostas.where((p) => p.de == f).toList();
    if (minhas.length >= _em.p.propostasPorIA) return false;
    final abertura = !_em.eventosMercado.any(
      (e) => e.tipo == TipoEventoMercado.nova,
    );
    for (final (da, quer, aMercado) in _propostasDaIA(f)) {
      if (minhas.any((p) => p.da.item == da.item && p.quer.item == quer.item)) {
        continue;
      }
      if (publicarProposta(f, da, quer, aMercado: aMercado) !=
          RespostaMercado.publicada) {
        continue;
      }
      final nova = _em.propostas.last;
      // avisa a proposta que o jogador pode aceitar agora e, uma vez, a abertura do Mercado
      if (abertura || podeAceitar(nova, kJogador) == RespostaMercado.trocou) {
        _em.eventosMercado.add(
          EventoMercado(TipoEventoMercado.nova, tempo, f, nova),
        );
      }
      return true;
    }
    return false;
  }

  /// Alguém (o jogador ou outra IA) pode fechar com [f] a troca em que [f] dá [da] e quer [quer]
  /// (relação, o que dar e lugar), sem olhar o preço: oferta sem comprador vence e baixa o preço.
  /// O jogador conta se pode fazer a aliança (sem guerra): "faça a aliança para pegar" (v0.21.2).
  bool _alguemPode(int f, Oferta da, Oferta quer, bool aMercado) {
    for (var g = 0; g < faccoes; g++) {
      if (g == f || !_noMercado(g)) continue;
      if (!_podeComAlianca(f, g, da.item, quer.item)) continue;
      final q = aMercado
          ? Oferta(
              ItemMercado.dinheiro,
              math.max(
                quer.qtd,
                ((precoNivelPara(g, da.item.evolucao!) ?? 0) *
                            (1 - _em.p.descontoPressa) -
                        1e-9)
                    .ceil(),
              ),
            )
          : quer;
      if (_temOferta(g, q) && _cabeOferta(g, da)) return true;
    }
    return false;
  }

  /// [f] e [g] podem trocar [x] por [y]; com o jogador, basta poder se aliar (não estar em guerra).
  bool _podeComAlianca(int f, int g, ItemMercado x, ItemMercado y) =>
      podeTrocar(f, g, x, y) ||
      (g == kJogador && x != y && relacao(f, g) == Relacao.neutra);

  /// Propostas que a IA [f] faria agora, na ordem de pressa, sem escolher para quem (decisão do
  /// dono, "várias propostas"; plano §15.3), cada uma com lucro pelo valor dela:
  /// - sob ataque, compra aviões pelo meio entre o preço de mercado e o máximo dela;
  /// - com a dívida apertando, vende um nível "a preço de mercado" de quem aceitar;
  /// - segura e com aviões sobrando, vende aviões pelo valor dela × (1 + margem);
  /// - com dinheiro e o nível abaixo de 1 ÷ (1 + margem) do custo, compra um nível pelo preço de
  ///   mercado (o do nível de destino no país dela).
  /// Entram também as que pedem aliança (aviões): só um aliado pode aceitar. Em guerra, nada.
  List<(Oferta, Oferta, bool)> _propostasDaIA(int f) {
    if (!_noMercado(f)) return const [];
    final p = _em.p;
    final m = margemMercado(f);
    final out = <(Oferta, Oferta, bool)>[];

    // a IA dá `da` e quer `quer`: entra se ela tem, cabe e alguém pode fechar
    void se(Oferta da, Oferta quer, {bool aMercado = false}) {
      if (_temOferta(f, da) &&
          _cabeOferta(f, quer) &&
          _alguemPode(f, da, quer, aMercado)) {
        out.add((da, quer, aMercado));
      }
    }

    int dez(double v) => math.max(10, (v / 10).floor() * 10);
    final ameacada = sobAtaque(f);
    final livre = dinheiroParaTroca(f);
    final vaIA = valorAviaoPara(f);
    if (ameacada && livre >= 20) {
      var maxAliado = 0;
      for (var g = 0; g < faccoes; g++) {
        if (g != f &&
            _noMercado(g) &&
            _podeComAlianca(f, g, ItemMercado.dinheiro, ItemMercado.avioes)) {
          maxAliado = math.max(
            maxAliado,
            avioesParaTroca(g) - avioesPrometidos(g),
          );
        }
      }
      final n = dez(
        math.min(
          math.min(p.avioesPorTroca.toDouble(), livre * (1 + m) / vaIA),
          math.max(10, maxAliado).toDouble(),
        ),
      );
      final preco = math.min(
        ((n * precoAviao + n * vaIA / (1 + m)) / 2).round(),
        livre.floor(),
      );
      se(Oferta(ItemMercado.dinheiro, preco), Oferta(ItemMercado.avioes, n));
    }
    final aperto =
        _em.divida[f] != null && _em.dinheiro[f] < _em.divida[f]!.devido;
    // atacada e sem caixa, também vende para se defender (v0.35.0)
    if (aperto || (ameacada && livre < _em.p.caixaBaixo)) {
      for (final item in [ItemMercado.fabrica, ItemMercado.infra]) {
        final um = Oferta(item, 1);
        se(
          um,
          Oferta(
            ItemMercado.dinheiro,
            (valorDado(f, um) * (1 + m) - 1e-6).ceil(),
          ),
          aMercado: true,
        );
      }
    }
    final sobra = avioesParaTroca(f) - avioesPrometidos(f);
    if (!ameacada && sobra >= 20) {
      final n = dez(math.min(sobra, p.avioesPorTroca).toDouble());
      se(
        Oferta(ItemMercado.avioes, n),
        Oferta(ItemMercado.dinheiro, (n * vaIA * (1 + m) - 1e-6).ceil()),
      );
    }
    if (!aperto) {
      for (final item in [ItemMercado.fabrica, ItemMercado.infra]) {
        if (indiceDe(item) * (1 + m) > 1 + 1e-9) continue;
        final preco = precoNivelPara(f, item.evolucao!)?.floor();
        if (preco == null || preco < 1 || livre < preco) continue;
        se(Oferta(ItemMercado.dinheiro, preco), Oferta(item, 1));
      }
    }
    return out;
  }
}
