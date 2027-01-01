part of 'partida.dart';

// Bolsa do modo Economia (v0.34.0; revista na v0.35.0, na v0.37.0, na v0.38.0 e na v0.39.0; plano
// docs/ECONOMIA_PLANO.md §16 a §20; skill `mercado-mundial`). Cada país produz petróleo, alimentos ou
// minérios. O preço sai da oferta do mundo: país produtor atingido ou conquistado produz menos, e o preço
// sobe na hora, enquanto o dos outros recursos cai (o mundo consome menos); quando o povo volta, tudo
// volta. O mercado se antecipa: com os aviões ainda a caminho, o preço já anda. E o uso conta: aviões no ar
// gastam petróleo, evoluções gastam minérios. Os grandes produtores mexem mais no preço. Nada é sorteado:
// toda notícia é um fato da partida. O mundo tem uma quantidade à venda de cada recurso, a mesma para você
// e para os rivais: quem compra faz o preço subir e quem vende faz cair; caro, o mundo procura e acha mais
// (descobertas). Uma IA com pressa encomenda um recurso e paga acima da Bolsa. Mais dois investimentos:
// ações de empresas, que pagam dividendos a cada minuto, e acordos comerciais.

enum Recurso {
  petroleo('Petróleo', 6),
  alimentos('Alimentos', 4),
  minerios('Minérios', 8);

  const Recurso(this.nome, this.base);

  final String nome;

  /// Preço normal de uma unidade, em dinheiro.
  final double base;
}

/// O que cada país produz, inspirado no mundo real. Os da lista dos alimentos são os demais.
const kProduzPetroleo = {
  'SAU', 'IRN', 'RUS', 'RUS_SIB', 'KAZ', 'LBY', 'DZA', 'NGA', 'AGO', 'MEX', //
  'CAN', 'TCD', 'USA_O', 'COL',
};
const kProduzMinerios = {
  'CHN', 'CHN_O', 'AUS_O', 'ZAF', 'COD', 'PER', 'BOL', 'MLI', 'MRT', 'NER', //
  'MNG', 'SWE', 'GRL', 'RUS_ORI', 'BRA_N', 'AFG', 'CAN_N', 'IDN',
};

/// Os 3 grandes de cada recurso (v0.35.0), um em cada canto do mapa: pesam [NumerosBolsa.pesoGrande]
/// vezes mais na oferta do mundo e no armazém do dono.
const kGrandesProdutores = {
  'SAU', 'RUS_SIB', 'USA_O', // petróleo
  'USA', 'BRA', 'IND', // alimentos
  'CHN', 'AUS_O', 'ZAF', // minérios
};

Recurso recursoPorId(String id) => kProduzPetroleo.contains(id)
    ? Recurso.petroleo
    : kProduzMinerios.contains(id)
    ? Recurso.minerios
    : Recurso.alimentos;

/// Empresas com ações na Bolsa (v0.37.0; no lugar dos títulos de potências, que o dono achou pouco
/// realistas). Uma ação é 1% da empresa. O lucro sai de fatos da partida, nunca de sorteio.
enum Empresa {
  petroleira(
    'Petroleira',
    'lucra quando o petróleo fica caro',
    Recurso.petroleo,
  ),
  agricola(
    'Agrícola',
    'lucra quando os alimentos ficam caros',
    Recurso.alimentos,
  ),
  mineradora(
    'Mineradora',
    'lucra quando os minérios ficam caros',
    Recurso.minerios,
  ),
  aviacao('Aviação', 'lucra quando a guerra derruba mais aviões'),
  construtora('Construtora', 'lucra quando os países evoluem mais');

  const Empresa(this.nome, this.porque, [this.recurso]);

  final String nome;

  /// O que mexe no lucro dela, em uma frase.
  final String porque;

  /// O recurso que ela vende (nulo: Aviação e Construtora).
  final Recurso? recurso;
}

/// Números da Bolsa (acertados por simulação, plano §16 a §19).
abstract final class NumerosBolsa {
  /// Unidades por compra ou venda.
  static const lote = 10;

  /// A bolsa cobra 3% na compra e 3% na venda.
  static const taxa = 0.03;

  /// Quantidade à venda no mundo em tempo normal, de cada recurso (v0.38.0, pedido do dono: "eu compro 10
  /// de minérios e já fico com 1/5?"; eram 80). O preço depende só dela: (normal ÷ à venda)^[elasticidade],
  /// entre 0,4 e 3 vezes o de sempre. A guerra num país produtor tira da venda (o preço vai para
  /// (procura ÷ oferta)^[choque]), quem compra tira, quem vende põe: 1% a menos no mundo (um lote) = 6%
  /// mais caro. É isso que não deixa ninguém juntar muito. O mundo repõe metade do que saiu em
  /// [meiaVidaAVenda] s. Comprar e vender em seguida perde sempre as duas taxas, em qualquer quantidade.
  static const aVenda = 1000.0;
  static const elasticidade = 6.0;
  static const choque = 2.5;
  static const meiaVidaAVenda = 90.0;
  static const ultimasAVenda = 10.0;
  static const minimo = 0.4;
  static const maximo = 3.0;

  /// Descobertas (v0.38.0, pedido do dono: "na realidade é descoberto outras coisas e a quantidade aumenta
  /// um pouco"): com o preço normal, o mundo acha uma jazida de cada recurso a cada [segundosDescoberta] s;
  /// caro, procura mais (preço^[pressaDescoberta]). A quantidade normal sobe [altaDescoberta] para sempre, e
  /// outro tanto entra à venda na hora: o preço cai e volta aos poucos. O país vira grande produtor.
  static const segundosDescoberta = 480.0;
  static const pressaDescoberta = 2.0;
  static const altaDescoberta = 0.04;

  /// Quanto um grande produtor pesa a mais que um país do mesmo tipo.
  static const pesoGrande = 3.0;

  /// Conquista vira notícia se mexeu o preço 10% ou mais, e no máximo uma por recurso a cada 25 s.
  static const minNoticia = 0.10;
  static const pausaNoticia = 25.0;

  /// País atingido por aviões inimigos produz 60% por 10 s.
  static const producaoSobFogo = 0.6;
  static const segundosSobFogo = 10.0;

  /// O mercado se antecipa (v0.39.0): aviões inimigos a caminho de um produtor já contam como até [medo] a
  /// menos de produção, na medida da força deles contra a defesa do país. O ataque falhou: o preço volta.
  static const medo = 0.25;

  /// O uso mexe na procura (v0.39.0; antes ela era igual para os três): com mais aviões no ar que o de
  /// sempre, mais petróleo; com mais evoluções, mais minérios. Procura × ritmo^[usoPetroleo].
  static const usoPetroleo = 0.15;
  static const usoMinerios = 0.25;

  /// Unidades por segundo de um país Comum com povo cheio (Potência ×1,5; Remoto ×0,5).
  static const producao = 0.04;

  /// Armazém: tantas unidades de cada recurso, mais tantas por país. O que passa é vendido na hora.
  static const armazem = 40;
  static const armazemPorPais = 10;

  /// Usar: quanto gasta e o que faz. Petróleo e alimentos valem para todos os países, então gastam
  /// outro tanto a cada [paisesPorUso] países (v0.35.0: o dinheiro sobrava no fim da partida). Os
  /// minérios custam, no preço normal, menos do que poupam até na evolução mais barata ($25 por $29):
  /// com 5 unidades, quem usava sempre perdia dinheiro.
  static const gastoPetroleo = 15;
  static const gastoAlimentos = 20;
  static const gastoMinerios = 3;
  static const paisesPorUso = 5;
  static const segundosCombustivel = 45.0;
  static const fatorCombustivel = 1.3;
  static const povoPorUso = 0.25;

  /// Alimentos: povo na hora e renda maior por um minuto. No preço normal, quase empata com vender o
  /// recurso; barato, compensa. (Aumentar a produção de aviões foi testado e saiu: +15% por 45 s
  /// já decidia a partida, uma loja de aviões disfarçada.)
  static const segundosAlimento = 60.0;
  static const rendaAlimento = 0.3;
  static const descontoMinerios = 0.3;

  /// Quando o efeito do petróleo ou dos alimentos acaba, só dá para usar de novo depois disto (v0.35.0:
  /// quem tinha dinheiro sobrando deixava os dois ligados sem parar, e isso decidia a partida).
  static const esperaUso = 90.0;

