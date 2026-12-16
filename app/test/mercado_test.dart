import 'dart:convert';

import 'package:conquista_mundo/game/partida.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ajuda.dart';

/// Mercado mundial do modo Economia (fase 3 do plano; skill `mercado-mundial`).
void main() {
  final mundo = carregarMundoDeTeste();
  final bra = idx(mundo, 'BRA'),
      arg = idx(mundo, 'ARG'),
      bol = idx(mundo, 'BOL');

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
        // a IA perde o 2º nível ($288 desde a v0.25.0); a normal quer 15%: 288 × 1,15 = 331,2
        p.publicarProposta(
          kJogador,
          const Oferta(din, 331),
          const Oferta(fab, 1),
        );
        p.mercadoIAParaTeste(1);
        expect(e.propostas, hasLength(1), reason: '331 < 331,2: recusa');
        p.retirarProposta(e.propostas.single.id, kJogador);
        p.publicarProposta(
          kJogador,
          const Oferta(din, 332),
          const Oferta(fab, 1),
        );
        p.mercadoIAParaTeste(1);
        expect(e.propostas, isEmpty);
        expect(e.nivel(Evolucao.fabrica, ia), 1);
        expect(e.nivel(Evolucao.fabrica, bra), 1);
        expect(e.dinheiro[kJogador], 1000 - 332);
        expect(e.dinheiro[1], greaterThanOrEqualTo(332));
        expect(e.eventosMercado.single.tipo, TipoEventoMercado.aceita);
        expect(e.eventosMercado.single.faccao, 1);
      },
    );

    test(
      'a vantagem da troca: o 1º nível da IA (\$166) vira o seu 2º (que custaria \$288 construir)',
      () {
        final p = nova();
        final e = p.eco!;
        final ia = paisDa(p, 1);
        e.niveis[Evolucao.fabrica]![ia] = 1;
        e.niveis[Evolucao.fabrica]![bra] = 1;
        e.dinheiro[kJogador] = 1000;
        p.publicarProposta(
          kJogador,
          const Oferta(din, 165),
          const Oferta(fab, 1),
        );
        p.mercadoIAParaTeste(1);
        expect(e.propostas, hasLength(1), reason: '144 × 1,15 = 165,6');
        p.retirarProposta(e.propostas.single.id, kJogador);
        p.publicarProposta(
          kJogador,
          const Oferta(din, 166),
          const Oferta(fab, 1),
        );
        p.mercadoIAParaTeste(1);
        expect(e.propostas, isEmpty);
        expect(e.nivel(Evolucao.fabrica, ia), 0);
        expect(e.nivel(Evolucao.fabrica, bra), 2);
        expect(e.custo(Evolucao.fabrica, bra), 576, reason: 'o próximo é o 3º');
      },
    );

    test(
      'a IA paga pelo nível o que custaria construí-lo onde ele cai: 1º dela até \$125, 2º até \$250',
      () {
        final p = nova();
        final e = p.eco!;
        final ia = paisDa(p, 1);
        e.dinheiro[1] = 1000;
        e.niveis[Evolucao.fabrica]![bra] = 3;
        // a IA sem Fábrica: o nível vira o 1º dela, que custa 144 → paga até 144 ÷ 1,15 = 125
        expect(p.valorRecebido(1, const Oferta(fab, 1)), 144);
        p.publicarProposta(
          kJogador,
          const Oferta(fab, 1),
          const Oferta(din, 126),
        );
        p.mercadoIAParaTeste(1);
        expect(e.propostas, hasLength(1), reason: '126 × 1,15 > 144: recusa');
        p.retirarProposta(e.propostas.single.id, kJogador);
        p.publicarProposta(
          kJogador,
          const Oferta(fab, 1),
          const Oferta(din, 125),
        );
        p.mercadoIAParaTeste(1);
        expect(e.propostas, isEmpty);
        expect(e.dinheiro[kJogador], 125);
        expect(e.nivel(Evolucao.fabrica, bra), 2);
        expect(e.nivel(Evolucao.fabrica, ia), 1);
        // agora o próximo vira o 2º dela (custa 288) → paga até 288 ÷ 1,15 = 250
        expect(p.valorRecebido(1, const Oferta(fab, 1)), 288);
        p.avancar(30.1);
        p.publicarProposta(
          kJogador,
          const Oferta(fab, 1),
          const Oferta(din, 251),
        );
        p.mercadoIAParaTeste(1);
        expect(e.propostas, hasLength(1), reason: '251 × 1,15 > 288: recusa');
        p.retirarProposta(e.propostas.single.id, kJogador);
        p.publicarProposta(
          kJogador,
          const Oferta(fab, 1),
          const Oferta(din, 250),
        );
        p.mercadoIAParaTeste(1);
        expect(e.propostas, isEmpty);
        expect(e.nivel(Evolucao.fabrica, ia), 2);
        // a IA nunca paga mais do que construiria: com a margem, sempre menos
        for (final m in [0.05, 0.15, 0.3]) {
          for (final c in [e.p.custoFabrica, e.p.custoInfra]) {
            for (final v in c) {
              expect(v / (1 + m), lessThan(v));
            }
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
      // perde o 3º nível: 384 × 1,15 = 441,6
      p.publicarProposta(
        kJogador,
        const Oferta(din, 450),
        const Oferta(inf, 1),
      );
      p.mercadoIAParaTeste(1);
      expect(e.nivel(Evolucao.infra, ia), 2);
      p.publicarProposta(
        kJogador,
        const Oferta(din, 450),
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
        final valor = p.valorRecebido(1, const Oferta(avi, 10));
        expect(valor, 20, reason: 'sem ataque, \$2 por avião');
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
        // destino comum e fraco (a capital defende ×3)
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

    test('o jogador dá aviões ao aliado: saem dos 2 países com mais aviões, no máximo metade de cada '
        '(pedido do dono, v0.21.4: nenhum país fica vazio)', () {
      final p = nova();
      final e = p.eco!;
      p.aliancas.add({kJogador, 1});
      p.estado[bra].tropas = 60;
      p.estado[arg]
        ..dono = kJogador
        ..tropas = 30;
      p.estado[bol]
        ..dono = kJogador
        ..tropas = 10;
      // metade do Brasil (30) + metade da Argentina (15); a Bolívia, 3ª, não entra
      expect(p.avioesParaTroca(kJogador), 45);
      // metade de 40 de cada; a Argentina só tem 15 para dar, o Brasil completa
      expect(p.origensDosAvioes(kJogador, 40), [(bra, 25), (arg, 15)]);
      expect(p.origensDosAvioes(kJogador, 20), [(bra, 10), (arg, 10)]);
      e.dinheiro[1] = 500;
      expect(
        p.publicarProposta(
          kJogador,
          const Oferta(avi, 50),
          const Oferta(din, 60),
        ),
        RespostaMercado.semRecurso,
      );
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
      expect(p.estado[bra].tropas, closeTo(35, 1e-9));
      expect(p.estado[arg].tropas, closeTo(15, 1e-9));
      expect(p.estado[bol].tropas, closeTo(10, 1e-9));
      expect(e.dinheiro[kJogador], 60);
    });
  });

  group('conferência da proposta (v0.21.1)', () {
    test('os aviões que o jogador dá nunca saem de país sob ataque', () {
      final p = nova();
      final e = p.eco!;
      p.aliancas.add({kJogador, 1});
      p.estado[bra].tropas = 50;
      p.estado[arg]
        ..dono = kJogador
        ..tropas = 60;
      // um ataque da IA 2 a caminho do Brasil
      final ia2 = paisDa(p, 2);
      p.estado[ia2].tropas = 60;
      p.enviar([ia2], bra, 2);
      expect(p.ataquesA(kJogador), isNotEmpty);
      expect(
        p.avioesParaTroca(kJogador),
        30,
        reason: 'só a metade da Argentina',
      );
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
      expect(p.estado[arg].tropas, closeTo(30, 1e-9));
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
        expect(r.maisPerto, isNull);
        // a IA 1 com um 1º nível: pede 144 × 1,15 = 165,6
        e.niveis[Evolucao.fabrica]![paisDa(p, 1)] = 1;
        r = p.previaProposta(const Oferta(din, 160), const Oferta(fab, 1));
        expect(r.aceitam, isEmpty);
        expect(r.podem, [1]);
        expect(r.maisPerto, 1);
        expect(r.pede, closeTo(165.6, 1e-9));
        expect(r.precisa, 166, reason: 'com \$166 ela aceita');
        r = p.previaProposta(const Oferta(din, 170), const Oferta(fab, 1));
        expect(r.aceitam, [1]);
        // nível de Infra (vale 96 para quem recebe sem Infra) por Fábrica: nunca
        e.niveis[Evolucao.infra]![bra] = 1;
        r = p.previaProposta(const Oferta(inf, 1), const Oferta(fab, 1));
        expect(r.podem, isEmpty, reason: 'nível por nível só com aliado');
        p.aliancas.add({kJogador, 1});
        r = p.previaProposta(const Oferta(inf, 1), const Oferta(fab, 1));
        expect(r.aceitam, isEmpty, reason: '96 < 165,6: ninguém aceita');
        expect(r.podem, [1]);
        expect(r.vale, 96);
        expect(r.precisa, isNull, reason: 'nível não tem quantidade');
        // aviões por Fábrica: a IA segura vale \$2 cada → 83 aviões
        p.estado[bra].tropas = 99;
        r = p.previaProposta(const Oferta(avi, 50), const Oferta(fab, 1));
        expect(r.aceitam, isEmpty);
        expect(r.precisa, 83);
        // aviões: o aliado dá só o que sobra
        p.estado[paisDa(p, 1)].tropas = 100;
        r = p.previaProposta(const Oferta(din, 200), const Oferta(avi, 50));
        expect(r.podem, isEmpty);
        expect(r.maxAvioes, 40);
      },
    );
  });

  group('quando o Mercado abre (v0.21.1 e v0.21.2, pedidos do dono)', () {
    test(
      'a 1ª proposta das IAs sai depois de 35 s e antes de 50 s (mediana 39 s: 1:18 a 0,5×)',
      () {
        // só sai o que serve aos dois: no começo, a IA atacada comprando aviões (simulação de 24
        // partidas: mediana 39 s, 21 de 24 até 45 s, a mais tarde 49 s)
        for (final s in [1, 2, 3, 4]) {
          final p = Partida.nova(
            mundo,
            Config(adversarios: 4, semente: s, modo: Modo.economia),
          )..iniciar(bra);
          bool temIA() => p.eco!.propostas.any((x) => x.de != kJogador);
          while (p.tempo < 50 && !temIA()) {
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
          final x = p.eco!.propostas.firstWhere((x) => x.de != kJogador);
          expect(
            p.ganhoDe(kJogador, da: x.quer, recebe: x.da),
            greaterThan(0),
            reason: 'serve a você também',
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
        final ia = paisDa(p, 1), ia2 = paisDa(p, 2);
        // 60 no Brasil: você pode dar a metade, 30 (v0.21.4); com 50, ela pediria só 20
        p.estado[bra].tropas = 60;
        // a IA 1 sob ataque da IA 2: avião vale \$3 para ela, \$2 para você
        p.estado[ia].tropas = 10;
        p.estado[ia2].tropas = 60;
        p.enviar([ia2], ia, 2);
        expect(p.sobAtaque(1), isTrue);
        expect(p.valorAviaoPara(1), 3);
        expect(p.valorAviaoPara(kJogador), 2);
        e.dinheiro[1] = 100;
        p.mercadoIAParaTeste(1);
        final antes = e.propostas.single;
        // 30 aviões: vale 60 para você e até 30 × 3 ÷ 1,15 = 78 para ela → divide: \$69
        expect([antes.da.item, antes.da.qtd], [din, 69]);
        expect([antes.quer.item, antes.quer.qtd], [avi, 30]);
        expect(
          p.podeTrocar(1, kJogador, antes.da.item, antes.quer.item),
          isFalse,
          reason: 'neutro: só com aliança',
        );
        // agora você tem um 1º nível de Infra e a dela vira o 2º: compra o seu (vale para neutro)
        e.niveis[Evolucao.infra]![bra] = 1;
        e.niveis[Evolucao.infra]![ia] = 1;
        e.dinheiro[1] = 1000;
        p.mercadoIAParaTeste(1);
        final depois = e.propostas.single;
        expect(depois.id, isNot(antes.id));
        // vale 96 para você repor e 192 para ela construir (até 167 com a margem): divide, \$131
        expect([depois.da.item, depois.da.qtd], [din, 131]);
        expect(depois.quer.item, inf);
        expect(
          p.podeTrocar(1, kJogador, depois.da.item, depois.quer.item),
          isTrue,
        );
      },
    );

    test(
      'a IA não oferece menos do que custa repor o seu nível (v0.21.2: os \$69 pela Infraestrutura de \$80)',
      () {
        final p = nova();
        final e = p.eco!;
        e.p = const ParametrosEconomia(chanceProporIA: 1, inicioPropostasIA: 0);
        e.niveis[Evolucao.infra]![bra] = 1;
        e.dinheiro[1] = 1000;
        // a IA sem Infra: o nível vira o 1º dela, vale 96 → pagaria até 83, e você perde 96
        p.mercadoIAParaTeste(1);
        expect(e.propostas.where((x) => x.quer.item == inf), isEmpty);
        expect(
          p.ganhoDe(
            kJogador,
            da: const Oferta(inf, 1),
            recebe: const Oferta(din, 83),
          ),
          -13,
        );
      },
    );

    test('quem fica sem território sai do Mercado, mesmo com aviões no ar', () {
      final p = nova();
      final e = p.eco!;
      final ia = paisDa(p, 1);
      e.dinheiro[1] = 500;
      p.estado[ia].tropas = 40;
      expect(
        p.publicarProposta(1, const Oferta(din, 100), const Oferta(inf, 1)),
        RespostaMercado.publicada,
      );
      // a IA 1 manda os aviões e perde o único país com eles no ar
      final alvo = mundo.jogaveis.firstWhere(
        (i) => p.estado[i].dono == kNeutro,
      );
      p.enviar([ia], alvo, 1);
      p.estado[ia].dono = kNeutro;
      // a contagem fecha no fim do passo; a mesa se limpa no seguinte
      p.avancar(0.1);
      p.avancar(0.1);
      expect(p.viva(1), isTrue, reason: 'ainda tem aviões no ar');
      expect(e.propostas, isEmpty);
      expect(
        p.previaProposta(const Oferta(din, 500), const Oferta(fab, 1)).podem,
        isNot(contains(1)),
      );
    });
  });

  group('IA na mesa e jogo salvo', () {
    test(
      'as propostas das IAs servem aos dois: lucro da IA, ganho seu, e você tem o que ela pede',
      () {
        final p = nova();
        final e = p.eco!;
        e.p = const ParametrosEconomia(chanceProporIA: 1, inicioPropostasIA: 0);
        p.estado[bra].tropas = 99;
        e.niveis[Evolucao.infra]![bra] = 1;
        e.niveis[Evolucao.fabrica]![bra] = 1;
        for (final f in [1, 2]) {
          e.dinheiro[f] = 1000;
          p.estado[paisDa(p, f)].tropas = 99;
        }
        e.niveis[Evolucao.infra]![paisDa(p, 1)] = 1;
        e.niveis[Evolucao.fabrica]![paisDa(p, 2)] = 1;
        p.mercadoIAParaTeste(1);
        p.aliancas.add({kJogador, 2});
        p.mercadoIAParaTeste(2);
        expect(e.propostas, hasLength(2));
        for (final x in e.propostas) {
          expect(p.podeTrocar(x.de, kJogador, x.da.item, x.quer.item), isTrue);
          // a IA fica com o lucro dela, você ganha, e você tem o que ela pede
          expect(
            p.valorRecebido(x.de, x.quer),
            greaterThanOrEqualTo(
              p.valorDado(x.de, x.da) * (1 + p.margemMercado(x.de)) - 1e-6,
            ),
          );
          expect(p.ganhoDe(kJogador, da: x.quer, recebe: x.da), greaterThan(0));
          expect(p.temParaTrocar(kJogador, x.quer), isTrue);
        }
        // a aliada: sua Fábrica vira o 2º nível dela (288): paga entre 144 e 250 → \$197
        final daAliada = e.propostas.firstWhere((x) => x.de == 2);
        expect([daAliada.da.qtd, daAliada.quer.item], [197, fab]);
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

  group('preço da sua proposta (v0.25.0, pedido do dono com prints)', () {
    test(
      '"dou 20 aviões ganho \$60, dou 40 e ganho \$20?": o preço acompanha o que você dá',
      () {
        final p = nova();
        p.estado[bra].tropas = 99;
        expect(precoNoQuero(avi, din), isTrue);
        expect(precoNoQuero(din, fab), isFalse);
        expect(precoNoQuero(avi, fab), isFalse, reason: 'aviões contra nível');
        expect(precoNoQuero(fab, inf), isNull, reason: 'nível por nível');
        // sem aliado ninguém compra: o preço é o justo, \$2 por avião, e cresce com os aviões
        var r = p.precoDaProposta(const Oferta(avi, 20), const Oferta(din, 1))!;
        expect([r.justo, r.sugerido], [40, 40]);
        expect(
          p.ganhoDe(
            kJogador,
            da: const Oferta(avi, 20),
            recebe: Oferta(din, r.sugerido),
          ),
          0,
          reason: 'nem lucro nem prejuízo',
        );
        r = p.precoDaProposta(const Oferta(avi, 40), const Oferta(din, 1))!;
        expect([r.justo, r.sugerido], [80, 80]);
      },
    );

    test(
      '"10 aviões por \$100!?": o pedido para no máximo que uma IA chegaria a pagar',
      () {
        final p = nova();
        // o avião vale no máximo \$3 para uma IA (sob ataque), menos a margem da fácil (5%)
        var r = p.precoDaProposta(const Oferta(avi, 10), const Oferta(din, 1))!;
        expect(r.teto, 28, reason: '10 × 3 ÷ 1,05 = 28,6');
        expect(100, greaterThan(r.teto!));
        r = p.precoDaProposta(const Oferta(avi, 20), const Oferta(din, 1))!;
        expect(r.teto, 57);
        // nível: no máximo o preço do último nível (576 a Fábrica) ÷ 1,05
        p.eco!.niveis[Evolucao.fabrica]![bra] = 1;
        r = p.precoDaProposta(const Oferta(fab, 1), const Oferta(din, 1))!;
        expect(r.justo, 144, reason: 'você perde um 1º nível');
        expect(r.teto, 548);
        // o teto nunca fica abaixo do justo: o seu 3º nível vale 576 para você
        p.eco!.niveis[Evolucao.fabrica]![bra] = 3;
        r = p.precoDaProposta(const Oferta(fab, 1), const Oferta(din, 1))!;
        expect([r.justo, r.teto], [576, 576]);
      },
    );

    test(
      'o sugerido é o melhor para você entre o justo e o que alguma IA aceita agora',
      () {
        final p = nova();
        final e = p.eco!;
        final ia = paisDa(p, 1), ia2 = paisDa(p, 2);
        p.estado[bra].tropas = 99;
        p.aliancas.add({kJogador, 1});
        // a aliada sob ataque da IA 2: avião vale \$3 para ela → paga até 20 × 3 ÷ 1,15 = 52
        p.estado[ia].tropas = 10;
        p.estado[ia2].tropas = 60;
        p.enviar([ia2], ia, 2);
        e.dinheiro[1] = 1000;
        var r = p.precoDaProposta(const Oferta(avi, 20), const Oferta(din, 1))!;
        expect([r.justo, r.sugerido], [40, 52]);
        expect(
          p
              .previaProposta(const Oferta(avi, 20), Oferta(din, r.sugerido))
              .aceitam,
          [1],
        );
        // comprando: sem Fábrica, o seu 1º custaria 144 (justo); a IA 1 vende o 1º dela por
        // 144 × 1,15 = 166, mais caro: fica o justo (ninguém aceita, a tela mostra o preço dela)
        e.niveis[Evolucao.fabrica]![ia] = 1;
        r = p.precoDaProposta(const Oferta(din, 1), const Oferta(fab, 1))!;
        expect([r.justo, r.sugerido, r.teto], [144, 144, null]);
        // com uma Fábrica sua, a dela vira o seu 2º (288): os 166 dela ficam abaixo do justo
        e.niveis[Evolucao.fabrica]![bra] = 1;
        r = p.precoDaProposta(const Oferta(din, 1), const Oferta(fab, 1))!;
        expect([r.justo, r.sugerido], [288, 166]);
      },
    );

    test(
      '"tem até valor negativo": a proposta da IA que deixa de valer para você sai da mesa',
      () {
        final p = nova();
        final e = p.eco!;
        e.p = const ParametrosEconomia(chanceProporIA: 1, inicioPropostasIA: 0);
        final ia = paisDa(p, 1), ia2 = paisDa(p, 2);
        p.estado[bra].tropas = 60;
        p.estado[ia].tropas = 10;
        p.estado[ia2].tropas = 60;
        p.enviar([ia2], ia, 2);
        e.dinheiro[1] = 100;
        p.mercadoIAParaTeste(1);
        final x = e.propostas.single;
        expect([x.da.item, x.quer.item], [din, avi]);
        expect(p.ganhoDe(kJogador, da: x.quer, recebe: x.da), greaterThan(0));
        // agora você está sob ataque: cada avião seu vale \$3 e a troca fica no prejuízo
        final outro = mundo.jogaveis.firstWhere(
          (i) => p.estado[i].dono == 2 && i != ia2,
          orElse: () => ia2,
        );
        p.estado[outro].tropas = 40;
        p.enviar([outro], bra, 2);
        expect(p.sobAtaque(kJogador), isTrue);
        expect(p.ganhoDe(kJogador, da: x.quer, recebe: x.da), lessThan(0));
        p.avancar(1.01);
        expect(e.propostas.where((y) => y.id == x.id), isEmpty);
        // a sua proposta fica (só você tira)
        expect(
          p.publicarProposta(
            kJogador,
            const Oferta(din, 1),
            const Oferta(fab, 1),
          ),
          RespostaMercado.publicada,
        );
        p.avancar(1.01);
        expect(e.propostas.where((y) => y.de == kJogador), hasLength(1));
      },
    );
  });

  group('retirada da sua proposta (v0.26.0, plano §15.5a)', () {
    test(
      'o ataque começa: sai a sua proposta que dá aviões, com aviso; a de dinheiro fica, e a '
      'publicada já sob ataque também',
      () {
        final p = nova();
        final e = p.eco!;
        p.aliancas.add({kJogador, 1});
        p.estado[bra].tropas = 50;
        p.estado[arg]
          ..dono = kJogador
          ..tropas = 60;
        e.dinheiro[kJogador] = 200;
        void segundo() {
          for (var k = 0; k < 10; k++) {
            p.avancar(0.1);
          }
        }

        expect(
          p.publicarProposta(
            kJogador,
            const Oferta(avi, 20),
            const Oferta(din, 40),
          ),
          RespostaMercado.publicada,
        );
        expect(
          p.publicarProposta(
            kJogador,
            const Oferta(din, 100),
            const Oferta(fab, 1),
          ),
          RespostaMercado.publicada,
        );
        segundo();
        expect(e.propostas, hasLength(2), reason: 'sem ataque, nada sai');
        final ia2 = paisDa(p, 2);
        p.estado[ia2].tropas = 60;
        p.enviar([ia2], bra, 2);
        segundo();
        expect(p.sobAtaque(kJogador), isTrue);
        expect(e.propostas.map((x) => x.da.item), [din]);
        expect(e.eventosMercado.last.tipo, TipoEventoMercado.retirada);
        expect(e.eventosMercado.last.proposta.da.qtd, 20);
        // publicada já sob ataque: fica (você sabia)
        expect(
          p.publicarProposta(
            kJogador,
            const Oferta(avi, 20),
            const Oferta(din, 40),
          ),
          RespostaMercado.publicada,
        );
        segundo();
        expect(e.propostas.where((x) => x.da.item == avi), hasLength(1));
      },
    );
  });
}
