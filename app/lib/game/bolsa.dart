part of 'partida.dart';

// Bolsa de recursos do modo Economia (v0.34.0, "pode executar tudo" do dono, 31/12/2026; plano
// docs/ECONOMIA_PLANO.md §16; skill `mercado-mundial`). Cada país produz petróleo, alimentos ou
// minérios. O preço sai da oferta do mundo: país produtor atingido ou conquistado produz menos, e o
// preço sobe na hora, enquanto o dos outros recursos cai (o mundo consome menos); quando o povo volta,
// tudo volta. Fábrica e Educação aumentam a oferta e baixam o preço. Nada é sorteado: toda notícia é um fato da partida. Compra e venda são imediatas, sem IA do
// outro lado. Mais dois investimentos: títulos de outras potências e acordos comerciais.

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

Recurso recursoPorId(String id) => kProduzPetroleo.contains(id)
    ? Recurso.petroleo
    : kProduzMinerios.contains(id)
    ? Recurso.minerios
    : Recurso.alimentos;

/// Números da Bolsa (pontos de partida acertados por simulação, plano §16).
abstract final class NumerosBolsa {
  /// Unidades por compra ou venda.
  static const lote = 10;

  /// A bolsa cobra 3% na compra e 3% na venda. Cada lote mexe o preço 0,5% (menos que a taxa: comprar
  /// e vender em seguida sempre perde), e esse empurrão some com meia-vida de 60 s.
  static const taxa = 0.03;
  static const empurrao = 0.005;
  static const meiaVidaEmpurrao = 60.0;

  /// Preço = base × (procura ÷ oferta)², entre metade e 2,5 vezes o normal.
  static const elasticidade = 2.0;
  static const minimo = 0.5;
  static const maximo = 2.5;

  /// Conquista vira notícia se mexeu o preço 7% ou mais, e no máximo uma por recurso a cada 25 s.
  static const minNoticia = 0.07;
  static const pausaNoticia = 25.0;

  /// País atingido por aviões inimigos produz 60% por 10 s.
  static const producaoSobFogo = 0.6;
  static const segundosSobFogo = 10.0;

  /// Unidades por segundo de um país Comum com povo cheio (Potência ×1,5; Remoto ×0,5).
  static const producao = 0.05;

  /// Armazém: tantas unidades de cada recurso, mais tantas por país. O que passa é vendido na hora.
  static const armazem = 40;
  static const armazemPorPais = 10;

  /// Usar: quanto gasta e o que faz.
  static const gastoPetroleo = 10;
  static const gastoAlimentos = 20;
  static const gastoMinerios = 10;
  static const segundosCombustivel = 30.0;
  static const fatorCombustivel = 1.25;
  static const povoPorUso = 0.25;
  static const descontoMinerios = 0.3;

  /// Títulos: valor = 30 × √países; renda de 0,1% do valor por segundo; no máximo 5 de cada potência;
  /// 5% na venda.
  static const valorTitulo = 30.0;
  static const rendaTitulo = 0.001;
  static const maxTitulos = 5;
  static const taxaTitulo = 0.05;

  /// Acordos: 10% da renda do menor dos dois, por segundo; no máximo 2; 60 s para refazer um rompido.
  static const parteAcordo = 0.10;
  static const minAcordo = 0.2;
  static const maxAcordo = 2.0;
  static const maxAcordos = 2;
  static const esperaAcordo = 60.0;

  static int gasto(Recurso r) => switch (r) {
    Recurso.petroleo => gastoPetroleo,
    Recurso.alimentos => gastoAlimentos,
    Recurso.minerios => gastoMinerios,
  };
}

enum TipoNoticia {
  /// Um país produtor caiu: o preço do recurso subiu.
  conquista,

  /// O preço voltou para perto do normal depois de uma alta.
  normalizou,

  /// A procura caiu (ou sobra no mundo): preço bem abaixo do normal.
  sobra,