  /// Encomendas das IAs: pagam 25% acima da Bolsa, por 45 s; no máximo 2 na mesa, e a mesma IA só
  /// faz outra depois de 60 s. A de minérios só com dinheiro para uma evolução grande.
  static const premioEncomenda = 0.25;
  static const prazoEncomenda = 45.0;
  static const esperaEncomenda = 60.0;
  static const maxEncomendas = 2;
  static const caixaParaMinerios = 240.0;

  /// Ações: 1% de uma empresa custa [precoAcao] em tempo normal e paga [dividendo] disso por segundo (6%
  /// por minuto), os dois vezes o lucro dela. Negocia-se de [loteAcoes] em [loteAcoes]%, com a taxa da
  /// Bolsa. Quanto mais a empresa já tem dono, mais cara fica (até 1 + [altaPorDono] vezes), e o dividendo
  /// não acompanha. Lei antimonopólio (v0.38.0): cada país tem no máximo [maximoPorPais]% de cada uma.
  static const precoAcao = 12.0;
  static const dividendo = 0.001;

  /// Os dividendos juntam e caem na conta de todos ao mesmo tempo, a cada tantos segundos (v0.39.0: um fio
  /// por segundo ninguém via). Quem vende antes não perde o que já juntou.
  static const segundosDividendo = 60.0;
  static const loteAcoes = 5;
  static const altaPorDono = 0.6;
  static const maximoPorPais = 25;
  static const minimoLucro = 0.5;
  static const maximoLucro = 2.0;

  /// O preço da ação anda menos que o lucro (lucro^[pesoDoLucro]): quem compra sabe que a guerra passa.
  static const pesoDoLucro = 0.75;

  /// Quanto o ritmo da guerra (aviões derrubados) e das obras (evoluções) pesa no lucro: ritmo^[pesoRitmo].
  static const pesoRitmo = 1.5;

  /// As IAs na Bolsa: compram o que lhes faz falta com o preço até [iaCompraAte] (mais caro, encomendam),
  /// vendem o que sobra de [iaVendeDe] para cima e, com [iaSobra] livres, compram na baixa até [iaBaixa].
  static const iaCompraAte = 1.0;
  static const iaVendeDe = 0.98;
  static const iaBaixa = 0.92;
  static const iaSobra = 130.0;

  /// As IAs e as empresas: cada uma tem no máximo [acoesPorIA]% de uma empresa, compra com
  /// [caixaParaAcoes] sobrando e o preço até [iaAcoesAte] do normal, e vende de [iaAcoesDe] para cima.
  static const acoesPorIA = 10;
  static const caixaParaAcoes = 100.0;
  static const iaAcoesAte = 1.1;
  static const iaAcoesDe = 1.35;

  /// Acordos: 10% da renda do menor dos dois, por segundo; abrir custa 45 s do que ele rende
  /// (v0.35.0: a guerra antes disso é prejuízo); no máximo 2; 60 s para refazer um rompido.
  static const segundosAcordo = 45.0;
  static const parteAcordo = 0.10;
  static const minAcordo = 0.2;
  static const maxAcordo = 2.0;
  static const maxAcordos = 2;
  static const esperaAcordo = 60.0;

  /// Quanto o país de um parceiro parece mais difícil para a IA que escolhe o alvo (`alvoDaIA`), em
  /// aviões: ela evita atacar quem lhe dá lucro.
  static const evitaParceiro = 10.0;

  static int gasto(Recurso r) => switch (r) {
    Recurso.petroleo => gastoPetroleo,
    Recurso.alimentos => gastoAlimentos,
    Recurso.minerios => gastoMinerios,
  };
}

/// Uma IA precisa agora de [qtd] de [recurso] e paga [paga], acima da Bolsa, a quem entregar até
/// [expira]. O dinheiro já saiu da conta dela e volta se ninguém entrega.
class Encomenda {
  const Encomenda(this.de, this.recurso, this.qtd, this.paga, this.expira);

  final int de;
  final Recurso recurso;
  final int qtd;
  final int paga;

  /// `Partida.tempo` em que sai da mesa.
  final double expira;
}

/// Uma compra ([qtd] positiva) ou venda (negativa) na Bolsa, de um recurso ou de ações (em %), para a tela
/// mostrar quem mexeu no preço.
class Negocio {
  Negocio(this.de, this.qtd, this.em, {this.recurso, this.empresa});

  final int de;
  final Recurso? recurso;
  final Empresa? empresa;
  int qtd;
  double em;
}

/// Quanto de uma coisa acontece por segundo, no curto e no longo prazo: a razão entre os dois diz se
/// esquentou ou esfriou. [base] entra nos dois lados: pouca coisa acontecendo não vira alta nem queda.
class Ritmo {
  Ritmo(this.meiaVidaCurta, this.meiaVidaLonga, this.base);

  final double meiaVidaCurta;
  final double meiaVidaLonga;
  final double base;
  double _curto = 0, _longo = 0, _tempo = 0;

  void soma(double v) {
    _curto += v * math.ln2 / meiaVidaCurta;
    _longo += v * math.ln2 / meiaVidaLonga;
  }

  void passa(double dt) {
    _tempo += dt;
    _curto *= math.pow(0.5, dt / meiaVidaCurta);
    _longo *= math.pow(0.5, dt / meiaVidaLonga);
  }

  /// 1 = o ritmo de sempre; 1,3 = 30% acima. A média começa em zero, e a divisão desconta isso.
  double get calor {
    if (_tempo <= 0) return 1;
    double m(double v, double meia) => v / (1 - math.pow(0.5, _tempo / meia));
    return (m(_curto, meiaVidaCurta) + base) /
        (m(_longo, meiaVidaLonga) + base);
  }

  List<double> toJson() => [_curto, _longo, _tempo];

  void carregar(List<dynamic> l) {
    _curto = (l[0] as num).toDouble();
    _longo = (l[1] as num).toDouble();
    _tempo = (l[2] as num).toDouble();
  }
}

enum TipoNoticia {
  /// Acharam uma jazida: há mais no mundo, e o preço caiu.
  descoberta,

  /// Um país produtor caiu: o preço do recurso subiu.
  conquista,

  /// O preço voltou para perto do normal depois de uma alta.
  normalizou,

  /// A procura caiu (ou sobra no mundo): preço bem abaixo do normal.
  sobra,

  /// O seu acordo acabou (`valor`: 0 = guerra, 1 = você atacou, 2 = ela atacou, 3 = ela saiu do jogo).
  acordoRompido,

  /// As suas empresas pagaram (`valor`: quanto caiu na conta).
  dividendos,
}

/// Um fato da partida que mexeu no Mercado.
class Noticia {
  const Noticia(
    this.tipo,
    this.em, {
    this.recurso,
    this.territorio,
    this.faccao,
    this.valor = 0,
  });

  final TipoNoticia tipo;
  final double em;
  final Recurso? recurso;
  final int? territorio;
  final int? faccao;

  /// Variação do preço (0,18 = +18%), o motivo do acordo rompido ou o dinheiro dos dividendos.
  final double valor;
}

enum RespostaBolsa {
  feito,
  semDinheiro,
  armazemCheio,
  semEstoque,
  jaAtivo,
  maximo,
  esgotado,
  antimonopolio,
  emGuerra,
  mesmoRecurso,
  aguarde,
  atacando,
  acabou,
}

/// Estado da Bolsa de uma partida.
class EstadoBolsa {
  EstadoBolsa(int faccoes, int territorios)
    : estoque = [
        for (var f = 0; f < faccoes; f++)
          List.filled(Recurso.values.length, 0.0),
      ],
      combustivelAte = List.filled(faccoes, -1.0),
      alimentoAte = List.filled(faccoes, -1.0),
      desconto = List.filled(faccoes, false),
      atingidoEm = List.filled(territorios, double.negativeInfinity),
      ameaca = List.filled(territorios, 0.0),
      _indiceAntes = List.filled(territorios, 1.0),
      aPagar = List.filled(faccoes, 0.0),
      acoes = [for (final _ in Empresa.values) List.filled(faccoes, 0)],
      esperaAcordo = List.filled(faccoes, 0.0),
      esperaEncomenda = List.filled(faccoes, 0.0);

  /// Unidades de cada recurso, por facção.
  final List<List<double>> estoque;

  /// Até quando (tempo de jogo) os aviões de cada facção saem mais rápidos.
  final List<double> combustivelAte;

  /// Até quando os países de cada facção rendem mais dinheiro (alimentos usados).
  final List<double> alimentoAte;

  /// A próxima evolução de cada facção sai com desconto.
  final List<bool> desconto;

