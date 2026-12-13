import 'package:conquista_mundo/game/partida.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ajuda.dart';

void main() {
  final mundo = carregarMundoDeTeste();
  final bra = idx(mundo, 'BRA'), arg = idx(mundo, 'ARG'), usa = idx(mundo, 'USA');

  Partida nova({int adversarios = 3, int semente = 7, Dificuldade d = Dificuldade.normal}) {
    final p = Partida.nova(mundo, Config(adversarios: adversarios, semente: semente, dificuldade: d));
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
      final p = nova(semente: 11, d: Dificuldade.dificil);
      rodar(p, 90);
      return p.contagem;
    }

    final c = jogo();
    expect(c.skip(1).any((n) => n >= 3), isTrue, reason: 'alguma IA cresceu: $c');
    expect(jogo(), c);
  });

  test('os aviões voam a 1/4 da velocidade original: 65 unidades de mapa por segundo', () {
    final p = nova();
    p.enviar([bra], arg, kJogador);
    final s = p.esquadroes.single;
    expect(kVelocidadeAviao, 65);
    expect(s.duracao, closeTo((s.para - s.de).distance / 65, 1e-9));
    expect(s.duracao, greaterThan(1.5), reason: 'Brasil–Argentina levava ~0,5 s antes');
  });
}
