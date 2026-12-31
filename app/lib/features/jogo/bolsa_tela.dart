part of 'jogo_screen.dart';

// A Bolsa na tela (v0.34.0; regras em `game/bolsa.dart`): a janela do Mercado com três abas (Bolsa,
// Trocas, Investir) e o botão dela na linha do alto, com os preços. As notícias e a encomenda na mesa vão
// na linha de mensagens, embaixo (v0.36.0). Desde a v0.37.0 (pedido do dono: "há muita informação
// escrita"), cada coisa ocupa uma linha só, com ícone no lugar de palavra; o toque explica.

String _pct(double v) => '${(v * 100).round()}%';

/// "1.012": o que há no mundo, com o ponto do milhar.
String _milhar(int v) =>
    v < 1000 ? '$v' : '${v ~/ 1000}.${(v % 1000).toString().padLeft(3, '0')}';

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

/// O que se acha numa descoberta.
String _achado(Recurso r) => switch (r) {
  Recurso.petroleo => 'novo poço',
  Recurso.alimentos => 'nova lavoura',
  Recurso.minerios => 'nova mina',
};

/// Uma notícia em uma frase. Todas são fatos da partida.
String textoDaNoticia(Partida p, Noticia n) {
  final r = n.recurso?.nome.toLowerCase();
  switch (n.tipo) {
    case TipoNoticia.descoberta:
      final pais = p.mundo.territorios[n.territorio!].nome;
      return '$pais: ${_achado(n.recurso!)}, $r −${_pct(-n.valor)}';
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
    case TipoNoticia.acordoRompido:
      final quem = nomeDe(n.faccao!);
      return switch (n.valor) {
        1 => 'Você atacou $quem: o acordo comercial acabou',
        2 => '$quem atacaram você: o acordo comercial acabou',
        3 => '$quem fora do jogo: o acordo comercial acabou',
        _ => 'Guerra com $quem: o acordo comercial acabou',
      };
  }
}

/// A notícia que merece a linha de mensagens: a que mexeu bastante no preço ou é com o jogador. Das outras,
/// a última aparece no rodapé da aba Bolsa (medido: com todas, a linha não parava quieta).
bool noticiaNaLinha(Noticia n) => switch (n.tipo) {
  TipoNoticia.normalizou => false,
  TipoNoticia.conquista || TipoNoticia.sobra => n.valor.abs() >= 0.15,
  TipoNoticia.descoberta || TipoNoticia.acordoRompido => true,
};

/// A notícia na linha de mensagens; o toque abre a Bolsa. Quem tem o recurso vê logo que é com ele.
Recado recadoDaNoticia(Partida p, Noticia n, VoidCallback aoTocar) {
  final tem = n.recurso == null ? 0 : p.estoqueDe(kJogador, n.recurso!);
  return Recado(
    textoDaNoticia(p, n),
    chave: 'noticia',
    icone: n.recurso == null ? Icons.campaign : iconeRecurso[n.recurso],
    corIcone: n.recurso == null ? kVermelho : corRecurso[n.recurso]!,
    destaque: n.tipo == TipoNoticia.descoberta && n.faccao == kJogador
        ? 'é seu'
        : tem >= NumerosBolsa.lote
        ? 'você tem $tem'
        : null,
    vez: n.recurso == null
        ? Vez.urgente
        : tem >= NumerosBolsa.lote
        ? Vez.seu
        : Vez.outros,
    aoTocar: aoTocar,
  );
}

/// A encomenda que você já pode entregar: fica na linha de mensagens enquanto está na mesa.
Encomenda? encomendaParaEntregar(Partida p) => p.bolsa.encomendas
    .where((x) => p.podeEntregar(x) == RespostaBolsa.feito)
    .firstOrNull;

/// A encomenda na linha de mensagens; o toque abre as Trocas.
Recado recadoDaEncomenda(Partida p, Encomenda x, VoidCallback aoTocar) {
  final da = p.podeEntregar(x) == RespostaBolsa.feito;
  return Recado(
    '${nomeDe(x.de)} pagam \$${x.paga} por ${x.qtd} de ${x.recurso.nome.toLowerCase()}',
    chave: 'faixa_encomenda',
    icone: iconeRecurso[x.recurso],
    corIcone: corRecurso[x.recurso]!,
    destaque: da
        ? 'toque para entregar'
        : 'você tem ${p.estoqueDe(kJogador, x.recurso)}',
    fundo: da ? const Color(0xE61E7A48) : const Color(0xE67A5600),
    vez: Vez.seu,
    segundos: 6,
    vale: () => p.bolsa.encomendas.contains(x),
    aoTocar: aoTocar,
  );
}