  /// Quando cada território foi atingido por aviões inimigos, a força dos que ainda vêm contra a defesa dele
  /// (de 0 a 1) e o preço antes do ataque.
  final List<double> atingidoEm;
  final List<double> ameaca;
  final List<double> _indiceAntes;

  /// Preço pela oferta dos produtores (1 = normal), por recurso.
  final List<double> oferta = List.filled(Recurso.values.length, 1.0);

  /// Quanto há à venda no mundo em tempo normal, por recurso: cresce com as descobertas.
  final List<double> mundoNormal = List.filled(
    Recurso.values.length,
    NumerosBolsa.aVenda,
  );

  /// Quanto falta da busca por uma jazida nova (1 = achou), e os países onde já se achou uma.
  final List<double> busca = List.filled(Recurso.values.length, 0.0);
  final Set<int> jazidas = {};

  /// Quanto há à venda contra o que haveria sem ninguém comprar nem vender (1 = igual), por recurso.
  final List<double> folga = List.filled(Recurso.values.length, 1.0);

  /// As últimas compras e vendas de recursos e de ações, de todos (não vão para o jogo salvo).
  final List<Negocio> negocios = [];
  static const maxNegocios = 80;

  /// Amostras do preço (índice) a cada [intervalo] s, para o gráfico (as últimas [amostras]).
  final List<List<double>> historico = [for (final _ in Recurso.values) []];
  static const intervalo = 3.0;
  static const amostras = 60;
  double _proxima = 0;

  /// Quando (tempo de jogo) saiu a última amostra.
  double get ultimaAmostra => _proxima - intervalo;

  /// Quanto um preço andou no último minuto (0,04 = subiu 4%), como a variação de uma bolsa de verdade;
  /// [curva] são as amostras dele, e [agora] o índice deste instante.
  static double variacao(List<double> curva, double agora) {
    if (curva.isEmpty) return 0;
    const minuto = 60 ~/ intervalo;
    return agora / curva[math.max(0, curva.length - minuto)] - 1;
  }

  double variacaoDe(Recurso r) => variacao(historico[r.index], indice(r));

  /// Quantos % de cada empresa cada facção tem, quanto o jogador pagou pelos dele e as amostras do preço
  /// (índice) para o gráfico.
  final List<List<int>> acoes;
  final List<double> custoAcoes = List.filled(Empresa.values.length, 0.0);
  final List<List<double>> historicoAcoes = [
    for (final _ in Empresa.values) [],
  ];

  /// Dividendos já juntados por cada facção, e quando caem na conta (negativo: ainda não se marcou).
  final List<double> aPagar;
  double proximoDividendo = -1;

  /// Aviões derrubados e evoluções feitas no mundo inteiro: o lucro da Aviação e da Construtora. Aviões no
  /// ar e evoluções também mexem na procura por petróleo e minérios ([RegrasBolsa.usoDe]).
  final Ritmo guerra = Ritmo(30, 180, 3),
      obras = Ritmo(60, 240, 0.2),
      voos = Ritmo(20, 180, 60);

  /// Potências com acordo comercial com o jogador, e até quando esperar para refazer um rompido.
  final Set<int> acordos = {};
  final List<double> esperaAcordo;

  /// Encomendas na mesa, e quando cada IA pode fazer outra.
  final List<Encomenda> encomendas = [];
  final List<double> esperaEncomenda;

  /// O que o jogador comprou e ainda tem de cada recurso (o resto do estoque é produção dele) e
  /// quanto pagou, em média. O lucro é só do que comprou, mais a renda de ações e acordos: a
  /// produção própria vendida é renda, não ganho no Mercado.
  final List<double> comprado = List.filled(Recurso.values.length, 0.0);
  final List<double> custoMedio = [for (final r in Recurso.values) r.base];
  double lucro = 0;

  /// Compras e vendas do jogador e das IAs (medição e primeira compra guiada).
  int comprasDoJogador = 0;
  int vendasDoJogador = 0;
  int negociosDasIAs = 0;
  int encomendasFeitas = 0;

  final List<Noticia> noticias = [];
  final List<bool> _emAlta = List.filled(Recurso.values.length, false);
  final List<bool> _emBaixa = List.filled(Recurso.values.length, false);

  /// Quanto haveria à venda sem ninguém comprar nem vender: menos na falta, mais na sobra.
  double normalAVenda(Recurso r) =>
      mundoNormal[r.index] *
      math.pow(oferta[r.index], -1 / NumerosBolsa.elasticidade);

  /// Unidades à venda no mundo agora.
  double aVenda(Recurso r) => folga[r.index] * normalAVenda(r);

  double indice(Recurso r) => _indiceCom(r, folga[r.index]);

  double _indiceCom(Recurso r, double folga) =>
      (oferta[r.index] *
              math.pow(math.max(folga, 0.05), -NumerosBolsa.elasticidade))
          .clamp(NumerosBolsa.minimo, NumerosBolsa.maximo);

  double preco(Recurso r) => r.base * indice(r);

  /// Uma compra ou venda de [qtd]; a mesma repetida em seguida conta como uma só.
  void _negocio(
    int de,
    int qtd,
    double em, {
    Recurso? recurso,
    Empresa? empresa,
  }) {
    final u = negocios.lastOrNull;
    if (u != null &&
        u.de == de &&
        u.recurso == recurso &&
        u.empresa == empresa &&
        u.qtd.sign == qtd.sign &&
        em - u.em < 3) {
      u
        ..qtd += qtd
        ..em = em;
      return;
    }
    negocios.add(Negocio(de, qtd, em, recurso: recurso, empresa: empresa));
    if (negocios.length > maxNegocios) negocios.removeAt(0);
  }

  /// % da empresa que tem dono, e quantos ainda há à venda.
  int comDono(Empresa e) => acoes[e.index].fold(0, (a, b) => a + b);
  int acoesAVenda(Empresa e) => 100 - comDono(e);

  void _noticia(Noticia n) {
    noticias.add(n);
    if (noticias.length > 30) noticias.removeAt(0);
  }

  Map<String, dynamic> toJson() => {
    'est': estoque,
    'comb': combustivelAte,
    'desc': desconto,
    'of': oferta,
    'fol': folga,
    'mun': mundoNormal,
    'bus': busca,
    'jaz': jazidas.toList(),
    'hist': historico,
    'prox': _proxima,
    'ac': acoes,
    'cac': custoAcoes,
    'hac': historicoAcoes,
    'rit': [guerra.toJson(), obras.toJson(), voos.toJson()],
    'apg': aPagar,
    'pdv': proximoDividendo,
    'aco': acordos.toList(),
    'espA': esperaAcordo,
    'cm': custoMedio,
    'cp': comprado,
    'ali': alimentoAte,
    'enc': [
      for (final x in encomendas)
        [x.de, x.recurso.index, x.qtd, x.paga, x.expira],
    ],
    'espE': esperaEncomenda,
    'lucro': lucro,
    'n': [comprasDoJogador, vendasDoJogador],
  };

