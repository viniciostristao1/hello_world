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
      'nível pelo destino (decisão 6 do dono, v0.28.0): o 1º nível da IA vira o seu 2º e custa '
      '\$288 × 0,85 = \$245, não mais os \$166 da "vantagem da troca"',
      () {
        final p = nova();
        final e = p.eco!;
        final ia = paisDa(p, 1);
        e.niveis[Evolucao.fabrica]![ia] = 1;
        e.niveis[Evolucao.fabrica]![bra] = 1;
        e.dinheiro[kJogador] = 1000;
        expect(
          p.precoNivelPara(kJogador, Evolucao.fabrica),
          closeTo(244.8, 1e-9),
        );
        for (final preco in [166, 244]) {
          p.publicarProposta(
            kJogador,
            Oferta(din, preco),
            const Oferta(fab, 1),
          );
          p.mercadoIAParaTeste(1);
          expect(e.propostas, hasLength(1), reason: '\$$preco < \$244,8');
          p.retirarProposta(e.propostas.single.id, kJogador);
        }
        p.publicarProposta(
          kJogador,
          const Oferta(din, 245),
          const Oferta(fab, 1),
        );
        p.mercadoIAParaTeste(1);
        expect(e.propostas, isEmpty);
        expect(e.nivel(Evolucao.fabrica, ia), 0);
        expect(e.nivel(Evolucao.fabrica, bra), 2);
        // a compra (mais de \$100) sobe o preço da Fábrica em 4%
        expect(p.indiceDe(fab), closeTo(0.85 * 1.04, 1e-9));
      },
    );

    test('a IA paga pelo nível o preço de mercado (85% do custo onde ele cai): 1º dela até \$122, '
        'o 2º pelo índice do momento; nunca mais que construir', () {
      final p = nova();
      final e = p.eco!;
      final ia = paisDa(p, 1);
      e.dinheiro[1] = 1000;
      e.niveis[Evolucao.fabrica]![bra] = 3;
      // a IA sem Fábrica: o nível vira o 1º dela (144) → mercado 144 × 0,85 = 122,4
      expect(
        p.valorRecebido(1, const Oferta(fab, 1)),
        closeTo(144 * 0.85 * 1.15, 1e-9),
      );
      p.publicarProposta(
        kJogador,
        const Oferta(fab, 1),
        const Oferta(din, 123),
      );
      p.mercadoIAParaTeste(1);
      expect(e.propostas, hasLength(1), reason: '123 > 122,4: recusa');
      p.retirarProposta(e.propostas.single.id, kJogador);
      p.publicarProposta(
        kJogador,
        const Oferta(fab, 1),
        const Oferta(din, 122),
      );
      p.mercadoIAParaTeste(1);
      expect(e.propostas, isEmpty);
      expect(e.dinheiro[kJogador], 122);
      expect(e.nivel(Evolucao.fabrica, bra), 2);
      expect(e.nivel(Evolucao.fabrica, ia), 1);
      // a venda baixou a Fábrica 4%; em 30 s ela volta um pouco para 0,85
      p.avancar(30.1);
      final idx = p.indiceDe(fab);
      expect(idx, inExclusiveRange(0.85 * 0.96, 0.85));
      // o próximo vira o 2º dela: 288 × índice
      final teto = (288 * idx + 1e-9).floor();
      p.publicarProposta(kJogador, const Oferta(fab, 1), Oferta(din, teto + 1));
      p.mercadoIAParaTeste(1);
      expect(e.propostas, hasLength(1), reason: 'acima do mercado: recusa');
      p.retirarProposta(e.propostas.single.id, kJogador);
      p.publicarProposta(kJogador, const Oferta(fab, 1), Oferta(din, teto));
      p.mercadoIAParaTeste(1);
      expect(e.propostas, isEmpty);
      expect(e.nivel(Evolucao.fabrica, ia), 2);
      // nunca mais que construir: no teto do índice (1,00), a margem a deixa abaixo do custo
      e.indice[1] = 1;
      final c = e.custo(Evolucao.fabrica, ia)!;
      expect(c, 576);
      expect(
        p.valorRecebido(1, const Oferta(fab, 1)) / (1 + p.margemMercado(1)),
        lessThan(c),
      );
    });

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
        // nível de Infra por Fábrica: para a IA sem Infra, 96 × 0,85 × 1,15 = 93,84
        e.niveis[Evolucao.infra]![bra] = 1;
        r = p.previaProposta(const Oferta(inf, 1), const Oferta(fab, 1));
        expect(r.podem, isEmpty, reason: 'nível por nível só com aliado');
        p.aliancas.add({kJogador, 1});
        r = p.previaProposta(const Oferta(inf, 1), const Oferta(fab, 1));
        expect(r.aceitam, isEmpty, reason: '93,84 < 165,6: ninguém aceita');
        expect(r.podem, [1]);
        expect(r.vale, closeTo(93.84, 1e-9));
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
        // no começo, a IA atacada comprando aviões (simulação de 24 partidas na v0.21.2: mediana
        // 39 s, 21 de 24 até 45 s, a mais tarde 49 s)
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
            p.valorRecebido(x.de, x.quer),
            greaterThanOrEqualTo(
              p.valorDado(x.de, x.da) * (1 + p.margemMercado(x.de)) - 1e-6,
            ),
            reason: 'a IA ganha pelo valor dela',
          );
        }
      },
    );

    test('a IA põe até 2 propostas, sem repetir: a que pede aliança (aviões) e a de nível, que um '
        'neutro aceita; o dinheiro delas fica reservado', () {
      final p = nova();
      final e = p.eco!;
      e.p = const ParametrosEconomia(chanceProporIA: 1, inicioPropostasIA: 0);
      final ia = paisDa(p, 1), ia2 = paisDa(p, 2);
      // 60 no Brasil: você pode dar a metade, 30 (v0.21.4)
      p.estado[bra].tropas = 60;
      // a IA 1 sob ataque da IA 2: avião vale \$3 para ela e \$2 no mercado
      p.estado[ia].tropas = 10;
      p.estado[ia2].tropas = 60;
      p.enviar([ia2], ia, 2);
      expect(p.sobAtaque(1), isTrue);
      expect(p.valorAviaoPara(1), 3);
      expect(p.precoAviao, 2);
      e.dinheiro[1] = 100;
      p.mercadoIAParaTeste(1);
      final antes = e.propostas.single;
      // 30 aviões: \$60 no mercado e até 30 × 3 ÷ 1,15 = 78 para ela → o meio: \$69
      expect([antes.da.item, antes.da.qtd], [din, 69]);
      expect([antes.quer.item, antes.quer.qtd], [avi, 30]);
      expect(
        p.podeTrocar(1, kJogador, din, avi),
        isFalse,
        reason: 'neutro: só com aliança',
      );
      expect(p.reservadoDinheiro(1), 69);
      // você tem um 1º nível de Infra e a dela vira o 2º: ela compra pelo mercado (neutro pode)
      e.niveis[Evolucao.infra]![bra] = 1;
      e.niveis[Evolucao.infra]![ia] = 1;
      e.dinheiro[1] = 1000;
      p.mercadoIAParaTeste(1);
      expect(e.propostas, hasLength(2));
      final depois = e.propostas.last;
      // o 2º dela custaria 192: 192 × 0,85 = \$163
      expect(
        [depois.da.item, depois.da.qtd, depois.quer.item],
        [din, 163, inf],
      );
      expect(p.podeTrocar(1, kJogador, din, inf), isTrue);
      expect(p.ganhoMercadoDa(depois).round(), 0, reason: 'preço de mercado');
      p.mercadoIAParaTeste(1);
      expect(e.propostas, hasLength(2), reason: 'até 2 por IA');
    });

    test(
      'a IA compra nível pelo mercado quando o índice está abaixo de 1 ÷ (1 + margem): a normal '
      'compra a 0,85; a difícil só mais barato (plano §15.2, item 4)',
      () {
        for (final (dif, compra) in [
          (Dificuldade.normal, true),
          (Dificuldade.dificil, false),
        ]) {
          final p = Partida.nova(
            mundo,
            Config(
              adversarios: 2,
              semente: 7,
              modo: Modo.economia,
              dificuldade: dif,
            ),
          );
          p.iaAtiva = false;
          p.diplomaciaAtiva = false;
          p.iniciar(bra);
          final e = p.eco!;
          e.p = const ParametrosEconomia(
            chanceProporIA: 1,
            inicioPropostasIA: 0,
          );
          e.niveis[Evolucao.infra]![bra] = 1;
          e.dinheiro[1] = 1000;
          p.mercadoIAParaTeste(1);
          final x = e.propostas.where((x) => x.quer.item == inf).toList();
          expect(x.isNotEmpty, compra, reason: '$dif');
          // a sua Infraestrutura vira o 1º nível dela: 96 × 0,85 = \$81
          if (compra) expect(x.single.da.qtd, 81);
          // a 0,75, a difícil também compra (0,75 × 1,30 < 1): \$72
          e.indice[2] = 0.75;
          e.propostas.clear();
          p.mercadoIAParaTeste(1);
          expect(
            e.propostas.where((x) => x.quer.item == inf).single.da.qtd,
            72,
            reason: '$dif',
          );
        }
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
      'as propostas das IAs dão lucro a ela pelo valor dela, e alguém pode aceitar; até 2 por IA, '
      'sem repetir',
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
          expect(
            p.valorRecebido(x.de, x.quer),
            greaterThanOrEqualTo(
              p.valorDado(x.de, x.da) * (1 + p.margemMercado(x.de)) - 1e-6,
            ),
          );
          expect(p.podeAceitar(x, kJogador), RespostaMercado.trocou);
        }
        // a aliada: a sua Fábrica vira o 2º nível dela (288): paga o mercado, 288 × 0,85 = \$244
        final daAliada = e.propostas.firstWhere((x) => x.de == 2);
        expect([daAliada.da.qtd, daAliada.quer.item], [244, fab]);
        final daNeutra = e.propostas.firstWhere((x) => x.de == 1);
        expect([daNeutra.da.item, daNeutra.quer.item], isNot(contains(avi)));
        expect(
          e.eventosMercado.map((x) => x.tipo),
          everyElement(TipoEventoMercado.nova),
        );
        p.mercadoIAParaTeste(1);
        p.mercadoIAParaTeste(1);
        final daIA1 = e.propostas.where((x) => x.de == 1).toList();
        expect(daIA1, hasLength(2), reason: 'até 2 por IA');
        expect(
          daIA1.map((x) => x.quer.item).toSet(),
          hasLength(2),
          reason: 'sem repetir',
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
        // nível que você vende: o justo é o mercado da IA que mais paga (sem Fábrica, vira o 1º
        // dela: 144 × 0,85 = 122); o teto, o preço do último nível (576) ÷ 1,05
        p.eco!.niveis[Evolucao.fabrica]![bra] = 1;
        r = p.precoDaProposta(const Oferta(fab, 1), const Oferta(din, 1))!;
        expect(r.justo, 122, reason: 'o 1º nível de quem compra');
        expect(r.teto, 548);
        // a IA 1 com 2 níveis: o seu vira o 3º dela, 576 × 0,85 = 489,60 (quem recebe arredonda para baixo)
        p.eco!.niveis[Evolucao.fabrica]![paisDa(p, 1)] = 2;
        r = p.precoDaProposta(const Oferta(fab, 1), const Oferta(din, 1))!;
        expect([r.justo, r.teto], [489, 548]);
      },
    );

    test('o sugerido é o preço de mercado (decisão 4 do dono, v0.28.0); a tela mostra quanto cada IA '
        'pagaria', () {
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
      expect([r.justo, r.sugerido], [40, 40]);
      final prev = p.previaProposta(
        const Oferta(avi, 20),
        const Oferta(din, 40),
      );
      expect(prev.aceitam, [1]);
      expect(prev.porIA.single.receberAte, 52);
      // comprando: sem Fábrica, o seu 1º custaria 144 → mercado \$122,40 (quem paga arredonda para cima, \$123); a IA 1 pede 166 (perde o
      // 1º dela): ninguém vende a esse preço, e a tela diz quanto ela pede
      e.niveis[Evolucao.fabrica]![ia] = 1;
      r = p.precoDaProposta(const Oferta(din, 1), const Oferta(fab, 1))!;
      expect([r.justo, r.sugerido, r.teto], [123, 123, null]);
      expect(
        p.previaProposta(const Oferta(din, 123), const Oferta(fab, 1)).aceitam,
        isEmpty,
      );
      // com uma Fábrica sua, a dela vira o seu 2º: mercado 288 × 0,85 = 245, e ela vende
      e.niveis[Evolucao.fabrica]![bra] = 1;
      r = p.precoDaProposta(const Oferta(din, 1), const Oferta(fab, 1))!;
      expect([r.justo, r.sugerido], [245, 245]);
      expect(
        p.previaProposta(const Oferta(din, 245), const Oferta(fab, 1)).aceitam,
        [1],
      );
    });

    test(
      'a proposta da IA que ela não faria mais sai da mesa (o ataque contra ela acabou); a sua fica',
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
        expect(
          [x.da.item, x.da.qtd, x.quer.item, x.quer.qtd],
          [din, 69, avi, 30],
        );
        // o selo é contra o mercado: os seus 30 aviões valem \$60 nele, atacado ou não
        expect(p.ganhoMercadoDa(x), closeTo(9, 1e-9));
        // o ataque contra ela acaba: o avião volta a valer \$2 para ela, e \$69 por 30 não paga
        p.esquadroes.clear();
        expect(p.sobAtaque(1), isFalse);
        p.avancar(1.01);
        expect(e.propostas.where((y) => y.id == x.id), isEmpty);
        // a sua proposta fica (só você tira, ou as regras da retirada)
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

  group('Mercado vivo (v0.28.0, plano §15)', () {
    // você aliado da IA 1, os dois com aviões e dinheiro
    Partida viva() {
      final p = nova();
      final e = p.eco!;
      p.aliancas.add({kJogador, 1});
      p.estado[bra].tropas = 99;
      p.estado[paisDa(p, 1)].tropas = 99;
      e.dinheiro[kJogador] = 1000;
      e.dinheiro[1] = 1000;
      return p;
    }

    test(
      'o índice: a venda desce e a compra sobe, na proporção do valor (no máximo 4%), dentro dos '
      'limites; a proposta vencida mexe metade; volta à base com meia-vida de 120 s',
      () {
        var p = viva();
        var e = p.eco!;
        expect(e.indice, [1, 0.85, 0.85]);
        // você vende 20 aviões por \$40: o avião desce 4% × 0,40
        p.publicarProposta(
          kJogador,
          const Oferta(avi, 20),
          const Oferta(din, 40),
        );
        expect(
          p.aceitarProposta(e.propostas.single.id, 1),
          RespostaMercado.trocou,
        );
        expect(p.indiceDe(avi), closeTo(1 - 0.016, 1e-9));
        expect(p.precoAviao, closeTo(2 * 0.984, 1e-9));
        // em 120 s, metade da distância até a base
        for (var k = 0; k < 1200; k++) {
          p.avancar(0.1);
        }
        expect(p.indiceDe(avi), closeTo(1 - 0.008, 1e-6));
        // você compra a Fábrica da IA por \$150 (mais de \$100): +4%
        p = viva();
        e = p.eco!;
        e.niveis[Evolucao.fabrica]![paisDa(p, 1)] = 1;
        p.publicarProposta(
          kJogador,
          const Oferta(din, 150),
          const Oferta(fab, 1),
        );
        p.aceitarProposta(e.propostas.single.id, 1);
        expect(p.indiceDe(fab), closeTo(0.85 * 1.04, 1e-9));
        // limites: a Fábrica não passa de 1,00 nem o avião de 0,60
        p = viva();
        e = p.eco!;
        e.niveis[Evolucao.fabrica]![paisDa(p, 1)] = 1;
        e.indice[1] = 0.99;
        e.indice[0] = 0.61;
        p.publicarProposta(
          kJogador,
          const Oferta(din, 150),
          const Oferta(fab, 1),
        );
        p.aceitarProposta(e.propostas.single.id, 1);
        e.mercadoAte.clear();
        p.publicarProposta(
          kJogador,
          const Oferta(avi, 20),
          const Oferta(din, 200),
        );
        p.aceitarProposta(e.propostas.single.id, 1);
        expect([p.indiceDe(fab), p.indiceDe(avi)], [1.0, 0.6]);
        // proposta vencida sem negócio: meio passo (procura sem vendedor sobe o preço)
        p = viva();
        e = p.eco!;
        e.p = const ParametrosEconomia(meiaVidaIndice: 1e12);
        p.publicarProposta(
          kJogador,
          const Oferta(din, 50),
          const Oferta(inf, 1),
        );
        while (e.propostas.isNotEmpty) {
          p.avancar(0.5);
        }
        expect(p.indiceDe(inf), closeTo(0.85 * (1 + 0.04 * 0.5 * 0.5), 1e-9));
      },
    );

    test(
      'manipular não paga: comprar e revender à mesma IA, de 1 a 10 vezes, com o preço andando, '
      'termina com menos dinheiro (passando por aceitarProposta)',
      () {
        for (final nivel in [false, true]) {
          for (var n = 1; n <= 10; n++) {
            final p = viva();
            final e = p.eco!;
            final ia = paisDa(p, 1);
            final quer = nivel ? const Oferta(fab, 1) : const Oferta(avi, 20);
            for (var k = 0; k < n; k++) {
              p.estado[ia].tropas = 99;
              p.estado[bra].tropas = 99;
              if (nivel) e.niveis[Evolucao.fabrica]![ia] = 1;
              e.nivelEm[Evolucao.fabrica]!
                  .clear(); // sem a espera de 60 s: o pior caso
              // compra pelo mínimo que a IA aceita
              final paga = p
                  .previaProposta(const Oferta(din, 1), quer)
                  .porIA
                  .single
                  .darPeloMenos!;
              p.publicarProposta(kJogador, Oferta(din, paga), quer);
              p.mercadoIAParaTeste(1);
              expect(e.propostas, isEmpty, reason: 'comprou ($n, $k)');
              e.mercadoAte.clear();
              // revende pelo máximo que ela paga (sem a espera de 60 s: o pior caso)
              e.nivelEm[Evolucao.fabrica]!.clear();
              final recebe = p
                  .previaProposta(quer, const Oferta(din, 1))
                  .porIA
                  .single
                  .receberAte!;
              p.publicarProposta(kJogador, quer, Oferta(din, recebe));
              p.mercadoIAParaTeste(1);
              expect(e.propostas, isEmpty, reason: 'vendeu ($n, $k)');
              e.mercadoAte.clear();
            }
            expect(
              e.dinheiro[kJogador],
              lessThan(1000),
              reason: '${nivel ? 'nível' : 'aviões'}, $n vezes',
            );
          }
        }
      },
    );

    test(
      'reserva (plano §15.5b): o dinheiro da proposta fica preso; se ele some (a dívida), a '
      'proposta sai com aviso; aviões prometidos nunca passam do que você pode dar',
      () {
        final p = nova();
        final e = p.eco!;
        e.dinheiro[kJogador] = 200;
        expect(
          p.publicarProposta(
            kJogador,
            const Oferta(din, 150),
            const Oferta(fab, 1),
          ),
          RespostaMercado.publicada,
        );
        expect(p.reservadoDinheiro(kJogador), 150);
        expect(p.dinheiroLivre(kJogador), 50);
        expect(
          p.publicarProposta(
            kJogador,
            const Oferta(din, 100),
            const Oferta(inf, 1),
          ),
          RespostaMercado.semRecurso,
        );
        // a Infraestrutura no Brasil custa \$96: com \$50 livres, não sai
        expect(p.evoluir(bra, Evolucao.infra, kJogador), isFalse);
        expect(e.dinheiro[kJogador], 200);
        // a dívida levou o dinheiro: a proposta descoberta sai, com aviso
        e.dinheiro[kJogador] = 100;
        p.avancar(1.01);
        expect(e.propostas, isEmpty);
        expect(e.eventosMercado.last.tipo, TipoEventoMercado.semDinheiro);
        // aviões: com 60 no Brasil você pode dar 30; prometidos, no máximo 30
        p.estado[bra].tropas = 60;
        expect(p.avioesParaTroca(kJogador), 30);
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
            const Oferta(avi, 20),
            const Oferta(din, 40),
          ),
          RespostaMercado.semRecurso,
        );
        expect(
          p.publicarProposta(
            kJogador,
            const Oferta(avi, 10),
            const Oferta(din, 20),
          ),
          RespostaMercado.publicada,
        );
        expect(p.avioesPrometidos(kJogador), 30);
      },
    );

    test(
      'o mercado andou 30% ou mais contra a sua proposta: ela sai, com aviso; menos que isso, '
      'fica e o selo avisa',
      () {
        final p = nova();
        final e = p.eco!;
        p.estado[bra].tropas = 99;
        p.publicarProposta(
          kJogador,
          const Oferta(avi, 20),
          const Oferta(din, 40),
        );
        final id = e.propostas.single.id;
        expect(e.propostas.single.ganho0, 0);
        // 20 aviões passam a valer \$50: você perde \$10 (25% de \$40): fica
        e.indice[0] = 1.25;
        p.avancar(1.01);
        expect(e.propostas, hasLength(1));
        expect(p.ganhoMercadoDa(e.propostas.single), lessThan(-9));
        // \$56: perde \$16 (40%): sai
        e.indice[0] = 1.4;
        p.avancar(1.01);
        expect(e.propostas, isEmpty);
        expect(e.eventosMercado.last.tipo, TipoEventoMercado.mercadoContra);
        expect(e.eventosMercado.last.proposta.id, id);
      },
    );

    test(
      '"ajustar ao mercado" (decisão 5 do dono): o preço vai ao de mercado e o prazo continua',
      () {
        final p = nova();
        final e = p.eco!;
        p.estado[bra].tropas = 99;
        p.publicarProposta(
          kJogador,
          const Oferta(avi, 20),
          const Oferta(din, 30),
        );
        final x = e.propostas.single;
        p.avancar(10);
        expect(p.ajustarProposta(x.id), isTrue);
        final y = e.propostas.single;
        expect(
          [y.id, y.da.qtd, y.quer.qtd, y.expira],
          [x.id, 20, 40, x.expira],
        );
        expect(y.ganho0, 0);
        expect(p.ajustarProposta(x.id), isFalse, reason: 'já está no mercado');
        // comprando: o dinheiro muda, e precisa estar livre
        e.dinheiro[kJogador] = 130;
        p.publicarProposta(
          kJogador,
          const Oferta(din, 100),
          const Oferta(fab, 1),
        );
        final z = e.propostas.last;
        expect(p.ajustarProposta(z.id), isTrue);
        expect(
          e.propostas.last.da.qtd,
          123,
          reason: 'o seu 1º nível: 144 × 0,85',
        );
        expect(p.reservadoDinheiro(kJogador), 123);
      },
    );

    test(
      'a IA apertada pela dívida vende um nível "a preço de mercado": cada um paga o do seu destino',
      () {
        final p = nova();
        final e = p.eco!;
        e.p = const ParametrosEconomia(chanceProporIA: 1, inicioPropostasIA: 0);
        final ia = paisDa(p, 1);
        e.niveis[Evolucao.fabrica]![ia] = 1;
        e.divida[1] = Divida(500, p.tempo + 100);
        e.dinheiro[1] = 0;
        e.dinheiro[kJogador] = 1000;
        p.mercadoIAParaTeste(1);
        final x = e.propostas.single;
        expect([x.da.item, x.aMercado], [fab, true]);
        // o mínimo dela: o 1º nível que perde, 144 × 1,15 = 166
        expect(x.quer.qtd, 166);
        expect(
          p.querPara(x, kJogador).qtd,
          166,
          reason: 'para você é o 1º: 122',
        );
        e.niveis[Evolucao.fabrica]![bra] = 1;
        // v0.35.0: com pressa, ela vende até 20% abaixo do mercado
        expect(
          p.querPara(x, kJogador).qtd,
          196,
          reason: 'o seu 2º: 288 × 0,85 × 0,8',
        );
        expect(p.aceitarProposta(x.id, kJogador), RespostaMercado.trocou);
        expect(e.dinheiro[kJogador], 1000 - 196);
        expect(e.nivel(Evolucao.fabrica, bra), 2);
      },
    );

    test(
      'IAs entre si (decisão 2 do dono): a aliada atacada compra aviões da outra, e o preço do '
      'avião sobe; em guerra, não',
      () {
        for (final guerra in [false, true]) {
          final p = nova();
          final e = p.eco!;
          e.p = const ParametrosEconomia(
            chanceProporIA: 1,
            inicioPropostasIA: 0,
          );
          final ia = paisDa(p, 1), ia2 = paisDa(p, 2);
          p.aliancas.add({1, 2});
          if (guerra) p.declararGuerra(1, 2);
          // você ataca a IA 1
          p.estado[bra].tropas = 60;
          p.estado[ia].tropas = 10;
          p.estado[ia2].tropas = 99;
          p.enviar([bra], ia, kJogador);
          expect(p.sobAtaque(1), isTrue);
          e.dinheiro[1] = 500;
          p.mercadoIAParaTeste(1);
          p.mercadoIAParaTeste(2);
          expect(e.trocas[2], guerra ? 0 : 1, reason: 'guerra: $guerra');
          if (guerra) {
            expect(p.indiceDe(avi), 1);
          } else {
            expect(p.indiceDe(avi), greaterThan(1));
            expect(p.esquadroes.where((s) => s.dono == 2), isNotEmpty);
          }
        }
      },
    );

    test(
      'jogo salvo: os índices e a venda "a preço de mercado" voltam; salvo antigo abre na base',
      () {
        final p = nova();
        final e = p.eco!;
        e.indice[0] = 1.3;
        e.indice[2] = 0.8;
        e.niveis[Evolucao.fabrica]![paisDa(p, 1)] = 1;
        p.publicarProposta(
          1,
          const Oferta(fab, 1),
          const Oferta(din, 166),
          aMercado: true,
        );
        e.dinheiro[kJogador] = 100;
        p.publicarProposta(
          kJogador,
          const Oferta(din, 100),
          const Oferta(inf, 1),
        );
        final j = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
        var q = Partida.deJson(mundo, j)!;
        expect(q.eco!.indice, [1.3, 0.85, 0.8]);
        final x = q.eco!.propostas;
        expect([x[0].aMercado, x[1].aMercado], [true, false]);
        expect(x[1].ganho0, closeTo(e.propostas[1].ganho0, 1e-9));
        expect(x[1].ganho0, closeTo(96 * 0.8 - 100, 1e-9));
        (j['eco'] as Map).remove('idx');
        q = Partida.deJson(mundo, j)!;
        expect(q.eco!.indice, [1, 0.85, 0.85]);
      },
    );
    test(
      'nível construído ou comprado há menos de 60 s não se vende (simulação M-c, plano §15.2 '
      'item 2); o jogo salvo guarda',
      () {
        final p = nova();
        final e = p.eco!;
        e.dinheiro[kJogador] = 1000;
        expect(p.evoluir(bra, Evolucao.fabrica, kJogador), isTrue);
        expect(
          p.publicarProposta(
            kJogador,
            const Oferta(fab, 1),
            const Oferta(din, 100),
          ),
          RespostaMercado.semRecurso,
        );
        expect(
          p.esperaParaVender(kJogador, Evolucao.fabrica),
          closeTo(60, 1e-9),
        );
        p.avancar(30);
        expect(
          p.esperaParaVender(kJogador, Evolucao.fabrica),
          closeTo(30, 1e-6),
        );
        final j = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
        final q = Partida.deJson(mundo, j)!;
        expect(
          q.esperaParaVender(kJogador, Evolucao.fabrica),
          closeTo(30, 1e-6),
        );
        p.avancar(30.1);
        expect(p.esperaParaVender(kJogador, Evolucao.fabrica), 0);
        expect(
          p.publicarProposta(
            kJogador,
            const Oferta(fab, 1),
            const Oferta(din, 100),
          ),
          RespostaMercado.publicada,
        );
        // o comprado também espera: a IA que compra a sua não revende logo
        final ia = paisDa(p, 1);
        e.dinheiro[1] = 1000;
        expect(
          p.aceitarProposta(e.propostas.single.id, 1),
          RespostaMercado.trocou,
        );
        expect(e.nivel(Evolucao.fabrica, ia), 1);
        expect(p.temParaTrocar(1, const Oferta(fab, 1)), isFalse);
        expect(p.esperaParaVender(1, Evolucao.fabrica), closeTo(60, 1e-9));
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
