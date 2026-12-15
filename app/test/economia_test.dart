import 'package:conquista_mundo/game/partida.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ajuda.dart';

/// Regras do modo Economia (plano em docs/ECONOMIA_PLANO.md; skill `modo-economia`).
void main() {
  final mundo = carregarMundoDeTeste();
  final bra = idx(mundo, 'BRA'), arg = idx(mundo, 'ARG');

  Partida nova({
    Modo modo = Modo.economia,
    int adversarios = 2,
    ParametrosEconomia? parametros,
  }) {
    final p = Partida.nova(
      mundo,
      Config(adversarios: adversarios, semente: 7, modo: modo),
    );
    if (parametros != null) p.eco!.p = parametros;
    p.iaAtiva = false;
    p.diplomaciaAtiva = false;
    p.iniciar(bra);
    return p;
  }

  double dist(int a, int b) =>
      (mundo.territorios[a].ancora - mundo.territorios[b].ancora).distance;

  group('alcance', () {
    /// Quantos pedaços o mundo tem se cada país alcança [alcance].
    int pedacos(Partida p) {
      final resto = mundo.jogaveis.toSet();
      var n = 0;
      while (resto.isNotEmpty) {
        n++;
        final fila = [resto.first];
        resto.remove(fila.first);
        while (fila.isNotEmpty) {
          final a = fila.removeLast();
          for (final b in resto.toList()) {
            if (p.alcanca(a, b)) {
              resto.remove(b);
              fila.add(b);
            }
          }
        }
      }
      return n;
    }

    test('com o mínimo de 255 o mundo inteiro fica ligado; com 254 se parte', () {
      expect(pedacos(nova()), 1, reason: 'Brasil–Mali está a 254,6');
      expect(
        pedacos(nova(parametros: const ParametrosEconomia(alcanceMinimo: 254))),
        2,
        reason: 'abaixo do mínimo as Américas ficam isoladas',
      );
    });

    test('enviar só vai até o alcance; a Infraestrutura leva mais longe', () {
      final p = nova();
      final longe = mundo.jogaveis.firstWhere((j) {
        final d = dist(bra, j);
        return d > 255 && d <= 255 + p.eco!.p.alcancePorInfra;
      });
      p.estado[bra].tropas = 50;
      expect(p.enviar([bra], longe, kJogador), 0, reason: 'fora do alcance');
      p.eco!.dinheiro[kJogador] = 1000;
      expect(p.evoluir(bra, Evolucao.infra, kJogador), isTrue);
      expect(p.enviar([bra], longe, kJogador), 1);
    });

    test('alcance de fronteira: alvo perto de um país seu pode ser atacado de qualquer país seu', () {
      final p = nova(parametros: const ParametrosEconomia(alcanceDeFronteira: true));
      final mli = idx(mundo, 'MLI');
      p.estado[arg].dono = kJogador; // ARG não alcança MLI sozinha; o Brasil alcança
      expect(dist(arg, mli), greaterThan(255));
      p.estado[arg].tropas = 50;
      expect(p.enviar([arg], mli, kJogador), 1);
    });

    test('Infraestrutura pode acelerar o voo em vez de alongar (simulação)', () {
      final p = nova(
        parametros: const ParametrosEconomia(alcanceMinimo: 1e9, velocidadePorInfra: 0.25),
      );
      p.eco!.dinheiro[kJogador] = 1000;
      expect(p.evoluir(bra, Evolucao.infra, kJogador), isTrue);
      p.estado[bra].tropas = 50;
      p.enviar([bra], arg, kJogador);
      expect(p.esquadroes.single.velocidade, closeTo(kVelocidadeAviao * 1.25, 1e-9));
    });

    test('fora do Economia o alcance não existe', () {
      final p = nova(modo: Modo.realista);
      final longe = mundo.jogaveis.reduce(
        (a, b) => dist(bra, a) > dist(bra, b) ? a : b,
      );
      p.estado[bra].tropas = 50;
      expect(p.alcanca(bra, longe), isTrue);
      expect(p.enviar([bra], longe, kJogador), 1);
      expect(p.eco, isNull);
    });
  });

  group('renda e evoluções', () {
    test('renda segue o tipo, o botão de produção e a educação, que chega aos poucos', () {
      final p = nova();
      expect(p.rendaEm(bra), closeTo(1.0, 1e-9), reason: 'Brasil é Comum');
      p.producaoVivo = 2;
      expect(p.rendaEm(bra), closeTo(2.0, 1e-9));
      p.producaoVivo = 1;
      p.eco!.dinheiro[kJogador] = 1000;
      expect(p.evoluir(bra, Evolucao.educacao, kJogador), isTrue);
      expect(p.rendaEm(bra), closeTo(1.0, 1e-9), reason: 'ainda não fez efeito');
      p.avancar(30);
      expect(p.rendaEm(bra), closeTo(1 + 0.35 / 2, 1e-6));
      p.avancar(30);
      expect(p.rendaEm(bra), closeTo(1.35, 1e-6));
    });

    test('Fábrica: +25% de aviões por nível; custa dinheiro, não aviões', () {
      final p = nova();
      p.eco!.dinheiro[kJogador] = 60;
      p.estado[bra].tropas = 10;
      expect(p.evoluir(bra, Evolucao.fabrica, kJogador), isTrue);
      expect(p.eco!.dinheiro[kJogador], closeTo(0, 1e-9));
      expect(p.estado[bra].tropas, 10, reason: 'evoluir não custa aviões');
      p.avancar(10);
      expect(p.estado[bra].tropas, closeTo(22.5, 0.01));
      expect(p.evoluir(bra, Evolucao.fabrica, kJogador), isFalse, reason: 'sem dinheiro');
    });

    test('conquista é revolta: o país perde as evoluções e metade do povo', () {
      final p = nova();
      p.estado[arg]
        ..dono = 1
        ..tropas = 5;
      p.eco!.dinheiro[1] = 1000;
      expect(p.evoluir(arg, Evolucao.fabrica, 1), isTrue);
      expect(p.evoluir(arg, Evolucao.educacao, 1), isTrue);
      p.estado[bra].tropas = 60;
      expect(p.enviar([bra], arg, kJogador), 1);
      // chega no 2º passo, curto, para o povo quase não voltar no mesmo quadro
      p.avancar(p.esquadroes.first.duracao - 0.05);
      p.avancar(0.06);
      expect(p.estado[arg].dono, kJogador);
      for (final e in Evolucao.values) {
        expect(p.eco!.nivel(e, arg), 0, reason: e.nome);
      }
      expect(p.eco!.povo[arg], closeTo(0.5, 0.02));
    });
  });

  group('dívida', () {
    /// Sem renda (povo zero, sem volta), para o vencimento não ser pago pela renda.
    Partida semRenda() {
      final p = nova(parametros: const ParametrosEconomia(recuperacaoPovo: 0));
      for (final i in mundo.jogaveis) {
        p.eco!.povo[i] = 0;
      }
      return p;
    }

    test('empréstimo: até 1 minuto da renda, a 20%, um por vez', () {
      final p = nova();
      final v = p.limiteEmprestimo(kJogador);
      expect(v, (p.rendaDe(kJogador) * 60).floorToDouble());
      expect(p.pegarEmprestimo(kJogador), v);
      expect(p.eco!.dinheiro[kJogador], closeTo(v, 1e-9));
      expect(p.eco!.divida[kJogador]!.devido, closeTo(v * 1.2, 1e-9));
      expect(p.pegarEmprestimo(kJogador), 0, reason: 'um por vez');
    });

    test('no vencimento paga sozinho quando há dinheiro', () {
      final p = semRenda();
      p.eco!.divida[kJogador] = Divida(120, p.tempo + 120);
      p.eco!.dinheiro[kJogador] = 200;
      p.avancar(120.01);
      expect(p.eco!.divida[kJogador], isNull);
      expect(p.eco!.dinheiro[kJogador], closeTo(80, 1e-6));
    });

    test('100 vira 120, 168 e 268,80; a 3ª falta termina o jogo do jogador', () {
      final p = semRenda();
      p.eco!.divida[kJogador] = Divida(120, p.tempo + 120);
      p.avancar(120.01);
      expect(p.eco!.divida[kJogador]!.devido, closeTo(168, 1e-9));
      expect(p.resultado, Resultado.andamento);
      p.avancar(120);
      expect(p.eco!.divida[kJogador]!.devido, closeTo(268.8, 1e-9));
      expect(p.resultado, Resultado.andamento);
      p.avancar(120);
      expect(p.resultado, Resultado.derrota);
      expect(p.eco!.jogadorFaliu, isTrue);
    });

    test('renovar por vontade conta como falta, mesmo com dinheiro', () {
      final p = semRenda();
      p.eco!.divida[kJogador] = Divida(120, p.tempo + 120)..renovar = true;
      p.eco!.dinheiro[kJogador] = 500;
      p.avancar(120.01);
      expect(p.eco!.divida[kJogador]!.faltas, 1);
      expect(p.eco!.divida[kJogador]!.devido, closeTo(168, 1e-9));
      expect(p.eco!.dinheiro[kJogador], 500);
    });

    test('IA na 3ª falta sai do jogo: os países dela ficam neutros com os aviões', () {
      final p = semRenda();
      final dela = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
      p.estado[dela].tropas = 40;
      p.eco!.divida[1] = Divida(268.8, p.tempo + 1)..faltas = 2;
      p.avancar(1.01);
      expect(p.estado[dela].dono, kNeutro);
      expect(p.estado[dela].tropas, closeTo(40, 1), reason: 'neutro não produz');
      expect(p.viva(1), isFalse);
      expect(p.resultado, Resultado.andamento);
    });
  });
}
