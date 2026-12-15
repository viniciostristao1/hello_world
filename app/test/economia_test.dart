import 'dart:convert';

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

  group('Infraestrutura, sem alcance', () {
    test('não há alcance: dá para mandar ao país mais longe do mapa', () {
      final p = nova();
      final longe = mundo.jogaveis.reduce(
        (a, b) => dist(bra, a) > dist(bra, b) ? a : b,
      );
      p.estado[bra].tropas = 50;
      expect(p.enviar([bra], longe, kJogador), 1);
    });

    test(
      'Infraestrutura: aviões que saem do país voam 25% mais rápido por nível',
      () {
        final p = nova();
        p.eco!.dinheiro[kJogador] = 1000;
        p.estado[bra].tropas = 50;
        p.enviar([bra], arg, kJogador);
        expect(p.esquadroes.last.velocidade, closeTo(kVelocidadeAviao, 1e-9));
        expect(p.evoluir(bra, Evolucao.infra, kJogador), isTrue);
        expect(p.evoluir(bra, Evolucao.infra, kJogador), isTrue);
        p.estado[bra].tropas = 50;
        p.enviar([bra], arg, kJogador);
        expect(
          p.esquadroes.last.velocidade,
          closeTo(kVelocidadeAviao * 1.5, 1e-9),
        );
        expect(p.eco!.dinheiro[kJogador], closeTo(1000 - 80 - 160, 1e-9));
      },
    );

    test('fora do Economia não há economia nem aviões mais rápidos', () {
      final p = nova(modo: Modo.realista);
      expect(p.eco, isNull);
      p.estado[bra].tropas = 50;
      p.enviar([bra], arg, kJogador);
      expect(p.esquadroes.single.velocidade, kVelocidadeAviao);
      expect(p.evoluir(bra, Evolucao.infra, kJogador), isFalse);
    });
  });

  group('renda e evoluções', () {
    test(
      'renda segue o tipo, o botão de produção e a educação, que chega aos poucos',
      () {
        final p = nova();
        expect(p.rendaEm(bra), closeTo(1.0, 1e-9), reason: 'Brasil é Comum');
        p.producaoVivo = 2;
        expect(p.rendaEm(bra), closeTo(2.0, 1e-9));
        p.producaoVivo = 1;
        p.eco!.dinheiro[kJogador] = 1000;
        expect(p.evoluir(bra, Evolucao.educacao, kJogador), isTrue);
        expect(
          p.rendaEm(bra),
          closeTo(1.0, 1e-9),
          reason: 'ainda não fez efeito',
        );
        p.avancar(30);
        expect(p.rendaEm(bra), closeTo(1 + 0.35 / 2, 1e-6));
        p.avancar(30);
        expect(p.rendaEm(bra), closeTo(1.35, 1e-6));
      },
    );

    test(
      'Educação também dá +10% de aviões quando chega (decisão do dono)',
      () {
        final p = nova();
        p.eco!.dinheiro[kJogador] = 1000;
        expect(p.evoluir(bra, Evolucao.educacao, kJogador), isTrue);
        p.avancar(60);
        p.estado[bra].tropas = 10;
        p.avancar(10);
        expect(p.estado[bra].tropas, closeTo(21, 0.01));
      },
    );

    test('Fábrica: +25% de aviões por nível; custa dinheiro, não aviões', () {
      final p = nova();
      p.eco!.dinheiro[kJogador] = 120;
      p.estado[bra].tropas = 10;
      expect(p.evoluir(bra, Evolucao.fabrica, kJogador), isTrue);
      expect(p.eco!.dinheiro[kJogador], closeTo(0, 1e-9));
      expect(p.estado[bra].tropas, 10, reason: 'evoluir não custa aviões');
      p.avancar(10);
      expect(p.estado[bra].tropas, closeTo(22.5, 0.01));
      expect(
        p.evoluir(bra, Evolucao.fabrica, kJogador),
        isFalse,
        reason: 'sem dinheiro',
      );
    });

    test('conquista é revolta: o país perde as evoluções e 60% do povo', () {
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
      expect(p.eco!.povo[arg], closeTo(0.4, 0.02));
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

    test(
      '100 vira 120, 168 e 268,80; a 3ª falta termina o jogo do jogador',
      () {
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
      },
    );

    test('renovar por vontade conta como falta, mesmo com dinheiro', () {
      final p = semRenda();
      p.eco!.divida[kJogador] = Divida(120, p.tempo + 120)..renovar = true;
      p.eco!.dinheiro[kJogador] = 500;
      p.avancar(120.01);
      expect(p.eco!.divida[kJogador]!.faltas, 1);
      expect(p.eco!.divida[kJogador]!.devido, closeTo(168, 1e-9));
      expect(p.eco!.dinheiro[kJogador], 500);
    });

    test(
      'IA na 3ª falta sai do jogo: os países dela ficam neutros com os aviões',
      () {
        final p = semRenda();
        final dela = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
        p.estado[dela].tropas = 40;
        p.eco!.divida[1] = Divida(268.8, p.tempo + 1)..faltas = 2;
        p.avancar(1.01);
        expect(p.estado[dela].dono, kNeutro);
        expect(
          p.estado[dela].tropas,
          closeTo(40, 1),
          reason: 'neutro não produz',
        );
        expect(p.viva(1), isFalse);
        expect(p.resultado, Resultado.andamento);
      },
    );
  });

  group('jogo salvo e avisos', () {
    test(
      'o jogo salvo do Economia volta com conta, dívida, níveis, povo e compras',
      () {
        final p = nova();
        final e = p.eco!;
        e.dinheiro[kJogador] = 321.5;
        e.dinheiro[1] = 77;
        e.niveis[Evolucao.infra]![bra] = 2;
        e.educacaoEfetiva[bra] = 0.4;
        e.niveis[Evolucao.educacao]![bra] = 1;
        e.povo[arg] = 0.45;
        e.compras[1][Evolucao.fabrica] = 3;
        e.divida[kJogador] = Divida(168, p.tempo + 50)
          ..faltas = 1
          ..renovar = true;
        final j = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
        final q = Partida.deJson(mundo, j)!;
        final f = q.eco!;
        expect(q.config.modo, Modo.economia);
        expect(f.dinheiro[kJogador], 321.5);
        expect(f.dinheiro[1], 77);
        expect(f.nivel(Evolucao.infra, bra), 2);
        expect(f.nivel(Evolucao.educacao, bra), 1);
        expect(f.educacaoEfetiva[bra], 0.4);
        expect(f.povo[arg], 0.45);
        expect(f.compras[1][Evolucao.fabrica], 3);
        final d = f.divida[kJogador]!;
        expect(
          [d.devido, d.vence, d.faltas, d.renovar],
          [168, p.tempo + 50, 1, true],
        );
        expect(f.divida[1], isNull);
      },
    );

    test(
      'jogo salvo do Economia de antes da conta (sem "eco") abre com tudo zerado',
      () {
        final j =
            jsonDecode(jsonEncode(nova().toJson())) as Map<String, dynamic>
              ..remove('eco');
        final q = Partida.deJson(mundo, j)!;
        expect(q.eco!.dinheiro[kJogador], 0);
      },
    );

    test(
      'pagar e renovar viram avisos para o jogador; a IA não gera aviso',
      () {
        final p = nova(
          parametros: const ParametrosEconomia(recuperacaoPovo: 0),
        );
        for (final i in mundo.jogaveis) {
          p.eco!.povo[i] = 0;
        }
        p.eco!.divida[kJogador] = Divida(120, p.tempo + 1);
        p.eco!.divida[1] = Divida(120, p.tempo + 1);
        p.avancar(1.01);
        final ev = p.eco!.eventos.single;
        expect(ev.tipo, EventoDivida.renovada);
        expect(ev.faltas, 1);
        expect(ev.valor, closeTo(168, 1e-9));
        p.eco!.dinheiro[kJogador] = 500;
        expect(p.pedirRenovacao(kJogador, true), isTrue);
        expect(p.eco!.divida[kJogador]!.renovar, isTrue);
        expect(p.pagarDivida(kJogador), isTrue);
        expect(p.eco!.eventos.last.tipo, EventoDivida.paga);
        expect(p.pedirRenovacao(kJogador, true), isFalse, reason: 'sem dívida');
      },
    );
  });
}
