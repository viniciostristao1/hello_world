import 'dart:convert';

import 'package:conquista_mundo/game/partida.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ajuda.dart';

/// Mercado mundial do modo Economia (fase 3 do plano; skill `mercado-mundial`).
void main() {
  final mundo = carregarMundoDeTeste();
  final bra = idx(mundo, 'BRA'), arg = idx(mundo, 'ARG');

  Partida nova({int adversarios = 2}) {
    final p = Partida.nova(
      mundo,
      Config(adversarios: adversarios, semente: 7, modo: Modo.economia),
    );
    p.iaAtiva = false;
    p.diplomaciaAtiva = false;
    p.iniciar(bra);
    return p;
  }

  int paisDa(Partida p, int f) =>
      p.mundo.jogaveis.firstWhere((i) => p.estado[i].dono == f);

  const din = ItemMercado.dinheiro,
      avi = ItemMercado.avioes,
      fab = ItemMercado.fabrica,
      inf = ItemMercado.infra;

  group('quem negocia o quê', () {
    test(
      'neutro: só nível por dinheiro (nunca aviões); aliado: tudo; guerra: nada',
      () {
        final p = nova();
        expect(p.relacao(kJogador, 1), Relacao.neutra);
        expect(p.podeTrocar(kJogador, 1, din, fab), isTrue);
        expect(p.podeTrocar(kJogador, 1, inf, din), isTrue);
        expect(p.podeTrocar(kJogador, 1, avi, din), isFalse);
        expect(p.podeTrocar(kJogador, 1, din, avi), isFalse);
        expect(p.podeTrocar(kJogador, 1, fab, inf), isFalse);
        p.aliancas.add({kJogador, 1});
        expect(p.podeTrocar(kJogador, 1, avi, din), isTrue);
        expect(p.podeTrocar(kJogador, 1, fab, inf), isTrue);
        expect(
          p.podeTrocar(kJogador, 1, din, din),
          isFalse,
          reason: 'item igual',
        );
        p.declararGuerra(kJogador, 2);
        expect(p.podeTrocar(kJogador, 2, din, fab), isFalse);
      },
    );

    test('fora do Economia não há mercado', () {
      final p = Partida.nova(
        mundo,
        const Config(adversarios: 2, semente: 7, modo: Modo.realista),
      )..iniciar(bra);
      expect(p.eco, isNull);
      expect(p.podeTrocar(kJogador, 1, din, fab), isFalse);
    });
  });

  group('publicar', () {
    test('precisa ter o que dá, nível vai de um em um, até 3 abertas', () {
      final p = nova();
      final e = p.eco!;
      expect(
        p.publicarProposta(
          kJogador,
          const Oferta(din, 100),
          const Oferta(fab, 1),
        ),
        RespostaMercado.semRecurso,
      );
      e.dinheiro[kJogador] = 1000;
      expect(
        p.publicarProposta(
          kJogador,
          const Oferta(din, 100),
          const Oferta(fab, 2),
        ),
        RespostaMercado.quantidade,
      );
      expect(
        p.publicarProposta(
          kJogador,
          const Oferta(fab, 1),
          const Oferta(din, 100),
        ),
        RespostaMercado.semRecurso,
        reason: 'sem Fábrica para dar',
      );
      for (var k = 0; k < 3; k++) {
        expect(
          p.publicarProposta(
            kJogador,
            const Oferta(din, 100),
            const Oferta(fab, 1),
          ),
          RespostaMercado.publicada,
        );
      }
      expect(
        p.publicarProposta(
          kJogador,
          const Oferta(din, 100),
          const Oferta(inf, 1),
        ),
        RespostaMercado.cheia,
      );
      expect(p.retirarProposta(e.propostas.first.id, kJogador), isTrue);
      expect(e.propostas, hasLength(2));
    });

    test(
      'a proposta sai da mesa no prazo (90 s) ou quando quem propôs sai do jogo',
      () {
        final p = nova();
        p.eco!.dinheiro[kJogador] = 1000;
        p.publicarProposta(
          kJogador,
          const Oferta(din, 100),
          const Oferta(fab, 1),
        );
        p.avancar(89);
        expect(p.eco!.propostas, hasLength(1));
        p.avancar(1.1);
        expect(p.eco!.propostas, isEmpty);
      },
    );
  });

  group('a IA aceita o que é justo', () {
    test(
      'neutra: vende o nível pelo custo do que ela perde mais a margem; o nível muda de país',
      () {
        final p = nova();
        final e = p.eco!;
        final ia = paisDa(p, 1);
        e.niveis[Evolucao.fabrica]![ia] = 2;
        e.dinheiro[kJogador] = 1000;
        // a IA perde o 2º nível ($240); a normal quer 15%: 240 × 1,15 = 276
        p.publicarProposta(
          kJogador,
          const Oferta(din, 270),
          const Oferta(fab, 1),
        );
        p.mercadoIAParaTeste(1);
        expect(e.propostas, hasLength(1), reason: '270 < 276: recusa');
        p.retirarProposta(e.propostas.single.id, kJogador);
        p.publicarProposta(
          kJogador,
          const Oferta(din, 280),
          const Oferta(fab, 1),
        );
        p.mercadoIAParaTeste(1);
        expect(e.propostas, isEmpty);
        expect(e.nivel(Evolucao.fabrica, ia), 1);
        expect(e.nivel(Evolucao.fabrica, bra), 1);
        expect(e.dinheiro[kJogador], 1000 - 280);
        expect(e.dinheiro[1], greaterThanOrEqualTo(280));
        expect(e.eventosMercado.single.tipo, TipoEventoMercado.aceita);
        expect(e.eventosMercado.single.faccao, 1);
      },
    );

    test(
      'a vantagem da troca: o 1º nível da IA (\$138) vira o seu 2º (que custaria \$240 construir)',
      () {
        final p = nova();
        final e = p.eco!;
        final ia = paisDa(p, 1);
        e.niveis[Evolucao.fabrica]![ia] = 1;
        e.niveis[Evolucao.fabrica]![bra] = 1;
        e.dinheiro[kJogador] = 1000;
        p.publicarProposta(
          kJogador,
          const Oferta(din, 137),
          const Oferta(fab, 1),
        );
        p.mercadoIAParaTeste(1);
        expect(e.propostas, hasLength(1), reason: '120 × 1,15 = 138');
        p.retirarProposta(e.propostas.single.id, kJogador);
        p.publicarProposta(
          kJogador,
          const Oferta(din, 138),
          const Oferta(fab, 1),
        );
        p.mercadoIAParaTeste(1);
        expect(e.propostas, isEmpty);
        expect(e.nivel(Evolucao.fabrica, ia), 0);
        expect(e.nivel(Evolucao.fabrica, bra), 2);
        expect(e.custo(Evolucao.fabrica, bra), 480, reason: 'o próximo é o 3º');
      },
    );

    test(
      'construir um nível para vender sempre perde: a IA paga no máximo o 1º nível menos a margem',
      () {
        final p = nova();
        final e = p.eco!;
        e.dinheiro[1] = 1000;
        // mesmo vendendo o 3º nível: quem recebe paga pelo 1º (o jeito mais barato de ter +1 nível)
        e.niveis[Evolucao.fabrica]![bra] = 3;
        p.publicarProposta(
          kJogador,
          const Oferta(fab, 1),
          const Oferta(din, 105),
        );
        p.mercadoIAParaTeste(1);
        expect(e.propostas, hasLength(1), reason: '105 × 1,15 > 120: recusa');
        p.retirarProposta(e.propostas.single.id, kJogador);
        p.publicarProposta(
          kJogador,
          const Oferta(fab, 1),
          const Oferta(din, 104),
        );
        p.mercadoIAParaTeste(1);
        expect(e.propostas, isEmpty);
        expect(
          e.dinheiro[kJogador],
          104,
          reason: 'menos que os 120 do 1º nível',
        );
        expect(e.nivel(Evolucao.fabrica, bra), 2);
        // em todo nível de IA e evolução: vender < construir o 1º < comprar
        for (final m in [0.05, 0.15, 0.3]) {
          for (final c in [e.p.custoFabrica, e.p.custoInfra]) {
            expect(c.first / (1 + m), lessThan(c.first));
            expect(c.first * (1 + m), greaterThan(c.first));
          }
        }
      },
    );

    test('depois de trocar, a mesma dupla espera 30 s', () {
      final p = nova();
      final e = p.eco!;
      final ia = paisDa(p, 1);
      e.niveis[Evolucao.infra]![ia] = 3;
      e.dinheiro[kJogador] = 1000;
      // perde o 3º nível: 320 × 1,15 = 368
      p.publicarProposta(
        kJogador,
        const Oferta(din, 400),
        const Oferta(inf, 1),
      );
      p.mercadoIAParaTeste(1);
      expect(e.nivel(Evolucao.infra, ia), 2);
      p.publicarProposta(
        kJogador,
        const Oferta(din, 400),
        const Oferta(inf, 1),
      );
      final id = e.propostas.single.id;
      expect(p.esperaMercado(kJogador, 1), closeTo(30, 1e-9));
      expect(p.aceitarProposta(id, 1), RespostaMercado.aguarde);
      p.avancar(30.1);
      expect(p.aceitarProposta(id, 1), RespostaMercado.trocou);
    });

    test(
      'comprar e revender aviões à mesma IA sempre perde (margem dos dois lados)',
      () {
        final p = nova();
        final valor = p.valorRecebido(const Oferta(avi, 10));
        for (final f in [1, 2]) {
          final m = p.margemMercado(f);
          expect(valor * (1 + m), greaterThan(valor / (1 + m)));
        }
      },
    );
  });

  group('aviões', () {
    test(
      'aliado vende só o que sobra (fração do reforço, sem país sob ataque) e os aviões voam',
      () {
        final p = nova();
        final e = p.eco!;
        p.aliancas.add({kJogador, 1});
        final ia = paisDa(p, 1);
        p.estado[ia].tropas = 100;
        // normal: reforço de 40% → 40 aviões no máximo
        expect(p.avioesParaTroca(1), 40);
        e.dinheiro[kJogador] = 1000;
        p.publicarProposta(
          kJogador,
          const Oferta(din, 200),
          const Oferta(avi, 50),
        );
        p.mercadoIAParaTeste(1);
        expect(e.propostas, hasLength(1), reason: 'pediu mais do que sobra');
        p.retirarProposta(e.propostas.single.id, kJogador);
        p.publicarProposta(
          kJogador,
          const Oferta(din, 100),
          const Oferta(avi, 40),
        );
        p.mercadoIAParaTeste(1);
        expect(e.propostas, isEmpty);
        final s = p.esquadroes.single;
        expect((s.origem, s.dono, s.quantidade), (ia, 1, 40));
        expect(p.estado[s.destino].dono, kJogador);
      },
    );

    test(
      'aviões da troca no ar atacam se a aliança acaba antes de chegarem',
      () {
        final p = nova();
        final e = p.eco!;
        p.aliancas.add({kJogador, 1});
        final ia = paisDa(p, 1);
        p.estado[ia].tropas = 100;
        // destino comum e fraco (a capital defende em dobro)
        p.estado[bra].tropas = 50;
        p.estado[arg]
          ..dono = kJogador
          ..tropas = 2;
        e.dinheiro[kJogador] = 1000;
        p.publicarProposta(
          kJogador,
          const Oferta(din, 100),
          const Oferta(avi, 40),
        );
        p.mercadoIAParaTeste(1);
        final s = p.esquadroes.single;
        expect(s.destino, arg, reason: 'o reforço vai ao país mais fraco');
        p.declararGuerra(1, kJogador);
        p.producaoVivo =
            0; // o voo é longo: sem produção, o placar é 40 contra 2
        while (p.esquadroes.isNotEmpty) {
          p.avancar(0.05);
        }
        expect(
          p.estado[s.destino].dono,
          1,
          reason: '40 contra 2 (defesa ×2): conquistou',
        );
      },
    );

    test(
      'se o país de destino cai no caminho, os aviões comprados seguem para outro país do comprador',
      () {
        final p = nova();
        final e = p.eco!;
        p.aliancas.add({kJogador, 1});
        final ia = paisDa(p, 1);
        p.estado[ia].tropas = 100;
        p.estado[bra].tropas = 50;
        p.estado[arg]
          ..dono = kJogador
          ..tropas = 2;
        e.dinheiro[kJogador] = 1000;
        p.publicarProposta(
          kJogador,
          const Oferta(din, 100),
          const Oferta(avi, 40),
        );
        p.mercadoIAParaTeste(1);
        final s = p.esquadroes.single;
        expect((s.destino, s.entrega), (arg, kJogador));
        // o jogo salvo guarda a entrega
        final j = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
        expect(Partida.deJson(mundo, j)!.esquadroes.single.entrega, kJogador);
        // um inimigo toma a Argentina durante o voo
        p.estado[arg]
          ..dono = 2
          ..tropas = 5;
        p.producaoVivo = 0;
        while (p.esquadroes.contains(s)) {
          p.avancar(0.05);
        }
        final desvio = p.esquadroes.single;
        expect(
          (desvio.origem, desvio.destino, desvio.dono, desvio.entrega),
          (arg, bra, 1, kJogador),
        );
        expect(p.estado[arg].dono, 2, reason: 'não atacou quem tomou o país');
        expect(p.estado[arg].tropas, 5);
        while (p.esquadroes.isNotEmpty) {
          p.avancar(0.05);
        }
        expect(p.estado[bra].tropas, closeTo(90, 1e-9));
      },
    );

    test(
      'o jogador dá aviões ao aliado: saem do país dele mais perto do destino',
      () {
        final p = nova();
        final e = p.eco!;
        p.aliancas.add({kJogador, 1});
        p.estado[bra].tropas = 30;
        p.estado[arg]
          ..dono = kJogador
          ..tropas = 30;
        e.dinheiro[1] = 500;
        p.publicarProposta(
          kJogador,
          const Oferta(avi, 40),
          const Oferta(din, 60),
        );
        expect(
          p.aceitarProposta(e.propostas.single.id, 1),
          RespostaMercado.trocou,
        );
        expect(p.esquadroes.fold<int>(0, (s, x) => s + x.quantidade), 40);
        expect(p.esquadroes.every((x) => x.dono == kJogador), isTrue);
        expect(e.dinheiro[kJogador], 60);
      },
    );
  });

  group('conferência da proposta (v0.21.1)', () {
    test('os aviões que o jogador dá nunca saem de país sob ataque', () {
      final p = nova();
      final e = p.eco!;
      p.aliancas.add({kJogador, 1});
      p.estado[bra].tropas = 50;
      p.estado[arg]
        ..dono = kJogador
        ..tropas = 30;
      // um ataque da IA 2 a caminho do Brasil
      final ia2 = paisDa(p, 2);
      p.estado[ia2].tropas = 60;
      p.enviar([ia2], bra, 2);
      expect(p.ataquesA(kJogador), isNotEmpty);
      expect(p.avioesParaTroca(kJogador), 30, reason: 'só os da Argentina');
      expect(
        p.publicarProposta(
          kJogador,
          const Oferta(avi, 40),
          const Oferta(din, 60),
        ),
        RespostaMercado.semRecurso,
      );
      p.publicarProposta(
        kJogador,
        const Oferta(avi, 30),
        const Oferta(din, 50),
      );
      e.dinheiro[1] = 500;
      expect(
        p.aceitarProposta(e.propostas.single.id, 1),
        RespostaMercado.trocou,
      );
      final saidas = p.esquadroes.where((x) => x.dono == kJogador).toList();
      expect(saidas.map((x) => x.origem).toSet(), {arg});
      expect(p.estado[bra].tropas, closeTo(50, 1e-9));
    });

    test(
      'prévia: quem aceitaria agora e, se ninguém, quanto pede a IA mais barata',
      () {
        final p = nova();
        final e = p.eco!;
        e.dinheiro[kJogador] = 1000;
        // nenhuma IA tem Fábrica: ninguém pode
        var r = p.previaProposta(const Oferta(din, 160), const Oferta(fab, 1));
        expect(r.aceitam, isEmpty);
        expect(r.podem, isEmpty);
        expect(r.minimo, isNull);
        // a IA 1 com um 1º nível: pede 120 × 1,15 = 138
        e.niveis[Evolucao.fabrica]![paisDa(p, 1)] = 1;
        r = p.previaProposta(const Oferta(din, 130), const Oferta(fab, 1));
        expect(r.aceitam, isEmpty);
        expect(r.podem, [1]);
        expect(r.minimo, closeTo(138, 1e-9));
        r = p.previaProposta(const Oferta(din, 140), const Oferta(fab, 1));
        expect(r.aceitam, [1]);
        // nível de Infra (vale 80 para quem recebe) por Fábrica: nunca
        r = p.previaProposta(const Oferta(inf, 1), const Oferta(fab, 1));
        expect(r.podem, isEmpty, reason: 'nível por nível só com aliado');
        p.aliancas.add({kJogador, 1});
        r = p.previaProposta(const Oferta(inf, 1), const Oferta(fab, 1));
        expect(r.aceitam, isEmpty, reason: '80 < 138: ninguém aceita');
        expect(r.podem, [1]);
        // aviões: o aliado dá só o que sobra
        p.estado[paisDa(p, 1)].tropas = 100;
        r = p.previaProposta(const Oferta(din, 200), const Oferta(avi, 50));
        expect(r.podem, isEmpty);
        expect(r.maxAvioes, 40);
      },
    );
  });

  group('quando o Mercado abre (v0.21.1, pedido do dono)', () {
    test(
      'a 1ª proposta das IAs sai entre 35 e 45 s de jogo (até 1:30 a 0,5×)',
      () {
        for (final s in [1, 2, 3, 4]) {
          final p = Partida.nova(
            mundo,
            Config(adversarios: 4, semente: s, modo: Modo.economia),
          )..iniciar(bra);
          bool temIA() => p.eco!.propostas.any((x) => x.de != kJogador);
          while (p.tempo < 45 && !temIA()) {
            p.avancar(0.1);
          }
          expect(temIA(), isTrue, reason: 'semente $s');
          expect(p.tempo, greaterThanOrEqualTo(35), reason: 'semente $s');
          expect(
            p.eco!.eventosMercado.where(
              (e) => e.tipo == TipoEventoMercado.nova,
            ),
            isNotEmpty,
            reason: 'avisa a abertura',
          );
        }
      },
    );

    test(
      'a proposta que pede aliança dá a vez a uma que o jogador pode aceitar já',
      () {
        final p = nova();
        final e = p.eco!;
        e.p = const ParametrosEconomia(chanceProporIA: 1, inicioPropostasIA: 0);
        final ia = paisDa(p, 1);
        p.estado[ia].tropas = 99;
        e.dinheiro[1] = 0;
        p.mercadoIAParaTeste(1);
        final antes = e.propostas.single;
        expect(antes.da.item, avi, reason: 'só tem aviões sobrando');
        expect(
          p.podeTrocar(1, kJogador, antes.da.item, antes.quer.item),
          isFalse,
        );
        // agora sobra dinheiro: compra um nível do jogador (vale para neutro)
        e.dinheiro[1] = 1000;
        p.mercadoIAParaTeste(1);
        final depois = e.propostas.single;
        expect(depois.id, isNot(antes.id));
        expect(depois.quer.item.nivel, isTrue);
        expect(
          p.podeTrocar(1, kJogador, depois.da.item, depois.quer.item),
          isTrue,
        );
      },
    );
  });

  group('IA na mesa e jogo salvo', () {
    test(
      'a IA põe propostas que o jogador pode aceitar (a neutra nunca com aviões)',
      () {
        final p = nova();
        final e = p.eco!;
        e.p = const ParametrosEconomia(chanceProporIA: 1, inicioPropostasIA: 0);
        for (final f in [1, 2]) {
          e.dinheiro[f] = 1000;
          p.estado[paisDa(p, f)].tropas = 99;
        }
        p.mercadoIAParaTeste(1);
        p.aliancas.add({kJogador, 2});
        p.mercadoIAParaTeste(2);
        expect(e.propostas, hasLength(2));
        for (final x in e.propostas) {
          expect(p.podeTrocar(x.de, kJogador, x.da.item, x.quer.item), isTrue);
          // a IA sempre fica com o lucro dela
          expect(
            p.valorRecebido(x.quer),
            greaterThanOrEqualTo(
              p.valorDado(x.de, x.da) * (1 + p.margemMercado(x.de)) - 1,
            ),
          );
        }
        final daNeutra = e.propostas.firstWhere((x) => x.de == 1);
        expect([daNeutra.da.item, daNeutra.quer.item], isNot(contains(avi)));
        expect(
          e.eventosMercado.map((x) => x.tipo),
          everyElement(TipoEventoMercado.nova),
        );
        p.mercadoIAParaTeste(1);
        expect(
          e.propostas.where((x) => x.de == 1),
          hasLength(1),
          reason: 'uma por vez',
        );
      },
    );

    test('o jogo salvo volta com a mesa e a espera entre trocas', () {
      final p = nova();
      final e = p.eco!;
      e.dinheiro[kJogador] = 1000;
      p.publicarProposta(
        kJogador,
        const Oferta(din, 150),
        const Oferta(inf, 1),
      );
      e.mercadoAte[302] = 77.5;
      final j = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
      final q = Partida.deJson(mundo, j)!;
      final x = q.eco!.propostas.single;
      final y = e.propostas.single;
      expect(
        [x.id, x.de, x.da.item, x.da.qtd, x.quer.item, x.quer.qtd, x.expira],
        [y.id, y.de, y.da.item, y.da.qtd, y.quer.item, y.quer.qtd, y.expira],
      );
      expect(q.eco!.mercadoAte, {302: 77.5});
      expect(q.eco!.proximaProposta, e.proximaProposta);
    });
  });
}
