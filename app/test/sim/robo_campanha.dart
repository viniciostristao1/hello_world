import 'package:conquista_mundo/game/campanha.dart';
import 'package:conquista_mundo/game/partida.dart';
import 'package:conquista_mundo/models/mundo.dart';

/// Joga a missão [missao] como uma pessoa comum, sem aliança: a cada 4 s escolhe o país que sai mais
/// barato (os aviões que ele terá quando o ataque chegar e a distância) e manda os aviões dos seus
/// países mais próximos até passar dessa conta. Serve para saber se a missão dá para vencer: mudar
/// uma regra do jogo já travou a 2ª e a 3ª sem ninguém ver (v0.29.0 a v0.38.1).
/// [partida] muda o sorteio e o país do começo; [espera]: segundos até o primeiro ataque.
({bool venceu, double tempo}) jogarMissao(
  Mundo mundo,
  int missao,
  int partida, {
  double espera = 2,
}) {
  const eu = kJogador;
  final base = configDaMissao(missao);
  final p = Partida.nova(
    mundo,
    Config(
      adversarios: base.adversarios,
      dificuldade: base.dificuldade,
      limite: base.limite,
      modo: base.modo,
      semente: base.semente + partida * 100,
      bonusAvioes: base.bonusAvioes,
      missao: missao,
    ),
  );
  p.iniciar(p.alvos[partida % p.alvos.length]);
  double voo(int a, int b) =>
      (mundo.territorios[a].ancora - mundo.territorios[b].ancora).distance /
      kVelocidadeAviao;
  var vez = espera + partida % 4;
  while (!p.acabou) {
    p.avancar(0.1);
    if (p.tempo < vez) continue;
    vez += 4;
    final meus = [
      for (final i in p.alvos)
        if (p.estado[i].dono == eu) i,
    ];
    ({int alvo, List<int> de, double custo})? melhor;
    for (final alvo in p.alvos) {
      final dono = p.estado[alvo].dono;
      if (dono == eu) continue;
      var indo = 0;
      for (final e in p.esquadroes) {
        if (e.dono == eu && e.destino == alvo) indo += e.quantidade;
      }
      final de = <int>[];
      var soma = 0;
      for (final i in [
        ...meus,
      ]..sort((a, b) => voo(a, alvo).compareTo(voo(b, alvo)))) {
        if (p.estado[i].inteiras < 3) continue;
        de.add(i);
        soma += p.estado[i].inteiras;
        // o que o país ganha até os aviões pousarem (a guarda também se refaz)
        final cresce = dono == kNeutro
            ? 0.0
            : (voo(i, alvo) + 6) *
                  p.nivel(dono).producao *
                  (p.guardaEm(alvo) > 0 ? 1.8 : 1);
        final falta = p.forcaDefesa(alvo) + cresce + 2 - indo;
        if (falta <= 0) break;
        if (soma > falta) {
          final custo = falta + voo(i, alvo);
          if (melhor == null || custo < melhor.custo) {
            melhor = (alvo: alvo, de: de, custo: custo);
          }
          break;
        }
      }
    }
    if (melhor != null) p.enviar(melhor.de, melhor.alvo, eu);
  }
  return (venceu: p.resultado == Resultado.vitoria, tempo: p.tempo);
}
