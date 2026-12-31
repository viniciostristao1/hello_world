part of 'jogo_screen.dart';

// A Bolsa na tela (v0.34.0; regras em `game/bolsa.dart`): a janela do Mercado com três abas (Bolsa,
// Trocas, Investir) e o botão dela na linha do alto, com os preços. As notícias e a encomenda na mesa vão
// na linha de mensagens, embaixo (v0.36.0).

/// Para que serve gastar o recurso. Os alimentos dizem quanto rendem, para comparar com vender.
String _efeitoDe(Partida p, Recurso r) => switch (r) {
  Recurso.petroleo =>
    'aviões ${_pct(NumerosBolsa.fatorCombustivel - 1)} mais rápidos por ${NumerosBolsa.segundosCombustivel.round()} s',
  Recurso.alimentos =>
    'povo +${_pct(NumerosBolsa.povoPorUso)}, renda '
        '${p.restaDoUso(kJogador, r) > 0 ? '+${_pct(NumerosBolsa.rendaAlimento)}' : '+${_dinheiro(p.rendaDe(kJogador) * NumerosBolsa.rendaAlimento * NumerosBolsa.segundosAlimento)}'}'
        ' em ${NumerosBolsa.segundosAlimento.round()} s',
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
      final quem = nomeDe(n.faccao!);
      return switch (n.valor) {
        1 => 'Você atacou $quem: o acordo comercial acabou',
        2 => '$quem atacaram você: o acordo comercial acabou',
        3 => '$quem fora do jogo: o acordo comercial acabou',
        _ => 'Guerra com $quem: o acordo comercial acabou',
      };
  }
}

/// A notícia que merece a linha de mensagens: a que mexeu bastante no preço ou é com o jogador. As outras
/// ficam só na lista da aba Bolsa (medido: com todas, a linha não parava quieta).
bool noticiaNaLinha(Noticia n) => switch (n.tipo) {
  TipoNoticia.normalizou => false,
  TipoNoticia.conquista || TipoNoticia.sobra => n.valor.abs() >= 0.15,
  TipoNoticia.calote || TipoNoticia.acordoRompido => true,
};

