import 'dart:math' as math;

import 'package:conquista_mundo/game/partida.dart';

import '../ajuda.dart';

/// Um jeito de jogar o Mercado (plano, capítulo 17). O "jogador robô" ataca sempre igual (o plano de
/// ataque das IAs, um a cada 4 s) e só muda o que faz com o dinheiro.
class Jeito {
  const Jeito(
    this.nome, {
    this.evolui = true,
    this.ligada = true,
    this.alta = false,
    this.compraAbaixo = 0.88,
    this.vendeAcima = 1.12,
    this.lotes = 1,
    this.aplica = 1,
    this.cego = false,
    this.mapa = false,
    this.usa = const {},
    this.semParar = const {},
    this.usaAte = 9,
    this.acoes = 0,
    this.acoesAte = 1.0,
    this.acoesDe = 1.3,
    this.acordos = false,
    this.trocas = false,
    this.encomendas = false,
    this.vendeNivel = false,
    this.compraAvioes = false,
    this.bonus = 0,
    this.turbo = const {},
    this.ciclo = 0,
    this.visita = 2,
    this.toques = 99,
  });

  final String nome;
  final bool evolui;

  /// Falso: a partida sem Bolsa, para comparar.
  final bool ligada;

  /// Compra na baixa e vende na alta, até tantos lotes de cada recurso por visita.
  final bool alta;
  final double compraAbaixo;
  final double vendeAcima;
  final int lotes;

  /// Quanto pode estar aplicado em recursos para cada $1 livre (1 = até metade do dinheiro todo).
  final double aplica;

  /// Compra e vende sem olhar o preço.
  final bool cego;

  /// Compra o que um país produz quando vê o ataque chegando nele, e vende na alta.
  final bool mapa;
  final Set<Recurso> usa;

  /// Usa assim que dá, antes de evoluir, comprando o que falta se o preço estiver até [usaAte].
  final Set<Recurso> semParar;
  final double usaAte;

  /// Até quantos lotes de ações de cada empresa: compra com o lucro dela até [acoesAte] e vende de
  /// [acoesDe] para cima.
  final int acoes;
  final double acoesAte;
  final double acoesDe;
  final bool acordos;
  final bool trocas;
  final bool encomendas;

  /// Vende níveis às IAs quando o preço paga refazer, com sobra (a "fábrica de níveis").
  final bool vendeNivel;

  /// Compra aviões dos aliados sempre que algum aceita até $3 cada (precisa de alianças).
  final bool compraAvioes;

  /// Só para medir quanto vale o dinheiro: renda a mais, e petróleo e alimentos sempre ligados, de graça.
  final double bonus;
  final Set<Recurso> turbo;

  /// 0: ligados sempre; senão, só nos primeiros 45 s de cada tantos segundos.
  final double ciclo;

  /// Abre o Mercado a cada tantos segundos de jogo e faz no máximo tantos toques.
  final double visita;
  final int toques;
}

const todosRecursos = {Recurso.petroleo, Recurso.alimentos, Recurso.minerios};

class Medida {
  double lucro = 0, renda = 0, fim = 0;
  double dominio10 = 0, caixa5 = 0, caixa10 = 0, caixa15 = 0, lucro5 = 0;
  bool viu5 = false, viu10 = false, viu15 = false;
  int venceu = 0, perdeu = 0, toques = 0;
  int compras = 0, vendas = 0, vendasNoPrejuizo = 0, usos = 0;
  int trocas = 0, minhas = 0, entregas = 0, noticias = 0, avisos = 0;
  double ganhoEntregas = 0;
  final tipos = List.filled(TipoNoticia.values.length, 0);
  int niveisVendidos = 0, avioesComprados = 0;
  int comprasDeAcoes = 0, vendasDeAcoes = 0;
  double ganhoNiveis = 0, pagoAvioes = 0;

  /// Média da parte do mundo do jogador, segundo a segundo, até o fim da conta (vencer = 1, sair = 0).
  double forca = 0;
  int acordos = 0;
  double comAcordo = 0;

