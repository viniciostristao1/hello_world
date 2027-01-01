part of 'jogo_screen.dart';

// A Bolsa na tela (v0.34.0; regras em `game/bolsa.dart`): a janela do Mercado com três abas (Bolsa,
// Trocas, Investir) e o botão dela na linha do alto, com os preços. As notícias e a encomenda na mesa vão
// na linha de mensagens, embaixo (v0.36.0). Desde a v0.37.0 (pedido do dono: "há muita informação
// escrita"), cada coisa ocupa uma linha só, com ícone no lugar de palavra; o toque explica. Desde a v0.39.0
// o jogo segue andando com o Mercado aberto (as peças do movimento estão em `pregao.dart`).

String _pct(double v) => '${(v * 100).round()}%';

/// "1.012": o que há no mundo, com o ponto do milhar.
String _milhar(int v) =>
    v < 1000 ? '$v' : '${v ~/ 1000}.${(v % 1000).toString().padLeft(3, '0')}';

/// "+18%" ou "−5%".
String _sinalPct(double v) {
  final n = (v * 100).round();
  return n < 0 ? '−${-n}%' : '+$n%';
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
    case TipoNoticia.dividendos:
      return 'As suas empresas pagaram ${_dinheiro(n.valor)} de dividendos';
  }
}

/// A notícia que merece a linha de mensagens: a que mexeu bastante no preço ou é com o jogador. As outras
/// passam no letreiro do Mercado (medido: com todas, a linha não parava quieta).
bool noticiaNaLinha(Noticia n) => switch (n.tipo) {
  TipoNoticia.normalizou || TipoNoticia.dividendos => false,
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
/// a loja com o número do que querem de você, os três preços (com a seta do último minuto, e piscando quando
/// saltam) e quanto vale o seu armazém. O recurso que está valendo mostra, no lugar do preço, quanto falta.
/// [chamar] acende (primeira compra).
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
                SizedBox(width: r.index == 0 ? 11 : 5),
                Icon(iconeRecurso[r], size: 16, color: corRecurso[r]),
                _precoOuFalta(r),
              ],
              // o que o seu armazém vale agora: dinheiro parado até você vender ou usar
              const SizedBox(width: 7),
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
      final v = b.variacaoDe(r);
      return Pisca(
        valor: b.indice(r),
        salto: 0.04,
        child: Row(
          children: [
            Text(
              _centavos(b.preco(r)),
              style: estiloJogo(12.5, cor: corDoMovimento(v)),
            ),
            const SizedBox(width: 2),
            SetaDoPreco(v, lado: 7),
          ],
        ),
      );
    }
    return Container(
      key: Key('valendo_${r.name}'),
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: kAzul,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(vale, style: estiloJogo(12.5)),
    );
  }
}

enum AbaDoMercado { bolsa, trocas, investir }

/// O Mercado do Economia: Bolsa (recursos), Trocas (as propostas de sempre) e Investir (ações de empresas
/// e acordos comerciais). O jogo segue andando (v0.39.0): os preços, as propostas e as notícias mudam na
/// frente de quem olha. O ⏸ do alto para tudo, e o escudo acende quando vem ataque.
class _MercadoDialog extends StatefulWidget {
  const _MercadoDialog({
    required this.partida,
    required this.parado,
    required this.aoParar,
    this.guia = false,
    this.aba = AbaDoMercado.bolsa,
  });

  final Partida partida;

  /// O jogo está parado? E parar ou soltar.
  final bool Function() parado;
  final ValueChanged<bool> aoParar;

  /// A aba em que abre.
  final AbaDoMercado aba;

  /// Primeira compra guiada: ainda não comprou nada neste aparelho.
  final bool guia;

  @override
  State<_MercadoDialog> createState() => _MercadoDialogState();
}

