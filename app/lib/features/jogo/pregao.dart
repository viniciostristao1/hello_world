part of 'jogo_screen.dart';

// O pregão na tela (v0.39.0, pedido do dono, 01/01/2027: "as telas devem representar a dinâmica de
// mercado"). O Mercado abre com o jogo andando, e estas são as peças que mostram o movimento: a cotação que
// pisca, o gráfico com os fatos marcados, o letreiro e o dinheiro que entra e sai. Nada aqui é enfeite
// inventado: tudo sai de fatos da partida.

/// Subiu é verde e caiu é vermelho, como numa bolsa de verdade (até a v0.38.2, era o contrário: laranja na
/// alta e verde na baixa). Caro ou barato se vê pela linha tracejada do preço normal, no gráfico.
const Color kSobe = kVerdeClaro;
const Color kDesce = Color(0xFFFF7B72);

/// Menos que isto é preço parado.
const double kParado = 0.005;

Color corDoMovimento(double v) => v.abs() < kParado
    ? kB70
    : v > 0
    ? kSobe
    : kDesce;

/// Triângulo cheio de [lado] de largura: para cima se [v] subiu, para baixo se caiu (nada se parado, mas o
/// lugar fica).
class SetaDoPreco extends StatelessWidget {
  const SetaDoPreco(this.v, {super.key, this.lado = 8});

  final double v;
  final double lado;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(lado, lado * 0.85),
    painter: _Triangulo(v.abs() < kParado ? 0 : v.sign, corDoMovimento(v)),
  );
}

Path _triangulo(Offset centro, double lado, {required bool cima}) {
  final h = lado * 0.85, y = cima ? -1.0 : 1.0;
  return Path()
    ..moveTo(centro.dx, centro.dy + y * h / 2)
    ..lineTo(centro.dx + lado / 2, centro.dy - y * h / 2)
    ..lineTo(centro.dx - lado / 2, centro.dy - y * h / 2)
    ..close();
}

class _Triangulo extends CustomPainter {
  const _Triangulo(this.sentido, this.cor);

  final double sentido;
  final Color cor;

  @override
  void paint(Canvas canvas, Size size) {
    if (sentido == 0) return;
    canvas.drawPath(
      _triangulo(size.center(Offset.zero), size.width, cima: sentido > 0),
      Paint()..color = cor,
    );
  }

  @override
  bool shouldRepaint(_Triangulo o) => o.sentido != sentido || o.cor != cor;
}

/// Quanto um preço andou no último minuto: a seta e os %.
class Movimento extends StatelessWidget {
  const Movimento(this.v, {super.key, this.fonte = 12.5});

  final double v;
  final double fonte;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SetaDoPreco(v, lado: fonte * 0.68),
      SizedBox(width: fonte * 0.22),
      Text(
        '${(v.abs() * 100).round()}%',
        style: estiloJogo(fonte, cor: corDoMovimento(v)),
      ),
    ],
  );
}

/// Pisca a cotação quando o [valor] (o índice do preço) anda [salto] ou mais desde o último pisco: verde na
/// alta, vermelho na queda.
class Pisca extends StatefulWidget {
  const Pisca({
    super.key,
    required this.valor,
    required this.child,
    this.salto = 0.02,
  });

  final double valor;
  final double salto;
  final Widget child;

  @override
  State<Pisca> createState() => _PiscaState();
}

class _PiscaState extends State<Pisca> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
    value: 1,
  );
  late double _visto = widget.valor;
  bool _subiu = true;

  @override
  void didUpdateWidget(Pisca velho) {
    super.didUpdateWidget(velho);
    final anda = widget.valor / _visto - 1;
    if (anda.abs() < widget.salto) return;
    _subiu = anda > 0;
    _visto = widget.valor;
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      child: widget.child,
    ),
    builder: (_, filho) => DecoratedBox(
      decoration: BoxDecoration(
        color: (_subiu ? kVerde : kVermelho).withValues(
          alpha: 0.75 * (1 - _c.value),
        ),
        borderRadius: BorderRadius.circular(6),
      ),
      child: filho,
    ),
  );
}

// ---- o gráfico ----