/// O botão do Mercado, na linha do alto (v0.36.0, pedido do dono: os preços na mesma linha, e não embaixo):
/// a loja com o número do que querem de você, os três preços e quanto vale o seu armazém. O recurso que
/// está valendo mostra, no lugar do preço, quanto falta. [chamar] acende (primeira compra).
class _BotaoMercado extends StatelessWidget {
  const _BotaoMercado({
    required this.partida,
    required this.repaint,
    required this.chamar,
    required this.aoTocar,
  });

  final Partida partida;
  final Listenable repaint;
  final bool chamar;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: repaint,
    builder: (context, _) {
      final n = propostasParaVoce(partida);
      return Semantics(
        button: true,
        label: 'Mercado',
        child: PilulaBarra(
          chave: 'mercado',
          aoTocar: aoTocar,
          fundo: chamar ? kHudAtivo : kHudFundo,
          realce: chamar ? kLaranja : null,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Badge(
                isLabelVisible: n > 0,
                label: Text('$n'),
                backgroundColor: kLaranja,
                textColor: kTinta,
                child: Icon(
                  Icons.storefront,
                  size: 24,
                  color: aoTocar == null ? kB54 : Colors.white,
                ),
              ),
              for (final r in Recurso.values) ...[
                SizedBox(width: r.index == 0 ? 11 : 8),
                Icon(iconeRecurso[r], size: 16, color: corRecurso[r]),
                const SizedBox(width: 3),
                _precoOuFalta(r),
              ],
              // o que o seu armazém vale agora: dinheiro parado até você vender ou usar
              const SizedBox(width: 9),
              const Icon(Icons.inventory_2, size: 15, color: kB70),
              const SizedBox(width: 3),
              Text(
                _dinheiro(partida.valorDoArmazem(kJogador)),
                key: const Key('faixa_armazem'),
                style: estiloJogo(12.5),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _precoOuFalta(Recurso r) {
    final b = partida.bolsa, falta = partida.restaDoUso(kJogador, r);
    final vale = falta > 0
        ? _mmss(falta)
        : r == Recurso.minerios && b.desconto[kJogador]
        ? '−${_pct(NumerosBolsa.descontoMinerios)}'
        : null;
    if (vale == null) {
      return Text(
        _centavos(b.preco(r)),
        style: estiloJogo(12.5, cor: _corVariacao(b.indice(r))),
      );
    }
    return Container(
      key: Key('valendo_${r.name}'),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: kAzul,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(vale, style: estiloJogo(12.5)),
    );
  }
}

enum _Aba { bolsa, trocas, investir }

/// O Mercado do Economia: Bolsa (recursos), Trocas (as propostas de sempre) e Investir (ações de empresas
/// e acordos comerciais).
class _MercadoDialog extends StatefulWidget {
  const _MercadoDialog({
    required this.partida,
    this.guia = false,
    this.aba = _Aba.bolsa,
  });

  final Partida partida;

  /// A aba em que abre.
  final _Aba aba;

  /// Primeira compra guiada: ainda não comprou nada neste aparelho.
  final bool guia;

  @override
  State<_MercadoDialog> createState() => _MercadoDialogState();
}

class _MercadoDialogState extends State<_MercadoDialog> {
  late _Aba _aba = widget.aba;

  /// Lotes por toque: 1, 5 ou todos os que der (o lote é de 10 nos recursos e de 5% nas ações).
  int _lotes = 1;
  static const _todos = 999;
  String? _mensagem;
  bool _ok = true;

  /// O acordo que o próximo toque encerra (o primeiro só avisa).
  int? _encerrar;

  Partida get p => widget.partida;

  void _dizer(String texto, {bool ok = false}) => setState(() {
    _ok = ok;
    _mensagem = texto;
    _encerrar = null;
  });

  void _fazer(RespostaBolsa r, String feito, {String? falta}) =>
      r == RespostaBolsa.feito
      ? _dizer(feito, ok: true)
      : _dizer(r == RespostaBolsa.semEstoque && falta != null ? falta : _motivo(r));

  static String _motivo(RespostaBolsa r) => switch (r) {
    RespostaBolsa.semDinheiro => 'Falta dinheiro.',
    RespostaBolsa.armazemCheio => 'Armazém cheio: venda ou use.',
    RespostaBolsa.semEstoque => 'Você não tem o bastante.',
    RespostaBolsa.jaAtivo => 'Já está valendo.',
    RespostaBolsa.maximo => 'No máximo ${NumerosBolsa.maxAcordos} acordos.',
    RespostaBolsa.esgotado => 'Acabou o que havia à venda: espere um pouco.',
    RespostaBolsa.antimonopolio =>
      'Lei antimonopólio: no máximo ${NumerosBolsa.maximoPorPais}% de cada empresa.',
    RespostaBolsa.emGuerra => 'Vocês estão em guerra.',
    RespostaBolsa.mesmoRecurso => 'Vocês produzem a mesma coisa.',
    RespostaBolsa.aguarde => 'Ainda não: espere um pouco.',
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
            if (p.reservadoDinheiro(kJogador) > 0) ...[
              const SizedBox(width: 8),
              Tooltip(
                message: 'Reservado nas suas propostas da mesa',
                triggerMode: TooltipTriggerMode.tap,
                child: Row(
                  key: const Key('mercado_reserva'),
                  children: [
                    const Icon(Icons.lock, size: 15, color: kB70),
                    const SizedBox(width: 2),
                    Text(
                      '\$${p.reservadoDinheiro(kJogador)}',
                      style: estiloJogo(14, cor: kB70),
                    ),
                  ],
                ),
              ),
            ],
            if (_aba != _Aba.trocas) ...[
              const SizedBox(width: 14),
              _resultado(),
            ],
          ],
        ),
      ),
      corpo: switch (_aba) {
        _Aba.bolsa => _bolsa(),
        // cada toque lá muda o dinheiro mostrado aqui em cima
        _Aba.trocas => _Trocas(partida: p, aoMudar: () => setState(() {})),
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
          _encerrar = null;
        }),
      ),
    ),
  );

  /// O que o Mercado já deu a você, contando o que daria vender agora.
  Widget _resultado() {
    final v = p.resultadoNoMercado().round();
    final cor = v < 0 ? kLaranja : kVerdeClaro;
    return Tooltip(
      message: 'O que você ganhou ou perdeu no Mercado',
      triggerMode: TooltipTriggerMode.tap,
      child: Row(
        children: [
          Icon(
            v < 0 ? Icons.trending_down : Icons.trending_up,
            size: 18,
            color: cor,
          ),
          const SizedBox(width: 3),
          Text(
            _comSinal(v),
            key: const Key('bolsa_lucro'),
            style: estiloJogo(14, cor: cor),
          ),
        ],
      ),
    );
  }

  /// Uma linha só, sempre no lugar: o resultado do último toque ou, sem ele, a última notícia (Bolsa) ou
  /// quanto rende o que é seu (Investir); à direita, quanto por toque.
  Widget _rodape() {
    final bolsa = _aba == _Aba.bolsa;
    final guia = widget.guia && bolsa && p.bolsa.comprasDoJogador == 0;
    final lote = bolsa ? NumerosBolsa.lote : NumerosBolsa.loteAcoes;
    final un = bolsa ? '' : '%';
    final texto =
        _mensagem ??
        (guia
            ? 'Primeira compra: toque em Comprar. Se a guerra chegar a quem produz, o preço sobe.'
            : !bolsa
            ? 'Rendendo ${_comSinal((p.rendaDoMercado() * 60).round())} por minuto'
            : null);
    return Row(
      children: [
        Expanded(
          child: texto == null
              ? _ultimaNoticia()
              : Text(
                  texto,
                  key: const Key('bolsa_msg'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: estiloJogo(
                    13,
                    cor: _mensagem == null
                        ? (guia ? kLaranja : kB70)
                        : _ok
                        ? kVerdeClaro
                        : kLaranja,
                    peso: FontWeight.w700,
                  ),
                ),
        ),
        for (final (lotes, nome) in [
          (1, '$lote$un'),
          (5, '${5 * lote}$un'),
          (_todos, 'Máx.'),
        ]) ...[
          const SizedBox(width: 6),
          SizedBox(
            width: 58,
            child: PilulaJogo(
              key: Key('lotes_$lotes'),
              texto: nome,
              altura: 36,
              escolhida: _lotes == lotes,
              aoTocar: () => setState(() => _lotes = lotes),
            ),
          ),
        ],
      ],
    );
  }

  /// Por que os preços andaram: "(símbolo) Moçambique (alimentos) +11%".
  Widget _ultimaNoticia() {
    final n = p.bolsa.noticias
        .where((n) => n.tipo != TipoNoticia.acordoRompido)
        .lastOrNull;
    if (n == null) return const SizedBox.shrink();
    final estilo = estiloJogo(12.5, cor: kB70, peso: FontWeight.w700);
    return FittedBox(
      key: const Key('bolsa_noticia'),
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        children: [
          Text(_mmss(p.tempo - n.em), style: estilo.copyWith(color: kB54)),
          const SizedBox(width: 8),
          if (n.tipo == TipoNoticia.conquista) ...[
            EmblemaIcone(n.faccao!, tamanho: 18),
            const SizedBox(width: 5),
            Text(
              'tomou ${p.mundo.territorios[n.territorio!].nome}',
              style: estilo,
            ),
            const SizedBox(width: 8),
          ] else if (n.tipo == TipoNoticia.descoberta) ...[
            Text(
              '${p.mundo.territorios[n.territorio!].nome}: ${_achado(n.recurso!)}',
              style: estilo,
            ),
            const SizedBox(width: 8),
          ],
          Icon(iconeRecurso[n.recurso], size: 16, color: corRecurso[n.recurso]),
          const SizedBox(width: 3),
          Text(
            n.tipo == TipoNoticia.normalizou
                ? 'voltou ao normal'
                : _variacao(1 + n.valor),
            style: estilo.copyWith(color: _corVariacao(1 + n.valor)),
          ),
        ],
      ),
    );
  }

  // ---- Bolsa ----

  Widget _bolsa() {
    // o gráfico fica com a altura que sobra da tela
    final altura = (MediaQuery.sizeOf(context).height - 312).clamp(26.0, 90.0);
    return Row(
      children: [
        for (final r in Recurso.values) ...[
          if (r.index > 0) const SizedBox(width: 8),
          Expanded(child: _cartao(r, altura)),
        ],
      ],
    );
  }

  Widget _cartao(Recurso r, double alturaGrafico) {
    final b = p.bolsa, i = b.indice(r), tem = p.estoqueDe(kJogador, r);
    final cor = corRecurso[r]!, cabe = p.armazemDe(kJogador);
    const lote = NumerosBolsa.lote;
    // o botão mostra o que vai acontecer: até a quantidade escolhida, o que der agora
    final venda = p.contaDaVenda(kJogador, r, _lotes);
    final compra = p.contaDaCompra(kJogador, r, _lotes);
    final qv = math.max(1, venda.lotes) * lote;
    final qc = math.max(1, compra.lotes) * lote;
    final nome = r.nome.toLowerCase();
    final ha = b.aVenda(r).floor(), ganho = p.ganhoNoRecurso(r).round();
    final cheio = tem + lote > cabe;
    final negocios = b.negocios.reversed
        .where((n) => n.recurso == r && n.de != kJogador)
        .take(2)
        .toList();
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
                flex: 4,
                child: Text(
                  r.nome,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: estiloJogo(14),
                ),
              ),
              Expanded(
                flex: 5,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(
                    children: [
                      Text(_centavos(b.preco(r)), style: estiloJogo(14)),
                      const SizedBox(width: 6),
                      Text(
                        _variacao(i),
                        style: estiloJogo(12.5, cor: _corVariacao(i)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: alturaGrafico,
            child: CustomPaint(
              // o último ponto é o preço de agora: comprar ou vender mexe na linha na hora
              painter: GraficoPreco([...b.historico[r.index], i], cor),
            ),
          ),
          const SizedBox(height: 5),
          // você: quanto tem e o que ganharia vendendo o que comprou; à direita, os últimos negócios dos
          // rivais
          SizedBox(
            height: 18,
            child: Row(
              children: [
                Expanded(
                  child: _toque(
                    () => _dizer(_armazemPorExtenso(tem, cabe, ganho), ok: true),
                    _linha(Alignment.centerLeft, [
                      const Icon(Icons.inventory_2, size: 15, color: kB70),
                      const SizedBox(width: 5),
                      Text(
                        '$tem',
                        key: Key('estoque_${r.name}'),
                        style: estiloJogo(
                          14,
                          cor: cheio ? kLaranja : Colors.white,
                        ),
                      ),
                      if (cheio) ...[
                        const SizedBox(width: 5),
                        Text('cheio', style: estiloJogo(12, cor: kLaranja)),
                      ],
                      if (ganho != 0) ...[
                        const SizedBox(width: 8),
                        _ganho(r, ganho),
                      ],
                    ]),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _toque(
                    () => _dizer(_negociosPorExtenso(negocios), ok: true),
                    _linha(Alignment.centerRight, [
                      for (final (k, n) in negocios.indexed) ...[
                        if (k > 0) const SizedBox(width: 7),
                        _negocio(n),
                      ],
                    ]),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          // o mundo inteiro numa barra: o que você guarda, o que cada rival guarda (na cor dele) e o que
          // está à venda, com o número
          _toque(
            () => _dizer(_mundoPorExtenso(r, ha), ok: true),
            Row(
              children: [
                const Icon(Icons.public, size: 15, color: kB70),
                const SizedBox(width: 5),
                Expanded(
                  child: SizedBox(
                    height: 18,
                    child: CustomPaint(
                      key: Key('mundo_${r.name}'),
                      painter: _Partes(
                        [for (final e in b.estoque) e[r.index]],
                        b.estoque.fold(b.aVenda(r), (s, e) => s + e[r.index]),
                        resto: cor.withValues(alpha: 0.38),
                      ),
                      child: Center(
                        child: Text(
                          _milhar(ha),
                          key: Key('a_venda_${r.name}'),
                          style: estiloJogo(12.5),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _acao(
                  'vender_${r.name}',
                  'Vender $qv',
                  _dinheiro(venda.lotes == 0 ? p.valorDoLote(r) : venda.valor),
                  kLaranja,
                  venda.lotes > 0,
                  () {
                    var x = p.venderRecurso(kJogador, r);
                    for (var k = 1; k < venda.lotes; k++) {
                      x = p.venderRecurso(kJogador, r);
                    }
                    _fazer(
                      x,
                      'Vendeu $qv de $nome por ${_dinheiro(venda.valor)}.',
                    );
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _acao(
                  'comprar_${r.name}',
                  'Comprar $qc',
                  _dinheiro(
                    (compra.lotes == 0 ? p.custoDoLote(r) : compra.valor)
                        .ceilToDouble(),
                  ),
                  kVerde,
                  compra.lotes > 0,
                  () {
                    var x = p.comprarRecurso(kJogador, r);
                    for (var k = 1; k < compra.lotes; k++) {
                      x = p.comprarRecurso(kJogador, r);
                    }
                    _fazer(
                      x,
                      'Comprou $qc de $nome por ${_dinheiro(compra.valor.ceilToDouble())}.',
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _usar(r),
        ],
      ),
    );
  }

  /// O toque explica, no rodapé.
  Widget _toque(VoidCallback aoTocar, Widget filho) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: aoTocar,
    child: filho,
  );

  /// Coisas numa linha só, encolhidas se não couberem.
  Widget _linha(Alignment lado, List<Widget> coisas) => SizedBox.expand(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: lado,
      child: Row(children: coisas),
    ),
  );

  Widget _ganho(Recurso r, int g) => Text(
    _comSinal(g),
    key: Key('resultado_${r.name}'),
    style: estiloJogo(13, cor: g < 0 ? _vermelhoClaro : kVerdeClaro),
  );

  static const _vermelhoClaro = Color(0xFFFF8A80);

  /// Um negócio de um rival: o símbolo, o carrinho (comprou) ou a etiqueta (vendeu), nas cores dos botões, e
  /// quanto.
  Widget _negocio(Negocio n) {
    final cor = n.qtd > 0 ? kVerdeClaro : kLaranja;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        EmblemaIcone(n.de, tamanho: 16),
        const SizedBox(width: 3),
        Icon(n.qtd > 0 ? Icons.shopping_cart : Icons.sell, size: 12, color: cor),
        const SizedBox(width: 2),
        Text('${n.qtd.abs()}', style: estiloJogo(12, cor: cor)),
      ],
    );
  }

  // o que cada linha do cartão diz por extenso, no toque
  String _armazemPorExtenso(int tem, int cabe, int ganho) =>
      'Seu armazém: $tem, e cabem $cabe. ${ganho == 0
          ? 'Cada país seu guarda mais ${NumerosBolsa.armazemPorPais}.'
          : 'Vendendo agora o que comprou, você ${ganho > 0 ? 'ganha' : 'perde'} \$${ganho.abs()}.'}';

  String _negociosPorExtenso(List<Negocio> negocios) => negocios.isEmpty
      ? 'Nenhum rival comprou nem vendeu há pouco.'
      : [
          for (final n in negocios)
            '${nomeDe(n.de)} ${n.qtd > 0 ? 'compraram' : 'venderam'} ${n.qtd.abs()}.',
        ].join(' ');

  String _mundoPorExtenso(Recurso r, int ha) {
    final (dono, parte) = p.maiorDono(r);
    return 'À venda no mundo: ${_milhar(ha)}. Quanto menos, mais caro. '
        '${parte < 0.005 ? '' : 'Quem mais guarda: ${nomeDe(dono)}, ${_pct(parte)}.'}';
  }

  /// Usar, numa linha: quanto gasta, o que faz e por quanto tempo. Valendo, o botão esvazia com o tempo;
  /// depois, conta a espera.
  Widget _usar(Recurso r) {
    final gasto = p.gastoDe(kJogador, r), tem = p.estoqueDe(kJogador, r);
    final resta = p.restaDoUso(kJogador, r), espera = p.esperaDoUso(kJogador, r);
    final pode = p.podeUsar(kJogador, r) == RespostaBolsa.feito;
    final (dura, efeitos, feito) = switch (r) {
      Recurso.petroleo => (
        NumerosBolsa.segundosCombustivel,
        [(Icons.flight, '+${_pct(NumerosBolsa.fatorCombustivel - 1)}')],
        'Os aviões que saírem agora voam mais rápido.',
      ),
      Recurso.alimentos => (
        NumerosBolsa.segundosAlimento,
        [
          (Icons.groups, '+${_pct(NumerosBolsa.povoPorUso)}'),
          (Icons.attach_money, '+${_pct(NumerosBolsa.rendaAlimento)}'),
        ],
        'Mais povo nos seus países, e eles rendem mais.',
      ),
      Recurso.minerios => (
        0.0,
        [(Icons.upgrade, '−${_pct(NumerosBolsa.descontoMinerios)}')],
        'A próxima evolução sai mais barata.',
      ),
    };
    final comprado = r == Recurso.minerios && p.bolsa.desconto[kJogador];
    final vale = resta > 0 || comprado;
    final cor = pode || vale ? Colors.white : kB70;
    return Material(
      color: kAzul.withValues(alpha: pode ? 1 : 0.28),
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: Key('usar_${r.name}'),
        onTap: () => _fazer(
          p.usarRecurso(kJogador, r),
          falta: 'Usar gasta $gasto, e você tem $tem.',
          feito,
        ),
        child: SizedBox(
          height: 34,
          child: Stack(
            children: [
              if (vale)
                FractionallySizedBox(
                  widthFactor: comprado ? 1 : (resta / dura).clamp(0.0, 1.0),
                  child: Container(color: kAzul),
                ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        if (!vale) ...[
                          Text('Usar $gasto', style: estiloJogo(12.5, cor: cor)),
                          const SizedBox(width: 4),
                        ],
                        for (final (icone, valor) in efeitos) ...[
                          const SizedBox(width: 6),
                          Icon(icone, size: 16, color: cor),
                          const SizedBox(width: 2),
                          Text(valor, style: estiloJogo(12.5, cor: cor)),
                        ],
                        if (resta > 0 || espera > 0 || dura > 0) ...[
                          const SizedBox(width: 9),
                          Icon(
                            espera > 0 && resta <= 0
                                ? Icons.hourglass_bottom
                                : Icons.timer_outlined,
                            size: 14,
                            color: cor,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            resta > 0
                                ? _mmss(resta)
                                : espera > 0
                                ? _mmss(espera)
                                : '${dura.round()} s',
                            key: Key('tempo_${r.name}'),
                            style: estiloJogo(12.5, cor: cor),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Botão de uma linha, sempre no lugar: apagado quando não dá, e o toque diz por quê.
  Widget _acao(
    String chave,
    String texto,
    String valor,
    Color cor,
    bool pode,
    VoidCallback aoTocar, {
    double altura = 36,
  }) => Material(
    color: cor.withValues(alpha: pode ? 1 : 0.28),
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      key: Key(chave),
      borderRadius: BorderRadius.circular(12),
      onTap: aoTocar,
      child: Container(
        height: altura,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              Text(
                texto,
                style: estiloJogo(12.5, cor: pode ? Colors.white : kB70),
              ),
              const SizedBox(width: 6),
              Text(
                valor,
                style: estiloJogo(12.5, cor: pode ? Colors.white : kB70),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  // ---- Investir ----

  Widget _investir() {
    final tela = MediaQuery.sizeOf(context);
    // cinco empresas e os acordos cabem na tela deitada sem rolar
    final altura = ((tela.height - 204) / Empresa.values.length).clamp(
      32.0,
      44.0,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final e in Empresa.values) _empresa(e, altura, tela.width >= 760),
        const SizedBox(height: 2),
        _acordos(),
      ],
    );
  }

  /// Uma empresa numa linha: preço nos últimos minutos, de quem ela é, a sua parte e o que você ganharia
  /// vendendo. Tocar no nome diz do que ela vive.
  Widget _empresa(Empresa e, double altura, bool larga) {
    final b = p.bolsa, i = p.indiceDaAcao(e);
    final donos = b.acoes[e.index], tem = donos[kJogador];
    final cor = corEmpresa[e]!;
    final venda = p.contaVendendoAcoes(kJogador, e, _lotes);
    final compra = p.contaDasAcoes(kJogador, e, _lotes);
    final qv = math.max(1, venda.lotes) * NumerosBolsa.loteAcoes;
    final qc = math.max(1, compra.lotes) * NumerosBolsa.loteAcoes;
    final g = p.ganhoNasAcoes(e).round();
    return Container(
      key: Key('empresa_${e.name}'),
      height: altura,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: kB08,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _dizer(_empresaPorExtenso(e, donos), ok: true),
              child: Row(
                children: [
                  Icon(iconeEmpresa[e], size: 20, color: cor),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: larga ? 84 : 72,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(e.nome, style: estiloJogo(13)),
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (larga) ...[
                    Expanded(
                      flex: 5,
                      child: SizedBox(
                        height: altura - 14,
                        child: CustomPaint(
                          painter: GraficoPreco([
                            ...b.historicoAcoes[e.index],
                            i,
                          ], cor),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  SizedBox(
                    width: 42,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        _variacao(i),
                        key: Key('preco_${e.name}'),
                        style: estiloJogo(12.5, cor: _corVariacao(i)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 5,
                    child: CustomPaint(
                      key: Key('donos_${e.name}'),
                      size: const Size(double.infinity, 14),
                      painter: _Partes([
                        for (final d in donos) d.toDouble(),
                      ], 100),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 76,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: tem == 0
                          ? const SizedBox(height: 14)
                          : Row(
                              children: [
                                Text(
                                  '$tem%',
                                  key: Key('suas_${e.name}'),
                                  style: estiloJogo(13),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  g == 0 ? '\$0' : _comSinal(g),
                                  style: estiloJogo(
                                    12.5,
                                    cor: g < 0 ? _vermelhoClaro : kVerdeClaro,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: larga ? 112 : 92,
            child: _acao(
              'vender_acoes_${e.name}',
              'Vender $qv%',
              _dinheiro(
                venda.lotes == 0
                    ? p.precoDaAcao(e) *
                          NumerosBolsa.loteAcoes *
                          (1 - NumerosBolsa.taxa)
                    : venda.valor,
              ),
              kLaranja,
              venda.lotes > 0,
              altura: altura - 6,
              () {
                var x = p.venderAcoes(kJogador, e);
                for (var k = 1; k < venda.lotes; k++) {
                  x = p.venderAcoes(kJogador, e);
                }
                _fazer(
                  x,
                  'Vendeu $qv% da ${e.nome} por ${_dinheiro(venda.valor)}.',
                );
              },
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: larga ? 122 : 98,
            child: _acao(
              'comprar_acoes_${e.name}',
              'Comprar $qc%',
              _dinheiro(
                (compra.lotes == 0
                        ? p.precoDaAcao(e) *
                              NumerosBolsa.loteAcoes *
                              (1 + NumerosBolsa.taxa)
                        : compra.valor)
                    .ceilToDouble(),
              ),
              kVerde,
              compra.lotes > 0,
              altura: altura - 6,
              () {
                var x = p.comprarAcoes(kJogador, e);
                for (var k = 1; k < compra.lotes; k++) {
                  x = p.comprarAcoes(kJogador, e);
                }
                x == RespostaBolsa.esgotado
                    ? _dizer('Todas as ações da ${e.nome} já têm dono.')
                    : _fazer(
                        x,
                        'Comprou $qc% da ${e.nome} por ${_dinheiro(compra.valor.ceilToDouble())}.',
                      );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Do que a empresa vive, quanto paga e de quem ela é, no toque.
  String _empresaPorExtenso(Empresa e, List<int> donos) {
    final paga = p.dividendoDa(e) * NumerosBolsa.loteAcoes * 60;
    final quem = [
      for (var f = 0; f < donos.length; f++)
        if (donos[f] > 0)
          '${f == kJogador ? 'você' : nomeDe(f)} ${donos[f]}%',
    ];
    return '${e.nome}: ${e.porque}. ${NumerosBolsa.loteAcoes}% pagam '
        '${_centavos(paga)} por minuto.'
        '${quem.isEmpty ? '' : ' Donos: ${quem.join(', ')}.'}';
  }

  /// Acordos comerciais numa linha: um botão por potência, com o que custa abrir e o que rende por minuto.
  Widget _acordos() => SizedBox(
    height: 38,
    child: Row(
      children: [
        const SizedBox(width: 6),
        Tooltip(
          message: 'Acordos comerciais: os dois ganham enquanto houver paz',
          triggerMode: TooltipTriggerMode.tap,
          child: Row(
            children: [
              const Icon(Icons.handshake, size: 20, color: kAzulAlianca),
              const SizedBox(width: 5),
              Text(
                '${p.bolsa.acordos.length}/${NumerosBolsa.maxAcordos}',
                key: const Key('acordos_quantos'),
                style: estiloJogo(13),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var f = 1; f < p.faccoes; f++)
                  if (p.contagem[f] > 0) _acordo(f),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _acordo(int f) {
    final tem = p.bolsa.acordos.contains(f);
    final pode = tem || p.podeAcordo(f) == RespostaBolsa.feito;
    final cor = pode ? Colors.white : kB54;
    final rende = '+${_dinheiro(p.rendaDoAcordo(f) * 60)}/min';
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Material(
        color: tem ? kAzul : kB12,
        shape: StadiumBorder(
          side: BorderSide(color: pode ? kAzulAlianca : kB12, width: 1.5),
        ),
        child: InkWell(
          key: Key('acordo_$f'),
          customBorder: const StadiumBorder(),
          onTap: () => _tocarAcordo(f),
          child: Container(
            height: 34,
            padding: const EdgeInsets.fromLTRB(5, 0, 10, 0),
            child: Row(
              children: [
                _EmblemaMercado(
                  f,
                  aliado: p.aliados(kJogador, f),
                  apagado: !pode,
                  tamanho: 22,
                ),
                const SizedBox(width: 3),
                if (tem)
                  const Icon(Icons.check, size: 16, color: Colors.white)
                else
                  Text(
                    '−${_dinheiro(p.custoDoAcordo(f).ceilToDouble())}',
                    style: estiloJogo(12, cor: pode ? kLaranja : kB54),
                  ),
                const SizedBox(width: 5),
                Text(rende, style: estiloJogo(12, cor: cor)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _tocarAcordo(int f) {
    if (!p.bolsa.acordos.contains(f)) {
      final custo = _dinheiro(p.custoDoAcordo(f).ceilToDouble());
      return _fazer(
        p.fecharAcordo(f),
        'Acordo com ${nomeDe(f)} por $custo: rende enquanto houver paz.',
      );
    }
    if (_encerrar == f) {
      p.encerrarAcordo(f);
      return _dizer('Acordo encerrado.', ok: true);
    }
    _dizer('Toque de novo para encerrar o acordo com ${nomeDe(f)}.');
    _encerrar = f;
  }
}

/// "+$12" ou "−$12".
String _comSinal(int v) => v < 0 ? '−\$${-v}' : '+\$$v';

/// Ícone e cor de cada empresa: as dos recursos usam os deles.
final Map<Empresa, IconData> iconeEmpresa = {
  for (final e in Empresa.values)
    e: e.recurso != null
        ? iconeRecurso[e.recurso]!
        : e == Empresa.aviacao
        ? Icons.flight
        : Icons.apartment,
};

final Map<Empresa, Color> corEmpresa = {
  for (final e in Empresa.values)
    e: e.recurso != null
        ? corRecurso[e.recurso]!
        : e == Empresa.aviacao
        ? const Color(0xFF8FC7FF)
        : const Color(0xFFD9B3FF),
};

/// Quem tem quanto de [total], numa barra: a sua parte primeiro (visível mesmo pequena), depois as dos
/// rivais, na cor de cada um; o [resto] está à venda.
class _Partes extends CustomPainter {
  _Partes(this.partes, this.total, {this.resto = kB12});

  final List<double> partes;
  final double total;
  final Color resto;

  @override
  void paint(Canvas canvas, Size size) {
    final tudo = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    canvas
      ..save()
      ..clipRRect(tudo)
      ..drawRect(Offset.zero & size, Paint()..color = resto);
    var x = 0.0;
    for (var f = 0; f < partes.length; f++) {
      if (partes[f] < 1) continue;
      final w = math.max(
        f == kJogador ? 6.0 : 0.0,
        size.width * partes[f] / total,
      );
      canvas.drawRect(
        Rect.fromLTWH(x, 0, math.max(0.5, w - 1), size.height),
        Paint()..color = Cores.cor(f),
      );
      x += w;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Partes o) =>
      o.total != total || o.resto != resto || !listEquals(o.partes, partes);
}

/// O preço de um recurso nos últimos 3 min, com a linha do preço normal.
class GraficoPreco extends CustomPainter {
  GraficoPreco(this.pontos, this.cor);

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