  /// Uma potência de quem você tem títulos foi eliminada.
  calote,

  /// Guerra ou ataque acabou com o seu acordo.
  acordoRompido,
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

  /// Variação do preço (0,18 = +18%) ou o dinheiro perdido.
  final double valor;
}

enum RespostaBolsa {
  feito,
  semDinheiro,
  armazemCheio,
  semEstoque,
  jaAtivo,
  semEfeito,
  maximo,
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
      desconto = List.filled(faccoes, false),
      atingidoEm = List.filled(territorios, double.negativeInfinity),
      _indiceAntes = List.filled(territorios, 1.0),
      titulos = List.filled(faccoes, 0),
      esperaAcordo = List.filled(faccoes, 0.0);

  /// Unidades de cada recurso, por facção.
  final List<List<double>> estoque;

  /// Até quando (tempo de jogo) os aviões de cada facção saem mais rápidos.
  final List<double> combustivelAte;

  /// A próxima evolução de cada facção sai com desconto.
  final List<bool> desconto;

  /// Quando cada território foi atingido por aviões inimigos, e o preço antes do ataque.
  final List<double> atingidoEm;
  final List<double> _indiceAntes;

  /// Preço pela oferta (1 = normal) e o empurrão das compras e vendas, por recurso.
  final List<double> oferta = List.filled(Recurso.values.length, 1.0);
  final List<double> empurrao = List.filled(Recurso.values.length, 1.0);

  /// Amostras do preço (índice) a cada [intervalo] s, para o gráfico (as últimas [amostras]).
  final List<List<double>> historico = [for (final _ in Recurso.values) []];
  static const intervalo = 3.0;
  static const amostras = 60;
  double _proxima = 0;

  /// Títulos do jogador, por potência, e quanto pagou por eles.
  final List<int> titulos;
  late final List<double> custoTitulos = List.filled(titulos.length, 0.0);

  /// Potências com acordo comercial com o jogador, e até quando esperar para refazer um rompido.
  final Set<int> acordos = {};
  final List<double> esperaAcordo;

  /// Custo médio do estoque do jogador e o lucro dele no Mercado (vendas menos custo, renda de
  /// títulos e de acordos).
  final List<double> custoMedio = [for (final r in Recurso.values) r.base];
  double lucro = 0;

  /// Compras e vendas do jogador e das IAs (medição e primeira compra guiada).
  int comprasDoJogador = 0;
  int vendasDoJogador = 0;
  int negociosDasIAs = 0;

  final List<Noticia> noticias = [];
  final List<bool> _emAlta = List.filled(Recurso.values.length, false);
  final List<bool> _emBaixa = List.filled(Recurso.values.length, false);

  double indice(Recurso r) => (oferta[r.index] * empurrao[r.index]).clamp(
    NumerosBolsa.minimo,
    NumerosBolsa.maximo,
  );

  double preco(Recurso r) => r.base * indice(r);

  void _noticia(Noticia n) {
    noticias.add(n);
    if (noticias.length > 30) noticias.removeAt(0);
  }

  Map<String, dynamic> toJson() => {
    'est': estoque,
    'comb': combustivelAte,
    'desc': desconto,
    'of': oferta,
    'emp': empurrao,
    'hist': historico,
    'prox': _proxima,
    'tit': titulos,
    'ctit': custoTitulos,
    'aco': acordos.toList(),
    'espA': esperaAcordo,
    'cm': custoMedio,
    'lucro': lucro,
    'n': [comprasDoJogador, vendasDoJogador],
  };