/// Um fato marcado no gráfico: um produtor que caiu, uma jazida, o que você comprou e o que vendeu.
enum TipoMarca { conquista, descoberta, compra, venda }

class Marca {
  const Marca(this.tipo, this.em, {this.faccao = kJogador});

  final TipoMarca tipo;
  final double em;
  final int faccao;
}

/// O que o gráfico de um preço mostra num instante: as amostras, o preço de agora e os fatos.
class Curva {
  const Curva({
    required this.amostras,
    required this.ultima,
    required this.agora,
    required this.valor,
    this.marcas = const [],
    this.negocios = const [],
    this.custo,
    this.normal,
    this.rotuloCusto,
  });

  /// Índices do preço a cada [EstadoBolsa.intervalo] s; o último é de [ultima] (tempo de jogo).
  final List<double> amostras;
  final double ultima;
  final double agora;
  final double valor;
  final List<Marca> marcas;

  /// Compras (positivas) e vendas de todos: o volume, no pé do gráfico.
  final List<({double em, int qtd})> negocios;

  /// Quanto você pagou, em média, pelo que tem (índice): acima desta linha, vender dá lucro.
  final double? custo;
  final String? rotuloCusto;

  /// O preço normal por extenso ("$6"), ao lado da linha tracejada.
  final String? normal;

  /// O preço no tempo [t], pelas amostras vizinhas.
  double em(double t) {
    if (amostras.isEmpty || t >= agora) return valor;
    final k = amostras.length - 1 + (t - ultima) / EstadoBolsa.intervalo;
    if (k <= 0) return amostras.first;
    final i = k.floor();
    if (i >= amostras.length - 1) {
      final f = ((t - ultima) / math.max(0.01, agora - ultima)).clamp(0.0, 1.0);
      return lerpDouble(amostras.last, valor, f)!;
    }
    return lerpDouble(amostras[i], amostras[i + 1], k - i)!;
  }
}

/// O alto e o baixo do gráfico: acompanham o preço aos poucos, em vez de pular quando um pico sai da janela.
class EscalaDoGrafico {
  double? _alto, _baixo;
  double get alto => _alto ?? 1.3;
  double get baixo => _baixo ?? 0.8;

  void seguir(double alto, double baixo) {
    // para dar lugar ao preço, na hora; para fechar, devagar
    _alto = _alto == null || alto > _alto!
        ? alto
        : lerpDouble(_alto, alto, 0.06);
    _baixo = _baixo == null || baixo < _baixo!
        ? baixo
        : lerpDouble(_baixo, baixo, 0.06);
  }
}

/// O preço nos últimos 3 min, andando com o relógio: a linha do preço normal (tracejada), a do que você pagou,
/// o volume no pé e os fatos que mexeram nele. O ponto de agora pulsa com o jogo correndo.
class GraficoPreco extends CustomPainter {
  GraficoPreco(
    this.curva,
    this.cor, {
    required this.escala,
    this.relogio,
    this.parado,
    this.pequeno = false,
  }) : super(repaint: relogio);

  final Curva Function() curva;
  final Color cor;
  final EscalaDoGrafico escala;

  /// Segundos de verdade, para o pulso do ponto.
  final ValueListenable<double>? relogio;
  final bool Function()? parado;

  /// O das empresas: só a linha e o ponto.
  final bool pequeno;

  /// Quanto tempo cabe na largura.
  static const double janela = EstadoBolsa.intervalo * EstadoBolsa.amostras;

  static final Map<(String, Color), TextPainter> _rotulos = {};

