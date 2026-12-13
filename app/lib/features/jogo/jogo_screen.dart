import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../game/partida.dart';
import '../../models/mundo.dart';
import '../../theme/cores.dart';
import 'camera.dart';
import 'mapa_painter.dart';

/// Velocidades escolhíveis no jogo (a de 1× é a padrão).
const List<double> kVelocidades = [0.25, 0.5, 1, 1.5, 2, 3];

String rotuloVelocidade(double v) => '${v.toString().replaceAll('.', ',').replaceAll(RegExp(r',0$'), '')}×';

/// Tela da partida. Um dedo começando num país seu arrasta a seta; começando fora, move o mapa;
/// dois dedos dão zoom.
class JogoScreen extends StatefulWidget {
  const JogoScreen({super.key, required this.mundo, required this.config});

  final Mundo mundo;
  final Config config;

  @override
  State<JogoScreen> createState() => JogoScreenState();
}

class JogoScreenState extends State<JogoScreen> with SingleTickerProviderStateMixin {
  late Partida partida = Partida.nova(widget.mundo, widget.config);
  final Camera camera = Camera();
  final ValueNotifier<int> _quadro = ValueNotifier(0);
  late final Ticker _ticker;

  GestoSeta? _gesto;
  bool _pausado = false;

  /// Velocidade do jogo (a produção de 1 tropa/s, o voo e a IA andam juntos). Uma das `kVelocidades`.
  double velocidade = 1;
  Duration _ultimo = Duration.zero;
  Size _tela = Size.zero;
  bool _ajustado = false;
  double _escalaInicio = 1;
  bool _zoom = false;
  bool _avisouFim = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_aCadaQuadro)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _quadro.dispose();
    super.dispose();
  }

  void _aCadaQuadro(Duration t) {
    final dt = ((t - _ultimo).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _ultimo = t;
    if (!_pausado) partida.avancar(dt * velocidade);
    _quadro.value++;
    if (partida.acabou && !_avisouFim && mounted) {
      _avisouFim = true;
      setState(() {});
    }
  }

  /// Tolerância do toque: o dedo acerta o país pequeno se estiver a até 22 px da âncora.
  int? _ondeToca(Offset telaPos) =>
      widget.mundo.ondeToca(camera.paraMundo(telaPos), tolerancia: 22 / camera.escala);

  @visibleForTesting
  Offset telaDe(int territorio) => camera.paraTela(widget.mundo.territorios[territorio].ancora);

  void _toque(Offset pos) {
    if (partida.iniciada) return;
    final i = _ondeToca(pos);
    if (i != null) setState(() => partida.iniciar(i));
  }

  void _inicio(ScaleStartDetails d) {
    _escalaInicio = camera.escala;
    _zoom = d.pointerCount >= 2;
    _gesto = null;
    if (_zoom || !partida.iniciada || partida.acabou) return;
    final i = _ondeToca(d.localFocalPoint);
    if (i != null && partida.estado[i].dono == kJogador) {
      _gesto = GestoSeta(i)..dedo = camera.paraMundo(d.localFocalPoint);
    }
  }

  void _atualiza(ScaleUpdateDetails d) {
    if (d.pointerCount >= 2) {
      _zoom = true;
      _gesto = null;
    }
    final g = _gesto;
    if (g != null) {
      g.dedo = camera.paraMundo(d.localFocalPoint);
      final i = _ondeToca(d.localFocalPoint);
      if (i != null && partida.estado[i].dono == kJogador) {
        // passar por cima de outro país seu junta as tropas dele no ataque
        if (!g.origens.contains(i)) g.origens.add(i);
        g.alvo = null;
      } else {
        g.alvo = i != null && !g.origens.contains(i) ? i : null;
      }
      return;
    }
    camera.desloc += d.focalPointDelta;
    if (_zoom) camera.zoomEm(d.localFocalPoint, _escalaInicio * d.scale);
    camera.limitar(_tela, Size(widget.mundo.largura, widget.mundo.altura));
  }

  void _fim(ScaleEndDetails d) {
    final g = _gesto;
    if (g != null && d.pointerCount == 0 && g.alvo != null) {
      partida.enviar(g.origens, g.alvo!, kJogador);
    }
    if (d.pointerCount == 0) _gesto = null;
  }

  void _reiniciar() => setState(() {
        partida = Partida.nova(widget.mundo, widget.config);
        _gesto = null;
        _pausado = false;
        _avisouFim = false;
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Cores.oceano,
      body: LayoutBuilder(builder: (context, caixa) {
        _tela = caixa.biggest;
        if (!_ajustado) {
          camera.ajustar(_tela, Size(widget.mundo.largura, widget.mundo.altura));
          _ajustado = true;
        }
        // expand: sem isso a pilha encolhe para o maior filho não posicionado (a barra do topo, 64 px)
        // assim que o aviso "toque no país" some, e o mapa só pinta e só recebe toque nessa faixa
        return Stack(fit: StackFit.expand, children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _toque(d.localPosition),
              onScaleStart: _inicio,
              onScaleUpdate: _atualiza,
              onScaleEnd: _fim,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: MapaPainter(
                    partida: partida,
                    camera: camera,
                    gesto: () => _gesto,
                    repaint: _quadro,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: Colors.white70, foregroundColor: Cores.texto),
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back),
                  tooltip: 'Menu',
                ),
                const SizedBox(width: 12),
                Expanded(child: BarraDominio(partida: partida, repaint: _quadro)),
                const SizedBox(width: 12),
                PopupMenuButton<double>(
                  key: const Key('velocidade'),
                  tooltip: 'Velocidade',
                  initialValue: velocidade,
                  onSelected: (v) => setState(() => velocidade = v),
                  itemBuilder: (_) => [
                    for (final v in kVelocidades) PopupMenuItem(value: v, child: Text(rotuloVelocidade(v))),
                  ],
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 64, minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(color: Colors.white70, shape: BoxShape.rectangle, borderRadius: BorderRadius.all(Radius.circular(24))),
                    child: Text(rotuloVelocidade(velocidade),
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Cores.texto)),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: Colors.white70, foregroundColor: Cores.texto),
                  onPressed: () => setState(() => _pausado = !_pausado),
                  icon: Icon(_pausado ? Icons.play_arrow : Icons.pause),
                  tooltip: _pausado ? 'Continuar' : 'Pausar',
                ),
              ]),
            ),
            ),
          ),
          if (!partida.iniciada)
            const Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.only(bottom: 24),
                child: _Faixa('Toque no país onde você quer começar'),
              ),
            ),
          if (partida.acabou) _FimDeJogo(venceu: partida.resultado == Resultado.vitoria, aoJogar: _reiniciar),
        ]);
      }),
    );
  }
}