  /// Devolve o dinheiro a pôr na conta do jogador: até a v0.36.0 havia títulos de potências, e um jogo
  /// salvo com eles abre com o que foi pago de volta na conta.
  double carregar(Map<String, dynamic> j) {
    void nums(String k, List<double> para) {
      final l = j[k] as List;
      if (l.length != para.length) throw const FormatException('tamanho');
      para.setAll(0, [for (final v in l) (v as num).toDouble()]);
    }

    final est = j['est'] as List;
    for (var f = 0; f < estoque.length; f++) {
      estoque[f].setAll(0, [
        for (final v in est[f] as List) (v as num).toDouble(),
      ]);
    }
    nums('comb', combustivelAte);
    desconto.setAll(0, [for (final v in j['desc'] as List) v as bool]);
    nums('of', oferta);
    if (j['fol'] != null) nums('fol', folga);
    if (j['mun'] != null) {
      nums('mun', mundoNormal);
      nums('bus', busca);
      jazidas.addAll([for (final v in j['jaz'] as List) v as int]);
    } else {
      // até a v0.37.0 a folga mexia menos no preço: fica o mesmo preço
      for (var k = 0; k < folga.length; k++) {
        folga[k] = math
            .pow(math.max(folga[k], 0.05), 0.5 / NumerosBolsa.elasticidade)
            .toDouble();
      }
    }
    void curvas(String k, List<List<double>> para) {
      final h = j[k] as List;
      for (var r = 0; r < para.length; r++) {
        para[r]
          ..clear()
          ..addAll([for (final v in h[r] as List) (v as num).toDouble()]);
      }
    }

    curvas('hist', historico);
    _proxima = (j['prox'] as num).toDouble();
    // ações (v0.37.0)
    if (j['ac'] != null) {
      final ac = j['ac'] as List;
      for (final e in Empresa.values) {
        acoes[e.index].setAll(0, [
          for (final v in ac[e.index] as List) v as int,
        ]);
      }
      nums('cac', custoAcoes);
      curvas('hac', historicoAcoes);
      final rit = j['rit'] as List;
      guerra.carregar(rit[0] as List);
      obras.carregar(rit[1] as List);
      if (rit.length > 2) voos.carregar(rit[2] as List);
    }
    // até a v0.38.2 os dividendos caíam a cada segundo: começa a juntar agora
    if (j['apg'] != null) {
      nums('apg', aPagar);
      proximoDividendo = (j['pdv'] as num).toDouble();
    }
    acordos
      ..clear()
      ..addAll([for (final v in j['aco'] as List) v as int]);
    nums('espA', esperaAcordo);
    nums('cm', custoMedio);
    // v0.34.0 não separava o comprado do produzido nem guardava os alimentos usados
    if (j['cp'] != null) nums('cp', comprado);
    if (j['ali'] != null) nums('ali', alimentoAte);
    // encomendas (v0.35.0)
    encomendas.clear();
    for (final l in (j['enc'] as List?) ?? const []) {
      final v = l as List;
      encomendas.add(
        Encomenda(
          v[0] as int,
          Recurso.values[v[1] as int],
          v[2] as int,
          v[3] as int,
          (v[4] as num).toDouble(),
        ),
      );
    }
    if (j['espE'] != null) nums('espE', esperaEncomenda);
    lucro = (j['lucro'] as num).toDouble();
    comprasDoJogador = (j['n'] as List)[0] as int;
    vendasDoJogador = (j['n'] as List)[1] as int;
    return ((j['ctit'] as List?) ?? const []).fold<double>(
      0,
      (a, v) => a + (v as num),
    );
  }
}

/// Regras da Bolsa dentro da `Partida`.
extension RegrasBolsa on Partida {
  EstadoBolsa get bolsa => eco!.bolsa;

  Recurso recursoDe(int i) => _recursos[i];

  /// [i] é um dos que mais mexem no preço: os nove de sempre ([kGrandesProdutores]) e os países onde se
  /// achou uma jazida.
  bool grandeProdutor(int i) => _grandes[i] || bolsa.jazidas.contains(i);

  double _pesoDe(int i) =>
      eco!.p.rendaDoTipo(tipo(i)) *
      (grandeProdutor(i) ? NumerosBolsa.pesoGrande : 1);

  /// Parte da produção normal do país [i] agora: povo, evoluções e ataque.
  double _producaoRelativa(int i) {
    final e = eco!;
    return e.povo[i] *
        (1 +
            0.10 * e.nivel(Evolucao.fabrica, i) +
            0.05 * e.educacaoEfetiva[i]) *
        (_sobFogo(i) ? NumerosBolsa.producaoSobFogo : 1);
  }

  bool _sobFogo(int i) =>
      tempo - bolsa.atingidoEm[i] < NumerosBolsa.segundosSobFogo;

  /// Quanto o uso mexe na procura por [r] (1 = o de sempre): os aviões no ar gastam petróleo, e as
  /// evoluções, minérios.
  double usoDe(Recurso r) => switch (r) {
    Recurso.petroleo =>
      math.pow(bolsa.voos.calor, NumerosBolsa.usoPetroleo).toDouble(),
    Recurso.minerios =>
      math.pow(bolsa.obras.calor, NumerosBolsa.usoMinerios).toDouble(),
    Recurso.alimentos => 1,
  };

  /// Para onde vai o preço de cada recurso: (procura ÷ oferta)^[NumerosBolsa.choque]. A oferta é a dos
  /// produtores dele, já com o [NumerosBolsa.medo] do ataque que vem; a procura, a força do mundo inteiro
  /// (quem perde o povo também consome menos) e o uso ([usoDe]). Por isso a guerra num produtor sobe o
  /// recurso dele e derruba os outros: comprar é aposta, para os dois lados.
  List<double> _alvos() {
    final n = Recurso.values.length, b = bolsa;
    final s = List.filled(n, 0.0), cheio = List.filled(n, 0.0);
    for (final i in mundo.jogaveis) {
      final p = _pesoDe(i), k = _recursos[i].index;
      // debaixo de fogo, a produção já caiu mais do que o medo
      final medo = _sobFogo(i) ? 0.0 : NumerosBolsa.medo * b.ameaca[i];
      cheio[k] += p;
      s[k] += p * _producaoRelativa(i) * (1 - medo);
    }
    double soma(List<double> l) => l.fold(0, (a, b) => a + b);
    final procura = math.max(soma(s) / soma(cheio), 0.01);
    return [
      for (final r in Recurso.values)
        math
            .pow(
              procura * usoDe(r) / math.max(s[r.index] / cheio[r.index], 0.01),
              NumerosBolsa.choque,
            )
            .toDouble()
            .clamp(NumerosBolsa.minimo, NumerosBolsa.maximo),
    ];
  }

  /// O que mexe no preço de [r] agora, cada parte em relação ao normal (0,18 = +18%): a falta (ou a sobra)
  /// na produção, o uso, e o que todos compraram e venderam.
  ({double producao, double uso, double negocios}) porQueDoPreco(Recurso r) {
    final uso = math.pow(usoDe(r), NumerosBolsa.choque).toDouble();
    return (
      producao: bolsa.oferta[r.index] / uso - 1,
      uso: uso - 1,
      negocios:
          math
              .pow(
                math.max(bolsa.folga[r.index], 0.05),
                -NumerosBolsa.elasticidade,
              )
              .toDouble() -
          1,
    );
  }

  /// Quem está sendo atacado neste instante: o preço anda com os aviões ainda no ar.
  void _ameacas() {
    final b = bolsa, vem = List.filled(estado.length, 0);
    for (final s in esquadroes) {
      if (!aliados(s.dono, estado[s.destino].dono)) {
        vem[s.destino] += s.quantidade;
      }
    }
    for (final i in mundo.jogaveis) {
      if (vem[i] > 0 && b.ameaca[i] == 0 && !_sobFogo(i)) {
        b._indiceAntes[i] = b.oferta[_recursos[i].index];
      }
      b.ameaca[i] = vem[i] == 0
          ? 0
          : math.min(1, vem[i] / math.max(1, forcaDefesa(i)));
    }
  }

  /// Aviões inimigos tocaram [i]: o país produz menos por uns segundos.
  void _atingido(int i) {
    final b = bolsa;
    if (b.ameaca[i] == 0 && !_sobFogo(i)) {
      b._indiceAntes[i] = b.oferta[_recursos[i].index];
    }
    b.atingidoEm[i] = tempo;
  }

  /// O país [i] mudou de dono (a revolta já derrubou o povo): o preço reage na hora e sai a notícia.
  void _noticiaDeConquista(int i) {
    final b = bolsa, r = _recursos[i];
    b.ameaca[i] = 0;
    b.oferta.setAll(0, _alvos());
    final novo = b.oferta[r.index];
    final v = novo / b._indiceAntes[i] - 1;
    if (v < NumerosBolsa.minNoticia || _noticiaRecente(r)) return;
    b._noticia(
      Noticia(
        TipoNoticia.conquista,
        tempo,
        recurso: r,
        territorio: i,
        faccao: estado[i].dono,
        valor: v,
      ),
    );
  }

  /// Onde o mundo acha a próxima jazida de [r]: quem não tem é quem procura. Entre os países produtores
  /// que ainda não são grandes, um neutro ou de quem menos produz [r] (assim ninguém concentra), e dos
  /// iguais o mais longe da guerra (dos ataques dos últimos 2 minutos). Nada é sorteado.
  int? _ondeDescobrir(Recurso r) {
    final guerra = <Offset>[], produz = List.filled(faccoes, 0.0);
    for (final j in mundo.jogaveis) {
      if (tempo - bolsa.atingidoEm[j] < 120) {
        guerra.add(mundo.territorios[j].ancora);
      }
      final d = estado[j].dono;
      if (d != kNeutro && _recursos[j] == r) produz[d] += _pesoDe(j);
    }
    int? melhor;
    var menos = double.infinity, longe = -1.0;
    for (final i in mundo.jogaveis) {
      if (_recursos[i] != r || grandeProdutor(i)) continue;
      final d = estado[i].dono, tem = d == kNeutro ? 0.0 : produz[d];
      final a = mundo.territorios[i].ancora;
      final km = guerra.fold<double>(
        9999,
        (m, g) => math.min(m, (g - a).distance),
      );
      if (tem < menos || tem == menos && km > longe) {
        menos = tem;
        longe = km;
        melhor = i;
      }
    }
    return melhor;
  }