  static TextPainter _rotulo(String t, Color cor) {
    if (_rotulos.length > 80) _rotulos.clear();
    return _rotulos[(t, cor)] ??= TextPainter(
      text: TextSpan(
        text: t,
        style: estiloJogo(9.5, cor: cor),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = curva(), n = c.amostras.length;
    escala.seguir(
      math.max(1.22, math.max(c.valor, c.amostras.fold(0.0, math.max)) * 1.02),
      math.min(0.84, math.min(c.valor, c.amostras.fold(9.0, math.min)) * 0.98),
    );
    final noAlto = pequeno ? 2.0 : 9.0, noPe = pequeno ? 2.0 : 7.0;
    final largura = size.width - (pequeno ? 3 : 7);
    final altura = size.height - noAlto - noPe;
    double y(double v) =>
        noAlto +
        altura *
            (escala.alto - v.clamp(escala.baixo, escala.alto)) /
            (escala.alto - escala.baixo);
    final primeira = c.ultima - math.max(0, n - 1) * EstadoBolsa.intervalo;
    final cabe = (c.agora - primeira).clamp(24.0, janela);
    double x(double t) => largura * (1 - (c.agora - t) / cabe);
    canvas
      ..save()
      ..clipRect(Offset.zero & size);

    _tracejada(canvas, size.width, y(1), kB24, 4, 4);
    if (c.normal != null) {
      final r = _rotulo(c.normal!, kB54);
      r.paint(canvas, Offset(1, y(1) - r.height));
    }

    // o volume: cada compra e cada venda, no pé
    for (final v in c.negocios) {
      final px = x(v.em);
      if (px < 0) continue;
      final h = 2.5 + 6 * math.min(1.0, v.qtd.abs() / 40);
      canvas.drawRect(
        Rect.fromLTWH(px - 1.2, size.height - h, 2.4, h),
        Paint()..color = (v.qtd > 0 ? kSobe : kDesce).withValues(alpha: 0.75),
      );
    }

    final fim = Offset(x(c.agora), y(c.valor));
    if (n > 0) {
      final linha = Path()..moveTo(x(primeira), y(c.amostras.first));
      for (var k = 1; k < n; k++) {
        linha.lineTo(x(primeira + k * EstadoBolsa.intervalo), y(c.amostras[k]));
      }
      linha.lineTo(fim.dx, fim.dy);
      final area = Path.from(linha)
        ..lineTo(fim.dx, size.height)
        ..lineTo(x(primeira), size.height)
        ..close();
      canvas
        ..drawPath(area, Paint()..color = cor.withValues(alpha: 0.16))
        ..drawPath(
          linha,
          Paint()
            ..color = cor
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = pequeno ? 1.8 : 2.2,
        );
    }

    if (c.custo != null) {
      final yc = y(c.custo!);
      _tracejada(canvas, size.width, yc, const Color(0xB3FFFFFF), 2, 3);
      if (c.rotuloCusto != null) {
        final r = _rotulo(c.rotuloCusto!, Colors.white);
        // ao lado do rótulo do normal quando os dois se encontrariam
        final ao = c.normal != null && (yc - y(1)).abs() < 11 ? 24.0 : 0.0;
        final onde = Rect.fromLTWH(
          ao,
          yc - r.height / 2 - 1,
          r.width + 8,
          r.height + 2,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(onde, const Radius.circular(5)),
          Paint()..color = Cores.cor(kJogador),
        );
        r.paint(canvas, Offset(onde.left + 4, onde.top + 1));
      }
    }

    for (final m in c.marcas) {
      final px = x(m.em);
      if (px < 2) continue;
      _marca(canvas, m, Offset(px, y(c.em(m.em))), size);
    }

    // o preço de agora, pulsando
    final t = relogio?.value;
    if (!pequeno && t != null && !(parado?.call() ?? true)) {
      final f = (t * 0.8) % 1;
      canvas.drawCircle(
        fim,
        3 + 6 * f,
        Paint()..color = cor.withValues(alpha: 0.5 * (1 - f)),
      );
    }
    canvas
      ..drawCircle(fim, pequeno ? 2.4 : 3.4, Paint()..color = Colors.white)
      ..drawCircle(fim, pequeno ? 1.4 : 2.1, Paint()..color = cor)
      ..restore();
  }

  void _tracejada(
    Canvas canvas,
    double largura,
    double y,
    Color cor,
    double traco,
    double vao,
  ) {
    final tinta = Paint()
      ..color = cor
      ..strokeWidth = 1;
    for (var x = 0.0; x < largura; x += traco + vao) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + traco, largura), y),
        tinta,
      );
    }
  }

  void _marca(Canvas canvas, Marca m, Offset o, Size size) {
    final branco = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.2;
    switch (m.tipo) {
      case TipoMarca.compra || TipoMarca.venda:
        final comprou = m.tipo == TipoMarca.compra;
        final dy = comprou ? 8.0 : -8.0;
        final p = _triangulo(
          Offset(o.dx, (o.dy + dy).clamp(5.0, size.height - 5)),
          9,
          cima: comprou,
        );
        canvas
          ..drawPath(p, Paint()..color = comprou ? kVerde : kVermelho)
          ..drawPath(p, branco);
      case TipoMarca.conquista || TipoMarca.descoberta:
        final c = Offset(o.dx, math.max(8, o.dy - 11));
        canvas
          ..drawLine(o, c, Paint()..color = kB54)
          ..drawCircle(c, 7.5, Paint()..color = kNoite);
        if (m.tipo == TipoMarca.conquista) {
          desenharEmblema(canvas, c, 5, m.faccao, Cores.emblema(m.faccao));
        } else {
          final p = Path()
            ..moveTo(c.dx, c.dy - 5)
            ..lineTo(c.dx + 5, c.dy)
            ..lineTo(c.dx, c.dy + 5)
            ..lineTo(c.dx - 5, c.dy)
            ..close();
          canvas.drawPath(p, Paint()..color = kLaranja);
        }
    }
  }

  @override
  bool shouldRepaint(GraficoPreco o) => true;
}

