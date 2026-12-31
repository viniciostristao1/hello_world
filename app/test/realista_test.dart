import 'package:conquista_mundo/game/partida.dart';
import 'package:conquista_mundo/game/pontuacao.dart';
import 'package:conquista_mundo/models/mundo.dart';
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
    test(
      'o tipo é fixo por país, vem da lista e as três classes aparecem no mapa',
      () {
        final vistos = <TipoTerritorio>{};
        for (final i in mundo.jogaveis) {
          final t = mundo.territorios[i];
          expect(tipoPorId(t.id), tipoPorId(t.id));
          vistos.add(tipoPorId(t.id));
        }
        expect(vistos, TipoTerritorio.values.toSet());
        expect(tipoPorId('USA'), TipoTerritorio.potencia);
        expect(tipoPorId('BRA'), TipoTerritorio.comum);
        expect(tipoPorId('MNG'), TipoTerritorio.remoto);
        expect(TipoTerritorio.potencia.producao, 1.3);
        expect(TipoTerritorio.potencia.defesa, 1.0);
      },
    );

    test('modo simples: todos comuns; modo realista: usa o tipo do país', () {
      final simples = nova(modo: Modo.classico);
      final real = nova();
      for (final i in mundo.jogaveis) {
        expect(simples.tipo(i), TipoTerritorio.comum);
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
          final f = modo == Modo.classico ? 1.0 : p.tipo(bra).producao;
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
        // escolhe um território com defesa 1,4 (remoto) para o teste
        final forte = mundo.jogaveis.firstWhere(
          (i) =>
              p.tipo(i) == TipoTerritorio.remoto && p.estado[i].dono == kNeutro,
        );
        p.estado[forte].tropas = 20; // defesa efetiva 28
        p.estado[bra].tropas = 40;
        p.enviar([bra], forte, kJogador);
        p.avancar(p.esquadroes.first.fim + 0.01);
        expect(p.estado[forte].dono, kJogador);
        expect(p.estado[forte].tropas, closeTo(12, 1.5), reason: '40 − 28');
      },
    );

    test(
      'defesa: o ataque que não vence deixa o defensor com (defesa − ataque)/defesa',
      () {
        final p = nova(adversarios: 1);
        final forte = mundo.jogaveis.firstWhere(
          (i) =>
              p.tipo(i) == TipoTerritorio.remoto && p.estado[i].dono == kNeutro,
        );
        p.estado[forte].tropas = 20; // 28 efetivos
        p.estado[bra].tropas = 15;
        p.enviar([bra], forte, kJogador);
        p.avancar(p.esquadroes.first.fim + 0.01);
        expect(p.estado[forte].dono, kNeutro);
        expect(
          p.estado[forte].tropas,
          closeTo(9.3, 1.5),
          reason: '(28 − 15)/1,4',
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
      p.avancar(p.esquadroes.first.fim + 0.01);
      expect(p.estado[alvo].tropas, closeTo(10, 1.2));
    });
  });

  group('guerra e aliança', () {
    test(
      'declarar guerra a um aliado: sai da aliança e vira inimigo, sem punição (nos dois modos)',
      () {
        for (final modo in Modo.values) {
          final p = nova(modo: modo, adversarios: 2)..exigeAvioesForcado = 0;
          p.estado[bra].tropas = 99;
          expect(p.propor(kJogador, 1), RespostaAlianca.aceitou);
          p.declararGuerra(kJogador, 1);
          expect(p.aliados(kJogador, 1), isFalse, reason: '$modo');
          expect(p.emGuerra(kJogador, 1), isTrue, reason: '$modo');
          // pode fechar aliança com outro em seguida, sem espera
          expect(p.propor(kJogador, 2), RespostaAlianca.aceitou);
        }
      },
    );

    test(
      'a IA mais forte às vezes declara guerra ao aliado, mas raramente; no simples, nunca',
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
            if (p.avisos.any((a) => a.tipo == TipoAviso.guerra)) n++;
          }
          return n;
        }

        expect(traicoes(Modo.classico), 0);
        final n = traicoes(Modo.realista);
        expect(n, greaterThan(0));
        expect(n, lessThan(600 * 0.2));
      },
    );

    test(
      'reforço a aliado soma tropas inteiras, sem multiplicador de defesa',
      () {
        final p = nova(adversarios: 1)..exigeAvioesForcado = 0;
        p.estado[bra].tropas = 99;
        final remoto = mundo.jogaveis.firstWhere(
          (i) => p.tipo(i) == TipoTerritorio.remoto && p.estado[i].dono == 1,
          orElse: () => -1,
        );
        if (remoto < 0) return;
        p.propor(kJogador, 1);
        final antes = p.estado[remoto].tropas;
        p.estado[bra].tropas = 10;
        p.enviar([bra], remoto, kJogador);
        p.avancar(p.esquadroes.first.fim + 0.01);
        expect(p.estado[remoto].tropas, closeTo(antes + 10, 2));
      },
    );
  });

  group('melhorias', () {
    Partida comMelhorias() {
      final p = nova(adversarios: 1);
      return p;
    }

    test(
      'custam 30, 60 e 100 na ordem de compra no mesmo país; depósito 150 fixo',
      () {
        final p = comMelhorias();
        expect(p.custoMelhoria(bra, Melhoria.porto), 30);
        expect(p.custoMelhoria(bra, Melhoria.deposito), 150);
        p.estado[bra].tropas = 90;
        expect(
          p.melhorar(bra, Melhoria.porto, kJogador),
          RespostaMelhoria.comprou,
        );
        expect(p.estado[bra].tropas, closeTo(60, 0.01));
        expect(p.custoMelhoria(bra, Melhoria.fortaleza), 60);
        expect(p.custoMelhoria(bra, Melhoria.porto), isNull, reason: 'já tem');
        expect(p.custoMelhoria(bra, Melhoria.deposito), 150);
        expect(
          p.melhorar(bra, Melhoria.fortaleza, kJogador),
          RespostaMelhoria.comprou,
        );
        expect(p.custoMelhoria(bra, Melhoria.aeroporto), 100);
        expect(
          p.melhorar(bra, Melhoria.porto, kJogador),
          RespostaMelhoria.jaTem,
        );
      },
    );

    test(
      'sem aviões não compra; o custo é dividido por igual entre todos os países seus',
      () {
        final p = comMelhorias();
        for (final i in mundo.jogaveis) {
          if (p.estado[i].dono == kJogador) p.estado[i].tropas = 5;
        }
        p.estado[bra].tropas = 20;
        expect(
          p.melhorar(bra, Melhoria.porto, kJogador),
          RespostaMelhoria.semAvioes,
        );
        expect(p.estado[bra].melhorias, 0);
        final livres = mundo.jogaveis
            .where((i) => p.estado[i].dono == kNeutro)
            .take(2)
            .toList();
        for (final i in livres) {
          p.estado[i]
            ..dono = kJogador
            ..tropas = 40;
        }
        p.estado[bra].tropas = 40;
        // 3 países com 40: cada um paga 10 dos 30
        expect(
          p.melhorar(bra, Melhoria.porto, kJogador),
          RespostaMelhoria.comprou,
        );
        for (final i in [bra, ...livres]) {
          expect(p.estado[i].tropas, closeTo(30, 0.01));
        }
        // 60 em 3 países: 20 cada
        expect(
          p.melhorar(bra, Melhoria.fortaleza, kJogador),
          RespostaMelhoria.comprou,
        );
        for (final i in [bra, ...livres]) {
          expect(p.estado[i].tropas, closeTo(10, 0.01));
        }
      },
    );

    test(
      'quem não tem a parte paga o que tem e os outros cobrem; a sobra do arredondamento vai a quem tem mais',
      () {
        final p = comMelhorias();
        for (final i in mundo.jogaveis) {
          if (p.estado[i].dono == kJogador) p.estado[i].tropas = 0;
        }
        final livres = mundo.jogaveis
            .where((i) => p.estado[i].dono == kNeutro)
            .take(2)
            .toList();
        for (final i in livres) {
          p.estado[i].dono = kJogador;
        }
        p.estado[bra].tropas = 3; // paga só 3 dos 10 da parte
        p.estado[livres[0]].tropas = 50;
        p.estado[livres[1]].tropas = 40;
        expect(
          p.melhorar(bra, Melhoria.porto, kJogador),
          RespostaMelhoria.comprou,
        );
        expect(p.estado[bra].tropas, closeTo(0, 0.01));
        final a = 50 - p.estado[livres[0]].tropas,
            b = 40 - p.estado[livres[1]].tropas;
        expect(a + b, closeTo(27, 0.01), reason: '30 − 3');
        expect(a, greaterThanOrEqualTo(b));
      },
    );

    test('só no modo realista e só em país seu', () {
      final s = nova(modo: Modo.classico, adversarios: 1);
      s.estado[bra].tropas = 99;
      expect(
        s.melhorar(bra, Melhoria.porto, kJogador),
        RespostaMelhoria.modoSimples,
      );
      final p = comMelhorias();
      final alheio = mundo.jogaveis.firstWhere(
        (i) => p.estado[i].dono != kJogador,
      );
      expect(
        p.melhorar(alheio, Melhoria.porto, kJogador),
        RespostaMelhoria.naoEhSeu,
      );
    });

    test(
      'Fortaleza ×1,5 na defesa, Porto ×1,5 na produção, Depósito sobe o limite para 150',
      () {
        final p = comMelhorias();
        final base = p.defesaDe(bra);
        final prod = 10.0;
        p.estado[bra].tropas = 99;
        p.melhorar(bra, Melhoria.fortaleza, kJogador);
        expect(p.defesaDe(bra), closeTo(base * 1.5, 1e-9));
        p.estado[bra].tropas = 99;
        p.melhorar(bra, Melhoria.porto, kJogador);
        p.estado[bra].tropas = 10;
        p.avancar(prod);
        expect(
          p.estado[bra].tropas - 10,
          closeTo(prod * p.tipo(bra).producao * 1.5, 0.05),
        );
        expect(p.tetoDe(bra), 99);
        p.estado[bra].tropas = 99;
        p.estado[mundo.jogaveis.firstWhere((i) => p.estado[i].dono == kNeutro)]
          ..dono = kJogador
          ..tropas = 99;
        expect(
          p.melhorar(bra, Melhoria.deposito, kJogador),
          RespostaMelhoria.comprou,
        );
        expect(p.tetoDe(bra), 150);
        p.estado[bra].tropas = 98;
        p.avancar(100);
        expect(p.estado[bra].tropas, greaterThan(99));
      },
    );

    test('Aeroporto: os aviões que saem voam ×1,5 mais rápido', () {
      final p = comMelhorias();
      final alvo = mundo.jogaveis.firstWhere(
        (i) => p.estado[i].dono == kNeutro,
      );
      p.estado[bra].tropas = 50;
      p.enviar([bra], alvo, kJogador);
      final lenta = p.esquadroes.last.duracao;
      p.esquadroes.clear();
      p.estado[bra].tropas = 99;
      p.melhorar(bra, Melhoria.aeroporto, kJogador);
      p.estado[bra].tropas = 50;
      p.enviar([bra], alvo, kJogador);
      expect(p.esquadroes.last.duracao, closeTo(lenta / 1.5, 0.01));
    });

    test(
      'conquistado, o território perde as melhorias; o jogo salvo guarda as melhorias',
      () {
        final p = comMelhorias();
        p.estado[bra].tropas = 99;
        p.melhorar(bra, Melhoria.fortaleza, kJogador);
        final q = Partida.deJson(mundo, p.toJson())!;
        expect(q.estado[bra].tem(Melhoria.fortaleza), isTrue);
        q.contagem[kJogador] = 2; // com 1 país só valeria a defesa de capital
        final d = q.defesaDe(bra);
        q.estado[bra].tropas = 5;
        final ia = 1;
        final origem = mundo.jogaveis.firstWhere((i) => q.estado[i].dono == ia);
        q.estado[origem].tropas = 99;
        q
          ..producaoVivo = 0
          ..iaAtiva = false; // só o ataque, sem a IA comprar melhoria depois
        q.enviar([origem], bra, ia);
        q.avancar(q.esquadroes.first.fim + 0.01);
        expect(d, greaterThan(1.4));
        expect(q.estado[bra].dono, ia);
        expect(q.estado[bra].melhorias, 0);
      },
    );

    test(
      'a IA compra melhorias quando sobra (só no realista, e guarda aviões para atacar)',
      () {
        var compras = 0;
        for (var k = 0; k < 40; k++) {
          final p = nova(
            adversarios: 1,
            semente: k + 1,
            d: Dificuldade.dificil,
          );
          for (final i in mundo.jogaveis) {
            if (p.estado[i].dono == 1) p.estado[i].tropas = 90;
          }
          p.jogadaIA(1);
          for (final i in mundo.jogaveis) {
            if (p.estado[i].dono == 1 && p.estado[i].melhorias != 0) compras++;
          }
        }
        expect(compras, greaterThan(10));
        final s = nova(
          modo: Modo.classico,
          adversarios: 1,
          d: Dificuldade.dificil,
        );
        for (final i in mundo.jogaveis) {
          if (s.estado[i].dono == 1) s.estado[i].tropas = 90;
        }
        for (var k = 0; k < 20; k++) {
          s.jogadaIA(1);
        }
        expect(mundo.jogaveis.every((i) => s.estado[i].melhorias == 0), isTrue);
      },
    );
  });

  group('neblina, envio parcial, alerta e histórico', () {
    Partida comNeblina({bool neblina = true, Modo modo = Modo.realista}) {
      final p = Partida.nova(
        mundo,
        Config(adversarios: 3, semente: 7, modo: modo, neblina: neblina),
      );
      p.iaAtiva = false;
      p.diplomaciaAtiva = false;
      p.iniciar(bra);
      return p;
    }

    test(
      'neblina: números só perto dos seus países e dos de aliados; sem neblina ou no simples, tudo à vista',
      () {
        final p = comNeblina();
        expect(p.numeroVisivel(bra), isTrue);
        final longe = mundo.jogaveis.firstWhere(
          (i) =>
              (mundo.territorios[i].ancora - mundo.territorios[bra].ancora)
                  .distance >
              Partida.kAlcanceVisao * 1.5,
        );
        expect(p.numeroVisivel(longe), isFalse);
        p.estado[longe].dono = kJogador; // virou seu
        expect(p.numeroVisivel(longe), isTrue);
        for (final i in mundo.jogaveis) {
          expect(comNeblina(neblina: false).numeroVisivel(i), isTrue);
          expect(comNeblina(modo: Modo.classico).numeroVisivel(i), isTrue);
        }
      },
    );

    test(
      'o jogo salvo guarda a neblina, a produção escolhida no jogo e o histórico',
      () {
        final p = comNeblina()..producaoVivo = 2.5;
        p.avancar(12);
        final q = Partida.deJson(mundo, p.toJson())!;
        expect(q.config.neblina, isTrue);
        expect(q.producaoVivo, 2.5);
        expect(q.historico.length, p.historico.length);
        expect(q.historico.length, greaterThanOrEqualTo(2));
      },
    );

    test(
      'a produção do jogo vale para todos: dobrar a produção dobra o ganho',
      () {
        final a = nova(adversarios: 1)..producaoVivo = 1;
        final b = nova(adversarios: 1)..producaoVivo = 2;
        a.estado[bra].tropas = 10;
        b.estado[bra].tropas = 10;
        a.avancar(5);
        b.avancar(5);
        expect(
          b.estado[bra].tropas - 10,
          closeTo((a.estado[bra].tropas - 10) * 2, 0.05),
        );
      },
    );

    test(
      'enviar metade manda metade dos aviões (no mínimo 1) e o resto fica',
      () {
        final p = nova(adversarios: 1);
        final alvo = mundo.jogaveis.firstWhere(
          (i) => p.estado[i].dono == kNeutro,
        );
        p.estado[bra].tropas = 41;
        p.enviar([bra], alvo, kJogador, fracao: 0.5);
        expect(p.esquadroes.single.quantidade, 20);
        expect(p.estado[bra].tropas, closeTo(21, 0.01));
        p.esquadroes.clear();
        p.estado[bra].tropas = 1;
        p.enviar([bra], alvo, kJogador, fracao: 0.5);
        expect(p.esquadroes.single.quantidade, 1);
      },
    );

    test(
      'ataquesA lista só aviões hostis a caminho de países do jogador, o mais urgente primeiro',
      () {
        final p = nova(adversarios: 2)..exigeAvioesForcado = 0;
        final ia = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
        p.estado[ia].tropas = 50;
        expect(p.ataquesA(kJogador), isEmpty);
        p.enviar([ia], bra, 1);
        final a = p.ataquesA(kJogador);
        expect(a.single.destino, bra);
        expect(a.single.quantidade, 50);
        expect(a.single.restante, greaterThan(0));
        // aliado do jogador atacando não conta; ataque ao aliado também não
        p.esquadroes.clear();
        p.estado[bra].tropas = 99;
        expect(p.propor(kJogador, 1), RespostaAlianca.aceitou);
        p.estado[ia].tropas = 50;
        p.enviar([ia], bra, 1);
        expect(p.ataquesA(kJogador), isEmpty);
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
      'pontuação no mapa dividido do Economia (v0.27.0): cada território vale 25 × 37 / 44',
      () {
        final eco = carregarMundoEconomiaDeTeste();
        int pontos(Mundo m, int territorios) {
          final p = Partida.nova(
            m,
            const Config(adversarios: 3, modo: Modo.economia),
          )..iniciar(m.indiceDe('BRA')!);
          p.resultado = Resultado.derrota;
          p.contagem[kJogador] = territorios;
          return calcularPontos(p);
        }

        // 1000 × domínio + 25 × territórios, × 1,5 (normal) × 1,2 (3 rivais) × 1,25 (Economia)
        const mult = 1.5 * 1.2 * 1.25;
        expect(
          pontos(mundo, 10) - pontos(mundo, 0),
          closeTo(25 * 10 * mult, 1),
          reason: 'no mapa de hoje, como antes',
        );
        expect(
          pontos(eco, 44) - pontos(eco, 0),
          closeTo(25 * 37 * mult, 1),
          reason: 'os 44 do mapa dividido valem o que os 37 valiam',
        );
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

  test('jogo salvo guarda modo, limite e desafio', () {
    final p = nova(adversarios: 2, limite: 300);
    p.declararGuerra(kJogador, 2);
    p.estado[arg].tropas = 3;
    final q = Partida.deJson(mundo, p.toJson())!;
    expect(q.config.modo, Modo.realista);
    expect(q.config.limite, 300);
    expect(q.emGuerra(kJogador, 2), isTrue);
  });
}
