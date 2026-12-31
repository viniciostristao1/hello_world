import 'dart:convert';

import 'package:conquista_mundo/game/partida.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ajuda.dart';

/// Bolsa de recursos, notícias, títulos e acordos do modo Economia (v0.34.0; plano §16).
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
    expect(n.valor, greaterThan(0.07));
    passar(p, 70);
    expect(p.bolsa.indice(pet), closeTo(1, 0.02));
  });

  test('comprar e vender em seguida sempre perde, uma vez ou enchendo o '
      'armazém', () {
    for (final lotes in [1, 5]) {
      final p = nova();
      final e = p.eco!;
      e.dinheiro[kJogador] = 1000;
      for (var k = 0; k < lotes; k++) {
        expect(p.comprarRecurso(kJogador, mine), ok);
      }
      for (var k = 0; k < lotes; k++) {
        expect(p.venderRecurso(kJogador, mine), ok);
      }
      expect(e.dinheiro[kJogador], lessThan(1000));
      expect(p.bolsa.lucro, lessThan(0));
      expect(p.bolsa.lucro, closeTo(e.dinheiro[kJogador] - 1000, 1e-6));
    }
  });

  test('comprar antes e vender na alta da guerra dá lucro', () {
    final p = nova();
    final e = p.eco!;
    e.dinheiro[kJogador] = 1000;
    for (var k = 0; k < 4; k++) {
      expect(p.comprarRecurso(kJogador, pet), ok);
    }
    tomar(p, sau);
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

  test('usar: petróleo acelera os aviões que saem, alimentos trazem o povo, '
      'minérios barateiam uma evolução', () {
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

    expect(p.usarRecurso(kJogador, ali), RespostaBolsa.semEfeito);
    e.povo[bra] = 0.4;
    expect(p.usarRecurso(kJogador, ali), ok);
    expect(e.povo[bra], closeTo(0.65, 1e-9));
    expect(p.estoqueDe(kJogador, ali), 20);

    final cheio = e.custo(Evolucao.fabrica, bra)!;
    expect(p.usarRecurso(kJogador, mine), ok);
    final menor = p.custoPara(kJogador, Evolucao.fabrica, bra)!;
    expect(menor, (cheio * 0.7).round());
    e.dinheiro[kJogador] = menor.toDouble();
    expect(p.evoluir(bra, Evolucao.fabrica, kJogador), isTrue);
    expect(e.dinheiro[kJogador], closeTo(0, 1e-9));
    expect(p.bolsa.desconto[kJogador], isFalse, reason: 'vale uma vez');
  });

  test(
    'títulos: rendem em paz, param na guerra, somem se a potência acaba',
    () {
      final p = nova();
      final e = p.eco!;
      e.dinheiro[kJogador] = 500;
      expect(p.comprarTitulo(1), ok);
      expect(p.rendaDosTitulos(1), greaterThan(0));
      expect(p.rendaDoMercado(), p.rendaDosTitulos(1));
      // comprar e vender perde a taxa
      expect(p.comprarTitulo(2), ok);
      expect(p.venderTitulo(2), ok);
      expect(e.dinheiro[kJogador], lessThan(500 - p.valorDoTitulo(1)));
      p.declararGuerra(kJogador, 1);
      expect(p.rendaDosTitulos(1), 0);
      expect(p.venderTitulo(1), RespostaBolsa.emGuerra);
      expect(p.comprarTitulo(1), RespostaBolsa.emGuerra);
      for (final i in mundo.jogaveis) {
        if (p.estado[i].dono == 1) p.estado[i].dono = kNeutro;
      }
      p.recontarParaTeste();
      passar(p, 0.2);
      expect(p.bolsa.titulos[1], 0);
      expect(p.bolsa.noticias.last.tipo, TipoNoticia.calote);
      expect(p.bolsa.lucro, lessThan(0));
    },
  );

  test('título de quem cresce vale mais', () {
    final p = nova();
    final antes = p.valorDoTitulo(1);
    for (final i in mundo.jogaveis.where((i) => p.estado[i].dono == kNeutro)) {
      p.estado[i].dono = 1;
      break;
    }
    p.recontarParaTeste();
    expect(p.valorDoTitulo(1), greaterThan(antes));
  });

  test('acordo: só em paz e com recursos diferentes; rende aos dois e a guerra '
      'rompe, com notícia', () {
    final p = nova();
    final outro = paisDa(p, 1);
    p.estado[outro].dono = kNeutro;
    p.estado[sau].dono = 1;
    p.recontarParaTeste();
    expect(p.recursoPrincipal(1), pet);
    expect(p.fecharAcordo(1), ok);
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

  test('acordo com quem produz o mesmo que você não sai', () {
    final p = nova();
    for (final i in mundo.jogaveis) {
      if (p.estado[i].dono == 1) p.estado[i].dono = kNeutro;
    }
    p.estado[idx(mundo, 'ARG')].dono = 1;
    p.recontarParaTeste();
    expect(p.podeAcordo(1), RespostaBolsa.mesmoRecurso);
  });

  test('salvar e abrir guarda tudo; jogo salvo antigo abre com o armazém '
      'vazio', () {
    final p = nova();
    p.eco!.dinheiro[kJogador] = 900;
    p.comprarRecurso(kJogador, pet);
    p.comprarTitulo(1);
    passar(p, 5);
    final j = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
    final q = Partida.deJson(mundo, j)!;
    expect(jsonEncode(q.bolsa.toJson()), jsonEncode(p.bolsa.toJson()));
    ((j['eco'] as Map<String, dynamic>)).remove('bolsa');
    final v = Partida.deJson(mundo, j)!;
    expect(v.estoqueDe(kJogador, pet), 0);
    expect(v.bolsa.indice(pet), 1);
    passar(v, 1);
  });
}