/// O preço de [r] agora, com o que aconteceu com ele nos últimos 3 minutos.
Curva curvaDoRecurso(Partida p, Recurso r) {
  final b = p.bolsa, desde = p.tempo - GraficoPreco.janela;
  final tem = b.comprado[r.index] >= 1;
  return Curva(
    amostras: b.historico[r.index],
    ultima: b.ultimaAmostra,
    agora: p.tempo,
    valor: b.indice(r),
    normal: '\$${r.base.round()}',
    custo: tem ? b.custoMedio[r.index] / r.base : null,
    rotuloCusto: tem ? _centavos(b.custoMedio[r.index]) : null,
    marcas: [
      for (final n in b.noticias)
        if (n.recurso == r &&
            n.em > desde &&
            (n.tipo == TipoNoticia.conquista ||
                n.tipo == TipoNoticia.descoberta))
          Marca(
            n.tipo == TipoNoticia.conquista
                ? TipoMarca.conquista
                : TipoMarca.descoberta,
            n.em,
            faccao: n.faccao!,
          ),
      for (final n in b.negocios)
        if (n.recurso == r && n.de == kJogador && n.em > desde)
          Marca(n.qtd > 0 ? TipoMarca.compra : TipoMarca.venda, n.em),
    ],
    negocios: [
      for (final n in b.negocios)
        if (n.recurso == r && n.em > desde) (em: n.em, qtd: n.qtd),
    ],
  );
}

Curva curvaDaEmpresa(Partida p, Empresa e) => Curva(
  amostras: p.bolsa.historicoAcoes[e.index],
  ultima: p.bolsa.ultimaAmostra,
  agora: p.tempo,
  valor: p.indiceDaAcao(e),
);

// ---- o letreiro ----

/// Uma coisa no letreiro: o que se vê e o que o toque explica.
class ItemDoLetreiro {
  const ItemDoLetreiro(this.pecas, this.explica, {this.chave});

  final List<Widget> pecas;
  final String explica;
  final String? chave;
}

/// Um fato à espera de entrar no letreiro. [peso]: 3 é com você, 2 mexe no preço, 1 é movimento dos rivais.
class FatoDoMercado {
  const FatoDoMercado(this.em, this.peso, this.item);

  final double em;
  final int peso;
  final ItemDoLetreiro item;
}

/// O que aconteceu no Mercado, do jeito que o letreiro conta: cada fato sai uma vez, o que é com o jogador na
/// frente, e o que ficou velho esperando não é mais novidade.
class FatosDoMercado {
  /// [desde]: quantos segundos de jogo para trás contam ao abrir.
  FatosDoMercado(this.p, {double desde = 45}) : _ate = p.tempo - desde;

  final Partida p;
  double _ate;
  final Set<Object> _ditos = Set.identity();
  final List<FatoDoMercado> _espera = [];

