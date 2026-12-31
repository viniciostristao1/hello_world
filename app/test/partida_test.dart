import 'dart:convert';

import 'package:conquista_mundo/game/partida.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ajuda.dart';

void main() {
  final mundo = carregarMundoDeTeste();
  final bra = idx(mundo, 'BRA'),
      arg = idx(mundo, 'ARG'),
      usa = idx(mundo, 'USA');

  Partida nova({
    int adversarios = 3,
    int semente = 7,
    Dificuldade d = Dificuldade.normal,
  }) {
    // IAs desligadas por padrão: os testes de regra precisam de alvo e chegada que ninguém mais mexe
    final p =
        Partida.nova(
            mundo,
            Config(adversarios: adversarios, semente: semente, dificuldade: d),
          )
          ..iaAtiva = false
          ..diplomaciaAtiva = false;
    p.iniciar(bra);
    return p;
  }

  /// Roda até todos os aviões pousarem. A produção do tick vem antes da chegada, então os números
  /// no instante do pouso são exatos.
  void ateChegar(Partida p) {
    for (var i = 0; i < 2000 && p.esquadroes.isNotEmpty; i++) {
      p.avancar(0.05);
    }
  }

  void rodar(Partida p, double segundos) {
    for (var t = 0.0; t < segundos; t += 0.05) {
      p.avancar(0.05);
    }
  }

  test(
    'antes de iniciar tudo é neutro, com defesa maior nos países grandes, e nada anda',
    () {
      final p = Partida.nova(mundo, const Config());
      expect(p.iniciada, isFalse);
      expect(p.estado.every((e) => e.dono == kNeutro), isTrue);
      final menor = mundo.jogaveis.reduce(
        (a, b) => mundo.territorios[a].area < mundo.territorios[b].area ? a : b,
      );
      final pequeno = p.estado[menor].tropas,
          grande = p.estado[idx(mundo, 'RUS')].tropas;
      expect(pequeno, inInclusiveRange(8, 30));
      expect(grande, greaterThan(pequeno));
      p.avancar(5);
      expect(p.tempo, 0);
    },
  );

  test(
    'iniciar põe o jogador no país escolhido e cada IA num país diferente e distante',
    () {
      final p = nova(adversarios: 3);
      expect(p.estado[bra].dono, kJogador);
      expect(p.estado[bra].inteiras, kTropasIniciais);
      expect(p.contagem, [1, 1, 1, 1]);
      final donos = [
        for (final i in mundo.jogaveis)
          if (p.estado[i].dono != kNeutro) i,
      ];
      expect(donos.toSet().length, 4);
      final ancora = mundo.territorios[bra].ancora;
      for (final i in donos.where((i) => i != bra)) {
        expect(
          (mundo.territorios[i].ancora - ancora).distance,
          greaterThan(300),
        );
      }
    },
  );

  test('só territórios com dono produzem tropas; o neutro fica parado', () {
    final p = nova();
    final neutro = p.estado[arg].tropas;
    rodar(p, 10);
    expect(p.estado[bra].tropas, closeTo(kTropasIniciais + 10, 0.5));
    expect(p.estado[arg].tropas, neutro);
  });

  test(
    'enviar manda todas as tropas inteiras e cria um esquadrão com tempo de voo',
    () {
      final p = nova();
      expect(p.enviar([bra], arg, kJogador), 1);
      expect(p.estado[bra].inteiras, 0);
      expect(p.esquadroes.single.quantidade, kTropasIniciais);
      expect(p.esquadroes.single.duracao, greaterThanOrEqualTo(0.7));
      expect(p.enviar([bra], arg, kJogador), 0, reason: 'não sobrou tropa');
    },
  );

  test(
    'não manda de território alheio, para si mesmo nem para país não jogável',
    () {
      final p = nova();
      expect(
        p.enviar([usa], arg, kJogador),
        0,
        reason: 'origem sem dono do jogador',
      );
      expect(p.enviar([bra], bra, kJogador), 0);
      final morto = mundo.territorios.firstWhere((t) => !t.jogavel).indice;
      expect(p.enviar([bra], morto, kJogador), 0);
    },
  );

  test(
    'conquista: o que sobra do ataque vira a guarnição do território novo',
    () {
      final p = nova();
      p.estado[arg].tropas = 5;
      p.enviar([bra], arg, kJogador);
      ateChegar(p);
      expect(p.estado[arg].dono, kJogador);
      // os aviões chegam em fila, e o país já produz 1 por segundo para o novo dono do 6º ao último
      expect(p.estado[arg].tropas, closeTo(20 + 19 * kPassoAviao, 0.2));
    },
  );

  test('empate não conquista: a defesa fica com 0', () {
    final p = nova();
    p.estado[arg].tropas = kTropasIniciais.toDouble();
    p.enviar([bra], arg, kJogador);
    ateChegar(p);
    expect(p.estado[arg].dono, kNeutro);
    expect(p.estado[arg].tropas, closeTo(0, 0.01));
  });

  test('ataque que não basta só desgasta a defesa', () {
    final p = nova();
    p.estado[arg].tropas = 40;
    p.enviar([bra], arg, kJogador);
    ateChegar(p);
    expect(p.estado[arg].dono, kNeutro);
    expect(p.estado[arg].tropas, closeTo(15, 0.01));
  });

  test(
    'várias origens: cada uma manda o seu esquadrão e as tropas se somam no alvo',
    () {
      final p = nova()
        ..iaAtiva =
            false; // com voo lento, uma IA poderia atacar o alvo no caminho
      final mex = idx(mundo, 'MEX');
      p.estado[mex]
        ..dono = kJogador
        ..tropas = 10;
      p.estado[arg].tropas = 30;
      expect(p.enviar([bra, mex], arg, kJogador), 2);
      ateChegar(p);
      // 25 + 10 contra 30 = 5; o 1º a chegar conquista e o território já produz até o 2º pousar
      expect(p.estado[arg].dono, kJogador);
      expect(p.estado[arg].tropas, inInclusiveRange(5, 12));
    },
  );

  test('reforço: chegar em território próprio soma tropas', () {
    final p = nova();
    p.estado[arg]
      ..dono = kJogador
      ..tropas = 4;
    p.enviar([bra], arg, kJogador);
    final voo = p
        .esquadroes
        .single
        .fim; // o território de destino também produz até o último avião pousar
    ateChegar(p);
    expect(p.estado[arg].tropas, closeTo(29 + voo, 0.1));
  });

  test('a produção para no teto', () {
    final p = nova();
    p.estado[bra].tropas = kTetoProducao - 1;
    rodar(p, 10);
    expect(p.estado[bra].tropas, kTetoProducao);
  });

  group('produção, 18 jogadores e alianças dinâmicas', () {
    double tropasApos(double producao) {
      final p = Partida.nova(
        mundo,
        Config(adversarios: 2, semente: 1, producao: producao),
      )..iniciar(bra);
      p.iaAtiva = false;
      p.estado[bra].tropas = 10;
      p.avancar(10);
      return p.estado[bra].tropas - 10;
    }

    test(
      'a velocidade de produção multiplica o 1 por segundo (0,25x a 2,5x)',
      () {
        expect(tropasApos(1), closeTo(10, 0.01));
        expect(tropasApos(0.25), closeTo(2.5, 0.01));
        expect(tropasApos(0.5), closeTo(5, 0.01));
        expect(tropasApos(1.5), closeTo(15, 0.01));
        expect(tropasApos(2.5), closeTo(25, 0.01));
      },
    );

    test('produção e cor vão e voltam no jogo salvo', () {
      final p = Partida.nova(
        mundo,
        const Config(adversarios: 2, semente: 1, producao: 1.5, cor: 9),
      )..iniciar(bra);
      final q = Partida.deJson(mundo, p.toJson())!;
      expect(q.config.producao, 1.5);
      expect(q.config.cor, 9);
    });

    test('18 jogadores: 17 rivais começam, cada um com um território', () {
      final p = Partida.nova(
        mundo,
        const Config(adversarios: kMaxAdversarios, semente: 4),
      )..iniciar(bra);
      expect(p.faccoes, 18);
      for (var f = 0; f < 18; f++) {
        expect(p.contagem[f], 1, reason: 'facção $f');
      }
    });

    test('eliminado sai da aliança e libera a vaga para outro entrar', () {
      final p = nova(adversarios: 4)..iaAtiva = false;
      p.exigeAvioesForcado = 0;
      p.estado[bra].tropas = 99;
      expect(p.propor(kJogador, 1), RespostaAlianca.aceitou);
      expect(p.propor(kJogador, 2), RespostaAlianca.aceitou);
      expect(p.propor(kJogador, 3), RespostaAlianca.cheia);
      for (final i in mundo.jogaveis) {
        if (p.estado[i].dono == 2) p.estado[i].dono = 1;
      }
      p.avancar(0.05);
      expect(p.membrosAlianca(kJogador), {kJogador, 1});
      expect(p.propor(kJogador, 3), RespostaAlianca.aceitou);
      expect(p.membrosAlianca(kJogador), {kJogador, 1, 3});
    });

    test('a IA às vezes sai da aliança, mas raramente', () {
      var saidas = 0;
      const rodadas = 400;
      for (var k = 0; k < rodadas; k++) {
        final p = nova(adversarios: 3, semente: k + 1)
          ..iaAtiva = false
          ..diplomaciaAtiva = false;
        p.exigeAvioesForcado = 0;
        p.estado[bra].tropas = 99;
        p.propor(1, 2);
        expect(p.aliados(1, 2), isTrue);
        p.diplomaciaDaIAParaTeste(1);
        if (!p.aliados(1, 2)) saidas++;
      }
      expect(saidas, greaterThan(0));
      expect(saidas, lessThan(rodadas * 0.15));
    });
  });

  group('combate', () {
    test(
      '30 atacam 20: os aviões se anulam e o conquistado fica com o saldo (10), não com 50',
      () {
        final p = nova();
        p.estado[bra].tropas = 30;
        p.estado[arg]
          ..dono = kNeutro
          ..tropas = 20;
        p.enviar([bra], arg, kJogador);
        p.avancar(p.esquadroes.first.fim + 0.01);
        expect(p.estado[arg].dono, kJogador);
        expect(p.estado[arg].inteiras, closeTo(10, 1));
        expect(p.estado[arg].tropas, lessThan(12));
      },
    );

    test('20 contra 30: o defensor fica com 10 e continua dono', () {
      final p = nova();
      p.estado[bra].tropas = 20;
      p.estado[arg]
        ..dono = kNeutro
        ..tropas = 30;
      p.enviar([bra], arg, kJogador);
      p.avancar(p.esquadroes.first.fim + 0.01);
      expect(p.estado[arg].dono, kNeutro);
      expect(p.estado[arg].tropas, closeTo(10, 1));
    });
  });

  group('fim do jogo', () {
    test('derrota: o jogador fica sem território (aviões dele em voo não o salvam)', () {
      final p = nova();
      p.estado[bra].tropas = 30;
      p.enviar([bra], arg, kJogador); // sai tudo, o território continua dele
      expect(p.resultado, Resultado.andamento);
      p.estado[bra].dono = kNeutro; // perdeu o último território com os aviões ainda voando
      expect(p.esquadroes, isNotEmpty);
      p.avancar(0.05);
      expect(p.resultado, Resultado.derrota);
      expect(p.acabou, isTrue);
    });

    test('vitória: sem nenhum inimigo vivo o jogo acaba, mesmo com neutros livres', () {
      final p = nova();
      for (final i in mundo.jogaveis) {
        if (p.estado[i].dono != kJogador) p.estado[i].dono = kNeutro;
      }
      p.avancar(0.05);
      expect(p.resultado, Resultado.vitoria, reason: 'nenhum rival vivo');
      expect(mundo.jogaveis.any((i) => p.estado[i].dono == kNeutro), isTrue, reason: 'ainda há neutros');
    });

    test('vitória: aliados vivos com neutros livres também encerram; um inimigo vivo impede', () {
      final p = nova(adversarios: 2)..exigeAvioesForcado = 0;
      p.estado[bra].tropas = 99;
      expect(p.propor(kJogador, 1), RespostaAlianca.aceitou);
      final inimigo = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 2);
      for (final i in mundo.jogaveis) {
        if (p.estado[i].dono == 2 && i != inimigo) p.estado[i].dono = kNeutro;
      }
      p.avancar(0.05);
      expect(p.resultado, Resultado.andamento, reason: 'a facção 2 ainda vive');
      p.estado[inimigo].dono = kNeutro;
      p.avancar(0.05);
      expect(p.resultado, Resultado.vitoria);
    });

    test('vitória em aliança: o jogador e os aliados têm tudo, mesmo que o jogador só tenha parte', () {
      final p = nova(adversarios: 2)..exigeAvioesForcado = 0;
      p.estado[bra].tropas = 99;
      expect(p.propor(kJogador, 1), RespostaAlianca.aceitou);
      for (final i in mundo.jogaveis) {
        if (p.estado[i].dono != kJogador) p.estado[i].dono = 1;
      }
      p.avancar(0.05);
      expect(p.resultado, Resultado.vitoria);
      expect(p.contagem[kJogador], lessThan(p.totalJogaveis), reason: 'não foi o jogador sozinho');
    });

    test('um rival que não é aliado com um território impede a vitória; eliminar os rivais não basta', () {
      final p = nova(adversarios: 2)..exigeAvioesForcado = 0;
      final inimigo = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 2);
      for (final i in mundo.jogaveis) {
        if (p.estado[i].dono != 2) p.estado[i].dono = kJogador;
      }
      p.avancar(0.05);
      expect(p.resultado, Resultado.andamento, reason: 'a facção 2 ainda tem um território');
      p.estado[inimigo].dono = kJogador;
      p.avancar(0.05);
      expect(p.resultado, Resultado.vitoria);
    });

    test('depois de acabar, nada mais anda e as ordens são ignoradas', () {
      final p = nova();
      for (final i in mundo.jogaveis) {
        p.estado[i].dono = kJogador;
      }
      p.avancar(0.05);
      expect(p.resultado, Resultado.vitoria);
      final t0 = p.tempo;
      p.avancar(5);
      expect(p.tempo, t0);
      expect(p.enviar([bra], arg, kJogador), 0);
    });
  });

  test('as IAs se expandem sozinhas e a mesma semente dá o mesmo jogo', () {
    List<int> jogo() {
      final p = nova(semente: 11, d: Dificuldade.dificil)..iaAtiva = true;
      rodar(p, 90);
      return p.contagem;
    }

    final c = jogo();
    expect(
      c.skip(1).any((n) => n >= 3),
      isTrue,
      reason: 'alguma IA cresceu: $c',
    );
    expect(jogo(), c);
  });

  test(
    'os aviões voam a 1/16 da velocidade original: 16,25 unidades de mapa por segundo',
    () {
      final p = nova();
      p.enviar([bra], arg, kJogador);
      final s = p.esquadroes.single;
      expect(kVelocidadeAviao, 16.25);
      expect(s.duracao, closeTo((s.para - s.de).distance / 16.25, 1e-9));
      expect(
        s.duracao,
        greaterThan(3),
        reason: 'Brasil–Argentina levava ~0,5 s na v0.1',
      );
    },
  );

  group('diplomacia', () {
    Partida jogo({int rivais = 3}) {
      final p = nova(adversarios: rivais, semente: 4)
        ..iaAtiva = false
        ..diplomaciaAtiva = false
        ..exigeAvioesForcado =
            1; // a IA sempre exige mais aviões: resultado determinístico
      p.estado[bra].tropas = 90; // o jogador é o mais forte
      return p;
    }

    test(
      'a IA aceita a aliança se o jogador tem mais aviões, e a guerra entre eles acaba',
      () {
        final p = jogo();
        p.declararGuerra(kJogador, 1);
        expect(p.relacao(kJogador, 1), Relacao.guerra);
        expect(p.propor(kJogador, 1), RespostaAlianca.aceitou);
        expect(p.relacao(kJogador, 1), Relacao.aliada);
        expect(p.emGuerra(kJogador, 1), isFalse);
        expect(p.avisos.last.tipo, TipoAviso.alianca);
      },
    );

    test('a IA recusa se o jogador tem menos aviões que ela', () {
      final p = jogo();
      p.estado[bra].tropas = 5;
      expect(p.propor(kJogador, 1), RespostaAlianca.recusou);
      expect(p.aliados(kJogador, 1), isFalse);
    });

    test('uma aliança tem no máximo 3 jogadores', () {
      final p = jogo(rivais: 4);
      expect(p.propor(kJogador, 1), RespostaAlianca.aceitou);
      expect(p.propor(kJogador, 2), RespostaAlianca.aceitou);
      expect(p.membrosAlianca(kJogador), {0, 1, 2});
      expect(p.propor(kJogador, 3), RespostaAlianca.cheia);
      p
              .estado[p.mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 3)]
              .tropas =
          99;
      expect(p.propor(3, 1), RespostaAlianca.cheia, reason: 'juntaria 3 + 2');
      expect(p.propor(kJogador, 1), RespostaAlianca.jaAliados);
    });

    test(
      'declarar guerra a um aliado tira você da aliança; os outros continuam aliados',
      () {
        final p = jogo(rivais: 3);
        p.propor(kJogador, 1);
        p.propor(kJogador, 2);
        p.declararGuerra(kJogador, 1);
        expect(p.emGuerra(kJogador, 1), isTrue);
        expect(p.aliados(kJogador, 1), isFalse);
        expect(
          p.aliados(kJogador, 2),
          isFalse,
          reason: 'quem sai deixa a aliança inteira',
        );
        expect(p.aliados(1, 2), isTrue);
        expect(p.avisos.last.tipo, TipoAviso.guerra);
      },
    );

    test(
      'tropas mandadas a território de aliado reforçam em vez de atacar',
      () {
        final p = jogo();
        p.propor(kJogador, 1);
        final dele = p.mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
        p.estado[dele].tropas = 10;
        p.enviar([bra], dele, kJogador);
        final s = p.esquadroes.single;
        ateChegar(p);
        expect(p.estado[dele].dono, 1);
        // o território do aliado também produz, até passar do teto no meio dos pousos
        final prod = Dificuldade.normal.producao;
        expect(
          p.estado[dele].tropas,
          inInclusiveRange(100 + s.duracao * prod - 1, 100 + s.fim * prod + 1),
        );
      },
    );

    /// Deixa só dois alvos baratos para a IA [f]: um neutro e um território do jogador.
    ({int neutro, int jogador}) cenario(Partida p, int f) {
      final base = p
          .mundo
          .territorios[p.mundo.jogaveis.firstWhere(
            (i) => p.estado[i].dono == f,
          )]
          .ancora;
      for (final i in p.mundo.jogaveis) {
        if (p.estado[i].dono != f) p.estado[i].tropas = 99;
      }
      final neutro = p.mundo.jogaveis.firstWhere(
        (i) => p.estado[i].dono == kNeutro && i != arg && i != usa,
      );
      double d(int i) => (p.mundo.territorios[i].ancora - base).distance / 50;
      p.estado[neutro].tropas = 20;
      // a IA com 3 países (com 1 ou 2 ela só atacaria neutros, v0.29.0); os 2 novos, pequenos, não
      // mudam a base dela
      for (final i
          in p.mundo.jogaveis
              .where(
                (i) =>
                    p.estado[i].dono == kNeutro &&
                    i != neutro &&
                    i != arg &&
                    i != usa,
              )
              .take(2)
              .toList()) {
        p.estado[i]
          ..dono = f
          ..tropas = 1;
      }
      p.avancar(0);
      p.contagem[kJogador] = 2; // com 1 país só ele teria a guarda de 50
      // sem guerra o neutro ganha por 12 pontos; com guerra o jogador ganha por 8
      p.estado[bra].tropas = p.estado[neutro].tropas + d(neutro) - d(bra) + 12;
      if (p.estado[bra].tropas < 0) p.estado[bra].tropas = 0;
      return (neutro: neutro, jogador: bra);
    }

    test('a IA prioriza atacar quem declarou guerra a ela', () {
      final p = jogo();
      final c = cenario(p, 1);
      if (p.estado[bra].tropas == 0) return; // geometria sem folga para o teste
      expect(p.alvoDaIA(1), c.neutro, reason: 'sem guerra, o mais barato');
      p.declararGuerra(kJogador, 1);
      expect(
        p.alvoDaIA(1),
        c.jogador,
        reason: 'em guerra, o inimigo vem primeiro',
      );
    });

    test('a IA nunca escolhe território de aliado como alvo', () {
      final p = jogo();
      cenario(p, 1);
      p.estado[bra].tropas = 1; // o mais barato do mapa
      expect(
        p.alvoDaIA(1),
        bra,
        reason: 'sem aliança a IA ataca o território mais fraco',
      );
      p.estado[bra].tropas = 90;
      expect(p.propor(kJogador, 1), RespostaAlianca.aceitou);
      p.estado[bra].tropas = 1; // continua o mais barato, mas agora é de aliado
      for (var k = 0; k < 20; k++) {
        expect(p.estado[p.alvoDaIA(1)!].dono, isNot(kJogador));
      }
    });

    test('a IA pede aliança ao jogador; ele aceita (ou deixa expirar)', () {
      final p = nova(semente: 9)..diplomaciaAtiva = true;
      for (var t = 0.0; t < 400 && p.pedido == null; t += 0.05) {
        p.avancar(0.05);
      }
      expect(p.pedido, isNotNull, reason: 'em 400 s alguma IA deveria pedir');
      final de = p.pedido!.de;
      p.responderPedido(true);
      expect(p.pedido, isNull);
      expect(p.aliados(kJogador, de), isTrue);

      final q = nova(semente: 9)..diplomaciaAtiva = true;
      q.pedido = PedidoAlianca(1, q.tempo + 25);
      for (var t = 0.0; t < 30; t += 0.05) {
        q.avancar(0.05);
        if (q.pedido == null) break;
      }
      expect(q.aliados(kJogador, 1), isFalse);
    });

    test(
      'as IAs se aliam entre si: a mais forte propõe e a mais fraca aceita',
      () {
        final p = nova(adversarios: 2, semente: 5)..diplomaciaAtiva = true;
        for (final i in p.mundo.jogaveis) {
          if (p.estado[i].dono == 1) p.estado[i].tropas = 99;
          if (p.estado[i].dono == 2) p.estado[i].tropas = 5;
        }
        for (var t = 0.0; t < 600 && !p.aliados(1, 2); t += 0.05) {
          p.avancar(0.05);
        }
        expect(p.aliados(1, 2), isTrue);
      },
    );

    test(
      '12 jogadores: 11 rivais cabem no mapa, cada um com o seu território',
      () {
        final p = nova(adversarios: 11, semente: 2);
        expect(p.faccoes, 12);
        expect(p.contagem, List.filled(12, 1));
      },
    );
  });

  group('jogo salvo', () {
    test('dominio: fração da área do mundo que a facção tem, de 0 a 1', () {
      final p = nova();
      final d = p.dominio(kJogador);
      expect(d, inExclusiveRange(0, 0.3));
      expect(p.dominio(1) + p.dominio(2) + p.dominio(3) + d, lessThan(1));
      for (final i in mundo.jogaveis) {
        p.estado[i].dono = kJogador;
      }
      expect(p.dominio(kJogador), closeTo(1, 1e-9));
      expect(p.dominio(1), 0);
    });

    test(
      'toJson e deJson devolvem o mesmo jogo: tropas, donos, aviões no ar, alianças, guerras, pedido',
      () {
        final p = nova(semente: 21, d: Dificuldade.dificil)
          ..iaAtiva = true
          ..diplomaciaAtiva = true;
        rodar(p, 30);
        expect(
          [1, 2, 3].every(p.viva),
          isTrue,
          reason: 'o teste precisa dos três rivais vivos',
        );
        p.estado[bra].tropas = 90;
        for (final i in mundo.jogaveis) {
          if (p.estado[i].dono == 1) {
            p.estado[i].tropas = 1; // fraca: aceita a aliança
          }
        }
        expect(p.propor(kJogador, 1), RespostaAlianca.aceitou);
        p.declararGuerra(kJogador, 2);
        p.enviar([bra], arg, kJogador);
        p.pedido = PedidoAlianca(3, p.tempo + 20);
        final texto = jsonEncode(
          p.toJson(),
        ); // passa pelo JSON de verdade, como no disco
        final q = Partida.deJson(
          mundo,
          jsonDecode(texto) as Map<String, dynamic>,
        )!;
        expect(q.tempo, closeTo(p.tempo, 1e-9));
        expect(q.config.adversarios, 3);
        expect(q.config.dificuldade, Dificuldade.dificil);
        for (var i = 0; i < p.estado.length; i++) {
          expect(q.estado[i].dono, p.estado[i].dono, reason: 'dono $i');
          expect(
            q.estado[i].tropas,
            closeTo(p.estado[i].tropas, 1e-9),
            reason: 'tropas $i',
          );
        }
        expect(q.esquadroes.length, p.esquadroes.length);
        expect(
          q.esquadroes.first.decorrido,
          closeTo(p.esquadroes.first.decorrido, 1e-9),
        );
        expect(q.aliancas, p.aliancas);
        expect(q.emGuerra(kJogador, 2), isTrue);
        expect(q.aliados(kJogador, 1), isTrue);
        expect(q.pedido!.de, 3);
        expect(q.contagem, p.contagem);
        expect(q.dominio(kJogador), closeTo(p.dominio(kJogador), 1e-9));
        expect(q.iniciada, isTrue);
        // e o jogo retomado continua rodando
        for (var t = 0.0; t < 20; t += 0.05) {
          q.avancar(0.05);
        }
        expect(q.tempo, greaterThan(p.tempo + 19));
      },
    );

    test(
      'deJson recusa o que não serve: outro mapa, versão desconhecida, dado quebrado',
      () {
        final j =
            jsonDecode(jsonEncode(nova().toJson())) as Map<String, dynamic>;
        expect(Partida.deJson(mundo, {...j, 'sig': 'outro-mapa'}), isNull);
        expect(Partida.deJson(mundo, {...j, 'v': 99}), isNull);
        expect(Partida.deJson(mundo, {...j, 'estado': []}), isNull);
        expect(Partida.deJson(mundo, {'v': 1}), isNull);
      },
    );
  });

  group('diplomacia por nível', () {
    Partida comNivel(Dificuldade d, {int semente = 3}) =>
        nova(semente: semente, d: d)..diplomaciaAtiva = true;

    /// Segundo de jogo em que a primeira IA convida o jogador (ou 999 se não convidou em 600 s).
    double primeiroConvite(Dificuldade d, int semente) {
      final p = comNivel(d, semente: semente);
      for (var t = 0.0; t < 600; t += 0.1) {
        p.avancar(0.1);
        if (p.pedido != null) return p.tempo;
      }
      return 999;
    }

    test(
      'o nível manda: no fácil convida mais cedo e aceita mais; no difícil exige mais aviões',
      () {
        const f = Dificuldade.facil,
            n = Dificuldade.normal,
            d = Dificuldade.dificil;
        expect([f.pedidoDesde, n.pedidoDesde, d.pedidoDesde], [8, 25, 60]);
        expect(
          f.pedidoDesde < n.pedidoDesde && n.pedidoDesde < d.pedidoDesde,
          isTrue,
        );
        expect(
          f.chancePedido > n.chancePedido && n.chancePedido > d.chancePedido,
          isTrue,
        );
        expect(
          f.exigeAvioes < n.exigeAvioes && n.exigeAvioes < d.exigeAvioes,
          isTrue,
        );
        expect(
          d.exigeAvioes,
          0.8,
          reason:
              'pedido do dono: no difícil, 80% das vezes ele só aceita com mais aviões',
        );
      },
    );

    test(
      'no fácil as IAs convidam o jogador antes do que no difícil (e nunca antes do mínimo do nível)',
      () {
        var somaFacil = 0.0, somaDificil = 0.0;
        for (var semente = 1; semente <= 6; semente++) {
          final tf = primeiroConvite(Dificuldade.facil, semente);
          final td = primeiroConvite(Dificuldade.dificil, semente);
          expect(
            tf,
            greaterThanOrEqualTo(Dificuldade.facil.pedidoDesde),
            reason: 'seed $semente',
          );
          expect(
            td,
            greaterThanOrEqualTo(Dificuldade.dificil.pedidoDesde),
            reason: 'seed $semente',
          );
          somaFacil += tf;
          somaDificil += td;
        }
        expect(
          somaFacil / 6,
          lessThan(somaDificil / 6),
          reason:
              'média do 1º convite: fácil ${somaFacil / 6}, difícil ${somaDificil / 6}',
        );
      },
    );

    /// Taxa de recusa de uma IA a um proponente mais fraco, medida em muitas propostas.
    double taxaDeRecusa(Dificuldade d) {
      final p = nova(adversarios: 2, semente: 8, d: d);
      for (final i in mundo.jogaveis) {
        if (p.estado[i].dono == 1) p.estado[i].tropas = 90;
        if (p.estado[i].dono == 2) p.estado[i].tropas = 5;
      }
      var recusas = 0;
      const n = 600;
      for (var k = 0; k < n; k++) {
        if (p.propor(2, 1) == RespostaAlianca.recusou) recusas++;
        p.declararGuerra(
          2,
          1,
        ); // desfaz a aliança, se saiu uma, para tentar de novo
      }
      return recusas / n;
    }

    test(
      'proponente mais fraco: a IA recusa 40% no fácil, 60% no normal e 80% no difícil',
      () {
        expect(taxaDeRecusa(Dificuldade.facil), closeTo(0.4, 0.07));
        expect(taxaDeRecusa(Dificuldade.normal), closeTo(0.6, 0.07));
        expect(taxaDeRecusa(Dificuldade.dificil), closeTo(0.8, 0.07));
      },
    );

    test('proponente mais forte: a IA aceita sempre, em qualquer nível', () {
      for (final d in Dificuldade.values) {
        final p = nova(adversarios: 2, semente: 8, d: d);
        for (final i in mundo.jogaveis) {
          if (p.estado[i].dono == 1) p.estado[i].tropas = 5;
          if (p.estado[i].dono == 2) p.estado[i].tropas = 90;
        }
        for (var k = 0; k < 50; k++) {
          expect(p.propor(2, 1), RespostaAlianca.aceitou, reason: d.name);
          p.declararGuerra(2, 1);
        }
      }
    });

    test(
      'depois de recusar, o jogador espera 20 s de jogo para insistir com o mesmo',
      () {
        final p = nova()..exigeAvioesForcado = 1;
        for (final i in mundo.jogaveis) {
          if (p.estado[i].dono == 1) p.estado[i].tropas = 90;
        }
        expect(p.propor(kJogador, 1), RespostaAlianca.recusou);
        expect(p.esperaPara(1), closeTo(20, 1e-9));
        expect(p.propor(kJogador, 1), RespostaAlianca.aguarde);
        expect(
          p.propor(kJogador, 2),
          isNot(RespostaAlianca.aguarde),
          reason: 'a espera é por jogador',
        );
        for (var t = 0.0; t < 21; t += 0.05) {
          p.avancar(0.05);
        }
        expect(p.esperaPara(1), 0);
        expect(
          p.propor(kJogador, 1),
          RespostaAlianca.recusou,
          reason: 'pode tentar de novo (e é recusado de novo)',
        );
      },
    );

    test(
      'a força que convence é a da aliança inteira, não só a do proponente',
      () {
        // facção 2 com 70 aviões; o jogador com 50 e a facção 1 com 45
        Partida montar() {
          final p = nova(adversarios: 3, semente: 6)..exigeAvioesForcado = 1;
          for (final i in mundo.jogaveis) {
            final d = p.estado[i].dono;
            if (d == kJogador) p.estado[i].tropas = 50;
            if (d == 1) p.estado[i].tropas = 45;
            if (d == 2) p.estado[i].tropas = 70;
          }
          return p;
        }

        // sozinho (50), o jogador não convence a facção 2 (70)
        expect(montar().propor(kJogador, 2), RespostaAlianca.recusou);
        // aliado à facção 1 (50 + 45 = 95), convence
        final q = montar();
        expect(
          q.propor(kJogador, 1),
          RespostaAlianca.aceitou,
          reason: '50 contra 45',
        );
        expect(q.forcaGrupo(kJogador), greaterThan(q.forca(2)));
        expect(q.propor(kJogador, 2), RespostaAlianca.aceitou);
      },
    );

    test(
      'uma dupla de IAs convida o jogador: aceitar forma a aliança de três',
      () {
        final p = nova(adversarios: 2, semente: 2)..exigeAvioesForcado = 1;
        for (final i in mundo.jogaveis) {
          if (p.estado[i].dono == 1) p.estado[i].tropas = 90;
        }
        expect(
          p.propor(1, 2),
          RespostaAlianca.aceitou,
          reason: 'a 1 (forte) leva a 2 para a aliança',
        );
        p.pedido = PedidoAlianca(1, p.tempo + 25);
        p.responderPedido(true);
        expect(p.membrosAlianca(kJogador), {0, 1, 2});
      },
    );

    test(
      'a IA não convida o jogador em nome de uma aliança em que alguém está em guerra com ele',
      () {
        final p = nova(adversarios: 2, semente: 2, d: Dificuldade.facil)
          ..exigeAvioesForcado = 1;
        for (final i in mundo.jogaveis) {
          if (p.estado[i].dono == 1) p.estado[i].tropas = 90;
        }
        p.propor(1, 2);
        p.declararGuerra(kJogador, 2);
        p.diplomaciaAtiva = true;
        for (var t = 0.0; t < 400; t += 0.1) {
          p.avancar(0.1);
          final ped = p.pedido;
          if (ped != null) {
            // as alianças mudam: a 1 pode ter saído da dupla, e aí convida em nome só dela
            expect(
              p.membrosAlianca(ped.de).every((m) => !p.emGuerra(m, kJogador)),
              isTrue,
              reason: 'convite em nome de aliança com inimigo (t=${p.tempo})',
            );
          }
        }
      },
    );
  });

  group('aviões bônus', () {
    test(
      'o bônus vai só para o país inicial do jogador; as IAs começam com 25',
      () {
        for (final b in [0, 10, 20, 30, 50]) {
          final p = Partida.nova(mundo, Config(bonusAvioes: b))..iniciar(bra);
          expect(
            p.estado[bra].inteiras,
            kTropasIniciais + b,
            reason: 'bônus $b',
          );
          for (final i in mundo.jogaveis) {
            if (p.estado[i].dono > kJogador) {
              expect(p.estado[i].inteiras, kTropasIniciais);
            }
          }
        }
      },
    );

    test('o bônus fica na configuração do jogo salvo', () {
      final p = Partida.nova(mundo, const Config(bonusAvioes: 30))
        ..iniciar(bra);
      final q = Partida.deJson(
        mundo,
        jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>,
      )!;
      expect(q.config.bonusAvioes, 30);
      expect(q.estado[bra].inteiras, kTropasIniciais + 30);
    });
  });

  group('inteligência por nível', () {
    const f = Dificuldade.facil,
        n = Dificuldade.normal,
        d = Dificuldade.dificil;

    test(
      'o fácil é lento, produz menos e hesita; o difícil decide mais rápido e defende',
      () {
        expect(
          f.intervaloIA > n.intervaloIA && n.intervaloIA > d.intervaloIA,
          isTrue,
        );
        expect(f.producao, lessThan(n.producao));
        expect(n.producao, inExclusiveRange(f.producao, d.producao), reason: 'o normal produz entre o fácil e o difícil');
        expect(
          d.producao,
          1,
          reason: 'a vantagem do difícil é inteligência, não aviões de graça',
        );
        expect(f.passividade, greaterThan(0.3));
        expect(n.passividade, inExclusiveRange(d.passividade, f.passividade));
        expect(
          [f.multiOrigem, n.multiOrigem, d.multiOrigem],
          [false, true, true],
        );
        expect([f.defende, n.defende, d.defende], [false, false, true]);
        expect(f.ruido, greaterThan(n.ruido));
        expect(n.ruido, greaterThan(d.ruido));
        expect(f.margem, lessThan(d.margem));
        expect(d.margem, lessThan(n.margem));
      },
    );

    test(
      'a produção das IAs segue o nível; a do jogador é sempre 1 por segundo',
      () {
        final p = nova(adversarios: 2, semente: 5)
          ..nivelPorFaccao[1] = f
          ..nivelPorFaccao[2] = n;
        final i1 = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
        final i2 = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 2);
        final antes = [
          p.estado[bra].tropas,
          p.estado[i1].tropas,
          p.estado[i2].tropas,
        ];
        rodar(p, 10);
        expect(p.estado[bra].tropas - antes[0], closeTo(10, 0.3));
        expect(
          p.estado[i1].tropas - antes[1],
          closeTo(6, 0.3),
          reason: 'fácil: 60%',
        );
        expect(p.estado[i2].tropas - antes[2], closeTo(10 * n.producao, 0.3), reason: 'normal: ${n.producao}');
      },
    );

    /// A IA 1 com três territórios de 30 aviões e um alvo neutro de 50; todo o resto é caro (99).
    ({Partida p, int alvo}) cenarioDeSoma(Dificuldade nivel) {
      final p = nova(adversarios: 1, semente: 3)..nivelPorFaccao[1] = nivel;
      final base = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
      final a = mundo.territorios[base].ancora;
      final perto =
          [
            for (final i in mundo.jogaveis)
              if (i != base && p.estado[i].dono == kNeutro) i,
          ]..sort(
            (x, y) => (mundo.territorios[x].ancora - a).distance.compareTo(
              (mundo.territorios[y].ancora - a).distance,
            ),
          );
      for (final i in mundo.jogaveis) {
        if (p.estado[i].dono != 1) p.estado[i].tropas = 99;
      }
      for (final i in perto.take(2)) {
        p.estado[i]
          ..dono = 1
          ..tropas = 30;
      }
      p.estado[base].tropas = 30;
      final alvo = perto[2];
      p.estado[alvo].tropas =
          50; // um território de 30 não basta; dois ou três, sim
      return (p: p, alvo: alvo);
    }

    test(
      'o fácil ataca só com a maior base (e então não vence um alvo de 50); o normal junta origens',
      () {
        final facil = cenarioDeSoma(f);
        expect(
          facil.p.planoDaIA(1),
          isNull,
          reason:
              'um território de 30 não vence 50, e o fácil não junta origens',
        );
        final normal = cenarioDeSoma(n);
        final plano = normal.p.planoDaIA(1);
        expect(
          plano,
          isNotNull,
          reason: 'o normal soma 30 + 30 = 60 contra 50 + 3',
        );
        expect(plano!.alvo, normal.alvo);
        expect(plano.fontes.length, greaterThanOrEqualTo(2));
      },
    );

    test(
      'o fácil também ataca com a margem 0: empata o que o normal não arrisca',
      () {
        for (final nivel in [f, n]) {
          final p = nova(adversarios: 1, semente: 3)..nivelPorFaccao[1] = nivel;
          final base = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
          for (final i in mundo.jogaveis) {
            if (p.estado[i].dono != 1) p.estado[i].tropas = 99;
          }
          final alvo = mundo.jogaveis.firstWhere(
            (i) => p.estado[i].dono == kNeutro,
          );
          p.estado[alvo].tropas = 20;
          // 29 aviões, 21 saem (a IA guarda 25%): 21 contra 20 passa com margem 0, não com margem 3
          p.estado[base].tropas = 29;
          final plano = p.planoDaIA(1);
          expect(plano != null, nivel == f, reason: nivel.name);
        }
      },
    );

    /// A IA 1 (difícil ou normal) tem X (10 aviões) e Y (40), vizinhos; a facção 2 manda 30 contra X,
    /// chegando em 8 s. Todo o resto do mapa é caro.
    ({Partida p, int x, int y}) cenarioDeDefesa(Dificuldade nivel) {
      final p = nova(adversarios: 2, semente: 3)..nivelPorFaccao[1] = nivel;
      for (final i in mundo.jogaveis) {
        p.estado[i]
          ..dono = kNeutro
          ..tropas = 99;
      }
      // o par de territórios mais próximo entre si (para o reforço chegar a tempo)
      int bx = 0, by = 1;
      var melhor = double.infinity;
      for (final i in mundo.jogaveis) {
        for (final j in mundo.jogaveis) {
          if (i >= j) continue;
          final dd = (mundo.territorios[i].ancora - mundo.territorios[j].ancora)
              .distance;
          if (dd < melhor) {
            melhor = dd;
            bx = i;
            by = j;
          }
        }
      }
      final z = mundo.jogaveis.reduce(
        (a, b) =>
            (mundo.territorios[a].ancora - mundo.territorios[bx].ancora)
                    .distance >
                (mundo.territorios[b].ancora - mundo.territorios[bx].ancora)
                    .distance
            ? a
            : b,
      );
      p.estado[bx]
        ..dono = 1
        ..tropas = 10;
      p.estado[by]
        ..dono = 1
        ..tropas = 40;
      p.estado[z]
        ..dono = 2
        ..tropas = 5;
      p.estado[bra]
        ..dono = kJogador
        ..tropas = 5;
      final e = Esquadrao(
        origem: z,
        destino: bx,
        dono: 2,
        quantidade: 30,
        de: mundo.territorios[z].ancora,
        para: mundo.territorios[bx].ancora,
      );
      e.decorrido = e.duracao - 8;
      p.esquadroes.add(e);
      p.avancar(0); // reconta: a IA 1 tem 2 países (sem guarda)
      return (p: p, x: bx, y: by);
    }

    test(
      'o difícil reforça o território que vai ser atacado, a tempo; o normal não',
      () {
        final dificil = cenarioDeDefesa(d);
        expect(dificil.p.esquadroes.length, 1);
        dificil.p.jogadaIA(1);
        final reforcos = dificil.p.esquadroes
            .where((e) => e.dono == 1)
            .toList();
        expect(reforcos, isNotEmpty, reason: 'mandou reforço');
        expect(reforcos.every((e) => e.destino == dificil.x), isTrue);
        expect(reforcos.map((e) => e.origem), contains(dificil.y));
        // e o reforço chega antes do ataque (8 s)
        expect(reforcos.every((e) => e.duracao < 8), isTrue);

        final normal = cenarioDeDefesa(n);
        normal.p.jogadaIA(1);
        expect(
          normal.p.esquadroes.where(
            (e) => e.dono == 1 && e.destino == normal.x,
          ),
          isEmpty,
          reason: 'o normal não defende',
        );
      },
    );

    test(
      'o difícil não usa como origem de ataque um território que está sendo atacado',
      () {
        final c = cenarioDeDefesa(d);
        c.p.estado[c.y].tropas =
            5; // sem aviões para reforçar: sobra decidir a jogada de ataque
        c.p.estado[c.x].tropas = 40;
        final plano = c.p.planoDaIA(1);
        if (plano != null) expect(plano.fontes, isNot(contains(c.x)));
      },
    );

    test(
      'o difícil prefere atacar quem o está atacando; sem agressor, escolhe o mais barato',
      () {
        Partida montar() {
          final p = nova(adversarios: 2, semente: 3)..nivelPorFaccao[1] = d;
          for (final i in mundo.jogaveis) {
            if (p.estado[i].dono == kNeutro) p.estado[i].tropas = 99;
          }
          return p;
        }

        final p = montar();
        final base = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
        final alvo2 = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 2);
        final neutro = mundo.jogaveis.firstWhere(
          (i) => p.estado[i].dono == kNeutro && i != bra,
        );
        double dist(int i) =>
            (mundo.territorios[i].ancora - mundo.territorios[base].ancora)
                .distance /
            50;
        p.estado[neutro].tropas = 20;
        p.contagem[kJogador] = 2; // sem capital (defesa ×2) no meio da conta
        p.contagem[2] = 2;
        // sem agressão o neutro ganha por 8 pontos; com agressão (−12) o inimigo ganha por 4
        p.estado[alvo2].tropas =
            p.estado[neutro].tropas + dist(neutro) - dist(alvo2) + 8;
        if (p.estado[alvo2].tropas < 0) return; // geometria sem folga
        p.estado[bra].tropas = 99;
        expect(
          p.alvoDaIA(1),
          neutro,
          reason: 'ninguém atacou o difícil: o mais barato',
        );
        // a facção 2 manda aviões contra um território do difícil
        final e = Esquadrao(
          origem: alvo2,
          destino: base,
          dono: 2,
          quantidade: 1,
          de: mundo.territorios[alvo2].ancora,
          para: mundo.territorios[base].ancora,
        );
        p.esquadroes.add(e);
        expect(
          p.alvoDaIA(1),
          alvo2,
          reason: 'retaliação: quem ataca vira alvo',
        );
      },
    );

    /// Campeonato curto: [a] contra [b], posições trocadas a cada semente; devolve as vitórias de [a].
    int vitorias(
      Dificuldade a,
      Dificuldade b, {
      int jogos = 8,
      double segundos = 360,
    }) {
      var va = 0;
      for (var semente = 1; semente <= jogos; semente++) {
        final troca = semente.isEven;
        final p = Partida.nova(mundo, Config(adversarios: 2, semente: semente))
          ..diplomaciaAtiva = false
          ..nivelPorFaccao[1] = troca ? b : a
          ..nivelPorFaccao[2] = troca ? a : b;
        p.iniciar(bra);
        for (var t = 0.0; t < segundos; t += 0.1) {
          p.avancar(0.1);
        }
        if (p.dominio(troca ? 2 : 1) > p.dominio(troca ? 1 : 2)) va++;
      }
      return va;
    }

    test(
      'campeonato: o difícil vence o normal e o normal vence o fácil, quase sempre',
      () {
        expect(
          vitorias(d, n),
          greaterThanOrEqualTo(7),
          reason: 'difícil × normal',
        );
        expect(
          vitorias(n, f),
          greaterThanOrEqualTo(7),
          reason: 'normal × fácil',
        );
      },
    );
  });

  group('IAs começam pelos neutros e guardam reserva (v0.29.0, pedido do dono)', () {
    /// A IA 1 com [territorios] países; a IA 2 com um país barato (1 avião) além do de início; um
    /// neutro de 20; todo o resto caro (99). Recontado (avancar(0)) para a guarda valer certo.
    ({Partida p, int neutro, int barato, int base}) cenario({
      int territorios = 1,
      Dificuldade d = Dificuldade.normal,
    }) {
      final p = nova(adversarios: 2, semente: 3, d: d);
      final base = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
      final a = mundo.territorios[base].ancora;
      final perto =
          [
            for (final i in mundo.jogaveis)
              if (p.estado[i].dono == kNeutro) i,
          ]..sort(
            (x, y) => (mundo.territorios[x].ancora - a).distance.compareTo(
              (mundo.territorios[y].ancora - a).distance,
            ),
          );
      for (final i in mundo.jogaveis) {
        if (p.estado[i].dono != 1) p.estado[i].tropas = 99;
      }
      for (final i in perto.take(territorios - 1)) {
        p.estado[i]
          ..dono = 1
          ..tropas = 40;
      }
      p.estado[base].tropas = 40;
      final barato = perto[territorios];
      p.estado[barato]
        ..dono = 2
        ..tropas = 1;
      final neutro = perto[territorios + 1];
      p.estado[neutro].tropas = 20;
      p.avancar(0);
      return (p: p, neutro: neutro, barato: barato, base: base);
    }

    test(
      'com menos de 3 países, a IA só ataca neutro, mesmo com um rival mais barato',
      () {
        for (final n in [1, 2]) {
          final c = cenario(territorios: n);
          expect(c.p.alvoDaIA(1), c.neutro, reason: '$n país(es)');
        }
        final c = cenario(territorios: 3);
        expect(
          c.p.alvoDaIA(1),
          c.barato,
          reason: 'com 3, volta ao mais barato',
        );
      },
    );

    test(
      'quem a ataca vira alvo mesmo antes dos 3 países (a defesa vem por cima)',
      () {
        final c = cenario();
        c.p.esquadroes.add(
          Esquadrao(
            origem: c.barato,
            destino: c.base,
            dono: 2,
            quantidade: 1,
            de: mundo.territorios[c.barato].ancora,
            para: mundo.territorios[c.base].ancora,
          ),
        );
        expect(c.p.alvoDaIA(1), c.barato);
      },
    );

    test('quem está em guerra com ela também vira alvo antes dos 3 países', () {
      final c = cenario();
      c.p.declararGuerra(2, 1);
      expect(c.p.alvoDaIA(1), c.barato);
    });

    test('sem neutro no palco, a IA ataca o rival mais barato, como antes', () {
      final c = cenario();
      for (final i in mundo.jogaveis) {
        if (c.p.estado[i].dono == kNeutro) c.p.estado[i].dono = 2;
      }
      c.p.avancar(0);
      expect(c.p.alvoDaIA(1), c.barato);
    });

    test(
      'a IA deixa 25% dos aviões em casa ao atacar; o jogador manda tudo',
      () {
        final c = cenario(d: Dificuldade.dificil); // o difícil não hesita
        c.p.jogadaIA(1);
        final voo = c.p.esquadroes.where((e) => e.dono == 1).toList();
        expect(voo, hasLength(1));
        expect(voo.single.destino, c.neutro);
        expect(voo.single.quantidade, 30, reason: '75% de 40');
        expect(c.p.estado[c.base].tropas, closeTo(10, 1e-9));
        final p = nova();
        final alvo = mundo.jogaveis.firstWhere(
          (i) => p.estado[i].dono == kNeutro,
        );
        final antes = p.estado[bra].inteiras;
        p.enviar([bra], alvo, kJogador);
        expect(p.esquadroes.single.quantidade, antes);
      },
    );

    test('a IA conta a guarda do último território do rival ao planejar', () {
      final c = cenario(territorios: 3);
      // o rival 2 fica só com o país barato: 1 avião + 50 de guarda
      for (final i in mundo.jogaveis) {
        if (c.p.estado[i].dono == 2 && i != c.barato) {
          c.p.estado[i].dono = kNeutro;
        }
      }
      c.p.avancar(0);
      expect(c.p.forcaDefesa(c.barato), closeTo(1 + kGuardaMax, 1e-9));
      expect(
        c.p.alvoDaIA(1),
        c.neutro,
        reason: '20 < 51: o neutro fica mais barato',
      );
    });

    test('o jogo salvo guarda a guarda de cada um', () {
      final p = nova();
      p.guarda[1] = 12.5;
      final q = Partida.deJson(mundo, jsonDecode(jsonEncode(p.toJson())))!;
      expect(q.guarda[1], 12.5);
      expect(q.guarda[kJogador], kGuardaMax);
    });
  });

  group('reforços de aliados', () {
    /// O jogador (BRA) aliado à facção 1, que tem [aviaoDoAliado] aviões num território só.
    Partida comAliado({int aviaoDoAliado = 60, Dificuldade nivel = Dificuldade.normal}) {
      final p = nova(adversarios: 2, semente: 4)
        ..exigeAvioesForcado = 0
        ..nivelPorFaccao[1] = nivel;
      p.estado[bra].tropas = 99;
      expect(p.propor(kJogador, 1), RespostaAlianca.aceitou);
      p.estado[bra].tropas = 3;
      for (final i in mundo.jogaveis) {
        if (p.estado[i].dono == 1) p.estado[i].tropas = aviaoDoAliado.toDouble();
      }
      return p;
    }

    test('o aliado manda aviões para o território mais fraco do jogador, que chegam e somam', () {
      final p = comAliado();
      final r = p.pedirReforcos(kJogador);
      expect(r.resposta, RespostaReforco.enviou);
      expect(r.destino, bra);
      expect(r.quem, [1]);
      expect(r.avioes, greaterThanOrEqualTo(24), reason: '40% de 60 no normal');
      final voando = p.esquadroes.where((e) => e.dono == 1).toList();
      expect(voando.every((e) => e.destino == bra), isTrue);
      ateChegar(p);
      expect(p.estado[bra].dono, kJogador);
      expect(p.estado[bra].tropas, greaterThan(3 + r.avioes - 1));
    });

    test('o mesmo aliado só atende de novo depois de 30 s de jogo', () {
      final p = comAliado();
      expect(p.pedirReforcos(kJogador).resposta, RespostaReforco.enviou);
      final outraVez = p.pedirReforcos(kJogador);
      expect(outraVez.resposta, RespostaReforco.aguarde);
      expect(outraVez.espera, closeTo(Partida.kEsperaReforco, 1e-9));
      for (var t = 0.0; t < 31; t += 0.05) {
        p.avancar(0.05);
      }
      expect(p.esperaReforcoDe(1), 0);
      expect(p.pedirReforcos(kJogador).resposta, RespostaReforco.enviou, reason: 'produziu de novo e já pode ajudar');
    });

    test('o reforço vai para o território ameaçado (ataque a caminho maior que a defesa), não para o mais fraco', () {
      final p = comAliado();
      final mex = idx(mundo, 'MEX');
      p.estado[mex]
        ..dono = kJogador
        ..tropas = 5; // o mais fraco
      p.estado[bra].tropas = 50;
      final z = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 2);
      p.esquadroes.add(Esquadrao(
        origem: z,
        destino: bra,
        dono: 2,
        quantidade: 90,
        de: mundo.territorios[z].ancora,
        para: mundo.territorios[bra].ancora,
      ));
      expect(p.destinoDeReforco(kJogador), bra, reason: '90 vindo contra 50');
      expect(p.pedirReforcos(kJogador).destino, bra);
    });

    test('sem aliados, sem aviões sobrando e sem território: respostas claras', () {
      final sozinho = nova();
      expect(sozinho.pedirReforcos(kJogador).resposta, RespostaReforco.semAliados);
      final pobre = comAliado(aviaoDoAliado: 10);
      expect(pobre.pedirReforcos(kJogador).resposta, RespostaReforco.semAvioes, reason: '40% de 10 = 4, menos que 8');
      final semTerra = comAliado();
      for (final i in mundo.jogaveis) {
        if (semTerra.estado[i].dono == kJogador) semTerra.estado[i].dono = kNeutro;
      }
      expect(semTerra.pedirReforcos(kJogador).resposta, RespostaReforco.semDestino);
    });

    test('o aliado do fácil é mais generoso que o do difícil (50% contra 30% dos aviões parados)', () {
      int enviados(Dificuldade nivel) {
        final p = comAliado(nivel: nivel, aviaoDoAliado: 20);
        // 5 territórios de 20 aviões para a fração aparecer em passos de 20
        final livres = mundo.jogaveis.where((i) => p.estado[i].dono == kNeutro).take(4).toList();
        for (final i in livres) {
          p.estado[i]
            ..dono = 1
            ..tropas = 20;
        }
        return p.pedirReforcos(kJogador).avioes;
      }

      expect(enviados(Dificuldade.facil), greaterThan(enviados(Dificuldade.dificil)));
      expect(Dificuldade.facil.reforcoAliado, 0.5);
      expect(Dificuldade.dificil.reforcoAliado, 0.3);
    });
  });

  group('modo automático (v0.18.0, pedido do dono)', () {
    final col = idx(mundo, 'COL'), per = idx(mundo, 'PER');

    /// Jogador com BRA 41, ARG 5, COL 10 e PER 20.
    Partida comQuatro() {
      final p = nova();
      for (final (i, t) in [
        (bra, 41.0),
        (arg, 5.0),
        (col, 10.0),
        (per, 20.0),
      ]) {
        p.estado[i]
          ..dono = kJogador
          ..tropas = t;
      }
      return p;
    }

    Map<int, int> voando(Partida p) => {
      for (final e in p.esquadroes) e.destino: e.quantidade,
    };

    test(
      'divide os aviões do país tocado entre os 2 seus com menos (o ímpar vai ao mais fraco)',
      () {
        final p = comQuatro();
        expect(p.distribuir(bra, kJogador), [arg, col]);
        expect(voando(p), {arg: 21, col: 20});
        expect(p.estado[bra].inteiras, 0);
        ateChegar(p);
        expect(p.estado[arg].inteiras, greaterThanOrEqualTo(26));
        expect(p.estado[col].inteiras, greaterThanOrEqualTo(30));
      },
    );

    test('conta os aviões seus já a caminho: tocar de novo espalha', () {
      final p = comQuatro();
      p.distribuir(bra, kJogador); // ARG 5+21, COL 10+20 a caminho
      expect(
        p.distribuir(per, kJogador),
        [bra, arg],
        reason: 'BRA ficou com 0; ARG tem 26 contando os que voam; COL 30',
      );
    });

    test(
      'com um só outro país vai tudo para ele; sozinho ou sem aviões, nada sai',
      () {
        final p = nova();
        p.estado[bra].tropas = 30;
        expect(p.distribuir(bra, kJogador), isEmpty, reason: 'só tem o Brasil');
        p.estado[arg]
          ..dono = kJogador
          ..tropas = 3;
        expect(p.distribuir(bra, kJogador), [arg]);
        expect(voando(p), {arg: 30});
        expect(p.distribuir(bra, kJogador), isEmpty, reason: 'sem aviões');
        expect(p.distribuir(usa, kJogador), isEmpty, reason: 'não é seu');
      },
    );

    test('com 1 avião só, ele vai para o mais fraco', () {
      final p = comQuatro();
      p.estado[per].tropas = 1;
      expect(p.distribuir(per, kJogador), [arg]);
      expect(voando(p), {arg: 1});
    });
  });
}
