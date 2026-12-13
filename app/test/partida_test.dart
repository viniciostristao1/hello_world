import 'dart:convert';

import 'package:conquista_mundo/game/partida.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ajuda.dart';

void main() {
  final mundo = carregarMundoDeTeste();
  final bra = idx(mundo, 'BRA'), arg = idx(mundo, 'ARG'), usa = idx(mundo, 'USA');

  Partida nova({int adversarios = 3, int semente = 7, Dificuldade d = Dificuldade.normal}) {
    // IAs desligadas por padrão: os testes de regra precisam de alvo e chegada que ninguém mais mexe
    final p = Partida.nova(mundo, Config(adversarios: adversarios, semente: semente, dificuldade: d))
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

  test('antes de iniciar tudo é neutro, com defesa maior nos países grandes, e nada anda', () {
    final p = Partida.nova(mundo, const Config());
    expect(p.iniciada, isFalse);
    expect(p.estado.every((e) => e.dono == kNeutro), isTrue);
    final menor = mundo.jogaveis.reduce((a, b) => mundo.territorios[a].area < mundo.territorios[b].area ? a : b);
    final pequeno = p.estado[menor].tropas, grande = p.estado[idx(mundo, 'RUS')].tropas;
    expect(pequeno, inInclusiveRange(8, 30));
    expect(grande, greaterThan(pequeno));
    p.avancar(5);
    expect(p.tempo, 0);
  });

  test('iniciar põe o jogador no país escolhido e cada IA num país diferente e distante', () {
    final p = nova(adversarios: 3);
    expect(p.estado[bra].dono, kJogador);
    expect(p.estado[bra].inteiras, kTropasIniciais);
    expect(p.contagem, [1, 1, 1, 1]);
    final donos = [for (final i in mundo.jogaveis) if (p.estado[i].dono != kNeutro) i];
    expect(donos.toSet().length, 4);
    final ancora = mundo.territorios[bra].ancora;
    for (final i in donos.where((i) => i != bra)) {
      expect((mundo.territorios[i].ancora - ancora).distance, greaterThan(300));
    }
  });

  test('só territórios com dono produzem tropas; o neutro fica parado', () {
    final p = nova();
    final neutro = p.estado[arg].tropas;
    rodar(p, 10);
    expect(p.estado[bra].tropas, closeTo(kTropasIniciais + 10, 0.5));
    expect(p.estado[arg].tropas, neutro);
  });

  test('enviar manda todas as tropas inteiras e cria um esquadrão com tempo de voo', () {
    final p = nova();
    expect(p.enviar([bra], arg, kJogador), 1);
    expect(p.estado[bra].inteiras, 0);
    expect(p.esquadroes.single.quantidade, kTropasIniciais);
    expect(p.esquadroes.single.duracao, greaterThanOrEqualTo(0.7));
    expect(p.enviar([bra], arg, kJogador), 0, reason: 'não sobrou tropa');
  });

  test('não manda de território alheio, para si mesmo nem para país não jogável', () {
    final p = nova();
    expect(p.enviar([usa], arg, kJogador), 0, reason: 'origem sem dono do jogador');
    expect(p.enviar([bra], bra, kJogador), 0);
    final morto = mundo.territorios.firstWhere((t) => !t.jogavel).indice;
    expect(p.enviar([bra], morto, kJogador), 0);
  });

  test('conquista: o que sobra do ataque vira a guarnição do território novo', () {
    final p = nova();
    p.estado[arg].tropas = 5;
    p.enviar([bra], arg, kJogador);
    ateChegar(p);
    expect(p.estado[arg].dono, kJogador);
    expect(p.estado[arg].tropas, closeTo(20, 0.01));
  });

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

  test('várias origens: cada uma manda o seu esquadrão e as tropas se somam no alvo', () {
    final p = nova()..iaAtiva = false; // com voo lento, uma IA poderia atacar o alvo no caminho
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
  });

  test('reforço: chegar em território próprio soma tropas', () {
    final p = nova();
    p.estado[arg]
      ..dono = kJogador
      ..tropas = 4;
    p.enviar([bra], arg, kJogador);
    final voo = p.esquadroes.single.duracao; // o território de destino também produz durante o voo
    ateChegar(p);
    expect(p.estado[arg].tropas, closeTo(29 + voo, 0.1));
  });

  test('a produção para no teto', () {
    final p = nova();
    p.estado[bra].tropas = kTetoProducao - 1;
    rodar(p, 10);
    expect(p.estado[bra].tropas, kTetoProducao);
  });

  test('derrota quando o jogador não tem mais território nem avião; vitória quando as IAs somem', () {
    final a = nova();
    a.estado[bra].dono = kNeutro;
    a.avancar(0.05);
    expect(a.resultado, Resultado.derrota);

    final b = nova();
    for (final i in mundo.jogaveis) {
      if (b.estado[i].dono > kJogador) b.estado[i].dono = kNeutro;
    }
    b.avancar(0.05);
    expect(b.resultado, Resultado.vitoria);
  });

  test('avião no ar mantém a facção viva: não dá para perder com tropas voando', () {
    final p = nova();
    p.enviar([bra], arg, kJogador);
    expect(p.viva(kJogador), isTrue);
    p.avancar(0.05);
    expect(p.resultado, Resultado.andamento);
  });

  test('as IAs se expandem sozinhas e a mesma semente dá o mesmo jogo', () {
    List<int> jogo() {
      final p = nova(semente: 11, d: Dificuldade.dificil)..iaAtiva = true;
      rodar(p, 90);
      return p.contagem;
    }

    final c = jogo();
    expect(c.skip(1).any((n) => n >= 3), isTrue, reason: 'alguma IA cresceu: $c');
    expect(jogo(), c);
  });

  test('os aviões voam a 1/8 da velocidade original: 32,5 unidades de mapa por segundo', () {
    final p = nova();
    p.enviar([bra], arg, kJogador);
    final s = p.esquadroes.single;
    expect(kVelocidadeAviao, 32.5);
    expect(s.duracao, closeTo((s.para - s.de).distance / 32.5, 1e-9));
    expect(s.duracao, greaterThan(3), reason: 'Brasil–Argentina levava ~0,5 s na v0.1');
  });

  group('diplomacia', () {
    Partida jogo({int rivais = 3}) {
      final p = nova(adversarios: rivais, semente: 4)
        ..iaAtiva = false
        ..diplomaciaAtiva = false
        ..exigeAvioesForcado = 1; // a IA sempre exige mais aviões: resultado determinístico
      p.estado[bra].tropas = 90; // o jogador é o mais forte
      return p;
    }

    test('a IA aceita a aliança se o jogador tem mais aviões, e a guerra entre eles acaba', () {
      final p = jogo();
      p.declararGuerra(kJogador, 1);
      expect(p.relacao(kJogador, 1), Relacao.guerra);
      expect(p.propor(kJogador, 1), RespostaAlianca.aceitou);
      expect(p.relacao(kJogador, 1), Relacao.aliada);
      expect(p.emGuerra(kJogador, 1), isFalse);
      expect(p.avisos.last.tipo, TipoAviso.alianca);
    });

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
      p.estado[p.mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 3)].tropas = 99;
      expect(p.propor(3, 1), RespostaAlianca.cheia, reason: 'juntaria 3 + 2');
      expect(p.propor(kJogador, 1), RespostaAlianca.jaAliados);
    });

    test('declarar guerra a um aliado tira você da aliança; os outros continuam aliados', () {
      final p = jogo(rivais: 3);
      p.propor(kJogador, 1);
      p.propor(kJogador, 2);
      p.declararGuerra(kJogador, 1);
      expect(p.emGuerra(kJogador, 1), isTrue);
      expect(p.aliados(kJogador, 1), isFalse);
      expect(p.aliados(kJogador, 2), isFalse, reason: 'quem sai deixa a aliança inteira');
      expect(p.aliados(1, 2), isTrue);
      expect(p.avisos.last.tipo, TipoAviso.guerra);
    });

    test('tropas mandadas a território de aliado reforçam em vez de atacar', () {
      final p = jogo();
      p.propor(kJogador, 1);
      final dele = p.mundo.jogaveis.firstWhere((i) => p.estado[i].dono == 1);
      p.estado[dele].tropas = 10;
      p.enviar([bra], dele, kJogador);
      final voo = p.esquadroes.single.duracao; // o território do aliado também produz durante o voo
      ateChegar(p);
      expect(p.estado[dele].dono, 1);
      expect(p.estado[dele].tropas, closeTo(100 + voo, 0.3));
    });

    /// Deixa só dois alvos baratos para a IA [f]: um neutro e um território do jogador.
    ({int neutro, int jogador}) cenario(Partida p, int f) {
      final base = p.mundo.territorios[p.mundo.jogaveis.firstWhere((i) => p.estado[i].dono == f)].ancora;
      for (final i in p.mundo.jogaveis) {
        if (p.estado[i].dono != f) p.estado[i].tropas = 99;
      }
      final neutro = p.mundo.jogaveis.firstWhere((i) => p.estado[i].dono == kNeutro && i != arg && i != usa);
      double d(int i) => (p.mundo.territorios[i].ancora - base).distance / 50;
      p.estado[neutro].tropas = 20;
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
      expect(p.alvoDaIA(1), c.jogador, reason: 'em guerra, o inimigo vem primeiro');
    });

    test('a IA nunca escolhe território de aliado como alvo', () {
      final p = jogo();
      cenario(p, 1);
      p.estado[bra].tropas = 1; // o mais barato do mapa
      expect(p.alvoDaIA(1), bra, reason: 'sem aliança a IA ataca o território mais fraco');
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

    test('as IAs se aliam entre si: a mais forte propõe e a mais fraca aceita', () {
      final p = nova(adversarios: 2, semente: 5)..diplomaciaAtiva = true;
      for (final i in p.mundo.jogaveis) {
        if (p.estado[i].dono == 1) p.estado[i].tropas = 99;
        if (p.estado[i].dono == 2) p.estado[i].tropas = 5;
      }
      for (var t = 0.0; t < 600 && !p.aliados(1, 2); t += 0.05) {
        p.avancar(0.05);
      }
      expect(p.aliados(1, 2), isTrue);
    });

    test('12 jogadores: 11 rivais cabem no mapa, cada um com o seu território', () {
      final p = nova(adversarios: 11, semente: 2);
      expect(p.faccoes, 12);
      expect(p.contagem, List.filled(12, 1));
    });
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

    test('toJson e deJson devolvem o mesmo jogo: tropas, donos, aviões no ar, alianças, guerras, pedido', () {
      final p = nova(semente: 21, d: Dificuldade.dificil)
        ..iaAtiva = true
        ..diplomaciaAtiva = true;
      rodar(p, 30);
      expect([1, 2, 3].every(p.viva), isTrue, reason: 'o teste precisa dos três rivais vivos');
      p.estado[bra].tropas = 90;
      for (final i in mundo.jogaveis) {
        if (p.estado[i].dono == 1) p.estado[i].tropas = 1; // fraca: aceita a aliança
      }
      expect(p.propor(kJogador, 1), RespostaAlianca.aceitou);
      p.declararGuerra(kJogador, 2);
      p.enviar([bra], arg, kJogador);
      p.pedido = PedidoAlianca(3, p.tempo + 20);
      final texto = jsonEncode(p.toJson()); // passa pelo JSON de verdade, como no disco
      final q = Partida.deJson(mundo, jsonDecode(texto) as Map<String, dynamic>)!;
      expect(q.tempo, closeTo(p.tempo, 1e-9));
      expect(q.config.adversarios, 3);
      expect(q.config.dificuldade, Dificuldade.dificil);
      for (var i = 0; i < p.estado.length; i++) {
        expect(q.estado[i].dono, p.estado[i].dono, reason: 'dono $i');
        expect(q.estado[i].tropas, closeTo(p.estado[i].tropas, 1e-9), reason: 'tropas $i');
      }
      expect(q.esquadroes.length, p.esquadroes.length);
      expect(q.esquadroes.first.decorrido, closeTo(p.esquadroes.first.decorrido, 1e-9));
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
    });

    test('deJson recusa o que não serve: outro mapa, versão desconhecida, dado quebrado', () {
      final j = jsonDecode(jsonEncode(nova().toJson())) as Map<String, dynamic>;
      expect(Partida.deJson(mundo, {...j, 'sig': 'outro-mapa'}), isNull);
      expect(Partida.deJson(mundo, {...j, 'v': 99}), isNull);
      expect(Partida.deJson(mundo, {...j, 'estado': []}), isNull);
      expect(Partida.deJson(mundo, {'v': 1}), isNull);
    });
  });

  group('diplomacia por nível', () {
    Partida comNivel(Dificuldade d, {int semente = 3}) => nova(semente: semente, d: d)
      ..diplomaciaAtiva = true;

    /// Segundo de jogo em que a primeira IA convida o jogador (ou 999 se não convidou em 600 s).
    double primeiroConvite(Dificuldade d, int semente) {
      final p = comNivel(d, semente: semente);
      for (var t = 0.0; t < 600; t += 0.1) {
        p.avancar(0.1);
        if (p.pedido != null) return p.tempo;
      }
      return 999;
    }

    test('o nível manda: no fácil convida mais cedo e aceita mais; no difícil exige mais aviões', () {
      const f = Dificuldade.facil, n = Dificuldade.normal, d = Dificuldade.dificil;
      expect([f.pedidoDesde, n.pedidoDesde, d.pedidoDesde], [8, 25, 60]);
      expect(f.pedidoDesde < n.pedidoDesde && n.pedidoDesde < d.pedidoDesde, isTrue);
      expect(f.chancePedido > n.chancePedido && n.chancePedido > d.chancePedido, isTrue);
      expect(f.exigeAvioes < n.exigeAvioes && n.exigeAvioes < d.exigeAvioes, isTrue);
      expect(d.exigeAvioes, 0.8, reason: 'pedido do dono: no difícil, 80% das vezes ele só aceita com mais aviões');
    });

    test('no fácil as IAs convidam o jogador antes do que no difícil (e nunca antes do mínimo do nível)', () {
      var somaFacil = 0.0, somaDificil = 0.0;
      for (var semente = 1; semente <= 6; semente++) {
        final tf = primeiroConvite(Dificuldade.facil, semente);
        final td = primeiroConvite(Dificuldade.dificil, semente);
        expect(tf, greaterThanOrEqualTo(Dificuldade.facil.pedidoDesde), reason: 'seed $semente');
        expect(td, greaterThanOrEqualTo(Dificuldade.dificil.pedidoDesde), reason: 'seed $semente');
        somaFacil += tf;
        somaDificil += td;
      }
      expect(somaFacil / 6, lessThan(somaDificil / 6), reason: 'média do 1º convite: fácil ${somaFacil / 6}, difícil ${somaDificil / 6}');
    });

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
        p.declararGuerra(2, 1); // desfaz a aliança, se saiu uma, para tentar de novo
      }
      return recusas / n;
    }

    test('proponente mais fraco: a IA recusa 40% no fácil, 60% no normal e 80% no difícil', () {
      expect(taxaDeRecusa(Dificuldade.facil), closeTo(0.4, 0.07));
      expect(taxaDeRecusa(Dificuldade.normal), closeTo(0.6, 0.07));
      expect(taxaDeRecusa(Dificuldade.dificil), closeTo(0.8, 0.07));
    });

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

    test('depois de recusar, o jogador espera 20 s de jogo para insistir com o mesmo', () {
      final p = nova()..exigeAvioesForcado = 1;
      for (final i in mundo.jogaveis) {
        if (p.estado[i].dono == 1) p.estado[i].tropas = 90;
      }
      expect(p.propor(kJogador, 1), RespostaAlianca.recusou);
      expect(p.esperaPara(1), closeTo(20, 1e-9));
      expect(p.propor(kJogador, 1), RespostaAlianca.aguarde);
      expect(p.propor(kJogador, 2), isNot(RespostaAlianca.aguarde), reason: 'a espera é por jogador');
      for (var t = 0.0; t < 21; t += 0.05) {
        p.avancar(0.05);
      }
      expect(p.esperaPara(1), 0);
      expect(p.propor(kJogador, 1), RespostaAlianca.recusou, reason: 'pode tentar de novo (e é recusado de novo)');
    });

    test('a força que convence é a da aliança inteira, não só a do proponente', () {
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
      expect(q.propor(kJogador, 1), RespostaAlianca.aceitou, reason: '50 contra 45');
      expect(q.forcaGrupo(kJogador), greaterThan(q.forca(2)));
      expect(q.propor(kJogador, 2), RespostaAlianca.aceitou);
    });

    test('uma dupla de IAs convida o jogador: aceitar forma a aliança de três', () {
      final p = nova(adversarios: 2, semente: 2)..exigeAvioesForcado = 1;
      for (final i in mundo.jogaveis) {
        if (p.estado[i].dono == 1) p.estado[i].tropas = 90;
      }
      expect(p.propor(1, 2), RespostaAlianca.aceitou, reason: 'a 1 (forte) leva a 2 para a aliança');
      p.pedido = PedidoAlianca(1, p.tempo + 25);
      p.responderPedido(true);
      expect(p.membrosAlianca(kJogador), {0, 1, 2});
    });

    test('a IA não convida o jogador em nome de uma aliança em que alguém está em guerra com ele', () {
      final p = nova(adversarios: 2, semente: 2, d: Dificuldade.facil)..exigeAvioesForcado = 1;
      for (final i in mundo.jogaveis) {
        if (p.estado[i].dono == 1) p.estado[i].tropas = 90;
      }
      p.propor(1, 2);
      p.declararGuerra(kJogador, 2);
      p.diplomaciaAtiva = true;
      for (var t = 0.0; t < 400; t += 0.1) {
        p.avancar(0.1);
        expect(p.pedido, isNull, reason: 'a 2 está em guerra com o jogador (t=${p.tempo})');
      }
    });
  });

  group('aviões bônus', () {
    test('o bônus vai só para o país inicial do jogador; as IAs começam com 25', () {
      for (final b in [0, 10, 20, 30, 50]) {
        final p = Partida.nova(mundo, Config(bonusAvioes: b))..iniciar(bra);
        expect(p.estado[bra].inteiras, kTropasIniciais + b, reason: 'bônus $b');
        for (final i in mundo.jogaveis) {
          if (p.estado[i].dono > kJogador) expect(p.estado[i].inteiras, kTropasIniciais);
        }
      }
    });

    test('o bônus fica na configuração do jogo salvo', () {
      final p = Partida.nova(mundo, const Config(bonusAvioes: 30))..iniciar(bra);
      final q = Partida.deJson(mundo, jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>)!;
      expect(q.config.bonusAvioes, 30);
      expect(q.estado[bra].inteiras, kTropasIniciais + 30);
    });
  });
}