  /// Um fato que esperou mais que isto sai da fila (o que é com você não vence).
  static const double validade = 25;

  /// O próximo fato, se há. Dos rivais, as compras e vendas ([bolsa]) e as [trocas], cada uma na sua aba. Na
  /// das trocas, a proposta nova e a encomenda já estão na mesa.
  FatoDoMercado? proximo({bool bolsa = true, bool trocas = true}) {
    _colher(bolsa: bolsa, trocas: trocas);
    _espera.removeWhere((x) => x.peso < 3 && p.tempo - x.em > validade);
    if (_espera.isEmpty) return null;
    var melhor = _espera.first;
    for (final x in _espera) {
      if (x.peso > melhor.peso || x.peso == melhor.peso && x.em > melhor.em) {
        melhor = x;
      }
    }
    _espera.remove(melhor);
    return melhor;
  }

  void _colher({required bool bolsa, required bool trocas}) {
    final e = p.eco!, b = p.bolsa;
    void junta<T extends Object>(
      Iterable<T> l,
      double Function(T) em,
      int Function(T) peso,
      ItemDoLetreiro? Function(T) item,
    ) {
      for (final x in l) {
        if (em(x) <= _ate || !_ditos.add(x)) continue;
        final v = item(x);
        if (v != null) _espera.add(FatoDoMercado(em(x), peso(x), v));
      }
    }

    junta(
      p.avisos.reversed.take(12),
      (a) => a.em,
      (_) => 3,
      (a) => a.a == kJogador || a.b == kJogador ? _doAviso(a) : null,
    );
    junta(e.eventos, (x) => x.em, (_) => 3, _daDivida);
    junta(
      e.eventosMercado.reversed.take(12),
      (x) => x.em,
      (x) => x.tipo == TipoEventoMercado.nova ? 2 : 3,
      (x) => trocas && x.tipo == TipoEventoMercado.nova ? null : _doEvento(x),
    );
    junta(
      b.noticias,
      (n) => n.em,
      (n) => switch (n.tipo) {
        TipoNoticia.acordoRompido || TipoNoticia.dividendos => 3,
        _ => n.faccao == kJogador ? 3 : 2,
      },
      _daNoticia,
    );
    junta(
      b.encomendas,
      (x) => x.expira - NumerosBolsa.prazoEncomenda,
      (_) => 2,
      (x) => trocas ? null : _daEncomenda(x),
    );
    junta(
      b.negocios,
      (n) => n.em,
      (_) => 1,
      (n) => bolsa && n.de != kJogador ? _doNegocio(n) : null,
    );
    junta(
      e.fechadas,
      (t) => t.em,
      (_) => 1,
      (t) =>
          trocas && t.de != kJogador && t.com != kJogador ? _daTroca(t) : null,
    );
    if (_ditos.length > 400) {
      _ditos.clear();
      _ate = p.tempo;
    }
  }

  static Widget _texto(String t, [Color cor = kB70]) => Text(
    t,
    style: estiloJogo(13, cor: cor, peso: FontWeight.w800),
  );
  static const _vao = SizedBox(width: 5);

  ItemDoLetreiro _doAviso(Aviso a) {
    final guerra = a.tipo == TipoAviso.guerra, t = textoDoAviso(a);
    return ItemDoLetreiro([
      Icon(
        guerra ? Icons.local_fire_department : Icons.handshake,
        size: 17,
        color: guerra ? kDesce : kAzulAlianca,
      ),
      _vao,
      _texto(t, guerra ? kDesce : Colors.white),
    ], t);
  }

  ItemDoLetreiro _daDivida(EventoEconomia x) {
    final t = textoDoEventoEco(x), paga = x.tipo == EventoDivida.paga;
    return ItemDoLetreiro([
      Icon(Icons.account_balance, size: 16, color: paga ? kSobe : kDesce),
      _vao,
      _texto(t, paga ? kSobe : kDesce),
    ], t);
  }

