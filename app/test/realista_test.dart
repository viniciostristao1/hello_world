import 'package:conquista_mundo/game/partida.dart';
import 'package:conquista_mundo/game/pontuacao.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ajuda.dart';

void main() {
  final mundo = carregarMundoDeTeste();
  final bra = idx(mundo, 'BRA'), arg = idx(mundo, 'ARG');

  Partida nova({
    Modo modo = Modo.realista,
    int adversarios = 3,
    int semente = 7,
    double limite = 0,
    Dificuldade d = Dificuldade.normal,
  }) {
    final p = Partida.nova(
      mundo,
      Config(
        adversarios: adversarios,
        semente: semente,
        modo: modo,
        limite: limite,
        dificuldade: d,
      ),
    );
    p.iaAtiva = false;
    p.diplomaciaAtiva = false;
    p.iniciar(bra);
    return p;
  }

  group('tipos de território', () {
    test('o tipo é fixo por país e as cinco classes aparecem no mapa', () {
      final vistos = <TipoTerritorio>{};
      for (final i in mundo.jogaveis) {
        final t = mundo.territorios[i];
        expect(tipoPorId(t.id), tipoPorId(t.id));
        vistos.add(tipoPorId(t.id));
      }
      expect(vistos, TipoTerritorio.values.toSet());
    });

    test('modo simples: todos planície; modo realista: usa o tipo do país', () {
      final simples = nova(modo: Modo.classico);
      final real = nova();
      for (final i in mundo.jogaveis) {
        expect(simples.tipo(i), TipoTerritorio.planicie);
        expect(real.tipo(i), tipoPorId(mundo.territorios[i].id));
      }
    });

    test(
      'a produção de cada território segue o tipo (no realista) e é igual no simples',
      () {
        for (final modo in Modo.values) {
          final p = nova(modo: modo, adversarios: 1);
          final ia = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
          for (final i in [bra, ia]) {
            p.estado[i].tropas = 10;
          }
          p.avancar(10);
          final f = modo == Modo.realista ? p.tipo(bra).producao : 1.0;
          expect(
            p.estado[bra].tropas - 10,
            closeTo(10 * f, 0.01),
            reason: '$modo',
          );
        }
      },
    );

    test(
      'defesa: cada atacante derruba 1/defesa defensores; empate fica com o defensor',
      () {
        final p = nova(adversarios: 1);
        // escolhe um território com defesa 1,5 (fortaleza) para o teste
        final forte = mundo.jogaveis.firstWhere(
          (i) =>
              p.tipo(i) == TipoTerritorio.fortaleza &&
              p.estado[i].dono == kNeutro,
        );
        p.estado[forte].tropas = 20; // defesa efetiva 30
        p.estado[bra].tropas = 40;
        p.enviar([bra], forte, kJogador);
        p.avancar(p.esquadroes.first.duracao + 0.01);
        expect(p.estado[forte].dono, kJogador);
        expect(p.estado[forte].tropas, closeTo(10, 1.5), reason: '40 − 30');
      },
    );

    test(
      'defesa: o ataque que não vence deixa o defensor com (defesa − ataque)/defesa',
      () {
        final p = nova(adversarios: 1);
        final forte = mundo.jogaveis.firstWhere(
          (i) =>
              p.tipo(i) == TipoTerritorio.fortaleza &&
              p.estado[i].dono == kNeutro,
        );
        p.estado[forte].tropas = 20; // 30 efetivos
        p.estado[bra].tropas = 15;
        p.enviar([bra], forte, kJogador);
        p.avancar(p.esquadroes.first.duracao + 0.01);
        expect(p.estado[forte].dono, kNeutro);
        expect(
          p.estado[forte].tropas,
          closeTo(10, 1.5),
          reason: '(30 − 15)/1,5',
        );
      },
    );

    test('no modo simples a conta é a de sempre: 30 contra 20 sobra 10', () {
      final p = nova(modo: Modo.classico, adversarios: 1);
      final alvo = mundo.jogaveis.firstWhere(
        (i) => p.estado[i].dono == kNeutro,
      );
      p.estado[alvo].tropas = 20;
      p.estado[bra].tropas = 30;
      p.enviar([bra], alvo, kJogador);
      p.avancar(p.esquadroes.first.duracao + 0.01);
      expect(p.estado[alvo].tropas, closeTo(10, 1.2));
    });
  });

  group('tratados de paz', () {
    test('só existem no modo realista', () {
      final p = nova(modo: Modo.classico);
      expect(p.proporTratado(kJogador, 1), RespostaTratado.modoClassico);
      expect(p.tratado(kJogador, 1), isFalse);
    });

    test(
      'aceito: vale por 3 minutos, a IA não ataca o parceiro e o tratado acaba sozinho',
      () {
        final p = nova(adversarios: 2)..aceitaTratadoForcado = 1;
        expect(p.proporTratado(kJogador, 1), RespostaTratado.aceitou);
        expect(p.tratado(kJogador, 1), isTrue);
        expect(p.tratado(1, kJogador), isTrue);
        expect(p.proporTratado(kJogador, 1), RespostaTratado.jaTem);
        // a IA 1 nunca escolhe o jogador como alvo enquanto dura
        for (var k = 0; k < 40; k++) {
          final alvo = p.alvoDaIA(1);
          expect(alvo == null || p.estado[alvo].dono != kJogador, isTrue);
        }
        p.avancar(Partida.kDuracaoTratado - 1);
        expect(p.tratado(kJogador, 1), isTrue);
        p.avancar(2);
        expect(p.tratado(kJogador, 1), isFalse);
        expect(p.avisos.any((a) => a.tipo == TipoAviso.fimTratado), isTrue);
      },
    );

    test('recusado: o jogador espera 20 s para pedir de novo', () {
      final p = nova(adversarios: 2)..aceitaTratadoForcado = 0;
      expect(p.proporTratado(kJogador, 1), RespostaTratado.recusou);
      expect(p.proporTratado(kJogador, 1), RespostaTratado.aguarde);
      expect(p.esperaTratadoPara(1), closeTo(Partida.kEsperaAposRecusa, 0.01));
    });

    test(
      'atacar o parceiro rompe o tratado e marca o agressor como traidor',
      () {
        final p = nova(adversarios: 2)..aceitaTratadoForcado = 1;
        p.proporTratado(kJogador, 1);
        final dele = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
        p.estado[bra].tropas = 30;
        p.enviar([bra], dele, kJogador);
        expect(p.tratado(kJogador, 1), isFalse);
        expect(p.desconfiam(kJogador), isTrue);
        expect(p.avisos.any((a) => a.tipo == TipoAviso.quebrou), isTrue);
        // ninguém aceita aliança nem tratado de um traidor
        expect(p.propor(kJogador, 2), RespostaAlianca.desconfiam);
        expect(p.proporTratado(kJogador, 2), RespostaTratado.desconfiam);
        p.avancar(Partida.kDuracaoDesconfianca + 1);
        expect(p.desconfiam(kJogador), isFalse);
      },
    );

    test('declarar guerra a um parceiro de tratado também o rompe', () {
      final p = nova(adversarios: 2)..aceitaTratadoForcado = 1;
      p.proporTratado(kJogador, 1);
      p.declararGuerra(kJogador, 1);
      expect(p.tratado(kJogador, 1), isFalse);
      expect(p.emGuerra(kJogador, 1), isTrue);
      expect(p.desconfiam(kJogador), isTrue);
    });
  });

  group('traição', () {
    test(
      'declarar guerra a um aliado é traição no realista (aviso e desconfiança), não no simples',
      () {
        for (final modo in Modo.values) {
          final p = nova(modo: modo, adversarios: 2)..exigeAvioesForcado = 0;
          p.estado[bra].tropas = 99;
          expect(p.propor(kJogador, 1), RespostaAlianca.aceitou);
          p.declararGuerra(kJogador, 1);
          final real = modo == Modo.realista;
          expect(p.desconfiam(kJogador), real, reason: '$modo');
          expect(
            p.avisos.any((a) => a.tipo == TipoAviso.traicao),
            real,
            reason: '$modo',
          );
        }
      },
    );

    test(
      'a IA mais forte às vezes trai o aliado, mas raramente; no simples, nunca',
      () {
        int traicoes(Modo modo) {
          var n = 0;
          for (var k = 0; k < 600; k++) {
            final p = nova(
              modo: modo,
              adversarios: 2,
              semente: k + 1,
              d: Dificuldade.dificil,
            )..exigeAvioesForcado = 0;
            p.propor(1, 2);
            for (final i in mundo.jogaveis) {
              if (p.estado[i].dono == 1) p.estado[i].tropas = 90;
              if (p.estado[i].dono == 2) p.estado[i].tropas = 5;
            }
            p.diplomaciaDaIAParaTeste(1);
            if (p.avisos.any((a) => a.tipo == TipoAviso.traicao)) n++;
          }
          return n;
        }

        expect(traicoes(Modo.classico), 0);
        final n = traicoes(Modo.realista);
        expect(n, greaterThan(0));
        expect(n, lessThan(600 * 0.2));
      },
    );
  });

  group('tempo limite e pontuação', () {
    test(
      'com limite, no fim vence quem tem mais mundo (o jogador e aliados contra cada rival)',
      () {
        final p = nova(modo: Modo.classico, adversarios: 2, limite: 100);
        for (final i in mundo.jogaveis) {
          p.estado[i].dono = p.estado[i].dono == kNeutro
              ? kJogador
              : p.estado[i].dono;
        }
        p.avancar(99);
        expect(p.resultado, Resultado.andamento);
        expect(p.restante, closeTo(1, 0.01));
        p.avancar(2);
        expect(p.resultado, Resultado.vitoria);
        expect(p.tempoEsgotado, isTrue);

        final q = nova(modo: Modo.classico, adversarios: 2, limite: 50);
        for (final i in mundo.jogaveis) {
          if (q.estado[i].dono == kNeutro) q.estado[i].dono = 1;
        }
        q.avancar(51);
        expect(q.resultado, Resultado.derrota);
        expect(q.tempoEsgotado, isTrue);
      },
    );

    test('sem limite a partida não acaba por tempo', () {
      final p = nova(modo: Modo.classico);
      p.avancar(5000);
      expect(p.resultado, Resultado.andamento);
      expect(p.restante, isNull);
    });

    test(
      'pontuação: vitória vale mais, nível e rivais multiplicam, realista ×1,25',
      () {
        Partida fim(Resultado r, Dificuldade d, int adv, Modo m, double t) {
          final p = Partida.nova(
            mundo,
            Config(adversarios: adv, dificuldade: d, modo: m),
          )..iniciar(bra);
          p.resultado = r;
          p.tempo = t;
          return p;
        }

        final derrota = calcularPontos(
          fim(Resultado.derrota, Dificuldade.normal, 3, Modo.classico, 600),
        );
        final vitoria = calcularPontos(
          fim(Resultado.vitoria, Dificuldade.normal, 3, Modo.classico, 600),
        );
        expect(vitoria, greaterThan(derrota + 1500));
        final rapida = calcularPontos(
          fim(Resultado.vitoria, Dificuldade.normal, 3, Modo.classico, 300),
        );
        expect(rapida, greaterThan(vitoria), reason: 'mais rápido pontua mais');
        final dificil = calcularPontos(
          fim(Resultado.vitoria, Dificuldade.dificil, 3, Modo.classico, 600),
        );
        expect(dificil, closeTo(vitoria * 2 / 1.5, 2));
        final real = calcularPontos(
          fim(Resultado.vitoria, Dificuldade.normal, 3, Modo.realista, 600),
        );
        expect(real, closeTo(vitoria * 1.25, 2));
        final mais = calcularPontos(
          fim(Resultado.vitoria, Dificuldade.normal, 11, Modo.classico, 600),
        );
        expect(mais, greaterThan(vitoria));
      },
    );

    test(
      'o desafio do dia tem sempre a mesma semente e regras para a mesma data',
      () {
        final a = Config.doDia(DateTime(2026, 12, 14, 8));
        final b = Config.doDia(DateTime(2026, 12, 14, 23));
        final c = Config.doDia(DateTime(2026, 12, 15));
        expect(a.semente, b.semente);
        expect(a.semente, isNot(c.semente));
        expect(a.desafio, '2026-12-14');
        expect(a.limite, 600);
        expect(a.adversarios, 5);
      },
    );
  });

  test('jogo salvo guarda modo, limite, desafio, tratados e traidores', () {
    final p = nova(adversarios: 2, limite: 300)..aceitaTratadoForcado = 1;
    p.proporTratado(kJogador, 1);
    p.declararGuerra(kJogador, 2); // não aliados: só guerra
    p.estado[arg].tropas = 3;
    final q = Partida.deJson(mundo, p.toJson())!;
    expect(q.config.modo, Modo.realista);
    expect(q.config.limite, 300);
    expect(q.tratado(kJogador, 1), isTrue);
    expect(
      q.tratadoRestante(kJogador, 1),
      closeTo(Partida.kDuracaoTratado, 0.5),
    );
    final r = nova(adversarios: 2)..aceitaTratadoForcado = 1;
    r.proporTratado(kJogador, 1);
    r.quebrarTratado(kJogador, 1);
    final s = Partida.deJson(mundo, r.toJson())!;
    expect(s.desconfiam(kJogador), isTrue);
  });
}
