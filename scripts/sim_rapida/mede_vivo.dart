import 'dart:io';
import 'dart:math' as math;
import '../ajuda.dart';
import '../game/partida.dart';
import 'mudar.dart';
import 'robo_mercado.dart' show mundoSim, comecosSim;

double q(List<double> l, double f) => l.isEmpty ? 0 : (l..sort())[(l.length * f).floor().clamp(0, l.length - 1)];
String pc(double v) => '${(v * 100).round()}%';

/// mede_vivo <numeros> <partidas> [rivais]: concentracao, precos, descobertas, empresas e tempo de encher.
void main(List<String> a) {
  mudar(a[0]);
  final n = int.parse(a[1]), rivais = a.length > 2 ? int.parse(a[2]) : 5;
  const eu = kJogador;
  final maior = <double>[], preco = [for (final _ in Recurso.values) <double>[]];
  final aVenda = [for (final _ in Recurso.values) <double>[]], donoMaior = <double>[], comDono = <double>[];
  final existe = <double>[], salto = <double>[], achou = <double>[], primeira = <double>[], fimMundo = <double>[], cheio = <double>[];
  final encher = <double>[], pago = <double>[], maxUm = <double>[], donoJazida = <String, int>{};
  final caixaIA = <double>[], quedas = <double>[];
  var min = 0.0, negocios = 0, noticias = 0, cegas = 0, perdas = 0, soma = 0.0;
  for (var s = 1; s <= n; s++) {
    final p = Partida.nova(mundoSim, Config(adversarios: rivais, semente: s, modo: Modo.economia))
      ..iniciar(idx(mundoSim, comecosSim[s % comecosSim.length]));
    final b = p.bolsa, e = p.eco!;
    var ataque = 3.0, cabeca = 2.0;
    final antes = [1.0, 1.0, 1.0];
    final series = [for (final _ in Empresa.values) <(double, double)>[]], divid = [0.0, 0.0, 0.0, 0.0, 0.0];
    Noticia? ult;
    // de 5 min em diante, uma copia da partida tenta encher o armazem com $15/s
    while (!p.acabou && p.tempo < 1200) {
      p.avancar(0.2);
      final t = p.tempo;
      for (final x in Empresa.values) {
        divid[x.index] += p.dividendoDa(x) * .2;
      }
      if (b.noticias.lastOrNull != ult) {
        ult = b.noticias.last;
        noticias++;
        if (ult.tipo == TipoNoticia.descoberta) {
          if (b.jazidas.length == 1) primeira.add(t);
          quedas.add(ult.valor);
          final d = ult.faccao == kNeutro ? 'neutro' : ult.faccao == eu ? 'jogador' : 'rival';
          donoJazida[d] = (donoJazida[d] ?? 0) + 1;
        }
      }
      if (t >= cabeca) {
        cabeca += 2;
        p.investirParaTeste(eu);
        for (final r in Recurso.values) {
          final k = r.index;
          var total = b.aVenda(r), topo = 0.0;
          for (var f = 0; f < p.faccoes; f++) {
            total += b.estoque[f][k];
            topo = math.max(topo, b.estoque[f][k]);
          }
          maior.add(topo / total);
          existe.add(total);
          preco[k].add(b.indice(r));
          aVenda[k].add(b.aVenda(r));
          cheio.add(b.estoque[eu][k] / p.armazemDe(eu));
          if ((t ~/ 2) % 15 == 0) {
            salto.add((b.indice(r) / antes[k] - 1).abs());
            antes[k] = b.indice(r);
          }
        }
        for (final x in Empresa.values) {
          donoMaior.add(b.acoes[x.index].reduce(math.max).toDouble());
          comDono.add(b.comDono(x).toDouble());
          series[x.index].add((p.precoDaAcao(x), divid[x.index]));
        }
        for (var f = 1; f < p.faccoes; f++) {
          if (p.contagem[f] > 0) caixaIA.add(e.dinheiro[f]);
        }
      }
      if (t >= ataque) {
        ataque += 4;
        final plano = p.planoDaIA(eu);
        if (plano != null) p.enviar(plano.fontes, plano.alvo, eu, reserva: kReservaIA);
      }
    }
    for (final se in series) {
      for (var i = 30; i + 60 < se.length; i += 20) {
        final g = (se[i + 60].$1 * .97 + se[i + 60].$2 - se[i].$2) / (se[i].$1 * 1.03) - 1;
        cegas++;
        soma += g;
        if (g < 0) perdas++;
      }
    }
    negocios += b.negociosDasIAs;
    achou.add(b.jazidas.length / p.tempo * 1200);
    fimMundo.add(b.mundoNormal.reduce((a, c) => a + c) / 3);
    min += p.tempo / 60;
  }
  // encher: outra partida, do zero aos 5 min, e dai so compra
  for (var s = 1; s <= n; s++) {
    final p = Partida.nova(mundoSim, Config(adversarios: rivais, semente: s, modo: Modo.economia))
      ..iniciar(idx(mundoSim, comecosSim[s % comecosSim.length]));
    var cabeca = 2.0, ataque = 3.0;
    while (!p.acabou && p.tempo < 300) {
      p.avancar(0.2);
      if (p.tempo >= cabeca) {
        cabeca += 2;
        p.investirParaTeste(eu);
      }
      if (p.tempo >= ataque) {
        ataque += 4;
        final plano = p.planoDaIA(eu);
        if (plano != null) p.enviar(plano.fontes, plano.alvo, eu, reserva: kReservaIA);
      }
    }
    if (p.acabou) continue;
    final r = Recurso.values[s % 3], b = p.bolsa, e = p.eco!;
    const renda = 15.0;
    var dinheiro = 0.0, gasto = 0.0, tem = 0.0;
    e.dinheiro[eu] = 60 * renda;
    b.estoque[eu][r.index] = 0;
    maxUm.add(p.contaDaCompra(eu, r, 99).lotes * 10);
    final t0 = p.tempo;
    while (tem + 10 <= 120 && p.tempo - t0 < 900 && !p.acabou) {
      p.avancar(0.2);
      dinheiro += renda * 0.2;
      e.dinheiro[eu] = math.max(0, dinheiro);
      b.estoque[eu][r.index] = 0;
      final c = p.contaDaCompra(eu, r, 1);
      if (c.lotes == 1) {
        p.comprarRecurso(eu, r);
        dinheiro -= c.valor;
        gasto += c.valor;
        tem += 10;
      }
    }
    encher.add(p.tempo - t0);
    pago.add(gasto / (tem * r.base));
  }
  String l3(List<List<double>> l, double f, int c) => [for (final x in l) q(x, f).toStringAsFixed(c)].join('/');
  stdout.writeln('== R=$rivais ${a[0]}\n'
      '  maior dono de um recurso 50/90/99%: ${pc(q(maior, .5))} ${pc(q(maior, .9))} ${pc(q(maior, .99))}; existe no mundo ${q(existe, .5).round()}; a venda 5/50/95% ${l3(aVenda, .05, 0)} ${l3(aVenda, .5, 0)} ${l3(aVenda, .95, 0)}\n'
      '  preco 5/50/95%: ${l3(preco, .05, 2)} ${l3(preco, .5, 2)} ${l3(preco, .95, 2)}; muda em 30 s 50/90%: ${pc(q(salto, .5))} ${pc(q(salto, .9))}; armazem do jogador 50/90% ${pc(q(cheio, .5))} ${pc(q(cheio, .9))}\n'
      '  comprar 120 com \$15/s: ${q(encher, .5).round()} s, pagando ${q(pago, .5).toStringAsFixed(2)}; "Max." com 1 min de renda: ${q(maxUm, .5).round()}\n'
      '  descobertas em 20 min ${q(achou, .5).toStringAsFixed(1)} (1a aos ${q(primeira, .5).round()} s; preco ${pc(q(quedas, .5))}; $donoJazida); mundo no fim ${q(fimMundo, .5).round()}\n'
      '  empresas: maior dono 50/90% ${q(donoMaior, .5).round()} ${q(donoMaior, .9).round()}; com dono 50/90/max ${q(comDono, .5).round()} ${q(comDono, .9).round()} ${q(comDono, .999).round()}; acoes as cegas 2 min: ${pc(perdas / math.max(1, cegas))} no prejuizo, media ${pc(soma / math.max(1, cegas))}\n'
      '  negocios das IAs/min ${(negocios / min).toStringAsFixed(1)}; noticias/min ${(noticias / min).toStringAsFixed(1)}; caixa IA 50/90% ${q(caixaIA, .5).round()} ${q(caixaIA, .9).round()}');
}
