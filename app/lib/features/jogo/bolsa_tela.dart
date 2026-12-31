part of 'jogo_screen.dart';

// A Bolsa na tela (v0.34.0; regras em `game/bolsa.dart`): a janela do Mercado com três abas (Bolsa,
// Trocas, Investir) e a faixa de preços e notícias em cima do mapa.

/// Para que serve gastar o recurso.
String _efeitoDe(Recurso r) => switch (r) {
  Recurso.petroleo =>
    'aviões +${_pct(NumerosBolsa.fatorCombustivel - 1)} por ${NumerosBolsa.segundosCombustivel.round()} s',
  Recurso.alimentos => 'povo +${_pct(NumerosBolsa.povoPorUso)}',
  Recurso.minerios => 'evolução −${_pct(NumerosBolsa.descontoMinerios)}',
};

String _pct(double v) => '${(v * 100).round()}%';

/// "+18%", "−5%" ou "normal".
String _variacao(double indice) {
  final v = ((indice - 1) * 100).round();
  return v == 0
      ? 'normal'
      : v > 0
      ? '+$v%'
      : '−${-v}%';
}

Color _corVariacao(double indice) {
  final v = ((indice - 1) * 100).round();
  return v == 0
      ? kB70
      : v > 0
      ? kLaranja
      : kVerdeClaro;
}

/// Uma notícia em uma frase. Todas são fatos da partida.
String textoDaNoticia(Partida p, Noticia n) {
  final r = n.recurso?.nome.toLowerCase();
  switch (n.tipo) {
    case TipoNoticia.conquista:
      final quem = n.faccao == kJogador
          ? 'Você tomou'
          : '${nomeDe(n.faccao!)} tomaram';
      final pais = p.mundo.territorios[n.territorio!].nome;
      return '$quem $pais: $r +${_pct(n.valor)}';
    case TipoNoticia.normalizou:
      return '${n.recurso!.nome}: o preço voltou ao normal';
    case TipoNoticia.sobra:
      return 'Procura menor por $r: preço ${_pct(-n.valor)} abaixo do normal';
    case TipoNoticia.calote:
      return '${nomeDe(n.faccao!)} fora do jogo: seus títulos (${_dinheiro(n.valor)}) se perderam';
    case TipoNoticia.acordoRompido:
      return 'Acabou a paz: o acordo comercial com ${nomeDe(n.faccao!)} foi rompido';
  }
}

/// Em cima do mapa: a notícia por 7 s e, no resto do tempo, os três preços. O toque abre o Mercado.
class _FaixaBolsa extends StatelessWidget {
  const _FaixaBolsa({
    required this.partida,
    required this.repaint,
    required this.velocidade,
    required this.aoTocar,
  });

  final Partida partida;
  final Listenable repaint;
  final double Function() velocidade;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => Material(
    color: kHudFundo,
    shape: const StadiumBorder(side: BorderSide(color: kB24, width: 1.5)),
    child: InkWell(
      key: const Key('faixa_bolsa'),
      customBorder: const StadiumBorder(),
      onTap: aoTocar,
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: AnimatedBuilder(
          animation: repaint,
          builder: (context, _) {
            final b = partida.bolsa;
            final n = b.noticias.lastOrNull;
            if (n != null && (partida.tempo - n.em) / velocidade() < 7) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    n.recurso == null
                        ? Icons.campaign
                        : iconeRecurso[n.recurso],
                    size: 17,
                    color: n.recurso == null
                        ? kVermelho
                        : corRecurso[n.recurso],
                  ),
                  const SizedBox(width: 6),
                  Text(
                    textoDaNoticia(partida, n),
                    key: const Key('noticia'),
                    style: estiloJogo(12.5, peso: FontWeight.w800),
                  ),
                ],
              );
            }
            final resta = b.combustivelAte[kJogador] - partida.tempo;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final r in Recurso.values) ...[
                  if (r.index > 0) const SizedBox(width: 12),
                  Icon(iconeRecurso[r], size: 16, color: corRecurso[r]),
                  const SizedBox(width: 4),
                  Text(
                    _centavos(b.preco(r)),
                    style: estiloJogo(12.5, cor: _corVariacao(b.indice(r))),
                  ),
                ],
                if (resta > 0) ...[
                  const SizedBox(width: 12),
                  const Icon(Icons.speed, size: 16, color: kLaranja),
                  const SizedBox(width: 3),
                  Text(_mmss(resta), style: estiloJogo(12.5)),
                ],
              ],
            );
          },
        ),
      ),
    ),
  );
}

enum _Aba { bolsa, trocas, investir }