  // o que há na tela, a cada 2 s
  int olhadas = 0, barato = 0, caro = 0, limite = 0, comEncomenda = 0;
  int podeTrocar = 0, trocaBoa = 0;
  int pedidas = 0;
  double minimo = 9, maximo = 0;

  double get nota => venceu == 1
      ? 1
      : perdeu == 1
      ? 0
      : 0.5;
}

final mundoSim = carregarMundoEconomiaDeTeste();

/// Começos variados: potência, comum e remoto, em quatro continentes.
const comecosSim = ['BRA', 'DEU', 'IND', 'ZAF', 'ARG', 'TUR', 'USA', 'COL'];

Medida jogar(
  Jeito j,
  int semente, {
  int rivais = 5,
  Dificuldade nivel = Dificuldade.normal,
  bool alia = false,
  double ate = 1500,
}) {
  const passo = 0.2, eu = kJogador;
  final p = Partida.nova(
    mundoSim,
    Config(
      adversarios: rivais,
      semente: semente,
      dificuldade: nivel,
      modo: Modo.economia,
    ),
  )..iniciar(idx(mundoSim, comecosSim[semente % comecosSim.length]));
  final e = p.eco!, b = p.bolsa, m = Medida();
  if (!j.ligada) e.p = const ParametrosEconomia(bolsaAtiva: false);
  final custoLotes = {for (final r in Recurso.values) r: <double>[]};
  var ataque = 3.0, cabeca = 2.0, visita = j.visita, contados = 0;
  Noticia? ultima;
  final esperando = <Recurso, double>{};

  bool vender(Recurso r) {
    final c = custoLotes[r]!;
    final v = p.valorDoLote(r);
    if (p.venderRecurso(eu, r) != RespostaBolsa.feito) return false;
    m.toques++;
    if (c.isNotEmpty) {
      m.vendas++;
      if (v < c.removeAt(0)) m.vendasNoPrejuizo++;
    }
    return true;
  }

  bool comprar(Recurso r) {
    final c = p.custoDoLote(r);
    if (p.comprarRecurso(eu, r) != RespostaBolsa.feito) return false;
    custoLotes[r]!.add(c);
    m
      ..toques += 1
      ..compras += 1;
    return true;
  }

  double aplicado() => Recurso.values.fold<double>(
    0,
    (a, r) => a + b.comprado[r.index] * b.custoMedio[r.index],
  );

  void usarSemParar() {
    for (final r in j.semParar) {
      if (p.contagem[eu] < 3) return;
      if (p.podeUsar(eu, r) == RespostaBolsa.semEstoque &&
          b.indice(r) <= j.usaAte) {
        while (p.estoqueDe(eu, r) < p.gastoDe(eu, r) && comprar(r)) {}
      }
      if (p.usarRecurso(eu, r) == RespostaBolsa.feito) {
        m
          ..usos += 1
          ..toques += 1;
      }
    }
  }

  void noMercado(double t) {
    final teto = m.toques + j.toques;
    bool chega() => m.toques >= teto;
    if (j.encomendas) {
      for (final x in b.encomendas.toList()) {
        if (chega() || p.emGuerra(x.de, eu)) continue;
        final falta = x.qtd - p.estoqueDe(eu, x.recurso);
        if (falta > 0) {
          final lotes = (falta / 10).ceil();
          final custo = lotes * p.custoDoLote(x.recurso);
          // comprar o que falta tem de sair mais barato do que ela paga por essa parte
          if (custo > x.paga * lotes * 10 / x.qtd - 2 ||
              custo > p.dinheiroLivre(eu)) {
            continue;
          }
          for (var k = 0; k < lotes; k++) {
            comprar(x.recurso);
          }
        }
        final antes = b.lucro;
        if (p.entregar(x) == RespostaBolsa.feito) {
          m
            ..entregas += 1
            ..toques += 1
            ..ganhoEntregas += b.lucro - antes;
        }
      }
    }
    for (final r in j.usa) {
      if (chega()) return;
      final quer = switch (r) {
        Recurso.alimentos => p.povoMedio(eu) < 0.75,
        Recurso.minerios => e.dinheiro[eu] > 100,
        Recurso.petroleo => true,
      };
      if (!quer) continue;
      if (p.podeUsar(eu, r) == RespostaBolsa.semEstoque &&
          p.contagem[eu] >= 5 &&
          b.indice(r) < 1.2) {
        final falta = p.gastoDe(eu, r) - p.estoqueDe(eu, r);
        final custo = (falta / 10).ceil() * p.custoDoLote(r);
        if (custo * 3 < p.dinheiroLivre(eu)) {
          for (var k = 0; k < (falta / 10).ceil(); k++) {
            comprar(r);
          }
        }
      }
      if (p.usarRecurso(eu, r) == RespostaBolsa.feito) {
        m
          ..usos += 1
          ..toques += 1;
      }
    }
    if (j.trocas) {
      for (final x in List.of(e.propostas)) {
        if (chega()) return;
        if (x.de == eu ||
            x.da.item == ItemMercado.dinheiro ||
            p.podeAceitar(x, eu) != RespostaMercado.trocou) {
          continue;
        }
        if (p.ganhoMercadoDa(x) >= 0 &&
            p.aceitarProposta(x.id, eu) == RespostaMercado.trocou) {
          m
            ..trocas += 1
            ..toques += 1;
        }
      }
      // compra um nível pelo preço de mercado, mais barato que construir
      if (!chega() && !e.propostas.any((x) => x.de == eu)) {
        for (final it in [ItemMercado.infra, ItemMercado.fabrica]) {
          final r = p.precoDaProposta(
            const Oferta(ItemMercado.dinheiro, 1),
            Oferta(it, 1),
          );
          if (r == null) continue;
          final antes = e.propostas.length;
          p.publicarProposta(
            eu,
            Oferta(ItemMercado.dinheiro, r.sugerido),
            Oferta(it, 1),
          );
          if (e.propostas.length > antes) {
            m.toques++;
            break;
          }
        }
      }
    }
    if (j.vendeNivel) {
      for (final it in [ItemMercado.fabrica, ItemMercado.infra]) {
        if (chega()) return;
        final onde = p.paisQuePerde(eu, it.evolucao!);
        if (onde == null) continue;
        final da = Oferta(it, 1);
        final r = p.precoDaProposta(da, const Oferta(ItemMercado.dinheiro, 1));
        if (r == null) continue;
        final refazer = e.p.custos(
          it.evolucao!,
        )[e.nivel(it.evolucao!, onde) - 1];
        for (final preco in [r.teto ?? r.sugerido, r.sugerido]) {
          if (preco < refazer + 10) continue;
          final quer = Oferta(ItemMercado.dinheiro, preco);
          if (p.previaProposta(da, quer).aceitam.isEmpty ||
              p.publicarProposta(eu, da, quer) != RespostaMercado.publicada) {
            continue;
          }
          final id = e.propostas.last.id;
          if (p.fecharAgora() == null) {
            p.retirarProposta(id, eu);
            continue;
          }
          m
            ..niveisVendidos += 1
            ..toques += 1
            ..ganhoNiveis += preco - refazer;
          break;
        }
      }
    }
    if (j.compraAvioes) {
      var comprou = false;
      for (final q in [40, 20, 10]) {
        if (chega() || comprou) break;
        final quer = Oferta(ItemMercado.avioes, q);
        final r = p.precoDaProposta(
          const Oferta(ItemMercado.dinheiro, 1),
          quer,
        );
        if (r == null) continue;
        for (var preco = r.sugerido; preco <= q * 3; preco += 5) {
          final da = Oferta(ItemMercado.dinheiro, preco);
          if (!p.temParaTrocar(eu, da)) break;
          if (p.previaProposta(da, quer).aceitam.isEmpty) continue;
          if (p.publicarProposta(eu, da, quer) != RespostaMercado.publicada) {
            break;
          }
          final id = e.propostas.last.id;
          if (p.fecharAgora() == null) {
            p.retirarProposta(id, eu);
            continue;
          }
          m
            ..avioesComprados += q
            ..pagoAvioes += preco
            ..toques += 1;
          comprou = true;
          break;
        }
      }
    }
    if (j.acordos) {
      for (var f = 1; f < p.faccoes && !chega(); f++) {
        if (p.podeAcordo(f) == RespostaBolsa.feito) {
          p.fecharAcordo(f);
          m
            ..acordos += 1
            ..toques += 1;
        }
      }
    }
    if (j.acoes > 0) {
      for (final x in Empresa.values) {
        if (chega()) break;
        final tem = b.acoes[x.index][eu], v = p.lucroDa(x);
        if (tem > 0 && (v >= j.acoesDe || j.acoesAte < 9 && t > 1380)) {
          while (!chega() && p.venderAcoes(eu, x) == RespostaBolsa.feito) {
            m
              ..toques += 1
              ..vendasDeAcoes += 1;
          }
        } else if (t > 60 &&
            v <= j.acoesAte &&
            tem < j.acoes * NumerosBolsa.loteAcoes &&
            p.dinheiroLivre(eu) >
                1.5 * p.precoDaAcao(x) * NumerosBolsa.loteAcoes &&
            p.comprarAcoes(eu, x) == RespostaBolsa.feito) {
          m
            ..toques += 1
            ..comprasDeAcoes += 1;
        }
      }
    }
    if (j.mapa) {
      for (final i in p.mundo.jogaveis) {
        final d = p.estado[i].dono;
        var vem = 0.0;
        for (final s in p.esquadroes) {
          if (s.destino == i && s.dono != d) vem += s.quantidade;
        }
        if (vem < 4 ||
            vem < p.forcaDefesa(i) ||
            p.tipo(i) == TipoTerritorio.remoto) {
          continue;
        }
        final r = p.recursoDe(i);
        if (!chega() && b.indice(r) < 1.1 && aplicado() < p.dinheiroLivre(eu)) {
          if (comprar(r)) esperando[r] = t;
        }
      }
      for (final r in esperando.keys.toList()) {
        if (chega()) return;
        final ganha = b.preco(r) * 0.97 > b.custoMedio[r.index] * 1.1;
        if (ganha || t - esperando[r]! > 45) {
          while (b.comprado[r.index] >= 10 && !chega() && vender(r)) {}
          esperando.remove(r);
        }
      }
    }
    if (j.alta) {
      for (final r in Recurso.values) {
        if (chega()) return;
        for (var k = 0; k < j.lotes && b.indice(r) > j.vendeAcima; k++) {
          if (chega() || !vender(r)) break;
        }
        // na baixa, com no máximo metade do dinheiro aplicado
        for (var k = 0; k < j.lotes && b.indice(r) < j.compraAbaixo; k++) {
          if (chega() ||
              aplicado() >= p.dinheiroLivre(eu) * j.aplica ||
              !comprar(r)) {
            break;
          }
        }
      }
    }
    if (j.cego) {
      final r = Recurso.values[(t ~/ 20) % 3];
      if ((t ~/ 2) % 10 == 0) comprar(r);
      if ((t ~/ 2) % 10 == 5) {
        for (final q in Recurso.values) {
          if (custoLotes[q]!.length > 1) vender(q);
        }
      }
    }
  }

  while (!p.acabou && p.tempo < ate) {
    p.avancar(passo);
    final t = p.tempo;
    if (p.pedido != null) p.responderPedido(alia);
    if (b.noticias.isNotEmpty && b.noticias.last != ultima) {
      ultima = b.noticias.last;
      m.noticias++;
      m.tipos[ultima.tipo.index]++;
    }
    final av = p.avisos.length + e.eventosMercado.length + e.eventos.length;
    if (av > contados) m.avisos += av - contados;
    contados = av;
    m.renda += p.rendaDe(eu) * passo;
    m.forca += p.dominio(eu) * passo;
    m.comAcordo += b.acordos.length * passo;
    e.dinheiro[eu] += p.rendaDe(eu) * j.bonus * passo;
    if (j.ciclo == 0 || t % j.ciclo < 45) {
      if (j.turbo.contains(Recurso.petroleo)) b.combustivelAte[eu] = t + .3;
      if (j.turbo.contains(Recurso.alimentos)) b.alimentoAte[eu] = t + .3;
    }
    if (!m.viu5 && t >= 300) {
      m
        ..viu5 = true
        ..caixa5 = e.dinheiro[eu]
        ..lucro5 = p.resultadoNoMercado();
    }
    if (!m.viu10 && t >= 600) {
      m
        ..viu10 = true
        ..dominio10 = p.dominio(eu)
        ..caixa10 = e.dinheiro[eu];
    }
    if (!m.viu15 && t >= 900) {
      m
        ..viu15 = true
        ..caixa15 = e.dinheiro[eu];
    }
    if (p.acabou) break;
    if (t >= cabeca) {
      cabeca += 2;
      m.olhadas++;
      var ba = false, ca = false, li = false;
      for (final r in Recurso.values) {
        final v = b.indice(r);
        m
          ..minimo = math.min(m.minimo, v)
          ..maximo = math.max(m.maximo, v);
        if (v < 0.88) ba = true;
        if (v > 1.12) ca = true;
        if (v <= NumerosBolsa.minimo || v >= NumerosBolsa.maximo) li = true;
      }
      if (ba) m.barato++;
      if (ca) m.caro++;
      if (li) m.limite++;
      if (b.encomendas.isNotEmpty) m.comEncomenda++;
      var pode = false, boa = false;
      for (final x in e.propostas) {
        if (x.de == eu || p.podeAceitar(x, eu) != RespostaMercado.trocou) {
          continue;
        }
        pode = true;
        if (p.ganhoMercadoDa(x) >= 1) boa = true;
      }
      if (pode) m.podeTrocar++;
      if (boa) m.trocaBoa++;
      if (j.cego) noMercado(t);
      usarSemParar();
      if (j.evolui) p.investirParaTeste(eu);
    }
    if (!j.cego && t >= visita) {
      visita += j.visita;
      noMercado(t);
    }
    if (t >= ataque) {
      ataque += 4;
      var plano = p.planoDaIA(eu);
      // com acordo, procura outro alvo em vez de ficar parado
      for (
        var k = 0;
        k < 4 && plano != null && p.temAcordo(eu, p.estado[plano.alvo].dono);
        k++
      ) {
        plano = p.planoDaIA(eu);
      }
      // gente não ataca o parceiro de propósito, a não ser que só sobrem parceiros
      final soParceiros = [
        for (var f = 1; f < p.faccoes; f++)
          if (p.viva(f) && !p.aliados(eu, f)) f,
      ].every((f) => p.temAcordo(eu, f));
      if (plano != null &&
          (soParceiros || !p.temAcordo(eu, p.estado[plano.alvo].dono))) {
        p.enviar(plano.fontes, plano.alvo, eu, reserva: kReservaIA);
      }
    }
  }
  if (p.resultado == Resultado.vitoria) m.forca += ate - p.tempo;
  return m
    ..forca = m.forca / ate
    ..pedidas = b.encomendasFeitas
    ..minhas = e.eventosMercado
        .where((v) => v.tipo == TipoEventoMercado.aceita)
        .length
    ..fim = p.tempo
    ..lucro = p.resultadoNoMercado()
    ..venceu = p.resultado == Resultado.vitoria ? 1 : 0
    ..perdeu = p.resultado == Resultado.derrota ? 1 : 0;
}

