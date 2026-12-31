import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/tempo_sessao.dart';
import 'estilo_jogo.dart';

/// Coração com um eletrocardiograma dentro (o desenho que o dono mandou em 15/12/2026), só traço.
class CoracaoEcg extends StatelessWidget {
  const CoracaoEcg({super.key, this.tamanho = 18, this.cor = Colors.white});

  final double tamanho;
  final Color cor;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(tamanho), painter: _CoracaoEcgPainter(cor));
}

class _CoracaoEcgPainter extends CustomPainter {
  _CoracaoEcgPainter(this.cor);
  final Color cor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Offset p(double x, double y) => Offset(x * w, y * h);
    final o = Path();
    void move(double x, double y) => o.moveTo(x * w, y * h);
    void linha(double x, double y) => o.lineTo(x * w, y * h);
    void curva(double ax, double ay, double bx, double by, double x, double y) {
      final a = p(ax, ay), b = p(bx, by), c = p(x, y);
      o.cubicTo(a.dx, a.dy, b.dx, b.dy, c.dx, c.dy);
    }

    // um traço só: fim do lobo direito → topo → covinha → lobo esquerdo → linha do batimento →
    // ponta de baixo → volta até a esquerda, com as aberturas do desenho original
    move(0.90, 0.54);
    curva(1.00, 0.33, 0.93, 0.06, 0.73, 0.06);
    curva(0.62, 0.06, 0.53, 0.14, 0.49, 0.27);
    curva(0.45, 0.14, 0.37, 0.06, 0.26, 0.06);
    curva(0.06, 0.06, -0.03, 0.38, 0.14, 0.62);
    linha(0.29, 0.62);
    linha(0.38, 0.30);
    linha(0.49, 0.80);
    linha(0.58, 0.44);
    linha(0.63, 0.62);
    linha(0.85, 0.62);
    linha(0.49, 0.94);
    linha(0.27, 0.73);
    canvas.drawPath(
      o,
      Paint()
        ..color = cor
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.085
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CoracaoEcgPainter old) => old.cor != cor;
}

/// O canto de baixo à direita do mapa (v0.24.0): o botão do coração com o cronômetro da sessão
/// ([TempoSessao]) e, em cima dele, os avisos do tempo programado ("Falta 1 minuto", com a contagem
/// grande, e "Terminou seu tempo") e o [meio] (os segundos dos ataques que vêm para você).
class CantoSessao extends StatefulWidget {
  const CantoSessao({super.key, required this.aoTocar, this.meio, this.aoLado});

  final VoidCallback aoTocar;
  final Widget? meio;

  /// O que fica à esquerda do coração, na mesma linha: as mensagens da partida (v0.36.0).
  final Widget? aoLado;

  @override
  State<CantoSessao> createState() => _CantoSessaoState();
}