/// O Mercado do Economia: Bolsa (recursos), Trocas (as propostas de sempre) e Investir (títulos de
/// outras potências e acordos comerciais).
class _MercadoDialog extends StatefulWidget {
  const _MercadoDialog({required this.partida, this.guia = false});

  final Partida partida;

  /// Primeira compra guiada: ainda não comprou nada neste aparelho.
  final bool guia;

  @override
  State<_MercadoDialog> createState() => _MercadoDialogState();
}

class _MercadoDialogState extends State<_MercadoDialog> {
  _Aba _aba = _Aba.bolsa;
  String? _mensagem;
  bool _ok = true;

  Partida get p => widget.partida;

  void _fazer(RespostaBolsa r, String feito) => setState(() {
    _ok = r == RespostaBolsa.feito;
    _mensagem = _ok ? feito : _motivo(r);
  });

  static String _motivo(RespostaBolsa r) => switch (r) {
    RespostaBolsa.semDinheiro => 'Falta dinheiro para isso.',
    RespostaBolsa.armazemCheio =>
      'Armazém cheio: venda, use ou conquiste mais países.',
    RespostaBolsa.semEstoque => 'Você não tem o bastante.',
    RespostaBolsa.jaAtivo => 'Já está valendo.',
    RespostaBolsa.semEfeito => 'O povo já está cheio em todos os seus países.',
    RespostaBolsa.maximo => 'Você já chegou ao limite.',
    RespostaBolsa.emGuerra => 'Vocês estão em guerra: nada se negocia.',
    RespostaBolsa.mesmoRecurso =>
      'Vocês produzem mais a mesma coisa: não há o que trocar.',
    RespostaBolsa.aguarde =>
      'O último acordo acabou há pouco. Espere um pouco.',
    RespostaBolsa.atacando => 'Há aviões de ataque entre vocês.',
    RespostaBolsa.acabou || RespostaBolsa.feito => 'Não dá para fazer agora.',
  };