  /// Acharam uma jazida de [r] em [i]: o mundo passa a ter mais, e o preço cai na hora.
  void _descobrir(Recurso r, int i) {
    final b = bolsa, k = r.index, antes = b.indice(r);
    b.jazidas.add(i);
    b.mundoNormal[k] *= 1 + NumerosBolsa.altaDescoberta;
    b.folga[k] *= 1 + NumerosBolsa.altaDescoberta;
    b._noticia(
      Noticia(
        TipoNoticia.descoberta,
        tempo,
        recurso: r,
        territorio: i,
        faccao: estado[i].dono,
        valor: b.indice(r) / antes - 1,
      ),
    );
  }

  @visibleForTesting
  void descobrirParaTeste(Recurso r) => _descobrir(r, _ondeDescobrir(r)!);

  bool _noticiaRecente(Recurso r) => bolsa.noticias.any(
    (n) => n.recurso == r && tempo - n.em < NumerosBolsa.pausaNoticia,
  );

  int armazemDe(int f) =>
      NumerosBolsa.armazem + NumerosBolsa.armazemPorPais * contagem[f];

  int estoqueDe(int f, Recurso r) => (bolsa.estoque[f][r.index] + 1e-9).floor();

  /// Quem mais guarda [r] e que parte é do que há no mundo (o dos armazéns mais o que está à venda).
  (int, double) maiorDono(Recurso r) {
    var dono = 0, total = bolsa.aVenda(r);
    for (var f = 0; f < faccoes; f++) {
      final q = bolsa.estoque[f][r.index];
      total += q;
      if (q > bolsa.estoque[dono][r.index]) dono = f;
    }
    return (dono, bolsa.estoque[dono][r.index] / total);
  }

  /// Quanto [f] receberia vendendo agora tudo o que tem no armazém. No botão do Mercado, é o dinheiro
  /// parado que chama para ele (v0.35.0).
  double valorDoArmazem(int f) => Recurso.values.fold(
    0,
    (s, r) => s + valorVendendo(r, estoqueDe(f, r).toDouble()),
  );

  /// Preço de um lote de [r] com [folga] à venda, sem a taxa.
  double _loteCom(Recurso r, double folga) =>
      r.base * NumerosBolsa.lote * bolsa._indiceCom(r, folga);

  /// Quanto um lote de [r] muda a folga.
  double _passoDe(Recurso r) => NumerosBolsa.lote / bolsa.normalAVenda(r);

  /// Quanto rende vender agora [q] unidades de [r], lote a lote: cada um já derruba o preço do seguinte.
  double valorVendendo(Recurso r, double q) {
    final passo = _passoDe(r);
    var folga = bolsa.folga[r.index], soma = 0.0;
    for (var falta = q; falta > 1e-9; falta -= NumerosBolsa.lote) {
      final parte = math.min(1.0, falta / NumerosBolsa.lote);
      folga += passo * parte;
      soma += _loteCom(r, folga) * parte;
    }
    return soma * (1 - NumerosBolsa.taxa);
  }

  /// Quanto se paga por um lote de [r] agora, e quanto se recebe por ele.
  double custoDoLote(Recurso r) =>
      _loteCom(r, bolsa.folga[r.index]) * (1 + NumerosBolsa.taxa);
  double valorDoLote(Recurso r) =>
      valorVendendo(r, NumerosBolsa.lote.toDouble());

  /// Quantos lotes de [r] ainda dá para comprar no mundo.
  int lotesAVenda(Recurso r) =>
      ((bolsa.aVenda(r) - NumerosBolsa.ultimasAVenda) / NumerosBolsa.lote +
              1e-9)
          .floor()
          .clamp(0, 99);

  /// Quantos lotes seguidos, até [n], [f] compra (ou vende) agora, e o dinheiro que passa: cada lote já
  /// sente o que o anterior fez com o preço.
  ({int lotes, double valor}) contaDaCompra(int f, Recurso r, int n) {
    final cabe = armazemDe(f) - bolsa.estoque[f][r.index], passo = _passoDe(r);
    final ha = math.min(n, lotesAVenda(r));
    var livre = dinheiroLivre(f), folga = bolsa.folga[r.index];
    var k = 0, soma = 0.0;
    while (k < ha && (k + 1) * NumerosBolsa.lote <= cabe) {
      final c = _loteCom(r, folga) * (1 + NumerosBolsa.taxa);
      if (livre < c) break;
      livre -= c;
      soma += c;
      folga -= passo;
      k++;
    }
    return (lotes: k, valor: soma);
  }

  ({int lotes, double valor}) contaDaVenda(int f, Recurso r, int n) {
    final k = math.min(n, estoqueDe(f, r) ~/ NumerosBolsa.lote);
    return (
      lotes: k,
      valor: valorVendendo(r, (k * NumerosBolsa.lote).toDouble()),
    );
  }

  RespostaBolsa podeComprar(int f, Recurso r) {
    if (acabou || !iniciada) return RespostaBolsa.acabou;
    if (bolsa.estoque[f][r.index] + NumerosBolsa.lote > armazemDe(f)) {
      return RespostaBolsa.armazemCheio;
    }
    if (lotesAVenda(r) < 1) return RespostaBolsa.esgotado;
    return dinheiroLivre(f) < custoDoLote(r)
        ? RespostaBolsa.semDinheiro
        : RespostaBolsa.feito;
  }

  RespostaBolsa comprarRecurso(int f, Recurso r) {
    final pode = podeComprar(f, r);
    if (pode != RespostaBolsa.feito) return pode;
    final b = bolsa, c = custoDoLote(r);
    eco!.dinheiro[f] -= c;
    final k = r.index, tinha = b.comprado[k];
    const q = NumerosBolsa.lote;
    b.estoque[f][k] += q;
    if (f == kJogador) {
      b.custoMedio[k] = (b.custoMedio[k] * tinha + c) / (tinha + q);
      b.comprado[k] = tinha + q;
    }
    b.folga[k] -= _passoDe(r);
    b._negocio(f, q, tempo, recurso: r);
    f == kJogador ? b.comprasDoJogador++ : b.negociosDasIAs++;
    return RespostaBolsa.feito;
  }

  RespostaBolsa venderRecurso(int f, Recurso r) {
    if (acabou || !iniciada) return RespostaBolsa.acabou;
    if (estoqueDe(f, r) < NumerosBolsa.lote) return RespostaBolsa.semEstoque;
    final b = bolsa, k = r.index, v = valorDoLote(r);
    b.folga[k] += _passoDe(r);
    b._negocio(f, -NumerosBolsa.lote, tempo, recurso: r);
    eco!.dinheiro[f] += v;
    b.estoque[f][k] = math.max(0, b.estoque[f][k] - NumerosBolsa.lote);
    if (f == kJogador) {
      // sai primeiro o que comprou
      final q = math.min(b.comprado[k], NumerosBolsa.lote.toDouble());
      b.lucro += (v / NumerosBolsa.lote - b.custoMedio[k]) * q;
      b.comprado[k] -= q;
      b.vendasDoJogador++;
    } else {
      b.negociosDasIAs++;
    }
    return RespostaBolsa.feito;
  }

  /// Quanto [f] gasta para usar [r]: petróleo e alimentos, outro tanto a cada 5 países.
  int gastoDe(int f, Recurso r) => r == Recurso.minerios
      ? NumerosBolsa.gastoMinerios
      : NumerosBolsa.gasto(r) *
            math.max(1, (contagem[f] / NumerosBolsa.paisesPorUso).ceil());

  /// Até quando vale o que [f] usou de [r] (negativo: nunca usou).
  double _valeAte(int f, Recurso r) => switch (r) {
    Recurso.petroleo => bolsa.combustivelAte[f],
    Recurso.alimentos => bolsa.alimentoAte[f],
    Recurso.minerios => -1,
  };

  /// Segundos que faltam para o efeito de [r] acabar e, depois, para [f] poder usar de novo.
  double restaDoUso(int f, Recurso r) => math.max(0, _valeAte(f, r) - tempo);
  double esperaDoUso(int f, Recurso r) {
    final ate = _valeAte(f, r);
    return ate < 0 ? 0 : math.max(0, ate + NumerosBolsa.esperaUso - tempo);
  }