class _CantoSessaoState extends State<CantoSessao> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final falta = TempoSessao.falta;
    final ligado = falta != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (falta != null &&
            falta > Duration.zero &&
            falta <= const Duration(minutes: 1))
          _avisoFalta(falta),
        if (widget.meio != null) widget.meio!,
        SizedBox(
          height: 48,
          child: Row(
            children: [
              Expanded(child: widget.aoLado ?? const SizedBox.shrink()),
              const SizedBox(width: 8),
              Material(
                color: ligado ? kHudAtivo : kHudFundo,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: ligado ? kLaranja : kB24,
                    width: ligado ? 2 : 1.5,
                  ),
                ),
                child: InkWell(
                  key: const Key('coracao'),
                  customBorder: const StadiumBorder(),
                  onTap: widget.aoTocar,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(9, 5, 11, 5),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CoracaoEcg(
                          tamanho: 17,
                          cor: ligado ? kLaranja : Colors.white,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          TempoSessao.texto(TempoSessao.decorrido),
                          key: const Key('relogio_sessao'),
                          style: estiloJogo(12.5, peso: FontWeight.w800)
                              .copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                        if (falta != null && falta > Duration.zero) ...[
                          Text(' · ', style: estiloJogo(12.5, cor: kB54)),
                          Text(
                            'faltam ${TempoSessao.texto(falta)}',
                            key: const Key('falta_meta'),
                            style:
                                estiloJogo(
                                  12.5,
                                  cor: kLaranja,
                                  peso: FontWeight.w800,
                                ).copyWith(
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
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
      ],
    );
  }

  /// O último minuto: "Falta 1 minuto" e a contagem grande. Só informa: o toque passa para o mapa.
  Widget _avisoFalta(Duration falta) => IgnorePointer(
    child: _cartaoAviso(
      key: const Key('falta_1_min'),
      cor: kLaranja,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CoracaoEcg(tamanho: 30, cor: kLaranja),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Falta 1 minuto', style: estiloJogo(15)),
              Text(
                'termina às ${TempoSessao.horaBrt(TempoSessao.fimMeta!)}',
                style: estiloJogo(11.5, cor: kB70, peso: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Text(
            TempoSessao.texto(falta + const Duration(milliseconds: 999)),
            key: const Key('contagem_final'),
            style: estiloJogo(
              32,
              cor: kLaranja,
            ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
          const SizedBox(width: 4),
        ],
      ),
    ),
  );
}

Widget _cartaoAviso({
  required Key key,
  required Color cor,
  required Widget child,
}) => Container(
  key: key,
  margin: const EdgeInsets.only(bottom: 6),
  padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
  decoration: BoxDecoration(
    color: kNoiteJanela,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: cor, width: 2),
    boxShadow: const [
      BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 5)),
    ],
  ),
  child: child,
);

/// O tempo acabou (v0.24.0; no meio da tela e com "+1 min" desde a v0.30.0): só o aviso, o jogo
/// continua. O "+1 min" dá mais um minuto, uma vez só; o ✕ desliga o tempo programado.
class AvisoTempoTerminou extends StatefulWidget {
  const AvisoTempoTerminou({super.key});

  @override
  State<AvisoTempoTerminou> createState() => _AvisoTempoTerminouState();
}

class _AvisoTempoTerminouState extends State<AvisoTempoTerminou> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (TempoSessao.falta != Duration.zero) return const SizedBox.shrink();
    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: _cartaoAviso(
          key: const Key('tempo_terminou'),
          cor: kVerde,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CoracaoEcg(tamanho: 30, cor: kVerdeClaro),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Terminou seu tempo', style: estiloJogo(16)),
                      Text(
                        'Bom descanso!',
                        style: estiloJogo(
                          13,
                          cor: kVerdeClaro,
                          peso: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    key: const Key('fechar_aviso_tempo'),
                    onPressed: () =>
                        setState(() => TempoSessao.programar(null)),
                    icon: const Icon(Icons.close, color: kB70),
                    tooltip: 'Fechar o aviso',
                  ),
                ],
              ),
              if (TempoSessao.podeProrrogar)
                Padding(
                  padding: const EdgeInsets.only(top: 2, right: 4),
                  child: BotaoJogo(
                    key: const Key('mais_1_min'),
                    texto: '+1 min',
                    icone: Icons.add_alarm,
                    cor: kVerde,
                    altura: 40,
                    aoTocar: () => setState(TempoSessao.prorrogar),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Janela do coração: quanto tempo você está jogando e quanto quer jogar, com a hora de Brasília em
/// que acaba. Escolher marca a pílula; AVISAR liga. Abrir não pausa o jogo.
class TempoDeJogoDialog extends StatefulWidget {
  const TempoDeJogoDialog({super.key});

  @override
  State<TempoDeJogoDialog> createState() => _TempoDeJogoDialogState();
}

class _TempoDeJogoDialogState extends State<TempoDeJogoDialog> {
  int? _minutos;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _minutos = TempoSessao.meta?.inMinutes;
    if (!TempoSessao.opcoesMinutos.contains(_minutos)) _minutos = null;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final falta = TempoSessao.falta;
    final ligado = falta != null && falta > Duration.zero;
    final m = _minutos;
    return JanelaJogo(
      icone: Icons.favorite,
      cor: const Color(0xFFE5484D),
      titulo: 'Tempo de jogo',
      largura: 600,
      corpo: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Jogando há '),
                TextSpan(
                  text: TempoSessao.texto(TempoSessao.decorrido),
                  style: estiloJogo(15, cor: kLaranja),
                ),
                const TextSpan(text: ', desde que abriu o jogo agora'),
              ],
            ),
            key: const Key('jogando_ha'),
            style: estiloJogo(13.5, cor: kB70, peso: FontWeight.w700),
          ),
          if (ligado) ...[
            const SizedBox(height: 4),
            Text(
              'Aviso ligado: termina às ${TempoSessao.horaBrt(TempoSessao.fimMeta!)} (faltam ${TempoSessao.texto(falta)})',
              key: const Key('aviso_ligado'),
              style: estiloJogo(13.5, cor: kLaranja, peso: FontWeight.w800),
            ),
          ],
          const SizedBox(height: 12),
          rotuloJogo('QUANTO TEMPO QUER JOGAR?'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final n in TempoSessao.opcoesMinutos)
                SizedBox(
                  width: 72,
                  child: PilulaJogo(
                    key: Key('meta_$n'),
                    texto: '$n min',
                    embaixo: 'até ${TempoSessao.terminaAs(n)}',
                    escolhida: m == n,
                    altura: 46,
                    aoTocar: () => setState(() => _minutos = n),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            m == null
                ? 'Escolha os minutos para ver a que horas termina.'
                : 'Termina às ${TempoSessao.terminaAs(m)} (horário de Brasília)',
            key: const Key('termina_as'),
            style: estiloJogo(
              m == null ? 13 : 17,
              cor: m == null ? kB70 : Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Um minuto antes aparece "Falta 1 minuto", com a contagem grande. No fim, só um aviso: o jogo não para.',
            style: estiloJogo(12, cor: kB54, peso: FontWeight.w600),
          ),
        ],
      ),
      rodape: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // fica sempre no lugar; apagado sem aviso ligado
          BotaoJogo(
            key: const Key('desligar_tempo'),
            texto: 'Desligar aviso',
            icone: Icons.notifications_off,
            cor: kB70,
            contorno: true,
            altura: 42,
            aoTocar: TempoSessao.falta == null
                ? null
                : () {
                    TempoSessao.programar(null);
                    Navigator.of(context).pop();
                  },
          ),
          const SizedBox(width: 8),
          BotaoJogo(
            key: const Key('avisar_tempo'),
            texto: m == null ? 'AVISAR' : 'AVISAR EM $m MIN',
            icone: Icons.notifications_active,
            altura: 42,
            aoTocar: m == null
                ? null
                : () {
                    TempoSessao.programar(Duration(minutes: m));
                    Navigator.of(context).pop();
                  },
          ),
        ],
      ),
    );
  }
}