class _Faixa extends StatelessWidget {
  const _Faixa(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Text(texto, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
        ),
      );
}

/// Barra no topo com a fatia do mundo de cada facção (cinza = ainda sem dono).
class BarraDominio extends StatelessWidget {
  const BarraDominio({super.key, required this.partida, required this.repaint});

  final Partida partida;
  final Listenable repaint;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: repaint,
        builder: (context, _) {
          final total = partida.totalJogaveis;
          final donos = partida.contagem.fold<int>(0, (a, b) => a + b);
          return Container(
            height: 22,
            decoration: BoxDecoration(
              color: Cores.neutro,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: Colors.white, width: 3),
            ),
            clipBehavior: Clip.antiAlias,
            child: Row(children: [
              for (var f = 0; f < partida.contagem.length; f++)
                if (partida.contagem[f] > 0)
                  Expanded(flex: partida.contagem[f], child: ColoredBox(color: Cores.faccoes[f], child: const SizedBox.expand())),
              if (total - donos > 0) Expanded(flex: total - donos, child: const SizedBox.expand()),
            ]),
          );
        },
      );
}

class _FimDeJogo extends StatelessWidget {
  const _FimDeJogo({required this.venceu, required this.aoJogar});

  final bool venceu;
  final VoidCallback aoJogar;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Colors.black54,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(
              venceu ? 'Você conquistou o mundo!' : 'Você foi derrotado',
              style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: aoJogar, child: const Text('Jogar de novo')),
            TextButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: const Text('Menu', style: TextStyle(color: Colors.white)),
            ),
          ]),
        ),
      );
}