class _MercadoDialogState extends State<_MercadoDialog>
    with SingleTickerProviderStateMixin {
  late AbaDoMercado _aba = widget.aba;

  /// Lotes por toque: 1, 5 ou todos os que der (o lote é de 10 nos recursos e de 5% nas ações).
  int _lotes = 1;
  static const _todos = 999;
  String? _mensagem;
  Color _corMensagem = Colors.white;

  /// O acordo que o próximo toque encerra (o primeiro só avisa).
  int? _encerrar;

  /// Segundos de verdade com a janela aberta: o letreiro e os gráficos andam por ele, quadro a quadro. Os
  /// números se refazem [_vezesPorSegundo] vezes por segundo.
  final ValueNotifier<double> _relogio = ValueNotifier(0);
  static const _vezesPorSegundo = 10;
  late final Ticker _ticker;
  Duration _ultimo = Duration.zero;
  double _refeito = 0;
  bool _viuParado = false;

  /// Até quando a [_mensagem] fica no lugar do letreiro.
  double _mensagemAte = 0;

  /// O último dinheiro que entrou ou saiu por um toque (ou pelos dividendos), e quando.
  double _mexeu = 0, _mexeuEm = 0;
  Noticia? _ultimaNoticia;

  final Map<Object, EscalaDoGrafico> _escalas = {};
  final GlobalKey _letreiro = GlobalKey();

  Partida get p => widget.partida;

  @override
  void initState() {
    super.initState();
    _ultimaNoticia = p.bolsa.noticias.lastOrNull;
    _ticker = createTicker(_aCadaQuadro)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _relogio.dispose();
    super.dispose();
  }

  void _aCadaQuadro(Duration t) {
    _relogio.value += (t - _ultimo).inMicroseconds / 1e6;
    _ultimo = t;
    final agora = _relogio.value, parado = widget.parado();
    final n = p.bolsa.noticias.lastOrNull;
    if (n != null && !identical(n, _ultimaNoticia)) {
      _ultimaNoticia = n;
      if (n.tipo == TipoNoticia.dividendos) _entrou(n.valor);
    }
    final passou = _mensagem != null && agora >= _mensagemAte;
    if (!passou &&
        parado == _viuParado &&
        (parado || agora - _refeito < 1 / _vezesPorSegundo)) {
      return;
    }
    _refeito = agora;
    _viuParado = parado;
    setState(() {
      if (!passou) return;
      _mensagem = null;
      _encerrar = null;
    });
  }

  /// Entrou (ou saiu) dinheiro: sobe ao lado do que você tem, no alto.
  void _entrou(double v) {
    _mexeu = v;
    _mexeuEm = _relogio.value;
  }

  /// A resposta a um toque fica no lugar do letreiro enquanto se lê.
  void _dizer(String texto, {bool ok = false, Color? cor}) => setState(() {
    _mensagem = texto;
    _corMensagem = cor ?? (ok ? kVerdeClaro : kLaranja);
    _mensagemAte = _relogio.value + math.max(4, texto.length * 0.07);
    _encerrar = null;
  });

  void _fazer(RespostaBolsa r, String feito, {String? falta}) =>
      r == RespostaBolsa.feito
      ? _dizer(feito, ok: true)
      : _dizer(
          r == RespostaBolsa.semEstoque && falta != null ? falta : _motivo(r),
        );

  /// Compra ou vende até [lotes] vezes [porLote] do que [oQue] diz. O jogo anda enquanto o dedo desce: a
  /// mensagem conta o que saiu de verdade, e não o que o botão prometia um instante antes.
  void _negociar(
    RespostaBolsa Function() um, {
    required int lotes,
    required int porLote,
    required String oQue,
    String? esgotado,
  }) {
    final antes = p.eco!.dinheiro[kJogador], lucro = p.bolsa.lucro;
    var x = um(), feitos = 0;
    while (x == RespostaBolsa.feito && ++feitos < lotes) {
      x = um();
    }
    if (feitos == 0) {
      return _dizer(
        x == RespostaBolsa.esgotado ? esgotado ?? _motivo(x) : _motivo(x),
      );
    }
    final v = p.eco!.dinheiro[kJogador] - antes;
    _entrou(v);
    Som.tocar(Efeito.moeda);
    _dizer(
      v < 0
          ? 'Comprou ${feitos * porLote}$oQue por ${_dinheiro((-v).ceilToDouble())}.'
          : 'Vendeu ${feitos * porLote}$oQue por ${_dinheiro(v)}${_lucroDaVenda(p.bolsa.lucro - lucro)}.',
      ok: true,
    );
  }

  /// "lucro de $8" ou "prejuízo de $5", do que foi comprado e vendido; nada se era produção sua.
  static String _lucroDaVenda(double v) => v.abs() < 0.5
      ? ''
      : v > 0
      ? ': lucro de \$${v.round()}'
      : ': prejuízo de \$${(-v).round()}';

  /// Mostra [janela] com o jogo parado, e volta como estava.
  Future<void> _comTudoParado(Future<void> Function() janela) async {
    final antes = widget.parado();
    widget.aoParar(true);
    await janela();
    if (mounted) widget.aoParar(antes);
  }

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
      acoes: [_botaoAtaque(), _botaoPausa()],
      rolar: _aba != AbaDoMercado.trocas,
      extra: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          children: [
            _pilula(AbaDoMercado.bolsa, 'Bolsa'),
            const SizedBox(width: 6),
            Badge(
              isLabelVisible: n > 0,
              label: Text('$n'),
              backgroundColor: kVermelho,
              child: _pilula(AbaDoMercado.trocas, 'Trocas'),
            ),
            const SizedBox(width: 6),
            _pilula(AbaDoMercado.investir, 'Investir'),
            const SizedBox(width: 12),
            DinheiroVivo(
              valor: p.dinheiroLivre(kJogador),
              mexeu: _mexeu,
              em: _mexeuEm,
              relogio: _relogio,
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
            const SizedBox(width: 14),
            _resultado(),
          ],
        ),
      ),
      corpo: switch (_aba) {
        AbaDoMercado.bolsa => _bolsa(),
        // cada toque lá muda o dinheiro mostrado aqui em cima
        AbaDoMercado.trocas => _Trocas(
          partida: p,
          relogio: _relogio,
          faixa: _faixa(),
          aoDizer: (t) => _dizer(t, cor: Colors.white),
          aoMexer: (v) {
            _entrou(v);
            Som.tocar(Efeito.moeda);
          },
          aoExplicar: _comTudoParado,
        ),
        AbaDoMercado.investir => _investir(),
      },
      rodape: _aba == AbaDoMercado.trocas ? null : _rodape(),
    );
  }

  /// ⏸ e ▶ do jogo aqui dentro: quem quer pensar com calma para tudo.
  Widget _botaoPausa() {
    final parado = widget.parado();
    return IconButton(
      key: const Key('mercado_pausar'),
      onPressed: () {
        widget.aoParar(!parado);
        setState(() {});
      },
      style: IconButton.styleFrom(
        backgroundColor: parado ? kLaranja : kB12,
        foregroundColor: parado ? kTinta : Colors.white,
      ),
      icon: Icon(parado ? Icons.play_arrow : Icons.pause),
      tooltip: parado ? 'Continuar' : 'Pausar',
    );
  }

  /// O escudo: apagado em paz; com ataque a caminho, fica vermelho e conta os segundos até o primeiro. O
  /// toque leva ao mapa.
  Widget _botaoAtaque() {
    final a = p.ataquesA(kJogador).firstOrNull;
    final pulso = 0.72 + 0.28 * math.sin(_relogio.value * 7);
    return IconButton(
      key: const Key('mercado_ataque'),
      onPressed: () => a == null
          ? _dizer('Nenhum ataque a caminho dos seus países.', ok: true)
          : Navigator.of(context).pop(),
      style: IconButton.styleFrom(
        backgroundColor: a == null ? kB08 : kVermelho.withValues(alpha: pulso),
        foregroundColor: a == null ? kB54 : Colors.white,
      ),
      icon: a == null
          ? const Icon(Icons.shield_outlined)
          : SizedBox.square(
              dimension: 24,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('${a.restante.ceil()}', style: estiloJogo(17)),
              ),
            ),
      tooltip: a == null ? 'Ataques' : 'Vem ataque: voltar ao mapa',
    );
  }

  Widget _pilula(AbaDoMercado a, String texto) => ConstrainedBox(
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

  /// O letreiro, sempre no lugar; a resposta ao último toque fica por cima dele enquanto se lê.
  Widget _faixa() {
    final guia =
        widget.guia &&
        _aba == AbaDoMercado.bolsa &&
        p.bolsa.comprasDoJogador == 0;
    final texto =
        _mensagem ??
        (guia
            ? 'Primeira compra: toque em Comprar. Se a guerra chegar a quem produz, o preço sobe.'
            : null);
    return SizedBox(
      height: 36,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          Visibility(
            visible: texto == null,
            maintainState: true,
            maintainAnimation: true,
            maintainSize: true,
            child: LetreiroDaBolsa(
              key: _letreiro,
              partida: p,
              relogio: _relogio,
              parado: widget.parado,
              aba: _aba,
              aoTocar: (t) => _dizer(t, cor: Colors.white),
            ),
          ),
          if (texto != null)
            Text(
              texto,
              key: const Key('bolsa_msg'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: estiloJogo(
                13,
                cor: _mensagem == null ? kLaranja : _corMensagem,
                peso: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }

  /// Uma linha só: em Investir, os dividendos que vão cair; o letreiro; e quanto por toque.
  Widget _rodape() {
    final bolsa = _aba == AbaDoMercado.bolsa;
    final lote = bolsa ? NumerosBolsa.lote : NumerosBolsa.loteAcoes;
    final un = bolsa ? '' : '%';
    return Row(
      children: [
        if (!bolsa) ...[_dividendos(), const SizedBox(width: 8)],
        Expanded(child: _faixa()),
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

  /// Quanto as suas ações já juntaram, e em quantos segundos cai na conta.
  Widget _dividendos() {
    final falta = math.max(0.0, p.bolsa.proximoDividendo - p.tempo);
    final junto = p.bolsa.aPagar[kJogador], tem = junto > 0;
    return _toque(
      () => _dizer(
        'Suas ações e acordos rendem ${_dinheiro(p.rendaDoMercado() * 60)} por minuto. '
        'Os dividendos caem na conta em ${_mmss(falta)}.',
        ok: true,
      ),
      SizedBox(
        key: const Key('dividendos'),
        width: 104,
        height: 36,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              Icon(Icons.payments, size: 18, color: tem ? kSobe : kB54),
              const SizedBox(width: 5),
              Text(
                '+${_dinheiro(junto)}',
                style: estiloJogo(14, cor: tem ? kSobe : kB54),
              ),
              const SizedBox(width: 7),
              Text(_mmss(falta), style: estiloJogo(12.5, cor: kB70)),
            ],
          ),
        ),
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
    final b = p.bolsa, tem = p.estoqueDe(kJogador, r);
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
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(r.nome, style: estiloJogo(14)),
                ),
              ),
              Expanded(
                flex: 5,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(
                    children: [
                      Pisca(
                        valor: b.indice(r),
                        child: Text(
                          _centavos(b.preco(r)),
                          key: Key('preco_${r.name}'),
                          style: estiloJogo(15),
                        ),
                      ),
                      const SizedBox(width: 3),
                      Movimento(b.variacaoDe(r), key: Key('andou_${r.name}')),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // o último ponto é o preço de agora: comprar ou vender mexe na linha na hora; o toque diz o que
          // está mexendo no preço
          _toque(
            () => _dizer(_precoPorExtenso(r), cor: Colors.white),
            SizedBox(
              height: alturaGrafico,
              child: RepaintBoundary(
                child: CustomPaint(
                  key: Key('grafico_${r.name}'),
                  painter: GraficoPreco(
                    () => curvaDoRecurso(p, r),
                    cor,
                    escala: _escalas[r] ??= EscalaDoGrafico(),
                    relogio: _relogio,
                    parado: widget.parado,
                  ),
                ),
              ),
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
                    () =>
                        _dizer(_armazemPorExtenso(tem, cabe, ganho), ok: true),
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
                  () => _negociar(
                    () => p.venderRecurso(kJogador, r),
                    lotes: venda.lotes,
                    porLote: lote,
                    oQue: ' de $nome',
                  ),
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
                  () => _negociar(
                    () => p.comprarRecurso(kJogador, r),
                    lotes: compra.lotes,
                    porLote: lote,
                    oQue: ' de $nome',
                  ),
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
        Icon(
          n.qtd > 0 ? Icons.shopping_cart : Icons.sell,
          size: 12,
          color: cor,
        ),
        const SizedBox(width: 2),
        Text('${n.qtd.abs()}', style: estiloJogo(12, cor: cor)),
      ],
    );
  }

  // o que cada linha do cartão diz por extenso, no toque

  /// "Petróleo (normal: $6): guerra nos produtores +12%, aviões no ar +5%, compras +2%." O preço de agora
  /// está no cartão.
  String _precoPorExtenso(Recurso r) {
    final q = p.porQueDoPreco(r);
    String? parte(double v, String sobe, String desce) =>
        v.abs() < 0.005 ? null : '${v > 0 ? sobe : desce} ${_sinalPct(v)}';
    final uso = r == Recurso.petroleo ? 'aviões no ar' : 'evoluções';
    final partes = [
      ?parte(q.producao, 'guerra nos produtores', 'menos procura'),
      ?parte(q.uso, uso, uso),
      ?parte(q.negocios, 'compras', 'vendas'),
    ];
    return '${r.nome} (normal: \$${r.base.round()}): '
        '${partes.isEmpty ? 'nada mexe no preço agora' : partes.join(', ')}.';
  }

  String _armazemPorExtenso(int tem, int cabe, int ganho) =>
      'Seu armazém: $tem, e cabem $cabe. ${ganho == 0 ? 'Cada país seu guarda mais ${NumerosBolsa.armazemPorPais}.' : 'Vendendo agora o que comprou, você ${ganho > 0 ? 'ganha' : 'perde'} \$${ganho.abs()}.'}';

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
    final resta = p.restaDoUso(kJogador, r),
        espera = p.esperaDoUso(kJogador, r);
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
                          Text(
                            'Usar $gasto',
                            style: estiloJogo(12.5, cor: cor),
                          ),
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
    final b = p.bolsa, donos = b.acoes[e.index], tem = donos[kJogador];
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
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: GraficoPreco(
                              () => curvaDaEmpresa(p, e),
                              cor,
                              escala: _escalas[e] ??= EscalaDoGrafico(),
                              relogio: _relogio,
                              pequeno: true,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  SizedBox(
                    width: 46,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Pisca(
                        valor: p.indiceDaAcao(e),
                        child: Movimento(
                          p.variacaoDaAcao(e),
                          key: Key('andou_${e.name}'),
                        ),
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
              () => _negociar(
                () => p.venderAcoes(kJogador, e),
                lotes: venda.lotes,
                porLote: NumerosBolsa.loteAcoes,
                oQue: '% da ${e.nome}',
              ),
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
              () => _negociar(
                () => p.comprarAcoes(kJogador, e),
                lotes: compra.lotes,
                porLote: NumerosBolsa.loteAcoes,
                oQue: '% da ${e.nome}',
                esgotado: 'Todas as ações da ${e.nome} já têm dono.',
              ),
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
        if (donos[f] > 0) '${f == kJogador ? 'você' : nomeDe(f)} ${donos[f]}%',
    ];
    return '${e.nome}: ${e.porque}. ${NumerosBolsa.loteAcoes}% custam '
        '\$${(p.precoDaAcao(e) * NumerosBolsa.loteAcoes).round()} (o normal é '
        '\$${(NumerosBolsa.precoAcao * NumerosBolsa.loteAcoes).round()}) e pagam ${_centavos(paga)} por minuto.'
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
