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
        expect(p.eco!.dinheiro[kJogador], closeTo(1000 - 96 - 192, 1e-9));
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
      p.eco!.dinheiro[kJogador] = 144; // v0.25.0: +20% (era 120)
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
      // os aviões chegam em fila (v0.30.0): avança em passos curtos até o país cair, para o povo
      // quase não voltar antes da conferência
      for (var i = 0; i < 2000 && p.estado[arg].dono != kJogador; i++) {
        p.avancar(0.01);
      }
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

    test(
      'empréstimo: o 1º até 1 minuto da renda a 20%; com ele aberto, o 2º até 30 s a 40%; um 3º não',
      () {
        final p = nova();
        p.estado[arg].dono = kJogador; // renda de 2/s: os limites saem inteiros
        final r = p.rendaDe(kJogador);
        expect(p.proximoEhSegundo(kJogador), isFalse);
        expect(p.jurosDoProximo(kJogador), 0.2);
        final v = p.limiteEmprestimo(kJogador);
        expect(v, (r * 60).floorToDouble());
        expect(p.pegarEmprestimo(kJogador), v);
        expect(p.eco!.dinheiro[kJogador], closeTo(v, 1e-9));
        expect(p.eco!.divida[kJogador]!.devido, closeTo(v * 1.2, 1e-9));
        // o 2º (pedido do dono, v0.25.0): metade do valor, juros em dobro
        expect(p.proximoEhSegundo(kJogador), isTrue);
        expect(p.jurosDoProximo(kJogador), 0.4);
        final v2 = p.limiteEmprestimo(kJogador);
        expect(v2, (r * 30).floorToDouble());
        expect(p.pegarEmprestimo(kJogador), v2);
        expect(p.eco!.segunda[kJogador]!.devido, closeTo(v2 * 1.4, 1e-9));
        expect(p.eco!.segunda[kJogador]!.vence, closeTo(p.tempo + 120, 1e-9));
        expect(p.devidoTotal(kJogador), closeTo(v * 1.2 + v2 * 1.4, 1e-9));
        expect(p.limiteEmprestimo(kJogador), 0);
        expect(p.pegarEmprestimo(kJogador), 0, reason: 'no máximo 2');
        // pagar o 1º libera o 1º de novo (barato); o 2º continua aberto
        p.eco!.dinheiro[kJogador] = 1000;
        expect(p.pagarDivida(kJogador), isTrue);
        expect(p.eco!.divida[kJogador], isNull);
        expect(p.eco!.segunda[kJogador], isNotNull);
        expect(p.jurosDoProximo(kJogador), 0.2);
        expect(p.pagarDivida(kJogador, segunda: true), isTrue);
        expect(p.eco!.segunda[kJogador], isNull);
        expect(p.devidoTotal(kJogador), 0);
      },
    );

    test(
      'a conta do 2º empréstimo: 40% em 2 min é mais do que a melhor evolução devolve no prazo',
      () {
        // Educação 1 numa Potência (renda 1,5/s): +35% = +0,525/s, chegando em 60 s. Em 120 s
        // devolve 0,525 × (120 − 30) ≈ 47, de um preço de 120: ~39% < 40%. O 2º não enriquece.
        const pe = ParametrosEconomia();
        final devolve =
            pe.rendaPotencia *
            pe.rendaPorEducacao *
            (pe.prazoDivida - pe.rampaEducacao / 2);
        expect(devolve / pe.custoEducacao.first, lessThan(pe.jurosSegundo));
        // Fábrica 1: +0,2/s de dinheiro, de 144 → 17% no prazo
        expect(
          pe.rendaPorFabrica * pe.prazoDivida / pe.custoFabrica.first,
          lessThan(pe.jurosSegundo),
        );
        // as duas dívidas juntas cabem nos 2 min de renda (1,2 + 0,7 = 1,9 min), sem sobra
        expect(
          pe.minutosDeRenda * (1 + pe.jurosIniciais) +
              pe.minutosDeRendaSegundo * (1 + pe.jurosSegundo),
          lessThanOrEqualTo(pe.prazoDivida / 60),
        );
      },
    );

    test(
      'o 2º empréstimo renova com 60% e depois 80%; a 3ª falta dele também termina o jogo',
      () {
        final p = semRenda();
        p.eco!.segunda[kJogador] = Divida(140, p.tempo + 120);
        p.avancar(120.01);
        expect(p.eco!.segunda[kJogador]!.faltas, 1);
        expect(p.eco!.segunda[kJogador]!.devido, closeTo(140 * 1.6, 1e-9));
        p.avancar(120);
        expect(
          p.eco!.segunda[kJogador]!.devido,
          closeTo(140 * 1.6 * 1.8, 1e-9),
        );
        expect(p.resultado, Resultado.andamento);
        p.avancar(120);
        expect(p.eco!.jogadorFaliu, isTrue);
        expect(p.resultado, Resultado.derrota);
        expect(p.eco!.segunda[kJogador], isNull);
      },
    );

    test(
      'no vencimento, cada empréstimo se paga sozinho com o dinheiro que há',
      () {
        final p = semRenda();
        p.eco!.divida[kJogador] = Divida(120, p.tempo + 50);
        p.eco!.segunda[kJogador] = Divida(70, p.tempo + 100);
        p.eco!.dinheiro[kJogador] = 200;
        p.avancar(50.01);
        expect(p.eco!.divida[kJogador], isNull);
        expect(p.eco!.segunda[kJogador], isNotNull);
        p.avancar(50);
        expect(p.eco!.segunda[kJogador], isNull);
        expect(p.eco!.dinheiro[kJogador], closeTo(10, 1e-6));
      },
    );

    test('a IA não pega o 2º empréstimo', () {
      final p = nova();
      final ia = p.mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
      expect(p.estado[ia].dono, 1);
      p.eco!.divida[1] = Divida(100, p.tempo + 100);
      p.eco!.dinheiro[1] = 0;
      for (var k = 0; k < 200; k++) {
        p.avancar(0.5);
      }
      expect(p.eco!.segunda[1], isNull);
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
        e.segunda[kJogador] = Divida(70, p.tempo + 90);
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
        final d2 = f.segunda[kJogador]!;
        expect(
          [d2.devido, d2.vence, d2.faltas, d2.renovar],
          [70, p.tempo + 90, 0, false],
        );
        // salvo de antes do 2º empréstimo (v0.24.0 e anteriores): sem "div2", abre sem ele
        (j['eco'] as Map<String, dynamic>).remove('div2');
        final velho = Partida.deJson(mundo, j)!;
        expect(velho.eco!.segunda[kJogador], isNull);
        expect(velho.eco!.divida[kJogador]!.devido, 168);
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

  group('mapa dividido (v0.27.0)', () {
    final eco = carregarMundoEconomiaDeTeste();

    test(
      'os tipos das partes: a principal fica com o do país; gelo, deserto e montanha são Remotos',
      () {
        final p = Partida.nova(
          eco,
          const Config(adversarios: 3, semente: 1, modo: Modo.economia),
        );
        TipoTerritorio tipo(String id) => p.tipo(idx(eco, id));
        expect(tipo('USA'), TipoTerritorio.potencia);
        expect(tipo('CHN'), TipoTerritorio.potencia);
        expect(tipo('CAN'), TipoTerritorio.potencia);
        expect(tipo('AUS'), TipoTerritorio.potencia);
        expect(tipo('RUS'), TipoTerritorio.comum);
        expect(tipo('BRA'), TipoTerritorio.comum);
        expect(tipo('USA_O'), TipoTerritorio.comum);
        expect(tipo('BRA_N'), TipoTerritorio.comum);
        for (final id in ['CAN_N', 'RUS_SIB', 'RUS_ORI', 'CHN_O', 'AUS_O']) {
          expect(tipo(id), TipoTerritorio.remoto, reason: id);
        }
      },
    );

    test(
      'os aviões neutros seguem a régua de hoje: país fora da divisão começa igual',
      () {
        final hoje = Partida.nova(
          mundo,
          const Config(adversarios: 3, semente: 1, modo: Modo.economia),
        );
        final p = Partida.nova(
          eco,
          const Config(adversarios: 3, semente: 1, modo: Modo.economia),
        );
        for (final id in ['ARG', 'KAZ', 'IND', 'DZA', 'GRL', 'MNG']) {
          expect(
            p.estado[idx(eco, id)].tropas,
            hoje.estado[idx(mundo, id)].tropas,
            reason: id,
          );
        }
        // cada parte começa com menos aviões que o país inteiro
        expect(
          p.estado[idx(eco, 'RUS_SIB')].tropas,
          lessThan(hoje.estado[idx(mundo, 'RUS')].tropas),
        );
      },
    );

    test(
      'a guarda no começo vale mais só com o parâmetro (padrão: como hoje; v0.29.0, era a capital)',
      () {
        final p = Partida.nova(
          eco,
          const Config(adversarios: 3, semente: 1, modo: Modo.economia),
        )..iniciar(idx(eco, 'BRA'));
        expect(p.guardaMaxima, kGuardaMax);
        p.eco!.p = const ParametrosEconomia(capitalNoComeco: 2);
        expect(p.guardaMaxima, kGuardaMax * 2);
        p.tempo = 121;
        expect(p.guardaMaxima, kGuardaMax);
      },
    );
  });
}