  void carregar(Map<String, dynamic> j) {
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
    nums('emp', empurrao);
    final h = j['hist'] as List;
    for (var r = 0; r < historico.length; r++) {
      historico[r]
        ..clear()
        ..addAll([for (final v in h[r] as List) (v as num).toDouble()]);
    }
    _proxima = (j['prox'] as num).toDouble();
    titulos.setAll(0, [for (final v in j['tit'] as List) v as int]);
    nums('ctit', custoTitulos);
    acordos
      ..clear()
      ..addAll([for (final v in j['aco'] as List) v as int]);
    nums('espA', esperaAcordo);
    nums('cm', custoMedio);
    lucro = (j['lucro'] as num).toDouble();
    comprasDoJogador = (j['n'] as List)[0] as int;
    vendasDoJogador = (j['n'] as List)[1] as int;
  }
}

/// Regras da Bolsa dentro da `Partida`.
extension RegrasBolsa on Partida {
  EstadoBolsa get bolsa => eco!.bolsa;

  Recurso recursoDe(int i) => _recursos[i];

  double _pesoDe(int i) => eco!.p.rendaDoTipo(tipo(i));

  /// Parte da produção normal do país [i] agora: povo, evoluções e ataque.
  double _producaoRelativa(int i) {
    final e = eco!;
    final fogo = tempo - e.bolsa.atingidoEm[i] < NumerosBolsa.segundosSobFogo;
    return e.povo[i] *
        (1 +
            0.10 * e.nivel(Evolucao.fabrica, i) +
            0.05 * e.educacaoEfetiva[i]) *
        (fogo ? NumerosBolsa.producaoSobFogo : 1);
  }

  /// Para onde vai o preço de cada recurso: (procura ÷ oferta)². A oferta é a dos produtores dele; a
  /// procura, a força do mundo inteiro (quem perde o povo também consome menos). Por isso a guerra num
  /// produtor sobe o recurso dele e derruba os outros: comprar é aposta, para os dois lados.
  List<double> _alvos() {
    final n = Recurso.values.length;
    final s = List.filled(n, 0.0), cheio = List.filled(n, 0.0);
    for (final i in mundo.jogaveis) {
      final p = _pesoDe(i), k = _recursos[i].index;
      cheio[k] += p;
      s[k] += p * _producaoRelativa(i);
    }
    double soma(List<double> l) => l.fold(0, (a, b) => a + b);
    final procura = soma(s) / soma(cheio);
    return [
      for (var k = 0; k < n; k++)
        math
            .pow(
              math.max(procura, 0.01) / math.max(s[k] / cheio[k], 0.01),
              NumerosBolsa.elasticidade,
            )
            .toDouble()
            .clamp(NumerosBolsa.minimo, NumerosBolsa.maximo),
    ];
  }

  /// Aviões inimigos tocaram [i]: o país produz menos por uns segundos.
  void _atingido(int i) {
    final b = bolsa;
    if (tempo - b.atingidoEm[i] >= NumerosBolsa.segundosSobFogo) {
      b._indiceAntes[i] = b.oferta[_recursos[i].index];
    }
    b.atingidoEm[i] = tempo;
  }

