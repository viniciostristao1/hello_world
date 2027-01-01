import 'dart:convert';
import 'dart:math' as math;

import 'package:conquista_mundo/game/partida.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ajuda.dart';

/// Bolsa de recursos, notícias, descobertas, encomendas, ações e acordos do modo Economia (v0.34.0;
/// revista na v0.35.0, na v0.37.0 e na v0.38.0; plano §16 a §19).
void main() {
  final mundo = carregarMundoEconomiaDeTeste();
  final bra = idx(mundo, 'BRA'), sau = idx(mundo, 'SAU');
  const pet = Recurso.petroleo,
      ali = Recurso.alimentos,
      mine = Recurso.minerios;
  const ok = RespostaBolsa.feito;

  Partida nova() {
    final p = Partida.nova(
      mundo,
      const Config(adversarios: 2, semente: 7, modo: Modo.economia),
    );
    p.iaAtiva = false;
    p.diplomaciaAtiva = false;
    p.producaoVivo = 0;
    p.iniciar(bra);
    return p;
  }

  int paisDa(Partida p, int f) =>
      p.mundo.jogaveis.firstWhere((i) => p.estado[i].dono == f);

  void passar(Partida p, double s) {
    for (var t = 0.0; t < s; t += 0.1) {
      p.avancar(0.1);
    }
  }

  /// O jogador toma [i] com aviões de sobra.
  void tomar(Partida p, int i) {
    p.estado[bra].tropas = 90;
    p.estado[i].tropas = 5;
    p.enviar([bra], i, kJogador);
    passar(p, p.esquadroes.first.fim + 0.2);
    expect(p.estado[i].dono, kJogador);
  }

  test('todo recurso tem vários produtores e os países existem no mapa', () {
    final p = nova();
    final ids = {for (final i in mundo.jogaveis) mundo.territorios[i].id};
    expect(ids.containsAll(kProduzPetroleo), isTrue);
    expect(ids.containsAll(kProduzMinerios), isTrue);
    for (final r in Recurso.values) {
      expect(
        mundo.jogaveis.where((i) => p.recursoDe(i) == r).length,
        greaterThanOrEqualTo(8),
        reason: r.nome,
      );
    }
    expect(p.recursoDe(sau), pet);
    expect(p.recursoDe(bra), ali);
  });

  test('os nove grandes produtores existem, três de cada recurso, e mexem mais '
      'no preço', () {
    final p = nova();
    final grandes = mundo.jogaveis.where(p.grandeProdutor).toList();
    expect(grandes, hasLength(9));
    for (final r in Recurso.values) {
      expect(grandes.where((i) => p.recursoDe(i) == r), hasLength(3));
    }
    double alta(int i) {
      final q = nova();
      tomar(q, i);
      return q.bolsa.indice(pet);
    }

    // os dois são do mesmo tipo e produzem petróleo; só a Arábia é grande
    final iran = idx(mundo, 'IRN');
    expect(p.tipo(sau), p.tipo(iran));
    expect(p.grandeProdutor(iran), isFalse);
    expect(alta(sau) - 1, greaterThan(2 * (alta(iran) - 1)));
  });

  test('começa no preço normal; sem fato nenhum, o preço e as notícias não '
      'mudam', () {
    final p = nova();
    passar(p, 30);
    for (final r in Recurso.values) {
      expect(p.bolsa.indice(r), closeTo(1, 0.001));
    }
    expect(p.bolsa.noticias, isEmpty);
    expect(p.bolsa.historico[pet.index], isNotEmpty);
  });

  test('tomar um produtor de petróleo sobe o petróleo, sai a notícia e o preço '
      'volta com o povo', () {
    final p = nova();
    tomar(p, sau);
    final alta = p.bolsa.indice(pet);
    expect(alta, greaterThan(1.05));
    expect(p.bolsa.indice(ali), lessThan(0.99), reason: 'os outros caem');
    expect(p.bolsa.indice(mine), lessThan(0.99));
    final n = p.bolsa.noticias.single;
    expect(n.tipo, TipoNoticia.conquista);
    expect(n.recurso, pet);
    expect(n.territorio, sau);
    expect(n.valor, greaterThan(NumerosBolsa.minNoticia));
    passar(p, 70);
    expect(p.porQueDoPreco(pet).producao, closeTo(0, 0.02));
  });

  // v0.39.0: a procura também vem do que se usa, e o preço anda antes da notícia
  group('o mercado vivo (v0.39.0)', () {
    /// Uma batalha grande e longa: 90 aviões no ar por uns 30 s.
    void voar(Partida p) {
      p.estado[bra].tropas = 90;
      p.enviar([bra], sau, kJogador);
    }

    test('o preço sobe com o ataque ainda no ar, salta quando o país cai e volta se o ataque não '
        'chega', () {
      final p = nova();
      p.estado[sau].tropas = 5;
      voar(p);
      passar(p, 8);
      expect(p.bolsa.ameaca[sau], 1);
      final boato = p.bolsa.indice(pet);
      expect(boato, greaterThan(1.05));
      expect(p.bolsa.noticias, isEmpty, reason: 'ainda é só o boato');
      while (p.estado[sau].dono != kJogador) {
        p.avancar(0.1);
      }
      expect(p.bolsa.indice(pet), greaterThan(boato * 1.05));
      // a notícia conta a alta inteira, desde antes do ataque
      expect(p.bolsa.noticias.single.valor, greaterThan(boato - 1));

      final q = nova();
      voar(q);
      passar(q, 8);
      expect(q.bolsa.indice(pet), greaterThan(1.01));
      q.esquadroes.clear();
      passar(q, 20);
      expect(q.bolsa.ameaca[sau], 0);
      expect(q.porQueDoPreco(pet).producao, closeTo(0, 0.005));
    });

    test('reforço de aliado não é ameaça', () {
      final p = nova();
      p.estado[sau].dono = kJogador;
      p.recontarParaTeste();
      voar(p);
      passar(p, 5);
      expect(p.bolsa.ameaca[sau], 0);
      expect(p.porQueDoPreco(pet).producao, closeTo(0, 0.005));
    });

    test('mais aviões no ar que o de sempre encarecem o petróleo; com o céu vazio, ele barateia', () {
      final p = nova();
      passar(p, 120);
      expect(p.usoDe(pet), closeTo(1, 1e-9));
      // entre países seus: não há ameaça, só consumo
      p.estado[sau].dono = kJogador;
      p.recontarParaTeste();
      voar(p);
      passar(p, 15);
      expect(p.usoDe(pet), greaterThan(1.02));
      expect(p.porQueDoPreco(pet).uso, greaterThan(0.02));
      expect(p.usoDe(ali), 1);
      passar(p, 120);
      expect(p.esquadroes, isEmpty);
      expect(p.usoDe(pet), lessThan(1));
    });

    test('mais evoluções que o de sempre encarecem os minérios', () {
      final p = nova();
      passar(p, 120);
      p.eco!.dinheiro[kJogador] = 5000;
      for (final ev in [Evolucao.fabrica, Evolucao.infra]) {
        for (var k = 0; k < 2; k++) {
          expect(p.evoluir(bra, ev, kJogador), isTrue);
        }
      }
      expect(p.usoDe(mine), greaterThan(1.02));
      expect(p.usoDe(pet), closeTo(1, 1e-9));
    });

    test('o porquê do preço explica o preço inteiro', () {
      final p = nova();
      p.eco!.dinheiro[kJogador] = 1000;
      for (var k = 0; k < 4; k++) {
        expect(p.comprarRecurso(kJogador, pet), ok);
      }
      tomar(p, sau);
      final q = p.porQueDoPreco(pet);
      expect(q.producao, greaterThan(0.1));
      expect(q.negocios, greaterThan(0));
      expect(
        (1 + q.producao) * (1 + q.uso) * (1 + q.negocios),
        closeTo(p.bolsa.indice(pet), 1e-9),
      );
    });

    test('a variação é contra o preço de 1 minuto atrás', () {
      final p = nova(), b = p.bolsa;
      passar(p, 90);
      expect(b.variacaoDe(pet), closeTo(0, 1e-9));
      final antes = b.indice(pet);
      tomar(p, sau);
      expect(b.variacaoDe(pet), closeTo(b.indice(pet) / antes - 1, 0.02));
      expect(b.variacaoDe(ali), lessThan(0));
    });
  });

  test('comprar e vender em seguida perde as duas taxas, nem mais nem menos, uma vez ou enchendo o '
      'armazém', () {
    for (final lotes in [1, 5]) {
      final p = nova();
      final e = p.eco!;
      e.dinheiro[kJogador] = 1000;
      final c = p.contaDaCompra(kJogador, mine, lotes);
      expect(c.lotes, lotes);
      for (var k = 0; k < lotes; k++) {
        expect(p.comprarRecurso(kJogador, mine), ok);
      }
      for (var k = 0; k < lotes; k++) {
        expect(p.venderRecurso(kJogador, mine), ok);
      }
      final semTaxa = c.valor / (1 + NumerosBolsa.taxa);
      expect(p.bolsa.lucro, closeTo(-2 * NumerosBolsa.taxa * semTaxa, 1e-6));
      expect(p.bolsa.lucro, closeTo(e.dinheiro[kJogador] - 1000, 1e-6));
      expect(p.bolsa.indice(mine), closeTo(1, 1e-9), reason: 'tudo como antes');
    }
  });

  group('quantidade à venda no mundo (v0.38.0: mil de cada)', () {
    /// O jogador com dinheiro e armazém de sobra.
    Partida rico() {
      final p = nova();
      p.eco!.dinheiro[kJogador] = 1e5;
      final livres = mundo.jogaveis
          .where((i) => p.estado[i].dono == kNeutro)
          .take(12)
          .toList();
      for (final i in livres) {
        p.estado[i].dono = kJogador;
      }
      p.recontarParaTeste();
      return p;
    }

    test('um lote é 1% do mundo e sai mais caro que o anterior; ninguém junta '
        'muito, e o mundo repõe aos poucos', () {
      final p = rico(), b = p.bolsa;
      expect(b.aVenda(pet), closeTo(NumerosBolsa.aVenda, 0.5));
      expect(NumerosBolsa.lote / NumerosBolsa.aVenda, 0.01);
      var antes = 0.0, comprou = 0;
      while (p.podeComprar(kJogador, pet) == ok) {
        final custo = p.custoDoLote(pet);
        if (b.indice(pet) < NumerosBolsa.maximo) {
          expect(custo, greaterThan(antes * 1.05));
        }
        antes = custo;
        p.comprarRecurso(kJogador, pet);
        comprou += NumerosBolsa.lote;
      }
      // com 13 países, o armazém para antes de 1/5 do mundo, e o último lote custa o triplo
      expect(p.comprarRecurso(kJogador, pet), RespostaBolsa.armazemCheio);
      expect(comprou, greaterThan(150));
      final (dono, parte) = p.maiorDono(pet);
      expect(dono, kJogador);
      expect(parte, lessThan(0.2));
      expect(b.indice(pet), greaterThan(2.8), reason: 'quem insiste paga caro');
      final falta = 1 - b.folga[pet.index];
      passar(p, NumerosBolsa.meiaVidaAVenda);
      expect(1 - b.folga[pet.index], closeTo(falta / 2, 0.02));
    });

    test('é o mesmo monte para todos: a compra de um rival encarece para você, '
        'e a venda barateia', () {
      final p = nova(), b = p.bolsa;
      p.eco!.dinheiro[1] = 500;
      final antes = p.custoDoLote(pet);
      expect(p.comprarRecurso(1, pet), ok);
      expect(p.custoDoLote(pet), greaterThan(antes * 1.05));
      expect(p.comprarRecurso(1, pet), ok);
      final n = b.negocios.single;
      expect([n.de, n.recurso, n.qtd], [1, pet, 20], reason: 'juntas');
      expect(p.venderRecurso(1, pet), ok);
      expect(p.venderRecurso(1, pet), ok);
      expect(p.custoDoLote(pet), closeTo(antes, 1e-9));
      expect(b.negocios.last.qtd, -20);
    });

    test('na falta há menos à venda; na sobra, mais', () {
      final p = nova();
      tomar(p, sau);
      expect(p.bolsa.aVenda(pet), lessThan(NumerosBolsa.aVenda * 0.98));
      expect(p.bolsa.aVenda(mine), greaterThan(NumerosBolsa.aVenda));
      // uma conta só: o preço sai do que há à venda contra o de sempre, venha a falta de onde vier
      p.eco!.dinheiro[1] = 500;
      expect(p.comprarRecurso(1, pet), ok);
      final parte = p.bolsa.aVenda(pet) / p.bolsa.mundoNormal[pet.index];
      expect(
        p.bolsa.indice(pet),
        closeTo(math.pow(parte, -NumerosBolsa.elasticidade), 1e-9),
      );
    });

    test('a IA compra o que lhe falta se o preço está bom, e vende o que '
        'sobra', () {
      final p = nova(), b = p.bolsa;
      p.avancar(p.eco!.p.inicioPropostasIA);
      for (final i in mundo.jogaveis) {
        if (p.estado[i].dono == 1) p.eco!.povo[i] = 0.4;
      }
      b.estoque[1].setAll(0, [0, 0, 40]);
      p.eco!.dinheiro[1] = 400;
      p.bolsaIAParaTeste(1);
      expect(b.alimentoAte[1], greaterThan(p.tempo), reason: 'comprou e usou');
      expect(b.encomendas.where((x) => x.recurso == ali), isEmpty);
      expect(
        [
          for (final n in b.negocios)
            if (n.recurso != null) (n.de, n.recurso, n.qtd),
        ],
        [(1, ali, 20), (1, mine, -10)],
      );
    });
  });

  group('descobertas (v0.38.0)', () {
    void anos(Partida p, double s) {
      for (var t = 0.0; t < s; t++) {
        p.avancar(1);
      }
    }

    test('com o preço normal, o mundo acha uma jazida de cada recurso a cada 8 '
        'min: há mais para sempre, e o preço cai e volta', () {
      final p = nova(), b = p.bolsa;
      anos(p, NumerosBolsa.segundosDescoberta - 2);
      expect(b.jazidas, isEmpty);
      anos(p, 4);
      expect(b.jazidas, hasLength(3), reason: 'uma de cada');
      for (final r in Recurso.values) {
        final n = b.noticias.firstWhere((n) => n.recurso == r);
        expect(n.tipo, TipoNoticia.descoberta);
        expect(n.valor, closeTo(-0.21, 0.02));
        expect(p.recursoDe(n.territorio!), r);
        expect(kGrandesProdutores, isNot(contains(mundo.territorios[n.territorio!].id)));
        expect(p.grandeProdutor(n.territorio!), isTrue, reason: 'aro dourado');
        expect(b.mundoNormal[r.index], NumerosBolsa.aVenda * 1.04);
        expect(b.indice(r), lessThan(0.85));
      }
      anos(p, 420);
      expect(b.indice(pet), closeTo(1, 0.03), reason: 'o preço voltou');
      expect(b.aVenda(pet), closeTo(1040, 4), reason: 'com mais no mundo');
    });

    test('caro, o mundo procura mais: quem segura o recurso chama descobertas', () {
      final p = nova(), q = nova();
      q.eco!.dinheiro[1] = 9999;
      for (var k = 0; k < 4; k++) {
        expect(q.comprarRecurso(1, pet), ok);
      }
      anos(p, 60);
      anos(q, 60);
      expect(
        q.bolsa.busca[pet.index],
        greaterThan(p.bolsa.busca[pet.index] * 1.2),
      );
      expect(q.bolsa.busca[ali.index], p.bolsa.busca[ali.index]);
    });

    test('acha quem menos produz, para ninguém concentrar; neutro primeiro', () {
      final p = nova();
      final comuns = mundo.jogaveis
          .where((i) => p.recursoDe(i) == pet && !p.grandeProdutor(i))
          .toList();
      for (final i in comuns) {
        p.estado[i].dono = kJogador;
      }
      final dela = comuns[3];
      p.estado[dela].dono = 1;
      p.estado[sau].dono = 2;
      p.estado[comuns[5]].dono = 2;
      p.recontarParaTeste();
      p.descobrirParaTeste(pet);
      expect(p.bolsa.jazidas, {dela});
      p.estado[comuns[7]].dono = kNeutro;
      p.descobrirParaTeste(pet);
      expect(p.bolsa.jazidas, {dela, comuns[7]});
    });
  });

  test('comprar antes e vender na alta da guerra dá lucro', () {
    final p = nova();
    final e = p.eco!;
    e.dinheiro[kJogador] = 1000;
    for (var k = 0; k < 4; k++) {
      expect(p.comprarRecurso(kJogador, pet), ok);
    }
    p.estado[bra].tropas = 90;
    p.estado[sau].tropas = 5;
    p.enviar([bra], sau, kJogador);
    while (p.estado[sau].dono != kJogador) {
      p.avancar(0.1);
    }
    for (var k = 0; k < 4; k++) {
      expect(p.venderRecurso(kJogador, pet), ok);
    }
    expect(p.bolsa.lucro, greaterThan(0));
  });

  test(
    'risco: quem comprou alimentos e viu a guerra num país do petróleo vende com '
    'prejuízo',
    () {
      final p = nova();
      p.eco!.dinheiro[kJogador] = 1000;
      for (var k = 0; k < 4; k++) {
        expect(p.comprarRecurso(kJogador, ali), ok);
      }
      tomar(p, sau);
      expect(
        p.resultadoNoMercado(),
        lessThan(-8),
        reason: 'já aparece antes de vender',
      );
      for (var k = 0; k < 4; k++) {
        expect(p.venderRecurso(kJogador, ali), ok);
      }
      // mais do que só as duas taxas (6% de ~$160)
      expect(p.bolsa.lucro, lessThan(-10));
    },
  );

  test('o armazém tem limite, e sem dinheiro ou sem estoque nada acontece', () {
    final p = nova();
    final e = p.eco!;
    e.dinheiro[kJogador] = 0;
    expect(p.comprarRecurso(kJogador, pet), RespostaBolsa.semDinheiro);
    expect(p.venderRecurso(kJogador, pet), RespostaBolsa.semEstoque);
    e.dinheiro[kJogador] = 99999;
    while (p.comprarRecurso(kJogador, pet) == ok) {}
    expect(p.podeComprar(kJogador, pet), RespostaBolsa.armazemCheio);
    expect(p.estoqueDe(kJogador, pet), lessThanOrEqualTo(p.armazemDe(0)));
  });

  test('os países enchem o armazém; cheio, a sobra vira dinheiro', () {
    final p = nova()..producaoVivo = 1;
    passar(p, 60);
    expect(p.bolsa.estoque[kJogador][ali.index], greaterThan(1));
    p.bolsa.estoque[kJogador][ali.index] = p.armazemDe(kJogador).toDouble();
    final antes = p.eco!.dinheiro[kJogador];
    p.avancar(0.1);
    expect(
      p.eco!.dinheiro[kJogador] - antes,
      greaterThan(p.rendaDe(kJogador) * 0.1),
    );
  });

  test('comprar ou vender vários lotes de uma vez dá a mesma conta que um por '
      'um', () {
    final p = nova();
    final e = p.eco!;
    e.dinheiro[kJogador] = 1000;
    final c = p.contaDaCompra(kJogador, pet, 3);
    expect(c.lotes, 3);
    for (var k = 0; k < 3; k++) {
      expect(p.comprarRecurso(kJogador, pet), ok);
    }
    expect(e.dinheiro[kJogador], closeTo(1000 - c.valor, 1e-6));
    final v = p.contaDaVenda(kJogador, pet, 999);
    expect(v.lotes, 3, reason: 'só o que tem');
    for (var k = 0; k < 3; k++) {
      expect(p.venderRecurso(kJogador, pet), ok);
    }
    expect(e.dinheiro[kJogador], closeTo(1000 - c.valor + v.valor, 1e-6));
    // o que cabe no armazém e o que o dinheiro paga
    e.dinheiro[kJogador] = 1e6;
    expect(
      p.contaDaCompra(kJogador, pet, 999).lotes,
      p.armazemDe(kJogador) ~/ NumerosBolsa.lote,
    );
    e.dinheiro[kJogador] = 130;
    expect(p.contaDaCompra(kJogador, pet, 999).lotes, 2);
  });

  test('usar: petróleo acelera os aviões que saem, alimentos trazem o povo e '
      'aumentam a renda, minérios barateiam uma evolução', () {
    final p = nova();
    final e = p.eco!;
    p.bolsa.estoque[kJogador].fillRange(0, 3, 40);
    p.estado[bra].tropas = 90;
    final alvo = paisDa(p, 1);
    p.enviar([bra], alvo, kJogador, fracao: 0.2);
    expect(p.usarRecurso(kJogador, pet), ok);
    expect(p.usarRecurso(kJogador, pet), RespostaBolsa.jaAtivo);
    p.enviar([bra], alvo, kJogador, fracao: 0.2);
    expect(
      p.esquadroes.last.velocidade / p.esquadroes.first.velocidade,
      closeTo(NumerosBolsa.fatorCombustivel, 1e-9),
    );

    p.producaoVivo = 1;
    e.povo[bra] = 1;
    final renda = p.rendaDe(kJogador);
    expect(p.usarRecurso(kJogador, ali), ok);
    expect(
      p.rendaDe(kJogador) / renda,
      closeTo(1 + NumerosBolsa.rendaAlimento, 1e-9),
    );
    expect(p.estoqueDe(kJogador, ali), 40 - NumerosBolsa.gastoAlimentos);
    final q = nova();
    q.bolsa.estoque[kJogador][ali.index] = 40;
    q.eco!.povo[bra] = 0.4;
    expect(q.usarRecurso(kJogador, ali), ok);
    expect(q.eco!.povo[bra], closeTo(0.4 + NumerosBolsa.povoPorUso, 1e-9));

    final cheio = e.custo(Evolucao.fabrica, bra)!;
    expect(p.usarRecurso(kJogador, mine), ok);
    expect(p.estoqueDe(kJogador, mine), 40 - NumerosBolsa.gastoMinerios);
    expect(p.usarRecurso(kJogador, mine), RespostaBolsa.jaAtivo);
    final menor = p.custoPara(kJogador, Evolucao.fabrica, bra)!;
    expect(menor, (cheio * (1 - NumerosBolsa.descontoMinerios)).round());
    e.dinheiro[kJogador] = menor.toDouble();
    expect(p.evoluir(bra, Evolucao.fabrica, kJogador), isTrue);
    expect(e.dinheiro[kJogador], closeTo(0, 1e-9));
    expect(p.bolsa.desconto[kJogador], isFalse, reason: 'vale uma vez');
  });

  test('minérios: no preço normal, custam menos do que poupam até na evolução '
      'mais barata', () {
    const p = ParametrosEconomia();
    final custo =
        NumerosBolsa.gastoMinerios * mine.base * (1 + NumerosBolsa.taxa);
    for (final e in Evolucao.values) {
      expect(
        p.custos(e).first * NumerosBolsa.descontoMinerios,
        greaterThan(custo),
        reason: e.nome,
      );
    }
  });

  test('o armazém vale o que renderia vendido agora', () {
    final p = nova();
    p.bolsa.estoque[kJogador].setAll(0, [10, 20, 0]);
    final antes = p.eco!.dinheiro[kJogador], vale = p.valorDoArmazem(kJogador);
    expect(p.venderRecurso(kJogador, pet), ok);
    expect(p.venderRecurso(kJogador, ali), ok);
    expect(p.venderRecurso(kJogador, ali), ok);
    expect(p.eco!.dinheiro[kJogador] - antes, closeTo(vale, 1e-9));
    // menos de um lote também conta
    p.bolsa.estoque[kJogador].setAll(0, [0, 0, 5.9]);
    expect(p.valorDoArmazem(kJogador), greaterThan(5 * mine.base * 0.9));
  });

  test('petróleo e alimentos esperam um pouco antes de valer de novo', () {
    final p = nova();
    p.bolsa.estoque[kJogador].fillRange(0, 3, 40);
    expect(p.podeUsar(kJogador, pet), ok, reason: 'a 1ª vez não espera');
    expect(p.usarRecurso(kJogador, pet), ok);
    expect(
      p.restaDoUso(kJogador, pet),
      closeTo(NumerosBolsa.segundosCombustivel, 1e-9),
    );
    passar(p, NumerosBolsa.segundosCombustivel + 0.2);
    expect(p.podeUsar(kJogador, pet), RespostaBolsa.aguarde);
    expect(p.podeUsar(kJogador, ali), ok, reason: 'cada um tem a sua espera');
    passar(p, NumerosBolsa.esperaUso);
    expect(p.podeUsar(kJogador, pet), ok);
  });

  test('petróleo e alimentos gastam mais quando você tem mais países', () {
    final p = nova();
    expect(p.contagem[kJogador], 1);
    expect(p.gastoDe(kJogador, pet), NumerosBolsa.gastoPetroleo);
    expect(p.gastoDe(kJogador, ali), NumerosBolsa.gastoAlimentos);
    var faltam = NumerosBolsa.paisesPorUso;
    for (final i in mundo.jogaveis.where((i) => p.estado[i].dono == kNeutro)) {
      if (faltam-- == 0) break;
      p.estado[i].dono = kJogador;
    }
    p.recontarParaTeste();
    expect(p.contagem[kJogador], NumerosBolsa.paisesPorUso + 1);
    expect(p.gastoDe(kJogador, pet), 2 * NumerosBolsa.gastoPetroleo);
    expect(p.gastoDe(kJogador, ali), 2 * NumerosBolsa.gastoAlimentos);
    expect(
      p.gastoDe(kJogador, mine),
      NumerosBolsa.gastoMinerios,
      reason: 'minérios valem para uma evolução só',
    );
  });

  group('encomendas', () {
    /// A IA 1 com o povo baixo, dinheiro e nada no armazém.
    Partida comPressa() {
      final p = nova();
      final e = p.eco!;
      p.avancar(e.p.inicioPropostasIA);
      for (final i in mundo.jogaveis) {
        if (p.estado[i].dono == 1) e.povo[i] = 0.4;
      }
      e.dinheiro[1] = 150;
      p.bolsa.estoque[1].fillRange(0, 3, 0);
      p.bolsaIAParaTeste(1);
      return p;
    }

    test('a IA com o povo baixo encomenda alimentos, paga acima da Bolsa e '
        'separa o dinheiro', () {
      final p = comPressa();
      final x = p.bolsa.encomendas.single;
      expect([x.de, x.recurso, x.qtd], [1, ali, NumerosBolsa.gastoAlimentos]);
      expect(
        x.paga,
        (p.bolsa.preco(ali) * x.qtd * (1 + NumerosBolsa.premioEncomenda))
            .ceil(),
      );
      expect(p.eco!.dinheiro[1], closeTo(150 - x.paga, 1e-9));
      expect(p.ganhoDaEncomenda(x), greaterThan(0));
      p.bolsaIAParaTeste(1);
      expect(p.bolsa.encomendas, hasLength(1), reason: 'uma por IA');
    });

    test('minérios: encomenda um lote, para mais de uma evolução', () {
      final p = nova();
      p.avancar(p.eco!.p.inicioPropostasIA);
      p.eco!.dinheiro[1] = NumerosBolsa.caixaParaMinerios + 200;
      p.bolsa.estoque[1].fillRange(0, 3, 0);
      p.bolsa.folga[mine.index] = 0.6; // caro na Bolsa: ela encomenda
      p.bolsaIAParaTeste(1);
      final x = p.bolsa.encomendas.single;
      expect([x.recurso, x.qtd], [mine, NumerosBolsa.lote]);
      p.bolsa.estoque[kJogador][mine.index] = 10;
      expect(p.entregar(x), ok);
      expect(p.bolsa.desconto[1], isTrue);
      expect(
        p.estoqueDe(1, mine),
        NumerosBolsa.lote - NumerosBolsa.gastoMinerios,
      );
    });

    test('entregar: precisa ter, recebe o dinheiro, e a IA usa o recurso', () {
      final p = comPressa();
      final e = p.eco!, x = p.bolsa.encomendas.single;
      expect(p.entregar(x), RespostaBolsa.semEstoque);
      e.dinheiro[kJogador] = 500;
      expect(p.comprarRecurso(kJogador, ali), ok);
      expect(p.comprarRecurso(kJogador, ali), ok);
      final antes = e.dinheiro[kJogador];
      final ia = paisDa(p, 1), povo = e.povo[ia];
      expect(p.entregar(x), ok);
      expect(e.dinheiro[kJogador], closeTo(antes + x.paga, 1e-9));
      expect(p.estoqueDe(kJogador, ali), 0);
      expect(e.povo[ia], greaterThan(povo));
      expect(p.bolsa.encomendas, isEmpty);
      // comprou na Bolsa e entregou: o lucro é o que sobrou no bolso
      expect(p.bolsa.lucro, closeTo(e.dinheiro[kJogador] - 500, 1e-6));
      expect(p.bolsa.lucro, greaterThan(0));
      expect(p.entregar(x), isNot(ok), reason: 'uma vez só');
    });

    test('sem entrega no prazo, ou com guerra, sai da mesa e o dinheiro '
        'volta', () {
      for (final guerra in [false, true]) {
        final p = comPressa();
        if (guerra) {
          p.declararGuerra(kJogador, 1);
          p.avancar(0.1);
        } else {
          p.avancar(NumerosBolsa.prazoEncomenda - 1);
          expect(p.bolsa.encomendas, hasLength(1));
          p.avancar(1.1);
        }
        expect(p.bolsa.encomendas, isEmpty);
        expect(p.eco!.dinheiro[1], closeTo(150, 1e-6));
      }
    });
  });

  group('ações de empresas (v0.37.0)', () {
    const petroleira = Empresa.petroleira;

    test('o lucro e o preço seguem os fatos da partida', () {
      final p = nova();
      p.avancar(0.1);
      for (final e in Empresa.values) {
        expect(p.lucroDa(e), closeTo(1, 0.01), reason: e.nome);
        expect(p.precoDaAcao(e), closeTo(NumerosBolsa.precoAcao, 0.1));
      }
      tomar(p, sau);
      expect(p.indiceDaAcao(petroleira), greaterThan(1.05));
      expect(p.indiceDaAcao(Empresa.agricola), lessThan(1));
      expect(p.lucroDa(Empresa.construtora), closeTo(1, 0.01));
      // uma batalha grande: alguém vai ter de repor os aviões
      final alvo = paisDa(p, 1);
      p.estado[bra].tropas = 90;
      p.estado[alvo].tropas = 60;
      p.enviar([bra], alvo, kJogador);
      passar(p, p.esquadroes.first.fim + 0.2);
      expect(p.lucroDa(Empresa.aviacao), greaterThan(1.1));
      p.eco!.dinheiro[kJogador] = 1000;
      p.producaoVivo = 1;
      expect(p.evoluir(bra, Evolucao.fabrica, kJogador), isTrue);
      expect(p.lucroDa(Empresa.construtora), greaterThan(1.05));
    });

    test('compram-se de 5 em 5%, cada vez mais caras, até 25% por país (lei '
        'antimonopólio); vender de volta perde só as taxas', () {
      final p = nova();
      final e = p.eco!, b = p.bolsa;
      e.dinheiro[kJogador] = 50;
      expect(p.comprarAcoes(kJogador, petroleira), RespostaBolsa.semDinheiro);
      expect(p.venderAcoes(kJogador, petroleira), RespostaBolsa.semEstoque);
      e.dinheiro[kJogador] = 5000;
      final c = p.contaDasAcoes(kJogador, petroleira, 999);
      expect(c.lotes, NumerosBolsa.maximoPorPais ~/ NumerosBolsa.loteAcoes);
      final primeiro = p.contaDasAcoes(kJogador, petroleira, 1).valor;
      for (var k = 0; k < c.lotes; k++) {
        expect(p.comprarAcoes(kJogador, petroleira), ok);
      }
      expect(b.acoes[petroleira.index][kJogador], NumerosBolsa.maximoPorPais);
      expect(e.dinheiro[kJogador], closeTo(5000 - c.valor, 1e-6));
      expect(c.valor, greaterThan(primeiro * c.lotes * 1.05));
      expect(p.comprarAcoes(kJogador, petroleira), RespostaBolsa.antimonopolio);
      expect(p.contaDasAcoes(kJogador, petroleira, 999).lotes, 0);
      e.dinheiro[1] = 5000;
      expect(p.podeComprarAcoes(1, petroleira), ok, reason: 'há para os outros');
      final v = p.contaVendendoAcoes(kJogador, petroleira, 999);
      for (var k = 0; k < v.lotes; k++) {
        expect(p.venderAcoes(kJogador, petroleira), ok);
      }
      expect(b.acoes[petroleira.index][kJogador], 0);
      expect(b.custoAcoes[petroleira.index], closeTo(0, 1e-6));
      expect(
        b.lucro,
        closeTo(-2 * NumerosBolsa.taxa * c.valor / (1 + NumerosBolsa.taxa), 1e-6),
      );
      expect(b.lucro, closeTo(e.dinheiro[kJogador] - 5000, 1e-6));
    });

    test('os dividendos juntam por segundo e caem na conta de cada dono a cada minuto, com aviso; quem '
        'sai do jogo larga as ações', () {
      final p = nova();
      final e = p.eco!, b = p.bolsa;
      e.dinheiro[kJogador] = 1000;
      e.dinheiro[1] = 1000;
      expect(p.comprarAcoes(kJogador, petroleira), ok);
      expect(p.comprarAcoes(kJogador, petroleira), ok);
      expect(p.comprarAcoes(1, petroleira), ok);
      expect([b.comDono(petroleira), b.acoesAVenda(petroleira)], [15, 85]);
      expect(p.rendaDoMercado(), closeTo(10 * p.dividendoDa(petroleira), 1e-9));
      // as compras de ações também aparecem no movimento do dia
      expect(
        [for (final n in b.negocios) (n.de, n.empresa, n.qtd)],
        [(kJogador, petroleira, 10), (1, petroleira, 5)],
      );
      final j = e.dinheiro[kJogador], d = e.dinheiro[1], lucro = b.lucro;
      final ganho = p.resultadoNoMercado();
      p.avancar(0.1);
      expect(b.proximoDividendo, closeTo(p.tempo + 60, 1e-6));
      passar(p, 30);
      final meio = b.aPagar[kJogador];
      expect(meio, greaterThan(0));
      expect(b.aPagar[1], closeTo(meio / 2, 1e-9));
      expect(e.dinheiro[kJogador], j, reason: 'só junta');
      expect(p.resultadoNoMercado(), closeTo(ganho + meio, 0.5));
      passar(p, 30.2);
      final pago =
          10 * NumerosBolsa.precoAcao * NumerosBolsa.dividendo * 60;
      expect(e.dinheiro[kJogador] - j, closeTo(pago, pago * 0.05));
      expect(e.dinheiro[1] - d, closeTo(pago / 2, pago * 0.05));
      expect(b.lucro - lucro, closeTo(pago, pago * 0.05));
      expect(b.aPagar[kJogador], lessThan(meio / 10));
      final n = b.noticias.single;
      expect(n.tipo, TipoNoticia.dividendos);
      expect(n.valor, closeTo(pago, pago * 0.05));
      for (final i in mundo.jogaveis) {
        if (p.estado[i].dono == 1) p.estado[i].dono = kNeutro;
      }
      p.recontarParaTeste();
      p.avancar(0.1);
      expect(b.acoes[petroleira.index][1], 0);
      expect(b.acoes[petroleira.index][kJogador], 10);
    });

    test('risco: quem comprou a petroleira na alta perde quando o petróleo '
        'volta ao normal', () {
      final p = nova();
      p.eco!.dinheiro[kJogador] = 1000;
      tomar(p, sau);
      expect(p.comprarAcoes(kJogador, petroleira), ok);
      final pago = p.bolsa.custoAcoes[petroleira.index];
      passar(p, 60);
      expect(p.ganhoNasAcoes(petroleira), lessThan(-pago * 0.1));
    });

    test('as IAs também investem: compram com dinheiro sobrando e vendem no '
        'aperto', () {
      final p = nova(), b = p.bolsa;
      p.eco!.dinheiro[1] = 230;
      p.bolsaIAParaTeste(1);
      int dela() => Empresa.values.fold(0, (s, e) => s + b.acoes[e.index][1]);
      expect(dela(), NumerosBolsa.loteAcoes);
      p.eco!.divida[1] = Divida(900, p.tempo + 5);
      p.eco!.dinheiro[1] = 0;
      p.bolsaIAParaTeste(1);
      expect(dela(), 0);
      expect(p.eco!.dinheiro[1], greaterThan(50));
    });
  });

  test('acordo: só em paz e com recursos diferentes; rende aos dois e a guerra '
      'rompe, com notícia', () {
    final p = nova();
    final outro = paisDa(p, 1);
    p.estado[outro].dono = kNeutro;
    p.estado[sau].dono = 1;
    p.recontarParaTeste();
    expect(p.recursoPrincipal(1), pet);
    p.eco!.dinheiro[kJogador] = 0;
    expect(p.fecharAcordo(1), RespostaBolsa.semDinheiro);
    p.eco!.dinheiro[kJogador] = 100;
    final custo = p.custoDoAcordo(1);
    expect(p.fecharAcordo(1), ok);
    expect(p.eco!.dinheiro[kJogador], closeTo(100 - custo, 1e-9));
    expect(p.bolsa.lucro, closeTo(-custo, 1e-9), reason: 'rende depois');
    expect(p.temAcordo(1, kJogador), isTrue);
    final j = p.eco!.dinheiro[kJogador], d = p.eco!.dinheiro[1];
    passar(p, 1);
    expect(p.eco!.dinheiro[kJogador], greaterThan(j + 0.1));
    expect(p.eco!.dinheiro[1], greaterThan(d));
    p.declararGuerra(kJogador, 1);
    passar(p, 0.2);
    expect(p.bolsa.acordos, isEmpty);
    expect(p.bolsa.noticias.last.tipo, TipoNoticia.acordoRompido);
    expect(p.fecharAcordo(1), isNot(ok));
  });

  test('acordo: só acaba com ataque lançado contra o parceiro, não com aviões '
      'cujo alvo mudou de dono no caminho', () {
    Partida comAcordo() {
      final p = nova();
      p.estado[paisDa(p, 1)].dono = kNeutro;
      p.estado[sau].dono = 1;
      p.recontarParaTeste();
      p.eco!.dinheiro[kJogador] = 100;
      expect(p.fecharAcordo(1), ok);
      return p;
    }

    final p = comAcordo();
    final livre = mundo.jogaveis.firstWhere((i) => p.estado[i].dono == kNeutro);
    p.estado[sau].tropas = 40;
    p.enviar([sau], livre, 1);
    p.estado[livre].dono = kJogador; // você chegou antes
    p.recontarParaTeste();
    passar(p, 1);
    expect(p.temAcordo(kJogador, 1), isTrue);
    p.estado[sau].tropas = 40;
    p.enviar([sau], bra, 1);
    expect(p.temAcordo(kJogador, 1), isFalse, reason: 'ela atacou você');
    expect(p.bolsa.noticias.last.tipo, TipoNoticia.acordoRompido);
    expect(p.bolsa.noticias.last.valor, 2);

    final q = comAcordo();
    q.estado[bra].tropas = 40;
    q.enviar([bra], sau, kJogador);
    expect(q.temAcordo(kJogador, 1), isFalse);
    expect(q.bolsa.noticias.last.valor, 1, reason: 'você atacou');

    // o parceiro saiu do jogo: a notícia não pode dizer que houve guerra
    final r = comAcordo();
    r.estado[sau].dono = 2;
    r.recontarParaTeste();
    passar(r, 0.2);
    expect(r.temAcordo(kJogador, 1), isFalse);
    expect(r.bolsa.noticias.last.valor, 3);
  });

  test('acordo com quem produz o mesmo que você não sai', () {
    final p = nova();
    for (final i in mundo.jogaveis) {
      if (p.estado[i].dono == 1) p.estado[i].dono = kNeutro;
    }
    p.estado[idx(mundo, 'ARG')].dono = 1;
    p.recontarParaTeste();
    expect(p.podeAcordo(1), RespostaBolsa.mesmoRecurso);
  });

  test('salvar e abrir guarda tudo; jogo salvo antigo abre, e os títulos de '
      'antes viram dinheiro', () {
    final p = nova();
    p.eco!.dinheiro[kJogador] = 900;
    p.comprarRecurso(kJogador, pet);
    p.comprarAcoes(kJogador, Empresa.aviacao);
    p.bolsa.estoque[kJogador][ali.index] = 40;
    expect(p.usarRecurso(kJogador, ali), ok);
    tomar(p, sau);
    p.bolsa.encomendas.add(Encomenda(2, mine, 5, 60, p.tempo + 30));
    p.descobrirParaTeste(mine);
    final j = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
    final q = Partida.deJson(mundo, j)!;
    expect(jsonEncode(q.bolsa.toJson()), jsonEncode(p.bolsa.toJson()));
    expect(q.bolsa.encomendas.single.recurso, mine);
    expect(q.bolsa.jazidas, hasLength(1));
    expect(q.grandeProdutor(q.bolsa.jazidas.single), isTrue);
    expect(q.bolsa.acoes[Empresa.aviacao.index][kJogador], 5);
    expect(q.lucroDa(Empresa.aviacao), p.lucroDa(Empresa.aviacao));
    // salvo pela v0.37.0: a folga mexia menos no preço, e o preço tem de abrir igual
    final eco37 = (jsonDecode(jsonEncode(j)) as Map<String, dynamic>)..['x'] = 0;
    final b37 = (eco37['eco'] as Map<String, dynamic>)['bolsa'] as Map<String, dynamic>;
    for (final k in ['mun', 'bus', 'jaz', 'apg', 'pdv']) {
      expect(b37.remove(k), isNotNull, reason: k);
    }
    // antes da v0.39.0, só dois ritmos: o dos aviões no ar começa do zero
    (b37['rit'] as List).removeLast();
    b37['fol'] = [0.25, 1, 1];
    final n = Partida.deJson(mundo, eco37)!.bolsa;
    expect(n.indice(pet), closeTo(p.bolsa.oferta[pet.index] * 2, 1e-9));
    expect(n.aVenda(pet), greaterThan(700));
    // salvo pela v0.34.0: sem o comprado, os alimentos usados, as encomendas e as ações, e com títulos
    final eco = j['eco'] as Map<String, dynamic>;
    final velha = eco['bolsa'] as Map<String, dynamic>;
    for (final k in [
      'cp', 'ali', 'enc', 'espE', 'fol', 'ac', 'cac', 'hac', 'rit', 'mun', 'bus', 'jaz', //
      'apg', 'pdv', //
    ]) {
      expect(velha.remove(k), isNotNull, reason: k);
    }
    velha.addAll({
      'emp': [0, 0, 0],
      'tit': [0, 2, 1],
      'ctit': [0, 120.5, 60],
    });
    final m = Partida.deJson(mundo, j)!;
    expect(
      m.eco!.dinheiro[kJogador],
      closeTo(p.eco!.dinheiro[kJogador] + 180.5, 1e-9),
    );
    expect(m.estoqueDe(kJogador, pet), 10);
    expect(m.bolsa.encomendas, isEmpty);
    expect(m.bolsa.comDono(Empresa.aviacao), 0);
    expect(m.podeUsar(kJogador, ali), ok);
    passar(m, 1);
    // de antes da Bolsa
    eco.remove('bolsa');
    final v = Partida.deJson(mundo, j)!;
    expect(v.estoqueDe(kJogador, pet), 0);
    expect(v.bolsa.indice(pet), 1);
    passar(v, 1);
  });
}