  RespostaBolsa podeUsar(int f, Recurso r) {
    if (acabou || !iniciada) return RespostaBolsa.acabou;
    if (r == Recurso.minerios ? bolsa.desconto[f] : restaDoUso(f, r) > 0) {
      return RespostaBolsa.jaAtivo;
    }
    if (esperaDoUso(f, r) > 0) return RespostaBolsa.aguarde;
    return estoqueDe(f, r) < gastoDe(f, r)
        ? RespostaBolsa.semEstoque
        : RespostaBolsa.feito;
  }

  /// Gasta o recurso: petróleo acelera os aviões que saírem, alimentos trazem o povo de volta e
  /// aumentam a renda de todos os países, minérios barateiam a próxima evolução.
  RespostaBolsa usarRecurso(int f, Recurso r) {
    final pode = podeUsar(f, r);
    if (pode != RespostaBolsa.feito) return pode;
    final b = bolsa;
    b.estoque[f][r.index] = math.max(0, b.estoque[f][r.index] - gastoDe(f, r));
    // gasta primeiro a produção própria
    if (f == kJogador) {
      b.comprado[r.index] = math.min(
        b.comprado[r.index],
        b.estoque[f][r.index],
      );
    }
    switch (r) {
      case Recurso.petroleo:
        b.combustivelAte[f] = tempo + NumerosBolsa.segundosCombustivel;
      case Recurso.alimentos:
        b.alimentoAte[f] = tempo + NumerosBolsa.segundosAlimento;
        for (final i in mundo.jogaveis) {
          if (estado[i].dono != f) continue;
          eco!.povo[i] = math.min(1, eco!.povo[i] + NumerosBolsa.povoPorUso);
        }
      case Recurso.minerios:
        b.desconto[f] = true;
    }
    return RespostaBolsa.feito;
  }

  double povoMedio(int f) {
    var s = 0.0, n = 0;
    for (final i in mundo.jogaveis) {
      if (estado[i].dono != f) continue;
      s += eco!.povo[i];
      n++;
    }
    return n == 0 ? 1 : s / n;
  }

  /// Custo do próximo nível de [e] em [i] para [f], já com o desconto dos minérios.
  int? custoPara(int f, Evolucao e, int i) {
    final c = eco!.custo(e, i);
    if (c == null || !bolsa.desconto[f]) return c;
    return (c * (1 - NumerosBolsa.descontoMinerios)).round();
  }

  // ---- encomendas (v0.35.0) ----

  /// O que a IA [f] usaria agora e não tem: alimentos com o povo baixo, petróleo sob ataque, minérios com
  /// dinheiro para uma evolução grande.
  List<Recurso> _faltaPara(int f, double livre) => [
    if (povoMedio(f) < 0.7) Recurso.alimentos,
    if (sobAtaque(f)) Recurso.petroleo,
    if (livre >= NumerosBolsa.caixaParaMinerios) Recurso.minerios,
  ].where((r) => podeUsar(f, r) == RespostaBolsa.semEstoque).toList();

  /// O que falta e a Bolsa não dá barato, a IA [f] encomenda. Paga pela pressa, como já faz com os aviões
  /// (`urgenciaAviao`). Em guerra com o jogador, não.
  void _encomendar(int f) {
    final b = bolsa;
    if (tempo < eco!.p.inicioPropostasIA ||
        tempo < b.esperaEncomenda[f] ||
        b.encomendas.length >= NumerosBolsa.maxEncomendas ||
        b.encomendas.any((x) => x.de == f) ||
        emGuerra(kJogador, f)) {
      return;
    }
    final livre = dinheiroLivre(f) - _reservaDivida(f);
    for (final r in _faltaPara(f, livre)) {
      if (b.encomendas.any((x) => x.recurso == r)) continue;
      final q = math.max(NumerosBolsa.lote, gastoDe(f, r));
      // o preço da falta no mundo, e não o que alguém acabou de encarecer comprando
      final preco = math.min(b.preco(r), r.base * b.oferta[r.index] * 1.1);
      final paga = (preco * q * (1 + NumerosBolsa.premioEncomenda)).ceil();
      if (livre < paga) continue;
      eco!.dinheiro[f] -= paga;
      b.encomendas.add(
        Encomenda(f, r, q, paga, tempo + NumerosBolsa.prazoEncomenda),
      );
      b.esperaEncomenda[f] = tempo + NumerosBolsa.esperaEncomenda;
      b.encomendasFeitas++;
      return;
    }
  }

  RespostaBolsa podeEntregar(Encomenda x) {
    if (acabou || !iniciada || !bolsa.encomendas.contains(x)) {
      return RespostaBolsa.acabou;
    }
    return estoqueDe(kJogador, x.recurso) < x.qtd
        ? RespostaBolsa.semEstoque
        : RespostaBolsa.feito;
  }

  /// O que a encomenda paga a mais do que vender o mesmo na Bolsa agora.
  double ganhoDaEncomenda(Encomenda x) =>
      x.paga - valorVendendo(x.recurso, x.qtd.toDouble());

  /// O jogador entrega: recebe o dinheiro, e a IA usa o recurso na hora. O lucro conta o que ele
  /// comprou pelo que custou, e a produção dele só pelo que pagaram a mais que a Bolsa.
  RespostaBolsa entregar(Encomenda x) {
    final pode = podeEntregar(x);
    if (pode != RespostaBolsa.feito) return pode;
    final b = bolsa, k = x.recurso.index, un = x.paga / x.qtd;
    final q = math.min(b.comprado[k], x.qtd.toDouble());
    b.lucro +=
        (un - b.custoMedio[k]) * q + ganhoDaEncomenda(x) * (x.qtd - q) / x.qtd;
    b.encomendas.remove(x);
    eco!.dinheiro[kJogador] += x.paga;
    b.comprado[k] -= q;
    b.estoque[kJogador][k] = math.max(0, b.estoque[kJogador][k] - x.qtd);
    b.estoque[x.de][k] += x.qtd;
    usarRecurso(x.de, x.recurso);
    return RespostaBolsa.feito;
  }

  void _encomendasAvancar() {
    for (final x in bolsa.encomendas.toList()) {
      if (tempo < x.expira && contagem[x.de] > 0 && !emGuerra(kJogador, x.de)) {
        continue;
      }
      bolsa.encomendas.remove(x);
      eco!.dinheiro[x.de] += x.paga;
    }
  }

  // ---- ações de empresas (v0.37.0) ----

  /// Uma evolução de [custo]: conta em segundos da renda do mundo inteiro. Em dinheiro, a conta subiria a
  /// partida toda só porque as potências ficam mais ricas.
  void _obra(int custo) {
    var renda = 0.0;
    for (var f = 0; f < faccoes; f++) {
      renda += rendaDe(f);
    }
    bolsa.obras.soma(custo / math.max(1, renda));
  }

  /// O lucro da empresa contra o normal (1): com o recurso caro ela vende menos, mas ganha mais; a Aviação
  /// repõe os aviões que a guerra derruba, e a Construtora vive das evoluções.
  double lucroDa(Empresa e) {
    final b = bolsa, r = e.recurso;
    final v = r != null
        ? math.pow(b.oferta[r.index], 2 / 3).toDouble()
        : e == Empresa.aviacao
        ? math.pow(b.guerra.calor, NumerosBolsa.pesoRitmo).toDouble()
        : math.pow(b.obras.calor, NumerosBolsa.pesoRitmo).toDouble();
    return v.clamp(NumerosBolsa.minimoLucro, NumerosBolsa.maximoLucro);
  }

  /// Preço de 1% da empresa contra o de sempre (1), com [dono]% já com dono.
  double _indiceDaAcao(Empresa e, int dono) =>
      math.pow(lucroDa(e), NumerosBolsa.pesoDoLucro) *
      (1 + NumerosBolsa.altaPorDono * dono / 100);
  double indiceDaAcao(Empresa e) => _indiceDaAcao(e, bolsa.comDono(e));

  double precoDaAcao(Empresa e) => NumerosBolsa.precoAcao * indiceDaAcao(e);

  /// Quanto a ação andou no último minuto.
  double variacaoDaAcao(Empresa e) =>
      EstadoBolsa.variacao(bolsa.historicoAcoes[e.index], indiceDaAcao(e));

