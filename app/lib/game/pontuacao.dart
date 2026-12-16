import 'partida.dart';

/// Pontuação de uma partida terminada (ver a skill `pontuacao-recordes`).
///
/// `base` = 1000 × parte do mundo do jogador (em área) + 25 × territórios dele no fim, na escala do
/// mapa de 37 jogáveis (no mapa dividido do Economia, com 44, cada território vale 25 × 37 / 44:
/// v0.27.0, o recorde continua comparável).
/// Vitória soma 1000 + até 1000 de rapidez (cai a zero em 1 h de jogo).
/// Depois multiplica: nível (fácil 1, normal 1,5, difícil 2) × rivais (1 + 0,1 por rival além do
/// primeiro) × modo (Realista e Economia 1,25).
/// Territórios jogáveis do mapa de hoje (`assets/mundo.json`), a escala dos 25 pontos.
const kJogaveisReferencia = 37;

int calcularPontos(Partida p) {
  final dom = p.dominio(kJogador);
  var pontos =
      1000 * dom +
      25 * p.contagem[kJogador] * kJogaveisReferencia / p.mundo.jogaveis.length;
  if (p.resultado == Resultado.vitoria) {
    pontos += 1000 + 1000 * (1 - (p.tempo / 3600).clamp(0.0, 1.0));
  }
  final nivel = switch (p.config.dificuldade) {
    Dificuldade.facil => 1.0,
    Dificuldade.normal => 1.5,
    Dificuldade.dificil => 2.0,
  };
  final rivais = 1 + 0.1 * (p.config.adversarios - 1);
  final modo = p.config.modo == Modo.classico ? 1.0 : 1.25;
  return (pontos * nivel * rivais * modo).round();
}