  @override
  Widget build(BuildContext context) {
    final n = propostasParaVoce(p);
    return JanelaJogo(
      icone: Icons.storefront,
      cor: kOuro,
      titulo: 'Mercado',
      largura: 900,
      chaveFechar: const Key('fechar_mercado'),
      rolar: _aba != _Aba.trocas,
      extra: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          children: [
            _pilula(_Aba.bolsa, 'Bolsa'),
            const SizedBox(width: 6),
            Badge(
              isLabelVisible: n > 0,
              label: Text('$n'),
              backgroundColor: kVermelho,
              child: _pilula(_Aba.trocas, 'Trocas'),
            ),
            const SizedBox(width: 6),
            _pilula(_Aba.investir, 'Investir'),
            const SizedBox(width: 12),
            Text(
              _dinheiro(p.dinheiroLivre(kJogador)),
              key: const Key('bolsa_dinheiro'),
              style: estiloJogo(17, cor: kVerdeClaro),
            ),
          ],
        ),
      ),
      corpo: switch (_aba) {
        _Aba.bolsa => _bolsa(),
        _Aba.trocas => _Trocas(partida: p),
        _Aba.investir => _investir(),
      },
      rodape: _aba == _Aba.trocas ? null : _rodape(),
    );
  }

  Widget _pilula(_Aba a, String texto) => ConstrainedBox(
    constraints: const BoxConstraints(minWidth: 84),
    child: IntrinsicWidth(
      child: PilulaJogo(
        key: Key('aba_${a.name}'),
        texto: texto,
        escolhida: _aba == a,
        aoTocar: () => setState(() {
          _aba = a;
          _mensagem = null;
        }),
      ),
    ),
  );

  /// Uma linha só, sempre no lugar: o resultado do último toque ou uma orientação curta.
  Widget _rodape() {
    final guia = widget.guia && p.bolsa.comprasDoJogador == 0;
    final lucro = p.resultadoNoMercado().round();
    return Row(
      children: [
        Expanded(
          child: Text(
            _mensagem ??
                (_aba == _Aba.investir
                    ? 'Título vale mais se a potência cresce e menos se ela encolhe. Ela eliminada, você perde tudo.'
                    : guia
                    ? 'Primeira compra: toque em Comprar. Se a guerra atingir um país que produz isso, o preço sobe; se atingir os outros, cai.'
                    : 'A guerra num país sobe o preço do que ele produz e derruba o dos outros. Dá para ganhar e para perder.'),
            key: const Key('bolsa_msg'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: estiloJogo(
              12.5,
              cor: _mensagem == null
                  ? (guia && _aba == _Aba.bolsa ? kLaranja : kB70)
                  : _ok
                  ? kVerdeClaro
                  : kLaranja,
              peso: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          lucro < 0 ? 'Prejuízo \$${-lucro}' : 'Lucro \$$lucro',
          key: const Key('bolsa_lucro'),
          style: estiloJogo(14, cor: lucro < 0 ? kLaranja : kVerdeClaro),
        ),
      ],
    );
  }

  // ---- Bolsa ----

  Widget _bolsa() {
    final noticias = p.bolsa.noticias.reversed.take(3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final r in Recurso.values) ...[
              if (r.index > 0) const SizedBox(width: 8),
              Expanded(child: _cartao(r)),
            ],
          ],
        ),
        for (final n in noticias)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              '${_mmss(p.tempo - n.em)} atrás · ${textoDaNoticia(p, n)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: estiloJogo(12, cor: kB70, peso: FontWeight.w600),
            ),
          ),
      ],
    );
  }

  Widget _cartao(Recurso r) {
    final b = p.bolsa, i = b.indice(r), tem = p.estoqueDe(kJogador, r);
    final cor = corRecurso[r]!;
    const lote = NumerosBolsa.lote;
    return Container(
      key: Key('recurso_${r.name}'),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: kB08,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kB12, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(iconeRecurso[r], color: cor, size: 20),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  r.nome,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: estiloJogo(14),
                ),
              ),
              Text(_variacao(i), style: estiloJogo(12.5, cor: _corVariacao(i))),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 40,
            child: CustomPaint(
              painter: GraficoPreco(b.historico[r.index], cor),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '${_centavos(b.preco(r))} · você tem $tem de ${p.armazemDe(kJogador)}',
              key: Key('estoque_${r.name}'),
              style: estiloJogo(12.5, peso: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 2),
          _seu(r, tem),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _acao(
                  'vender_${r.name}',
                  'Vender $lote',
                  _dinheiro(p.valorDoLote(r)),
                  kLaranja,
                  tem >= lote,
                  () {
                    final v = _dinheiro(p.valorDoLote(r));
                    _fazer(
                      p.venderRecurso(kJogador, r),
                      'Vendeu $lote de ${r.nome.toLowerCase()} por $v.',
                    );
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _acao(
                  'comprar_${r.name}',
                  'Comprar $lote',
                  _dinheiro(p.custoDoLote(r).ceilToDouble()),
                  kVerde,
                  p.podeComprar(kJogador, r) == RespostaBolsa.feito,
                  () => _fazer(
                    p.comprarRecurso(kJogador, r),
                    'Comprou $lote de ${r.nome.toLowerCase()}. O preço pode subir ou cair.',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _acao(
            'usar_${r.name}',
            'Usar ${NumerosBolsa.gasto(r)}',
            _efeitoDe(r),
            kAzul,
            p.podeUsar(kJogador, r) == RespostaBolsa.feito,
            () => _fazer(p.usarRecurso(kJogador, r), switch (r) {
              Recurso.petroleo =>
                'Os aviões que saírem nos próximos ${NumerosBolsa.segundosCombustivel.round()} s voam mais rápido.',
              Recurso.alimentos => 'O povo cresceu em todos os seus países.',
              Recurso.minerios => 'A sua próxima evolução sai mais barata.',
            }),
          ),
        ],
      ),
    );
  }

  /// Quanto custou o que você tem e o que daria vender agora: lucro em verde, prejuízo em vermelho.
  Widget _seu(Recurso r, int tem) {
    final b = p.bolsa, custo = b.custoMedio[r.index];
    final g = ((b.preco(r) * (1 - NumerosBolsa.taxa) - custo) * tem).round();
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        tem == 0
            ? 'nada no armazém'
            : 'custou ${_centavos(custo)} · ${g < 0 ? 'perdendo' : 'ganhando'} \$${g.abs()}',
        key: Key('resultado_${r.name}'),
        style: estiloJogo(
          12,
          cor: tem == 0
              ? kB54
              : g < 0
              ? const Color(0xFFFF8A80)
              : kVerdeClaro,
          peso: FontWeight.w800,
        ),
      ),
    );
  }

  /// Botão de duas linhas, sempre no lugar: apagado quando não dá, e o toque diz por quê.
  Widget _acao(
    String chave,
    String texto,
    String embaixo,
    Color cor,
    bool pode,
    VoidCallback aoTocar,
  ) => Material(
    color: cor.withValues(alpha: pode ? 1 : 0.28),
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      key: Key(chave),
      borderRadius: BorderRadius.circular(12),
      onTap: aoTocar,
      child: Container(
        height: 40,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            children: [
              Text(
                texto,
                style: estiloJogo(12.5, cor: pode ? Colors.white : kB70),
              ),
              Text(
                embaixo,
                style: estiloJogo(
                  11.5,
                  cor: pode ? Colors.white : kB70,
                  peso: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  // ---- Investir ----

  Widget _investir() {
    final vivos = [
      for (var f = 1; f < p.faccoes; f++)
        if (p.contagem[f] > 0) f,
    ];
    final meu = p.recursoPrincipal(kJogador)?.nome.toLowerCase() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text(
            'Rendendo ${_centavos(p.rendaDoMercado() * 60)} por minuto · você produz mais $meu · '
            'acordos ${p.bolsa.acordos.length} de ${NumerosBolsa.maxAcordos}',
            key: const Key('investir_topo'),
            style: estiloJogo(12.5, cor: kB70, peso: FontWeight.w700),
          ),
        ),
        for (final f in vivos) _potencia(f),
      ],
    );
  }

  Widget _potencia(int f) {
    final b = p.bolsa, tem = b.titulos[f], acordo = b.acordos.contains(f);
    final r = p.recursoPrincipal(f);
    final paises = p.contagem[f];
    return Container(
      key: Key('potencia_$f'),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: kB08,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          _EmblemaMercado(f, aliado: p.aliados(kJogador, f)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${nomeDe(f)} · $paises ${paises == 1 ? 'país' : 'países'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: estiloJogo(13),
                ),
                Text(
                  '${tem == 0
                      ? 'sem títulos'
                      : tem == 1
                      ? '1 título'
                      : '$tem títulos'} · produz ${r?.nome.toLowerCase() ?? '-'}',
                  key: Key('titulos_$f'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: estiloJogo(11.5, cor: kB70, peso: FontWeight.w700),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 92,
            child: _acao(
              'vender_titulo_$f',
              'Vender título',
              _dinheiro(p.valorDoTitulo(f) * (1 - NumerosBolsa.taxaTitulo)),
              kLaranja,
              tem > 0 && !p.emGuerra(kJogador, f),
              () => _fazer(p.venderTitulo(f), 'Título vendido.'),
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 92,
            child: _acao(
              'comprar_titulo_$f',
              'Comprar título',
              _dinheiro(p.valorDoTitulo(f).ceilToDouble()),
              kVerde,
              p.podeInvestir(f) == RespostaBolsa.feito,
              () => _fazer(
                p.comprarTitulo(f),
                'Título comprado: ele vale mais quanto mais países ${nomeDe(f)} tiverem.',
              ),
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 116,
            child: _acao(
              'acordo_$f',
              acordo ? 'Encerrar acordo' : 'Fechar acordo',
              '+${_dinheiro(p.rendaDoAcordo(f) * 60)}/min cada',
              acordo ? kAzulAlianca : kAzul,
              acordo || p.podeAcordo(f) == RespostaBolsa.feito,
              () {
                if (acordo) {
                  p.encerrarAcordo(f);
                  _fazer(RespostaBolsa.feito, 'Acordo encerrado.');
                } else {
                  _fazer(
                    p.fecharAcordo(f),
                    'Acordo fechado: os dois ganham enquanto houver paz.',
                  );
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// O preço de um recurso nos últimos 3 min, com a linha do preço normal.
class GraficoPreco extends CustomPainter {
  GraficoPreco(List<double> historico, this.cor) : pontos = List.of(historico);

  final List<double> pontos;
  final Color cor;

  @override
  void paint(Canvas canvas, Size size) {
    final alto = math.max(1.3, pontos.fold(0.0, math.max));
    final baixo = math.min(0.8, pontos.fold(9.0, math.min));
    double y(double v) => size.height * (alto - v) / (alto - baixo);
    final normal = Paint()
      ..color = kB24
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawLine(
        Offset(x, y(1)),
        Offset(math.min(x + 4, size.width), y(1)),
        normal,
      );
    }
    if (pontos.length < 2) return;
    final dx = size.width / (pontos.length - 1);
    final linha = Path()..moveTo(0, y(pontos.first));
    for (var k = 1; k < pontos.length; k++) {
      linha.lineTo(dx * k, y(pontos[k]));
    }
    final area = Path.from(linha)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas
      ..drawPath(area, Paint()..color = cor.withValues(alpha: 0.18))
      ..drawPath(
        linha,
        Paint()
          ..color = cor
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 2.2,
      );
  }

  @override
  bool shouldRepaint(GraficoPreco o) => true;
}
