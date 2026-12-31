import 'package:conquista_mundo/game/partida.dart';
import 'package:flutter_test/flutter_test.dart';

import 'robo_mercado.dart';

/// Quanto o Mercado vale para quem joga (plano, capítulo 17; skill `mercado-mundial` §0.1). Não é
/// teste de regra: joga as mesmas sementes de cada jeito e imprime uma linha, contra quem só evolui.
/// Uns 30 s para 160 partidas de cada jeito; um comando por vez (PROTOCOLO_VPS).
///   flutter test test/sim/mercado_valor_sim.dart --dart-define=Q=completo,casual --dart-define=N=160
/// Q: os nomes de [jeitos]; N: partidas; S: primeira semente; R: rivais; D: facil, normal ou dificil;
/// A=1: aceita as alianças. Só vale a diferença contra "evolui", com o erro ao lado (±).
const jeitos = {
  'completo': Jeito(
    'investidor completo',
    semParar: {Recurso.petroleo, Recurso.alimentos},
    usa: {Recurso.minerios},
    usaAte: 1.1,
    alta: true,
    titulos: 2,
    acordos: true,
    trocas: true,
    vendeNivel: true,
    encomendas: true,
  ),
  // sem a paz dos acordos (que sozinha já ajuda o robô) e sem especular
  'semacordo': Jeito(
    'investidor sem acordos',
    semParar: {Recurso.petroleo, Recurso.alimentos},
    usa: {Recurso.minerios},
    titulos: 2,
    vendeNivel: true,
    encomendas: true,
  ),
  // abre o Mercado a cada 45 s e faz no máximo 3 toques
  'casual': Jeito(
    'investidor casual',
    usa: todosRecursos,
    alta: true,
    titulos: 2,
    acordos: true,
    trocas: true,
    vendeNivel: true,
    encomendas: true,
    visita: 45,
    toques: 3,
  ),
  'cego': Jeito('compra sem olhar o preço', cego: true),
  'avioes': Jeito('só aviões', evolui: false),
  'alta': Jeito('compra na baixa, vende na alta', alta: true),
  'petroleo': Jeito('petróleo sem parar', semParar: {Recurso.petroleo}),
  'alimentos': Jeito('alimentos sem parar', semParar: {Recurso.alimentos}),
  'minerios': Jeito('minérios em toda evolução', usa: {Recurso.minerios}),
  'titulos': Jeito('títulos', titulos: 2),
  'acordos': Jeito('acordos', acordos: true),
  'encomendas': Jeito('encomendas', encomendas: true),
  'trocas': Jeito('compra níveis', trocas: true),
  'niveis': Jeito('vende níveis', vendeNivel: true),
  'aliados': Jeito('compra aviões de aliados', compraAvioes: true),
  // réguas: quanto vale mais dinheiro e mais aviões, de graça
  'renda25': Jeito('renda +25%', bonus: 0.25),
  'motor': Jeito('petróleo sempre ligado, de graça', turbo: {Recurso.petroleo}),
};

void main() {
  const quais = String.fromEnvironment('Q', defaultValue: 'completo');
  const n = int.fromEnvironment('N', defaultValue: 160);
  const de = int.fromEnvironment('S', defaultValue: 1);
  const rivais = int.fromEnvironment('R', defaultValue: 5);
  const nivel = String.fromEnvironment('D', defaultValue: 'normal');
  const alia = String.fromEnvironment('A') == '1';

  test('quanto vale o Mercado', () {
    Rodada todas(Jeito j) => rodar(
      j,
      n,
      de: de,
      rivais: rivais,
      nivel: Dificuldade.values.byName(nivel),
      alia: alia,
    );
    final base = todas(const Jeito('evolui'));
    // ignore: avoid_print
    print(base.linha());
    for (final q in quais.split(',')) {
      // ignore: avoid_print
      print(todas(jeitos[q]!).linha(base));
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}