  /// O que 1% da empresa paga por segundo.
  double dividendoDa(Empresa e) =>
      NumerosBolsa.precoAcao * NumerosBolsa.dividendo * lucroDa(e);

  /// Quantos lotes de ações [f] compra (ou vende) agora, até [n], e o dinheiro que passa. Cada lote deixa
  /// o seguinte mais caro (ou mais barato).
  ({int lotes, double valor}) contaDasAcoes(int f, Empresa e, int n) {
    const lote = NumerosBolsa.loteAcoes;
    final ha = math.min(
      n,
      math.min(
            bolsa.acoesAVenda(e),
            NumerosBolsa.maximoPorPais - bolsa.acoes[e.index][f],
          ) ~/
          lote,
    );
    var livre = dinheiroLivre(f), dono = bolsa.comDono(e), k = 0, soma = 0.0;
    while (k < ha) {
      final c = _loteDeAcoes(e, dono) * (1 + NumerosBolsa.taxa);
      if (livre < c) break;
      livre -= c;
      soma += c;
      dono += lote;
      k++;
    }
    return (lotes: k, valor: soma);
  }

  ({int lotes, double valor}) contaVendendoAcoes(int f, Empresa e, int n) {
    const lote = NumerosBolsa.loteAcoes;
    final k = math.min(n, bolsa.acoes[e.index][f] ~/ lote);
    var dono = bolsa.comDono(e), soma = 0.0;
    for (var i = 0; i < k; i++) {
      dono -= lote;
      soma += _loteDeAcoes(e, dono) * (1 - NumerosBolsa.taxa);
    }
    return (lotes: k, valor: soma);
  }

  double _loteDeAcoes(Empresa e, int dono) =>
      NumerosBolsa.precoAcao * _indiceDaAcao(e, dono) * NumerosBolsa.loteAcoes;

  /// Quanto as suas ações de [e] valem agora, vendidas.
  double valorDasAcoes(int f, Empresa e) => contaVendendoAcoes(f, e, 100).valor;

  RespostaBolsa podeComprarAcoes(int f, Empresa e) {
    if (acabou || !iniciada) return RespostaBolsa.acabou;
    if (bolsa.acoes[e.index][f] >= NumerosBolsa.maximoPorPais) {
      return RespostaBolsa.antimonopolio;
    }
    if (bolsa.acoesAVenda(e) < NumerosBolsa.loteAcoes) {
      return RespostaBolsa.esgotado;
    }
    return contaDasAcoes(f, e, 1).lotes == 0
        ? RespostaBolsa.semDinheiro
        : RespostaBolsa.feito;
  }

  RespostaBolsa comprarAcoes(int f, Empresa e) {
    final pode = podeComprarAcoes(f, e);
    if (pode != RespostaBolsa.feito) return pode;
    final c = contaDasAcoes(f, e, 1).valor;
    eco!.dinheiro[f] -= c;
    bolsa.acoes[e.index][f] += NumerosBolsa.loteAcoes;
    bolsa._negocio(f, NumerosBolsa.loteAcoes, tempo, empresa: e);
    if (f == kJogador) bolsa.custoAcoes[e.index] += c;
    return RespostaBolsa.feito;
  }

  RespostaBolsa venderAcoes(int f, Empresa e) {
    if (acabou || !iniciada) return RespostaBolsa.acabou;
    final b = bolsa, k = e.index, tem = b.acoes[k][f];
    if (tem < NumerosBolsa.loteAcoes) return RespostaBolsa.semEstoque;
    final v = contaVendendoAcoes(f, e, 1).valor;
    eco!.dinheiro[f] += v;
    b.acoes[k][f] -= NumerosBolsa.loteAcoes;
    b._negocio(f, -NumerosBolsa.loteAcoes, tempo, empresa: e);
    if (f == kJogador) {
      final custo = b.custoAcoes[k] * NumerosBolsa.loteAcoes / tem;
      b.lucro += v - custo;
      b.custoAcoes[k] -= custo;
    }
    return RespostaBolsa.feito;
  }

  // ---- acordos comerciais ----

  /// O recurso que [f] mais produz (nulo sem países).
  Recurso? recursoPrincipal(int f) {
    final s = List.filled(Recurso.values.length, 0.0);
    for (final i in mundo.jogaveis) {
      if (estado[i].dono == f) s[_recursos[i].index] += _pesoDe(i);
    }
    var m = 0;
    for (var k = 1; k < s.length; k++) {
      if (s[k] > s[m]) m = k;
    }
    return s[m] == 0 ? null : Recurso.values[m];
  }

  /// Quanto o acordo com [f] rende a cada um, por segundo.
  double rendaDoAcordo(int f) =>
      (math.min(rendaDe(kJogador), rendaDe(f)) * NumerosBolsa.parteAcordo)
          .clamp(NumerosBolsa.minAcordo, NumerosBolsa.maxAcordo);

  bool _seAtacam(int a, int b) => esquadroes.any(
    (s) =>
        (s.dono == a && estado[s.destino].dono == b) ||
        (s.dono == b && estado[s.destino].dono == a),
  );

  /// Quanto o jogador paga para abrir o acordo com [f].
  double custoDoAcordo(int f) => rendaDoAcordo(f) * NumerosBolsa.segundosAcordo;

  /// A IA [f] aceita um acordo se os dois estão em paz e produzem coisas diferentes.
  RespostaBolsa podeAcordo(int f) {
    if (acabou || !iniciada || contagem[f] == 0) return RespostaBolsa.acabou;
    if (bolsa.acordos.contains(f)) return RespostaBolsa.jaAtivo;
    if (emGuerra(kJogador, f)) return RespostaBolsa.emGuerra;
    if (!aliados(kJogador, f) && _seAtacam(kJogador, f)) {
      return RespostaBolsa.atacando;
    }
    if (tempo < bolsa.esperaAcordo[f]) return RespostaBolsa.aguarde;
    if (recursoPrincipal(kJogador) == recursoPrincipal(f)) {
      return RespostaBolsa.mesmoRecurso;
    }
    if (bolsa.acordos.length >= NumerosBolsa.maxAcordos) {
      return RespostaBolsa.maximo;
    }
    return dinheiroLivre(kJogador) < custoDoAcordo(f)
        ? RespostaBolsa.semDinheiro
        : RespostaBolsa.feito;
  }

  RespostaBolsa fecharAcordo(int f) {
    final pode = podeAcordo(f);
    if (pode != RespostaBolsa.feito) return pode;
    final c = custoDoAcordo(f);
    eco!.dinheiro[kJogador] -= c;
    bolsa.lucro -= c;
    bolsa.acordos.add(f);
    return pode;
  }

  void encerrarAcordo(int f) {
    if (bolsa.acordos.remove(f)) {
      bolsa.esperaAcordo[f] = tempo + NumerosBolsa.esperaAcordo;
    }
  }

  /// Aviões de [a] decolaram contra um país de [b]: o acordo entre os dois acaba. Só conta o ataque
  /// que já sai contra o parceiro: se o alvo muda de dono com os aviões no ar, ninguém rompeu nada
  /// (v0.35.0: era assim que quase todo acordo acabava, em menos de meio minuto).
  void _ataqueContra(int a, int b) {
    if (a == b || !temAcordo(a, b) || aliados(a, b)) return;
    _romperAcordo(a == kJogador ? b : a, a == kJogador ? 1 : 2);
  }

  void _romperAcordo(int f, double motivo) {
    encerrarAcordo(f);
    bolsa._noticia(
      Noticia(TipoNoticia.acordoRompido, tempo, faccao: f, valor: motivo),
    );
  }

  /// [a] e [b] têm acordo comercial (um deles é o jogador).
  bool temAcordo(int a, int b) =>
      (a == kJogador && bolsa.acordos.contains(b)) ||
      (b == kJogador && bolsa.acordos.contains(a));

  /// Quanto os dividendos e os acordos rendem por segundo ao jogador.
  double rendaDoMercado() {
    var s = 0.0;
    for (final e in Empresa.values) {
      s += bolsa.acoes[e.index][kJogador] * dividendoDa(e);
    }
    for (final f in bolsa.acordos) {
      s += rendaDoAcordo(f);
    }
    return s;
  }

  /// O que você ganharia (ou perderia) vendendo agora o que comprou de [r], ou as suas ações de [e].
  double ganhoNoRecurso(Recurso r) {
    final q = bolsa.comprado[r.index];
    return valorVendendo(r, q) - bolsa.custoMedio[r.index] * q;
  }

  double ganhoNasAcoes(Empresa e) =>
      valorDasAcoes(kJogador, e) - bolsa.custoAcoes[e.index];