  ItemDoLetreiro _doEvento(EventoMercado x) {
    final t = textoDoEventoMercado(x), o = x.proposta;
    final aceita = x.tipo == TipoEventoMercado.aceita;
    if (aceita || x.tipo == TipoEventoMercado.nova) {
      return ItemDoLetreiro(
        [
          EmblemaIcone(x.faccao, tamanho: 18),
          _vao,
          _Ficha(o.da.item, _qtdDaOferta(o.da), tamanho: 18, fonte: 13),
          const Icon(Icons.swap_horiz, size: 18, color: kB54),
          _Ficha(o.quer.item, _qtdDaOferta(o.quer), tamanho: 18, fonte: 13),
          _vao,
          Icon(
            aceita ? Icons.check : Icons.storefront,
            size: 16,
            color: aceita ? kSobe : kOuro,
          ),
        ],
        aceita
            ? t
            : '${nomeDe(x.faccao)} dão ${o.da} e querem ${o.quer}: veja na aba Trocas.',
        chave: 'letreiro_proposta',
      );
    }
    return ItemDoLetreiro([
      const Icon(Icons.storefront, size: 16, color: kOuro),
      _vao,
      _texto(t, Colors.white),
    ], t);
  }

  ItemDoLetreiro? _daNoticia(Noticia n) {
    final t = textoDaNoticia(p, n);
    switch (n.tipo) {
      case TipoNoticia.dividendos:
        return ItemDoLetreiro([
          const Icon(Icons.payments, size: 17, color: kSobe),
          _vao,
          _texto('Dividendos', Colors.white),
          _vao,
          _texto('+${_dinheiro(n.valor)}', kSobe),
        ], t);
      case TipoNoticia.acordoRompido:
        return ItemDoLetreiro([
          const Icon(Icons.handshake, size: 17, color: kDesce),
          _vao,
          _texto(t, kDesce),
        ], t);
      case TipoNoticia.conquista || TipoNoticia.descoberta:
        final pais = p.mundo.territorios[n.territorio!].nome;
        return ItemDoLetreiro(
          [
            if (n.tipo == TipoNoticia.conquista) ...[
              EmblemaIcone(n.faccao!, tamanho: 18),
              _vao,
              _texto('tomou $pais', Colors.white),
            ] else
              _texto('$pais: ${_achado(n.recurso!)}', Colors.white),
            const SizedBox(width: 7),
            Icon(
              iconeRecurso[n.recurso],
              size: 16,
              color: corRecurso[n.recurso],
            ),
            const SizedBox(width: 3),
            Movimento(n.valor, fonte: 13),
          ],
          t,
          chave: 'letreiro_${n.tipo.name}',
        );
      case TipoNoticia.normalizou || TipoNoticia.sobra:
        return ItemDoLetreiro([
          Icon(iconeRecurso[n.recurso], size: 16, color: corRecurso[n.recurso]),
          _vao,
          _texto(
            n.tipo == TipoNoticia.normalizou
                ? 'voltou ao normal'
                : 'sobrando no mundo',
          ),
        ], t);
    }
  }

  ItemDoLetreiro _daEncomenda(Encomenda x) => ItemDoLetreiro(
    [
      EmblemaIcone(x.de, tamanho: 18),
      _vao,
      _texto('paga', Colors.white),
      _vao,
      _texto('\$${x.paga}', kSobe),
      _vao,
      _texto('por ${x.qtd}', Colors.white),
      const SizedBox(width: 3),
      Icon(iconeRecurso[x.recurso], size: 16, color: corRecurso[x.recurso]),
    ],
    '${nomeDe(x.de)} pagam \$${x.paga} por ${x.qtd} de ${x.recurso.nome.toLowerCase()}: entregue na aba Trocas.',
  );

