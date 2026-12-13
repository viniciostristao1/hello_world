import 'dart:math' as math;
import 'dart:ui';

/// Zoom e deslocamento do mapa. `escala` = pixels de tela por unidade de mapa.
class Camera {
  double escala = 1;
  Offset desloc = Offset.zero;
  double escalaMin = 0.2;
  double escalaMax = 6;

  Offset paraTela(Offset m) => m * escala + desloc;
  Offset paraMundo(Offset t) => (t - desloc) / escala;

  /// Enquadra o mapa inteiro na tela e centraliza. Os limites de zoom nascem daqui.
  void ajustar(Size tela, Size mundo) {
    final e =
        math.min(tela.width / mundo.width, tela.height / mundo.height) * 0.96;
    escala = e;
    escalaMin = e * 0.9;
    escalaMax = e * 14;
    desloc = Offset(
      (tela.width - mundo.width * e) / 2,
      (tela.height - mundo.height * e) / 2,
    );
  }

  /// Muda a escala mantendo parado o ponto do mapa que está sob [focoTela].
  void zoomEm(Offset focoTela, double nova) {
    nova = nova.clamp(escalaMin, escalaMax);
    final m = paraMundo(focoTela);
    escala = nova;
    desloc = focoTela - m * nova;
  }

  /// Não deixa o mapa sair da tela por completo.
  void limitar(Size tela, Size mundo) {
    final w = mundo.width * escala, h = mundo.height * escala;
    const folga = 80.0;
    final x = desloc.dx.clamp(folga - w, tela.width - folga);
    final y = desloc.dy.clamp(folga - h, tela.height - folga);
    desloc = Offset(x, y);
  }
}