/// A notícia na linha de mensagens; o toque abre a Bolsa. Quem tem o recurso vê logo que é com ele.
Recado recadoDaNoticia(Partida p, Noticia n, VoidCallback aoTocar) {
  final tem = n.recurso == null ? 0 : p.estoqueDe(kJogador, n.recurso!);
  return Recado(
    textoDaNoticia(p, n),
    chave: 'noticia',
    icone: n.recurso == null ? Icons.campaign : iconeRecurso[n.recurso],
    corIcone: n.recurso == null ? kVermelho : corRecurso[n.recurso]!,
    destaque: tem >= NumerosBolsa.lote ? 'você tem $tem' : null,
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
        child: Material(
          color: chamar ? kHudAtivo : kHudFundo,
          shape: StadiumBorder(
            side: BorderSide(
              color: chamar ? kLaranja : kB24,
              width: chamar ? 2 : 1.5,
            ),
          ),
          child: InkWell(
            key: const Key('mercado'),
            customBorder: const StadiumBorder(),
            onTap: aoTocar,
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 12),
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

/// O Mercado do Economia: Bolsa (recursos), Trocas (as propostas de sempre) e Investir (títulos de
/// outras potências e acordos comerciais).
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

  /// Lotes por toque: 1, 5 ou todos os que der.
  int _lotes = 1;
  static const _todos = 999;
  String? _mensagem;
  bool _ok = true;

  Partida get p => widget.partida;

  void _fazer(RespostaBolsa r, String feito, {String? falta, String? limite}) =>
      setState(() {
        _ok = r == RespostaBolsa.feito;
        _mensagem = _ok
            ? feito
            : r == RespostaBolsa.semEstoque && falta != null
            ? falta
            : r == RespostaBolsa.maximo && limite != null
            ? limite
            : _motivo(r);
      });

  static String _motivo(RespostaBolsa r) => switch (r) {
    RespostaBolsa.semDinheiro => 'Falta dinheiro para isso.',
    RespostaBolsa.armazemCheio =>
      'Armazém cheio: venda, use ou conquiste mais países.',
    RespostaBolsa.semEstoque => 'Você não tem o bastante.',
    RespostaBolsa.jaAtivo => 'Já está valendo.',
    RespostaBolsa.maximo => 'Você já chegou ao limite.',
    RespostaBolsa.emGuerra => 'Vocês estão em guerra: nada se negocia.',
    RespostaBolsa.mesmoRecurso =>
      'Vocês produzem mais a mesma coisa: não há o que trocar.',
    RespostaBolsa.aguarde => 'Você fez isso há pouco: espere um pouco.',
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
                    ? 'Título rende só dinheiro: vale mais se a potência cresce e se perde se ela for eliminada. Acordo paga em paz, e ela evita atacar você.'
                    : guia
                    ? 'Primeira compra: toque em Comprar. Se a guerra atingir um país que produz isso, o preço sobe; se atingir os outros, cai.'
                    : 'Guerra num produtor sobe o recurso dele e derruba os outros dois.'),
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
    // celular pequeno deitado: gráfico mais baixo, para o "Por toque" não ficar cortado
    final baixa = MediaQuery.sizeOf(context).height < 380;
    final noticias = p.bolsa.noticias.reversed.take(baixa ? 1 : 2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final r in Recurso.values) ...[
              if (r.index > 0) const SizedBox(width: 8),
              Expanded(child: _cartao(r, baixa ? 26 : 40)),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final n in noticias)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5, left: 4),
                      child: Text(
                        '${_mmss(p.tempo - n.em)} atrás · ${textoDaNoticia(p, n)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: estiloJogo(12, cor: kB70, peso: FontWeight.w600),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text('Por toque', style: estiloJogo(12, cor: kB70)),
            for (final (lotes, texto) in [
              (1, '${NumerosBolsa.lote}'),
              (5, '${5 * NumerosBolsa.lote}'),
              (_todos, 'Máx.'),
            ]) ...[
              const SizedBox(width: 6),
              SizedBox(
                width: 58,
                child: PilulaJogo(
                  key: Key('lotes_$lotes'),
                  texto: texto,
                  escolhida: _lotes == lotes,
                  aoTocar: () => setState(() => _lotes = lotes),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _cartao(Recurso r, double alturaGrafico) {
    final b = p.bolsa, i = b.indice(r), tem = p.estoqueDe(kJogador, r);
    final cor = corRecurso[r]!;
    const lote = NumerosBolsa.lote;
    // o botão mostra o que vai acontecer: até a quantidade escolhida, o que der agora
    final venda = p.contaDaVenda(kJogador, r, _lotes);
    final compra = p.contaDaCompra(kJogador, r, _lotes);
    final qv = math.max(1, venda.lotes) * lote;
    final qc = math.max(1, compra.lotes) * lote;
    final nome = r.nome.toLowerCase();
    final resta = p.restaDoUso(kJogador, r);
    final espera = p.esperaDoUso(kJogador, r);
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
            height: alturaGrafico,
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
          _seu(r),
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
                      'Comprou $qc de $nome. O preço pode subir ou cair.',
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _acao(
            'usar_${r.name}',
            resta > 0
                ? 'Valendo por ${_mmss(resta)}'
                : espera > 0
                ? 'De novo em ${_mmss(espera)}'
                : p.bolsa.desconto[kJogador] && r == Recurso.minerios
                ? 'Valendo na próxima'
                : 'Usar ${p.gastoDe(kJogador, r)}',
            _efeitoDe(p, r),
            kAzul,
            p.podeUsar(kJogador, r) == RespostaBolsa.feito,
            () => _fazer(
              p.usarRecurso(kJogador, r),
              falta:
                  'Usar gasta ${p.gastoDe(kJogador, r)}, e você tem $tem: compre mais.',
              switch (r) {
                Recurso.petroleo =>
                  'Os aviões que saírem nos próximos ${NumerosBolsa.segundosCombustivel.round()} s voam mais rápido.',
                Recurso.alimentos =>
                  'O povo cresceu, e os seus países rendem mais dinheiro por ${NumerosBolsa.segundosAlimento.round()} s.',
                Recurso.minerios => 'A sua próxima evolução sai mais barata.',
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Quanto custou o que você tem e o que daria vender agora: lucro em verde, prejuízo em vermelho.
  Widget _seu(Recurso r) {
    final b = p.bolsa, custo = b.custoMedio[r.index];
    final comprou = b.comprado[r.index], tem = p.estoqueDe(kJogador, r);
    final g = ((b.preco(r) * (1 - NumerosBolsa.taxa) - custo) * comprou)
        .round();
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        comprou < 0.5
            ? (tem == 0 ? 'nada no armazém' : 'produção dos seus países')
            : 'custou ${_centavos(custo)} · ${g < 0 ? 'perdendo' : 'ganhando'} \$${g.abs()}',
        key: Key('resultado_${r.name}'),
        style: estiloJogo(
          12,
          cor: comprou < 0.5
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
            width: 88,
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
            width: 104,
            child: _acao(
              'comprar_titulo_$f',
              'Comprar título',
              '${_dinheiro(p.valorDoTitulo(f).ceilToDouble())}, +${_dinheiro(p.rendaDoTitulo(f) * 60)}/min',
              kVerde,
              p.podeInvestir(f) == RespostaBolsa.feito,
              () => _fazer(
                p.comprarTitulo(f),
                'Título comprado: ele vale mais quanto mais países os ${nomeDe(f)} tiverem.',
                limite:
                    'No máximo ${NumerosBolsa.maxTitulos} títulos de cada potência.',
              ),
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 128,
            child: _acao(
              'acordo_$f',
              acordo ? 'Encerrar acordo' : 'Fechar acordo',
              acordo
                  ? '+${_dinheiro(p.rendaDoAcordo(f) * 60)}/min'
                  : 'custa ${_dinheiro(p.custoDoAcordo(f).ceilToDouble())}, +${_dinheiro(p.rendaDoAcordo(f) * 60)}/min',
              acordo ? kAzulAlianca : kAzul,
              acordo || p.podeAcordo(f) == RespostaBolsa.feito,
              () {
                if (acordo) {
                  p.encerrarAcordo(f);
                  _fazer(RespostaBolsa.feito, 'Acordo encerrado.');
                } else {
                  _fazer(
                    p.fecharAcordo(f),
                    'Acordo fechado: os dois ganham enquanto houver paz. Se ela acabar antes de ${_mmss(NumerosBolsa.segundosAcordo)}, você perde parte do que pagou.',
                    limite:
                        'No máximo ${NumerosBolsa.maxAcordos} acordos ao mesmo tempo.',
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