  /// O resultado do jogador no Mercado: o já realizado, os dividendos que vão cair e o que o estoque e as
  /// ações dariam agora contra o que custaram.
  double resultadoNoMercado() {
    var s = bolsa.lucro + bolsa.aPagar[kJogador];
    for (final r in Recurso.values) {
      s += ganhoNoRecurso(r);
    }
    for (final e in Empresa.values) {
      s += ganhoNasAcoes(e);
    }
    return s;
  }

  // ---- o relógio ----

  void _bolsaAvancar(double dt) {
    if (!eco!.p.bolsaAtiva) return;
    if (bolsa.encomendas.isNotEmpty) _encomendasAvancar();
    final b = bolsa, e = eco!;
    final volta = math.pow(0.5, dt / NumerosBolsa.meiaVidaAVenda).toDouble();
    final segue = 1 - math.pow(0.5, dt / 1.5).toDouble();
    var noAr = 0;
    for (final s in esquadroes) {
      noAr += s.quantidade;
    }
    b.voos
      ..soma(noAr * dt)
      ..passa(dt);
    _ameacas();
    final alvos = _alvos();
    for (final r in Recurso.values) {
      final k = r.index;
      b.folga[k] = 1 + (b.folga[k] - 1) * volta;
      b.oferta[k] += (alvos[k] - b.oferta[k]) * segue;
      final v = b.oferta[k];
      if (v > 1.25) b._emAlta[k] = true;
      if (b._emAlta[k] && v < 1.05 && !_noticiaRecente(r)) {
        b._emAlta[k] = false;
        b._noticia(
          Noticia(TipoNoticia.normalizou, tempo, recurso: r, valor: v - 1),
        );
      }
      b.busca[k] +=
          dt *
          math.pow(b.indice(r), NumerosBolsa.pressaDescoberta) /
          NumerosBolsa.segundosDescoberta;
      if (b.busca[k] >= 1) {
        b.busca[k] = 0;
        final i = _ondeDescobrir(r);
        if (i != null) _descobrir(r, i);
      }
      if (v > 0.95) b._emBaixa[k] = false;
      if (v < 0.8 && !b._emBaixa[k] && !_noticiaRecente(r)) {
        b._emBaixa[k] = true;
        b._noticia(Noticia(TipoNoticia.sobra, tempo, recurso: r, valor: v - 1));
      }
    }
    b.guerra.passa(dt);
    b.obras.passa(dt);
    if (tempo >= b._proxima) {
      b._proxima = tempo + EstadoBolsa.intervalo;
      void amostra(List<double> h, double v) {
        h.add(v);
        if (h.length > EstadoBolsa.amostras) h.removeAt(0);
      }

      for (final r in Recurso.values) {
        amostra(b.historico[r.index], b.indice(r));
      }
      for (final x in Empresa.values) {
        amostra(b.historicoAcoes[x.index], indiceDaAcao(x));
      }
    }
    for (final i in mundo.jogaveis) {
      final d = estado[i].dono;
      if (d == kNeutro) continue;
      final r = _recursos[i];
      final q =
          NumerosBolsa.producao *
          _pesoDe(i) *
          _producaoRelativa(i) *
          _producaoDe(d) *
          dt;
      if (q <= 0) continue;
      if (b.estoque[d][r.index] + q <= armazemDe(d)) {
        b.estoque[d][r.index] += q;
      } else {
        // armazém cheio: a produção não se perde, vai direto para a venda
        e.dinheiro[d] += q * b.preco(r) * (1 - NumerosBolsa.taxa);
        b.folga[r.index] += q / b.normalAVenda(r);
      }
    }
    for (final x in Empresa.values) {
      final donos = b.acoes[x.index], v = dividendoDa(x) * dt;
      for (var f = 0; f < faccoes; f++) {
        if (donos[f] == 0) continue;
        // quem saiu do jogo larga as ações: voltam a ficar à venda
        if (f != kJogador && !viva(f)) {
          donos[f] = 0;
          b.aPagar[f] = 0;
          continue;
        }
        b.aPagar[f] += v * donos[f];
      }
    }
    if (b.proximoDividendo < 0) {
      b.proximoDividendo = tempo + NumerosBolsa.segundosDividendo;
    } else if (tempo >= b.proximoDividendo) {
      b.proximoDividendo += NumerosBolsa.segundosDividendo;
      _pagarDividendos();
    }
    for (var f = 1; f < faccoes; f++) {
      if (!b.acordos.contains(f)) continue;
      if (contagem[f] == 0 || emGuerra(kJogador, f)) {
        _romperAcordo(f, contagem[f] == 0 ? 3 : 0);
        continue;
      }
      final v = rendaDoAcordo(f) * dt;
      e.dinheiro[kJogador] += v;
      e.dinheiro[f] += v;
      b.lucro += v;
    }
  }

  /// Dia de dividendos: o que cada um juntou cai na conta.
  void _pagarDividendos() {
    final b = bolsa;
    for (var f = 0; f < faccoes; f++) {
      final v = b.aPagar[f];
      if (v <= 0) continue;
      b.aPagar[f] = 0;
      eco!.dinheiro[f] += v;
      if (f != kJogador) continue;
      b.lucro += v;
      b._noticia(Noticia(TipoNoticia.dividendos, tempo, valor: v));
    }
  }

  @visibleForTesting
  void bolsaIAParaTeste(int f) => _bolsaIA(f);

  /// A IA [f] na Bolsa, uma vez por jogada, sem sortear: usa o que tem quando faz falta; compra o que falta
  /// se o preço está até o normal (senão encomenda); vende na alta e, com dinheiro sobrando, compra na
  /// baixa. As mesmas regras, preços e quantidade à venda do jogador.
  void _bolsaIA(int f) {
    if (!eco!.p.bolsaAtiva) return;
    final b = bolsa;
    double livre() => dinheiroLivre(f) - _reservaDivida(f);
    if (livre() >= 100) usarRecurso(f, Recurso.minerios);
    if (povoMedio(f) < 0.7) usarRecurso(f, Recurso.alimentos);
    if (estoqueDe(f, Recurso.petroleo) >= 2 * gastoDe(f, Recurso.petroleo)) {
      usarRecurso(f, Recurso.petroleo);
    }
    for (final r in _faltaPara(f, livre())) {
      if (b.indice(r) > NumerosBolsa.iaCompraAte) continue;
      final lotes = ((gastoDe(f, r) - estoqueDe(f, r)) / NumerosBolsa.lote)
          .ceil();
      final c = contaDaCompra(f, r, lotes);
      if (c.lotes < lotes || c.valor > livre() / 2) continue;
      for (var k = 0; k < lotes; k++) {
        comprarRecurso(f, r);
      }
      usarRecurso(f, r);
    }
    for (final r in Recurso.values) {
      if (livre() < 0) {
        // apertada pela dívida: vende tudo o que der
        while (livre() < 0 && venderRecurso(f, r) == RespostaBolsa.feito) {}
      } else if (b.indice(r) >= NumerosBolsa.iaVendeDe &&
          estoqueDe(f, r) >= gastoDe(f, r) + NumerosBolsa.lote) {
        venderRecurso(f, r);
      } else if (b.indice(r) <= NumerosBolsa.iaBaixa &&
          livre() > NumerosBolsa.iaSobra) {
        comprarRecurso(f, r);
      }
    }
    _encomendar(f);
    // empresa só com o que sobra depois de tratar do que faz falta
    if (_faltaPara(f, livre()).isEmpty || livre() < 0) _acoesIA(f, livre());
  }

  /// A IA [f] e as empresas: vende um lote se está apertada (dívida, ou ataque com o caixa vazio) ou com o
  /// lucro bem alto; compra um lote com o lucro abaixo do normal, se sobra dinheiro.
  void _acoesIA(int f, double livre) {
    final b = bolsa;
    final aperto = livre < 0 || sobAtaque(f) && livre < eco!.p.caixaBaixo;
    for (final e in Empresa.values) {
      final tem = b.acoes[e.index][f], v = indiceDaAcao(e);
      if (tem > 0 && (aperto || v > NumerosBolsa.iaAcoesDe)) {
        venderAcoes(f, e);
        return;
      }
      if (!aperto &&
          livre > NumerosBolsa.caixaParaAcoes &&
          v < NumerosBolsa.iaAcoesAte &&
          tem < NumerosBolsa.acoesPorIA) {
        comprarAcoes(f, e);
        return;
      }
    }
  }
}