  ItemDoLetreiro _doNegocio(Negocio n) {
    final comprou = n.qtd > 0, e = n.empresa, r = n.recurso;
    final cor = comprou ? kSobe : kLaranja, q = n.qtd.abs();
    return ItemDoLetreiro(
      [
        EmblemaIcone(n.de, tamanho: 18),
        const SizedBox(width: 4),
        Icon(comprou ? Icons.shopping_cart : Icons.sell, size: 14, color: cor),
        const SizedBox(width: 3),
        _texto(e == null ? '$q' : '$q%', cor),
        const SizedBox(width: 4),
        if (e != null) ...[
          Icon(iconeEmpresa[e], size: 16, color: corEmpresa[e]),
          const SizedBox(width: 3),
          _texto(e.nome),
        ] else
          Icon(iconeRecurso[r], size: 16, color: corRecurso[r]),
      ],
      '${nomeDe(n.de)} ${comprou ? 'compraram' : 'venderam'} '
      '${e == null ? '$q de ${r!.nome.toLowerCase()}' : '$q% da ${e.nome}'}: '
      'o preço ${comprou ? 'subiu' : 'caiu'}.',
      chave: 'letreiro_negocio',
    );
  }

  ItemDoLetreiro _daTroca(TrocaFechada t) => ItemDoLetreiro(
    [
      EmblemaIcone(t.de, tamanho: 18),
      _vao,
      _Ficha(t.da.item, _qtdDaOferta(t.da), tamanho: 18, fonte: 13),
      const Icon(Icons.swap_horiz, size: 18, color: kB54),
      _Ficha(t.quer.item, _qtdDaOferta(t.quer), tamanho: 18, fonte: 13),
      _vao,
      EmblemaIcone(t.com, tamanho: 18),
    ],
    '${nomeDe(t.de)} deram ${t.da} a ${nomeDe(t.com)} e receberam ${t.quer}.',
    chave: 'letreiro_troca',
  );
}

/// O letreiro da Bolsa, como o de uma bolsa de verdade: corre da direita para a esquerda com o que acabou de
/// acontecer e, entre um fato e outro, as cotações que não estão na aba aberta. Para com o jogo parado; o
/// toque explica o que foi tocado.
class LetreiroDaBolsa extends StatefulWidget {
  const LetreiroDaBolsa({
    super.key,
    required this.partida,
    required this.relogio,
    required this.parado,
    required this.aba,
    required this.aoTocar,
  });

  final Partida partida;
  final ValueListenable<double> relogio;
  final bool Function() parado;
  final AbaDoMercado aba;
  final ValueChanged<String> aoTocar;

  /// Pixels por segundo.
  static const double velocidade = 46;

  @override
  State<LetreiroDaBolsa> createState() => _LetreiroDaBolsaState();
}

class _LetreiroDaBolsaState extends State<LetreiroDaBolsa> {
  final ScrollController _rolo = ScrollController();
  late final FatosDoMercado _fatos = FatosDoMercado(widget.partida);

  /// O que está no letreiro, pela ordem de entrada: cada um se decide na hora em que entra à direita.
  final Map<int, ItemDoLetreiro> _itens = {};
  late double _visto = widget.relogio.value;
  int _cota = 0, _fatosSeguidos = 0;

  Partida get p => widget.partida;

  @override
  void initState() {
    super.initState();
    widget.relogio.addListener(_andar);
  }

  @override
  void didUpdateWidget(LetreiroDaBolsa velho) {
    super.didUpdateWidget(velho);
    if (identical(velho.relogio, widget.relogio)) return;
    velho.relogio.removeListener(_andar);
    widget.relogio.addListener(_andar);
  }

  @override
  void dispose() {
    widget.relogio.removeListener(_andar);
    _rolo.dispose();
    super.dispose();
  }

  void _andar() {
    final dt = widget.relogio.value - _visto;
    _visto = widget.relogio.value;
    if (widget.parado() || !_rolo.hasClients) return;
    _rolo.jumpTo(_rolo.offset + dt * LetreiroDaBolsa.velocidade);
  }

  ItemDoLetreiro _item(int i) {
    final tem = _itens[i];
    if (tem != null) return tem;
    _itens.remove(i - 40);
    final aba = widget.aba;
    // dois fatos e uma cotação: o letreiro conta o que houve sem esconder os preços
    final f = _fatosSeguidos >= 2
        ? null
        : _fatos.proximo(
            bolsa: aba != AbaDoMercado.trocas,
            trocas: aba == AbaDoMercado.trocas,
          );
    _fatosSeguidos = f == null ? 0 : _fatosSeguidos + 1;
    return _itens[i] = f?.item ?? _cotacao(_cota++);
  }