  /// O país [i] mudou de dono (a revolta já derrubou o povo): o preço reage na hora e sai a notícia.
  void _noticiaDeConquista(int i) {
    final b = bolsa, r = _recursos[i];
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

  bool _noticiaRecente(Recurso r) => bolsa.noticias.any(
    (n) => n.recurso == r && tempo - n.em < NumerosBolsa.pausaNoticia,
  );

  int armazemDe(int f) =>
      NumerosBolsa.armazem + NumerosBolsa.armazemPorPais * contagem[f];

  int estoqueDe(int f, Recurso r) => (bolsa.estoque[f][r.index] + 1e-9).floor();

  /// Quanto [f] paga por um lote de [r] agora, e quanto recebe por ele.
  double custoDoLote(Recurso r) =>
      bolsa.preco(r) * NumerosBolsa.lote * (1 + NumerosBolsa.taxa);
  double valorDoLote(Recurso r) =>
      bolsa.preco(r) * NumerosBolsa.lote * (1 - NumerosBolsa.taxa);

  void _empurrar(Recurso r, double fator) => bolsa.empurrao[r.index] =
      (bolsa.empurrao[r.index] * fator).clamp(0.7, 1.4);

  RespostaBolsa podeComprar(int f, Recurso r) {
    if (acabou || !iniciada) return RespostaBolsa.acabou;
    if (bolsa.estoque[f][r.index] + NumerosBolsa.lote > armazemDe(f)) {
      return RespostaBolsa.armazemCheio;
    }
    return dinheiroLivre(f) < custoDoLote(r)
        ? RespostaBolsa.semDinheiro
        : RespostaBolsa.feito;
  }

  RespostaBolsa comprarRecurso(int f, Recurso r) {
    final pode = podeComprar(f, r);
    if (pode != RespostaBolsa.feito) return pode;
    final b = bolsa, c = custoDoLote(r);
    eco!.dinheiro[f] -= c;
    _guardar(f, r, NumerosBolsa.lote.toDouble(), c / NumerosBolsa.lote);
    _empurrar(r, 1 + NumerosBolsa.empurrao);
    f == kJogador ? b.comprasDoJogador++ : b.negociosDasIAs++;
    return RespostaBolsa.feito;
  }

  void _guardar(int f, Recurso r, double q, double custo) {
    final b = bolsa, k = r.index, tinha = b.estoque[f][k];
    if (f == kJogador) {
      b.custoMedio[k] = (b.custoMedio[k] * tinha + custo * q) / (tinha + q);
    }
    b.estoque[f][k] = tinha + q;
  }

  RespostaBolsa venderRecurso(int f, Recurso r) {
    if (acabou || !iniciada) return RespostaBolsa.acabou;
    if (estoqueDe(f, r) < NumerosBolsa.lote) return RespostaBolsa.semEstoque;
    final b = bolsa, k = r.index;
    // vende pelo preço depois do empurrão da própria venda
    _empurrar(r, 1 - NumerosBolsa.empurrao);
    final v = valorDoLote(r);
    eco!.dinheiro[f] += v;
    b.estoque[f][k] = math.max(0, b.estoque[f][k] - NumerosBolsa.lote);
    if (f == kJogador) {
      b.lucro += v - b.custoMedio[k] * NumerosBolsa.lote;
      b.vendasDoJogador++;
    } else {
      b.negociosDasIAs++;
    }
    return RespostaBolsa.feito;
  }

  RespostaBolsa podeUsar(int f, Recurso r) {
    if (acabou || !iniciada) return RespostaBolsa.acabou;
    if (estoqueDe(f, r) < NumerosBolsa.gasto(r)) {
      return RespostaBolsa.semEstoque;
    }
    return switch (r) {
      Recurso.petroleo when tempo < bolsa.combustivelAte[f] =>
        RespostaBolsa.jaAtivo,
      Recurso.minerios when bolsa.desconto[f] => RespostaBolsa.jaAtivo,
      Recurso.alimentos when povoMedio(f) > 0.99 => RespostaBolsa.semEfeito,
      _ => RespostaBolsa.feito,
    };
  }

  /// Gasta o recurso: petróleo acelera os aviões que saírem, alimentos trazem o povo de volta em
  /// todos os países, minérios barateiam a próxima evolução.
  RespostaBolsa usarRecurso(int f, Recurso r) {
    final pode = podeUsar(f, r);
    if (pode != RespostaBolsa.feito) return pode;
    final b = bolsa;
    b.estoque[f][r.index] = math.max(
      0,
      b.estoque[f][r.index] - NumerosBolsa.gasto(r),
    );
    switch (r) {
      case Recurso.petroleo:
        b.combustivelAte[f] = tempo + NumerosBolsa.segundosCombustivel;
      case Recurso.alimentos:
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

  // ---- títulos ----

  double valorDoTitulo(int f) =>
      contagem[f] == 0 ? 0 : NumerosBolsa.valorTitulo * math.sqrt(contagem[f]);

  /// Renda por segundo dos seus títulos de [f] (em guerra com ela, nada).
  double rendaDosTitulos(int f) => emGuerra(kJogador, f)
      ? 0
      : bolsa.titulos[f] * valorDoTitulo(f) * NumerosBolsa.rendaTitulo;

  RespostaBolsa podeInvestir(int f) {
    if (acabou || !iniciada || contagem[f] == 0) return RespostaBolsa.acabou;
    if (emGuerra(kJogador, f)) return RespostaBolsa.emGuerra;
    if (bolsa.titulos[f] >= NumerosBolsa.maxTitulos) {
      return RespostaBolsa.maximo;
    }
    return dinheiroLivre(kJogador) < valorDoTitulo(f)
        ? RespostaBolsa.semDinheiro
        : RespostaBolsa.feito;
  }

  RespostaBolsa comprarTitulo(int f) {
    final pode = podeInvestir(f);
    if (pode != RespostaBolsa.feito) return pode;
    final v = valorDoTitulo(f);
    eco!.dinheiro[kJogador] -= v;
    bolsa.titulos[f]++;
    bolsa.custoTitulos[f] += v;
    return RespostaBolsa.feito;
  }

  RespostaBolsa venderTitulo(int f) {
    if (acabou || !iniciada) return RespostaBolsa.acabou;
    final b = bolsa;
    if (b.titulos[f] == 0) return RespostaBolsa.semEstoque;
    if (emGuerra(kJogador, f)) return RespostaBolsa.emGuerra;
    final v = valorDoTitulo(f) * (1 - NumerosBolsa.taxaTitulo);
    final custo = b.custoTitulos[f] / b.titulos[f];
    eco!.dinheiro[kJogador] += v;
    b.lucro += v - custo;
    b.titulos[f]--;
    b.custoTitulos[f] -= custo;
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
    return bolsa.acordos.length >= NumerosBolsa.maxAcordos
        ? RespostaBolsa.maximo
        : RespostaBolsa.feito;
  }

  RespostaBolsa fecharAcordo(int f) {
    final pode = podeAcordo(f);
    if (pode == RespostaBolsa.feito) bolsa.acordos.add(f);
    return pode;
  }

  void encerrarAcordo(int f) {
    if (bolsa.acordos.remove(f)) {
      bolsa.esperaAcordo[f] = tempo + NumerosBolsa.esperaAcordo;
    }
  }

  /// [a] e [b] têm acordo comercial (um deles é o jogador).
  bool temAcordo(int a, int b) =>
      (a == kJogador && bolsa.acordos.contains(b)) ||
      (b == kJogador && bolsa.acordos.contains(a));

  /// Tudo o que o Mercado rende por segundo ao jogador (títulos e acordos).
  double rendaDoMercado() {
    var s = 0.0;
    for (var f = 1; f < faccoes; f++) {
      if (bolsa.titulos[f] > 0) s += rendaDosTitulos(f);
      if (bolsa.acordos.contains(f)) s += rendaDoAcordo(f);
    }
    return s;
  }

  /// O resultado do jogador no Mercado: o já realizado mais o que o estoque e os títulos valem agora
  /// contra o que custaram (potência eliminada: o título vale zero).
  double resultadoNoMercado() {
    final b = bolsa;
    var s = b.lucro;
    for (final r in Recurso.values) {
      s +=
          b.estoque[kJogador][r.index] *
          (b.preco(r) * (1 - NumerosBolsa.taxa) - b.custoMedio[r.index]);
    }
    for (var f = 1; f < faccoes; f++) {
      s +=
          b.titulos[f] * valorDoTitulo(f) * (1 - NumerosBolsa.taxaTitulo) -
          b.custoTitulos[f];
    }
    return s;
  }

  // ---- o relógio ----

  void _bolsaAvancar(double dt) {
    if (!eco!.p.bolsaAtiva) return;
    final b = bolsa, e = eco!;
    final volta = math.pow(0.5, dt / NumerosBolsa.meiaVidaEmpurrao).toDouble();
    final segue = 1 - math.pow(0.5, dt / 1.5).toDouble();
    final alvos = _alvos();
    for (final r in Recurso.values) {
      final k = r.index;
      b.empurrao[k] = 1 + (b.empurrao[k] - 1) * volta;
      b.oferta[k] += (alvos[k] - b.oferta[k]) * segue;
      final v = b.oferta[k];
      if (v > 1.25) b._emAlta[k] = true;
      if (b._emAlta[k] && v < 1.05 && !_noticiaRecente(r)) {
        b._emAlta[k] = false;
        b._noticia(
          Noticia(TipoNoticia.normalizou, tempo, recurso: r, valor: v - 1),
        );
      }
      if (v > 0.95) b._emBaixa[k] = false;
      if (v < 0.8 && !b._emBaixa[k] && !_noticiaRecente(r)) {
        b._emBaixa[k] = true;
        b._noticia(Noticia(TipoNoticia.sobra, tempo, recurso: r, valor: v - 1));
      }
    }
    if (tempo >= b._proxima) {
      b._proxima = tempo + EstadoBolsa.intervalo;
      for (final r in Recurso.values) {
        final h = b.historico[r.index]..add(b.indice(r));
        if (h.length > EstadoBolsa.amostras) h.removeAt(0);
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
        _guardar(d, r, q, b.preco(r));
      } else {
        // armazém cheio: a produção não se perde, vai direto para a bolsa
        e.dinheiro[d] += q * b.preco(r) * (1 - NumerosBolsa.taxa);
      }
    }
    for (var f = 1; f < faccoes; f++) {
      if (b.titulos[f] > 0) {
        if (!viva(f)) {
          b.lucro -= b.custoTitulos[f];
          b._noticia(
            Noticia(
              TipoNoticia.calote,
              tempo,
              faccao: f,
              valor: b.custoTitulos[f],
            ),
          );
          b.titulos[f] = 0;
          b.custoTitulos[f] = 0;
        } else {
          final v = rendaDosTitulos(f) * dt;
          e.dinheiro[kJogador] += v;
          b.lucro += v;
        }
      }
      if (!b.acordos.contains(f)) continue;
      if (contagem[f] == 0 ||
          emGuerra(kJogador, f) ||
          (!aliados(kJogador, f) && _seAtacam(kJogador, f))) {
        encerrarAcordo(f);
        b._noticia(Noticia(TipoNoticia.acordoRompido, tempo, faccao: f));
        continue;
      }
      final v = rendaDoAcordo(f) * dt;
      e.dinheiro[kJogador] += v;
      e.dinheiro[f] += v;
      b.lucro += v;
    }
  }

  /// A IA [f] na Bolsa, uma vez por jogada: vende na alta, compra na baixa se sobra dinheiro e usa o
  /// que tem quando faz falta. Sem sortear.
  void _bolsaIA(int f) {
    if (!eco!.p.bolsaAtiva) return;
    final b = bolsa;
    final livre = dinheiroLivre(f) - _reservaDivida(f);
    if (livre >= 100 && podeUsar(f, Recurso.minerios) == RespostaBolsa.feito) {
      usarRecurso(f, Recurso.minerios);
    }
    if (povoMedio(f) < 0.7) usarRecurso(f, Recurso.alimentos);
    if (estoqueDe(f, Recurso.petroleo) >= 20) usarRecurso(f, Recurso.petroleo);
    for (final r in Recurso.values) {
      var n = 0;
      while (n++ < 4 && (b.indice(r) > 1.2 || livre < 0)) {
        if (venderRecurso(f, r) != RespostaBolsa.feito) break;
      }
      if (b.indice(r) < 0.85 && livre > 200) comprarRecurso(f, r);
    }
  }
}
