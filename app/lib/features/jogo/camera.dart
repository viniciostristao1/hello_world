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

  /// Enquadra o mapa inteiro na tela. Os limites de zoom nascem daqui. [miolo] é a faixa do mapa, de cima a
  /// baixo, que não pode ficar atrás dos botões, e [livre], a faixa da tela que eles deixam: para caber, o
  /// mundo encolhe até 10% (v0.36.0: com os preços na linha do alto, a Groenlândia sumia).
  void ajustar(
    Size tela,
    Size mundo, {
    required ({double de, double ate}) miolo,
    required ({double de, double ate}) livre,
  }) {
    final cheio =
        math.min(tela.width / mundo.width, tela.height / mundo.height) * 0.96;
    final e = ((livre.ate - livre.de) / (miolo.ate - miolo.de)).clamp(
      cheio * 0.9,
      cheio,
    );
    escala = e;
    escalaMin = cheio * 0.9;
    escalaMax = cheio * 14;
    desloc = Offset(
      (tela.width - mundo.width * e) / 2,
      (livre.de + livre.ate) / 2 - (miolo.de + miolo.ate) / 2 * e,
    );
  }

  /// Enquadra [area] (unidades de mapa) na [janela] (pixels da tela). O zoom mínimo passa a ser o
  /// desse enquadramento: é a região de uma missão, e fora dela não há nada desenhado.
  void enquadrar(Rect janela, Rect area) {
    final e = math.min(janela.width / area.width, janela.height / area.height);
    escala = e;
    escalaMin = e * 0.9;
    escalaMax = math.max(escalaMax, e * 4);
    desloc = janela.center - area.center * e;
  }

  /// Muda a escala mantendo parado o ponto do mapa que está sob [focoTela].
  void zoomEm(Offset focoTela, double nova) {
    nova = nova.clamp(escalaMin, escalaMax);
    final m = paraMundo(focoTela);
    escala = nova;
    desloc = focoTela - m * nova;
  }

  /// Não deixa a [area] do mapa (o mundo inteiro, ou a região da missão) sair da tela por completo.
  void limitar(Size tela, Rect area) {
    final w = area.width * escala, h = area.height * escala;
    final l = area.left * escala, t = area.top * escala;
    const folga = 80.0;
    final x = desloc.dx.clamp(folga - w - l, tela.width - folga - l);
    final y = desloc.dy.clamp(folga - h - t, tela.height - folga - t);
    desloc = Offset(x, y);
  }
}