  /// As cotações, em rodízio: as que não estão na aba aberta.
  ItemDoLetreiro _cotacao(int k) {
    final b = p.bolsa, aba = widget.aba;
    final tudo = <Enum>[
      if (aba != AbaDoMercado.bolsa) ...Recurso.values,
      if (aba != AbaDoMercado.investir) ...Empresa.values,
    ];
    final x = tudo[k % tudo.length];
    final (icone, cor, nome, preco, normal, v) = x is Recurso
        ? (
            iconeRecurso[x]!,
            corRecurso[x]!,
            x.nome,
            b.preco(x),
            x.base,
            b.variacaoDe(x),
          )
        : (
            iconeEmpresa[x as Empresa]!,
            corEmpresa[x]!,
            x.nome,
            p.precoDaAcao(x),
            NumerosBolsa.precoAcao,
            p.variacaoDaAcao(x),
          );
    return ItemDoLetreiro(
      [
        Icon(icone, size: 16, color: cor),
        const SizedBox(width: 4),
        Text(
          nome,
          style: estiloJogo(13, cor: kB70, peso: FontWeight.w700),
        ),
        const SizedBox(width: 5),
        Text(_centavos(preco), style: estiloJogo(13)),
        const SizedBox(width: 5),
        Movimento(v, fonte: 13),
      ],
      '$nome a ${_centavos(preco)}: ${_andou(v)}. O normal é \$${normal.round()}.',
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    height: 32,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: const Color(0x52000000),
      borderRadius: BorderRadius.circular(10),
    ),
    // as pontas somem aos poucos
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(10),
      gradient: const LinearGradient(
        colors: [
          Color(0xCC07162B),
          Color(0x0007162B),
          Color(0x0007162B),
          Color(0xCC07162B),
        ],
        stops: [0, 0.05, 0.95, 1],
      ),
    ),
    child: ListView.builder(
      controller: _rolo,
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      // cada item se decide ao entrar na tela, e não antes: o fato aparece assim que acontece
      scrollCacheExtent: const ScrollCacheExtent.pixels(0),
      itemBuilder: (_, i) {
        final x = _item(i);
        return GestureDetector(
          key: x.chave == null ? null : Key('${x.chave}_$i'),
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.aoTocar(x.explica),
          child: Padding(
            padding: const EdgeInsets.only(left: 12, right: 14),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white),
              child: Row(children: x.pecas),
            ),
          ),
        );
      },
    ),
  );
}

/// "subiu 4% no último minuto".
String _andou(double v) => v.abs() < kParado
    ? 'parado no último minuto'
    : '${v > 0 ? 'subiu' : 'caiu'} ${(v.abs() * 100).round()}% no último minuto';

// ---- o dinheiro ----

/// O dinheiro livre; o que acabou de entrar ou sair sobe ao lado dele e some.
class DinheiroVivo extends StatelessWidget {
  const DinheiroVivo({
    super.key,
    required this.valor,
    required this.mexeu,
    required this.em,
    required this.relogio,
  });

  final double valor;

  /// Quanto entrou (positivo) ou saiu por último, e quando, no [relogio].
  final double mexeu;
  final double em;
  final ValueListenable<double> relogio;

  static const double dura = 1.4;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Text(
        _dinheiro(valor),
        key: const Key('bolsa_dinheiro'),
        style: estiloJogo(17, cor: kVerdeClaro),
      ),
      if (mexeu != 0)
        Positioned(
          left: 2,
          top: 0,
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: relogio,
              builder: (_, filho) {
                final t = (relogio.value - em) / dura;
                if (t >= 1) return const SizedBox.shrink();
                return Transform.translate(
                  offset: Offset(0, -9 - 9 * Curves.easeOut.transform(t)),
                  child: Opacity(
                    opacity: (1.6 * (1 - t)).clamp(0.0, 1.0),
                    child: filho,
                  ),
                );
              },
              child: Text(
                _comSinal(mexeu.round()),
                key: const Key('dinheiro_mexeu'),
                style: estiloJogo(13, cor: mexeu > 0 ? kSobe : kDesce),
              ),
            ),
          ),
        ),
    ],
  );
}