/// Muitas partidas do mesmo jeito, com as mesmas sementes.
class Rodada {
  Rodada(this.nome, this.partidas);
  final String nome;
  final List<Medida> partidas;

  double media(num Function(Medida) g) =>
      partidas.fold<double>(0, (a, m) => a + g(m)) / partidas.length;

  /// Diferença contra [o], partida a partida, e o erro padrão.
  (double, double) contra(Rodada o, double Function(Medida) g) {
    final d = [
      for (var k = 0; k < partidas.length; k++)
        g(partidas[k]) - g(o.partidas[k]),
    ];
    final md = d.fold<double>(0, (a, b) => a + b) / d.length;
    final v =
        d.fold<double>(0, (a, b) => a + (b - md) * (b - md)) / (d.length - 1);
    return (md, math.sqrt(v / d.length));
  }

  String linha([Rodada? o]) {
    String pc(double x) => '${(x * 100).round()}%';
    String n(num Function(Medida) g) => media(g).round().toString();
    String d(num Function(Medida) g) => media(g).toStringAsFixed(1);
    final min = media((m) => m.fim) / 60;
    var dif = '';
    if (o != null) {
      final (a, ea) = contra(o, (m) => m.nota);
      final (c, ec) = contra(o, (m) => m.forca);
      dif =
          ' [${(a * 100).toStringAsFixed(1)} ± ${(ea * 100).toStringAsFixed(1)}; '
          'forca ${(c * 100).toStringAsFixed(1)} ± ${(ec * 100).toStringAsFixed(1)} vs ${o.nome}]';
    }
    double parte(int Function(Medida) g) =>
        media(g) / math.max(1, media((m) => m.olhadas));
    final vend = media((m) => m.vendas);
    return 'VAR|$nome|vence ${pc(media((m) => m.venceu))} sai ${pc(media((m) => m.perdeu))}'
        ' nota ${pc(media((m) => m.nota))}$dif|força ${pc(media((m) => m.forca))}'
        ' dura ${min.toStringAsFixed(1)}'
        '|lucro ${n((m) => m.lucro)} (5 min ${n((m) => m.lucro5)}; no prejuízo ${pc(media((m) => m.lucro < -1 ? 1 : 0))}) renda ${n((m) => m.renda)}'
        '|caixa ${n((m) => m.caixa5)}/${n((m) => m.caixa10)}/${n((m) => m.caixa15)}'
        '|toques/min ${(media((m) => m.toques) / min).toStringAsFixed(1)} compras ${n((m) => m.compras)}'
        ' vendas ${n((m) => m.vendas)} com perda ${vend == 0 ? '-' : pc(media((m) => m.vendasNoPrejuizo) / vend)}'
        ' usos ${n((m) => m.usos)} trocas ${d((m) => m.trocas)}+${d((m) => m.minhas)}'
        ' acordos ${d((m) => m.acordos)} de ${media((m) => m.acordos) == 0 ? '-' : (media((m) => m.comAcordo) / media((m) => m.acordos)).round()} s'
        ' niveis ${d((m) => m.niveisVendidos)} (+\$${media((m) => m.ganhoNiveis).round()})'
        ' avioes ${d((m) => m.avioesComprados)} (\$${media((m) => m.pagoAvioes).round()})'
        ' ações +${d((m) => m.comprasDeAcoes)} −${d((m) => m.vendasDeAcoes)}'
        ' entregas ${d((m) => m.entregas)} de ${d((m) => m.pedidas)} (+\$${n((m) => m.ganhoEntregas)})'
        '|tipos ${[for (final k in TipoNoticia.values) '${k.name} ${media((m) => m.tipos[k.index]).toStringAsFixed(1)}'].join(' ')}'
        '|tela: barato ${pc(parte((m) => m.barato))} caro ${pc(parte((m) => m.caro))} no limite ${pc(parte((m) => m.limite))}'
        ' encomenda ${pc(parte((m) => m.comEncomenda))} troca possível ${pc(parte((m) => m.podeTrocar))} boa ${pc(parte((m) => m.trocaBoa))}'
        ' notícias/min ${(media((m) => m.noticias) / min).toStringAsFixed(1)} avisos/min ${(media((m) => m.avisos) / min).toStringAsFixed(1)}'
        ' preço ${media((m) => m.minimo).toStringAsFixed(2)}-${media((m) => m.maximo).toStringAsFixed(2)}';
  }
}

Rodada rodar(
  Jeito j,
  int sementes, {
  int de = 1,
  int rivais = 5,
  Dificuldade nivel = Dificuldade.normal,
  bool alia = false,
  double ate = 1500,
}) => Rodada(j.nome, [
  for (var s = de; s < de + sementes; s++)
    jogar(j, s, rivais: rivais, nivel: nivel, alia: alia, ate: ate),
]);
