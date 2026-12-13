import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/continente.dart';
import '../../models/mundo.dart';
import '../../theme/cores.dart';

/// Barra inferior do botão Continentes: um quadradinho com o mapa minúsculo de cada continente.
/// Tocar num deles manda a tela dar zoom nele ([aoEscolher]).
class ContinentesBar extends StatelessWidget {
  const ContinentesBar({
    super.key,
    required this.mundo,
    required this.aoEscolher,
  });

  final Mundo mundo;
  final ValueChanged<Continente> aoEscolher;

  /// Altura que a barra ocupa na base da tela (o zoom deixa essa faixa livre).
  static const double altura = 100;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xAA071A33),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final c in Continente.values) ...[
            if (c != Continente.values.first) const SizedBox(width: 10),
            _BotaoContinente(
              key: Key('continente_${c.chave}'),
              continente: c,
              mundo: mundo,
              aoTocar: () => aoEscolher(c),
            ),
          ],
        ],
      ),
    ),
  );
}

class _BotaoContinente extends StatelessWidget {
  const _BotaoContinente({
    super.key,
    required this.continente,
    required this.mundo,
    required this.aoTocar,
  });

  final Continente continente;
  final Mundo mundo;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: aoTocar,
    child: SizedBox(
      width: 78,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              size: const Size.square(62),
              painter: _MiniMapaPainter(mundo, mundo.vistas[continente]!),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            continente.nome,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    ),
  );
}

/// O continente desenhado pequeno num quadrado: o mapa recortado na janela da vista.
class _MiniMapaPainter extends CustomPainter {
  _MiniMapaPainter(this.mundo, this.vista);

  final Mundo mundo;
  final Rect vista;

  @override
  void paint(Canvas canvas, Size size) {
    final caixa = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(12),
    );
    canvas.save();
    canvas.clipRRect(caixa);
    canvas.drawRect(Offset.zero & size, Paint()..color = Cores.oceano);
    final e = math.min(size.width / vista.width, size.height / vista.height);
    canvas.translate(
      (size.width - vista.width * e) / 2 - vista.left * e,
      (size.height - vista.height * e) / 2 - vista.top * e,
    );
    canvas.scale(e);
    canvas.clipRect(vista);
    final terra = Paint();
    final borda = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9 / e
      ..strokeJoin = StrokeJoin.round
      ..color = Cores.borda;
    for (final i in mundo.ordemDesenho) {
      final t = mundo.territorios[i];
      if (!t.caixa.overlaps(vista)) continue;
      terra.color = t.jogavel ? Cores.neutro : Cores.terraMorta;
      canvas.drawPath(t.caminho, terra);
      canvas.drawPath(t.caminho, borda);
    }
    canvas.restore();
    canvas.drawRRect(
      caixa,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_MiniMapaPainter old) =>
      old.vista != vista || old.mundo != mundo;
}
