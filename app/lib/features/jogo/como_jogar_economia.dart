import 'package:flutter/material.dart';

import '../../game/partida.dart';
import '../../theme/cores.dart';

/// Minutos até o nível [nivel] (1 a 3) da evolução [e] se pagar num país do tipo [t], com povo
/// cheio e o país sem parar em 99. Cada avião vale o preço de um aliado normal (`valorAviao` com a
/// margem do normal), porque é o que custaria comprar o mesmo avião. Para a Educação soma metade da
/// rampa, porque o efeito chega aos poucos. Infraestrutura não entra: dá tempo, não aviões nem
/// dinheiro.
double minutosParaSePagar(
  ParametrosEconomia p,
  Evolucao e,
  TipoTerritorio t,
  int nivel,
) {
  final aviao = p.valorAviao * (1 + p.margemMercado.normal);
  final custo = p.custos(e)[nivel - 1];
  return switch (e) {
    Evolucao.fabrica =>
      custo /
          (t.producao * p.producaoPorFabrica * aviao + p.rendaPorFabrica) /
          60,
    Evolucao.educacao =>
      (custo /
                  (p.rendaDoTipo(t) * p.rendaPorEducacao +
                      t.producao * p.producaoPorEducacao * aviao) +
              p.rampaEducacao / 2) /
          60,
    Evolucao.infra => double.nan,
  };
}

/// Guia do modo Economia (pedido do dono, 15/12/2026: "assim eu também vou aprendendo"). Abre pelo
/// menu (com o Economia marcado) e pelo ? da partida. Os números vêm de [ParametrosEconomia]: se
/// o equilíbrio mudar, o guia acompanha. O texto fixo (conselhos) fica em dia com o plano
/// `docs/ECONOMIA_PLANO.md` §4.1 e a skill `modo-economia`.
class ComoJogarEconomia extends StatelessWidget {
  const ComoJogarEconomia({super.key});

  @override
  Widget build(BuildContext context) {
    const p = ParametrosEconomia();
    // dinheiro: inteiro sem casas ($120); com centavos, duas casas ($2,30)
    String d(num v) => v == v.roundToDouble()
        ? '\$${v.round()}'
        : '\$${v.toStringAsFixed(2).replaceAll('.', ',')}';
    String pct(double v) => '${(v * 100).round()}%';
    String niveis(List<int> c) => c.map(d).join(' · ');
    final aviaoAliado = [
      p.margemMercado.facil,
      p.margemMercado.normal,
      p.margemMercado.dificil,
    ].map((m) => d(p.valorAviao * (1 + m))).toList();
    final fab = p.custoFabrica, inf = p.custoInfra, edu = p.custoEducacao;
    // Mercado vivo (v0.28.0): o 2º nível de Fábrica no preço de mercado de base
    final segundoNoMercado = (fab[1] * p.baseNivel).round();
    final multFabrica = [
      for (var n = 1; n <= fab.length; n++)
        '×${_br(1 + p.producaoPorFabrica * n)}',
    ].join(', ');
    final vooMenor = [
      for (var n = 1; n <= inf.length; n++)
        pct(1 - 1 / (1 + p.velocidadePorInfra * n)),
    ];
    // Fábrica de 1º nível num Comum feita no minuto 2 de uma partida de 15 min: 13 min de efeito
    const efeito = 13 * 60;
    final porMinuto = (p.producaoPorFabrica * 60).round();
    // empréstimo de exemplo com renda de $6/s
    final pega = 6 * 60 * p.minutosDeRenda, deve = pega * (1 + p.jurosIniciais);
    final guardar = deve / (6 * p.prazoDivida);

    return Scaffold(
      key: const Key('como_jogar_economia'),
      backgroundColor: const Color(0xFFF3F6FA),
      appBar: AppBar(title: const Text('Como jogar o Economia')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                _Secao(
                  titulo: 'O básico',
                  icone: Icons.public,
                  filhos: [
                    const _P(
                      'Cada país seu dá aviões e dinheiro todo segundo. Com o dinheiro você evolui '
                      'países (⬆), pega empréstimo (toque no dinheiro, no alto à esquerda) e negocia '
                      'no Mercado (a loja ao lado do dinheiro).',
                    ),
                    const _P(
                      'No Economia o mapa tem 44 países: a Rússia vem em 3 (Europeia, Sibéria e '
                      'Extremo Oriente), e EUA, Canadá, Brasil, China e Austrália em 2 cada.',
                    ),
                    _Tabela(
                      cabecalho: const [
                        'Tipo',
                        'Aviões/s',
                        'Dinheiro/s',
                        'Defesa',
                      ],
                      linhas: [
                        for (final t in TipoTerritorio.values)
                          [
                            t.nome,
                            _br(t.producao),
                            d(p.rendaDoTipo(t)),
                            t.defesa == 1 ? 'normal' : '×${_br(t.defesa)}',
                          ],
                      ],
                    ),
                    const _P(
                      'Um país para de produzir aviões em 99: avião parado em país cheio é '
                      'produção jogada fora.',
                    ),
                    _P(
                      'País conquistado fica com ${pct(p.povoNaConquista)} do povo: rende menos '
                      'dinheiro e leva ~${((1 - p.povoNaConquista) / p.recuperacaoPovo / 60).ceil()} '
                      'min para encher de novo. A conquista também apaga todas as evoluções do país.',
                    ),
                    _P(
                      'Quem fica com um país só (você também) tem nele ${kGuardaMax.round()} aviões '
                      'de guarda (o escudo ao lado do número): só defendem, caem primeiro e se refazem '
                      '${kGuardaPorSeg.round()} por segundo. Os rivais começam pelos países sem dono (até '
                      'terem 3, a não ser contra quem os ataca) e '
                      'deixam um quarto dos aviões em casa ao atacar.',
                    ),
                  ],
                ),
                _Secao(
                  titulo: 'As 3 evoluções (⬆)',
                  icone: Icons.upgrade,
                  filhos: [
                    const _P(
                      'Marque um país seu e toque no ⬆. Cada evolução tem 3 níveis, e cada nível '
                      'custa o dobro do anterior. As setas da janela passam para os seus outros '
                      'países, os menos evoluídos primeiro.',
                    ),
                    _Item(
                      'Fábrica (${niveis(fab)})',
                      '+${pct(p.producaoPorFabrica)} de aviões naquele país por nível ($multFabrica: '
                          'os níveis somam, não multiplicam), mais ${d(p.rendaPorFabrica)}/s. '
                          'Só rende em país que você esvazia sempre: parado em 99, não produz nada a '
                          'mais.',
                    ),
                    _Item(
                      'Educação (${niveis(edu)})',
                      '+${pct(p.rendaPorEducacao)} de dinheiro e +${pct(p.producaoPorEducacao)} de '
                          'aviões naquele país por nível. Chega aos poucos, em '
                          '${(p.rampaEducacao / 60).round()} min. Dá dinheiro, que vira mais '
                          'evoluções: vale cedo e em país seguro, longe da frente.',
                    ),
                    _Item(
                      'Infraestrutura (${niveis(inf)})',
                      'os aviões que saem daquele país voam ${pct(p.velocidadePorInfra)} mais '
                          'rápido por nível (o voo encurta ${vooMenor.take(vooMenor.length - 1).join(', ')} '
                          'e ${vooMenor.last}). O inimigo tem menos tempo '
                          'para produzir e receber reforço. Ponha na base de onde você mais ataca. '
                          'Nas simulações, foi a evolução que mais ajudou sozinha.',
                    ),
                  ],
                ),
                _Secao(
                  titulo: 'Quanto tempo leva para se pagar',
                  icone: Icons.timer_outlined,
                  filhos: [
                    _Tabela(
                      cabecalho: [
                        'Minutos',
                        for (final t in TipoTerritorio.values) t.nome,
                      ],
                      linhas: [
                        for (final e in [Evolucao.fabrica, Evolucao.educacao])
                          for (var n = 1; n <= p.custos(e).length; n++)
                            [
                              '${e == Evolucao.fabrica ? 'Fábrica' : 'Educação'} $n',
                              for (final t in TipoTerritorio.values)
                                _br(minutosParaSePagar(p, e, t, n), 1),
                            ],
                      ],
                    ),
                    _P(
                      'Conta com cada avião valendo ${aviaoAliado[1]} (o preço de um aliado normal), '
                      'povo cheio e país que não para em 99.',
                    ),
                    const _P(
                      'A partida dura uns 13 a 15 min. Então: o 1º nível quase sempre vale; o 2º, só '
                      'nos primeiros minutos e em Potência; o 3º, quase nunca; Educação em Remoto, '
                      'nunca.',
                    ),
                  ],
                ),
                _Secao(
                  titulo: 'Comprar aviões ou investir?',
                  icone: Icons.balance,
                  filhos: [
                    const _P(
                      'Não existe loja de aviões. Dinheiro vira avião de dois jeitos:',
                    ),
                    _Item(
                      'Investir (Fábrica, Educação)',
                      'mais barato no longo prazo, mas devagar. Ex.: uma Fábrica de 1º nível num país '
                          'Comum feita no minuto 2 dá +$porMinuto aviões por minuto até o fim. Em 13 '
                          'min são ~${(p.producaoPorFabrica * efeito).round()} aviões e '
                          '~${d(p.rendaPorFabrica * efeito)} a mais, por ${d(fab.first)}.',
                    ),
                    _Item(
                      'Comprar de um aliado',
                      'mais caro (${aviaoAliado.join(', ')} cada, no fácil, normal e difícil), mas '
                          'chegam de uma vez. Os mesmos ${d(fab.first)} compram '
                          '~${(fab.first / (p.valorAviao * (1 + p.margemMercado.normal))).floor()} '
                          'aviões de um aliado normal.',
                    ),
                    const _P(
                      'Compre aviões quando precisa deles agora (ataque chegando, conquista quase '
                      'fechada) ou nos últimos ~3 min, quando uma evolução não tem mais tempo de se '
                      'pagar. Venda os aviões de país parado em 99: é produção que você ia perder.',
                    ),
                  ],
                ),
                _Secao(
                  titulo: 'Bolsa: a guerra mexe nos preços',
                  icone: Icons.show_chart,
                  filhos: [
                    const _P(
                      'Cada país produz petróleo, alimentos ou minérios: é o símbolo pequeno ao lado '
                      'do emblema, no mapa. Quando um produtor é atacado ou conquistado, o mundo '
                      'recebe menos dele e o preço sobe na hora; os outros dois recursos caem, porque o '
                      'mundo consome menos. Quando o povo volta, tudo volta. '
                      'Nada é sorteado: toda notícia aconteceu na partida.',
                    ),
                    _P(
                      'Nove grandes produtores (o símbolo maior, com anel dourado) valem por '
                      '${NumerosBolsa.pesoGrande.round()}: petróleo na Arábia Saudita, na Sibéria e no '
                      'Oeste dos EUA; alimentos no Leste dos EUA, no Sul do Brasil e na Índia; minérios '
                      'no Leste da China, na Austrália Ocidental e na África do Sul. Viu um ataque '
                      'chegando num deles? O preço vai subir. Quem é dono de um também enche o armazém '
                      'mais depressa.',
                    ),
                    _P(
                      'Os preços ficam no botão da loja, ao lado do dinheiro, e as notícias embaixo, ao '
                      'lado do disquete. Compre na baixa e venda na alta, em lotes de ${NumerosBolsa.lote} (ou vários de uma vez, em "Por '
                      'toque"); a bolsa cobra ${pct(NumerosBolsa.taxa)}. Os seus países também enchem o '
                      'seu armazém (a caixinha no botão diz quanto ele vale agora); parado, ele não '
                      'rende: venda na alta ou use. O que não couber é vendido sozinho. Comprar é aposta: '
                      'se a guerra for para o outro lado, o que você comprou cai e você perde. Evolua '
                      'primeiro e aplique só o que sobrar.',
                    ),
                    _Item(
                      'Usar em vez de vender',
                      'Petróleo: os aviões que saírem em '
                          '${NumerosBolsa.segundosCombustivel.round()} s voam '
                          '${pct(NumerosBolsa.fatorCombustivel - 1)} mais rápido; use logo antes de um '
                          'ataque. Alimentos: +${pct(NumerosBolsa.povoPorUso)} do povo em todos os seus '
                          'países, e eles rendem ${pct(NumerosBolsa.rendaAlimento)} mais dinheiro por '
                          '${NumerosBolsa.segundosAlimento.round()} s. Os dois gastam '
                          '${NumerosBolsa.gastoPetroleo} e ${NumerosBolsa.gastoAlimentos} a cada '
                          '${NumerosBolsa.paisesPorUso} países seus e, quando acabam, só dá para usar '
                          'de novo ${NumerosBolsa.esperaUso.round()} s depois. Minérios '
                          '(${NumerosBolsa.gastoMinerios}): a próxima evolução sai '
                          '${pct(NumerosBolsa.descontoMinerios)} mais barata; dá para usar no próprio '
                          'painel de evoluir.',
                    ),
                    _Item(
                      'Encomendas (aba Trocas)',
                      'uma potência com pressa (povo baixo, sob ataque ou juntando para evoluir) paga '
                          '${pct(NumerosBolsa.premioEncomenda)} acima da Bolsa a quem entregar o recurso '
                          'em ${NumerosBolsa.prazoEncomenda.round()} s. Guardar um pouco de cada coisa no '
                          'armazém vale por isso. Mas ela usa o que recebe: você ganha dinheiro e ela '
                          'ganha força.',
                    ),
                    _Item(
                      'Títulos (aba Investir)',
                      'você compra um pedaço de outra potência. Rende só dinheiro: '
                          '${pct(NumerosBolsa.rendaTitulo * 60)} do valor por minuto e vale mais quanto '
                          'mais países ela tiver; se ela encolher, vale menos. Em guerra com ela, para '
                          'tudo; se ela for eliminada, você perde o que pôs. Venda antes do fim.',
                    ),
                    _Item(
                      'Acordo comercial (aba Investir)',
                      'você paga para abrir (o que ele rende em '
                          '${NumerosBolsa.segundosAcordo.round()} s), e você e uma potência que produz '
                          'outra coisa ganham dinheiro por segundo enquanto houver paz; ela também evita '
                          'atacar você. Um ataque ou uma guerra entre vocês rompe o acordo. Para vencer '
                          'é preciso eliminar os rivais: com só 2 ou 3 deles, acordo demais atrasa.',
                    ),
                    const _Item(
                      'Vale a pena?',
                      'sim, mas não ganha a partida sozinho. Nas simulações, de cada 10 partidas, quem '
                          'cuida do Mercado vence perto de 4; quem só evolui, 3; quem só joga aviões, '
                          'entre 2 e 3. Quem compra sem olhar o preço perde dinheiro.',
                    ),
                  ],
                ),
                _Secao(
                  titulo: 'Trocas com as outras potências',
                  icone: Icons.storefront,
                  filhos: [
                    const _P(
                      'Aliado troca tudo: aviões, dinheiro e níveis de Fábrica e Infraestrutura. '
                      'Neutro só troca nível por dinheiro. Em guerra, nada. Educação não se negocia.',
                    ),
                    _P(
                      'Cada item tem um preço de mercado, na linha do alto da janela: avião '
                      '${d(p.valorAviao * p.baseAviao)}; um nível, ${pct(p.baseNivel)} do custo de '
                      'construir o nível que ele vira no país de quem recebe (Fábrica ${d(fab[0])}, '
                      '${d(fab[1])}, ${d(fab[2])}; Infraestrutura ${d(inf[0])}, ${d(inf[1])}, '
                      '${d(inf[2])}). Ex.: com 1 Fábrica no seu país que mais produz, a comprada vira '
                      'o 2º: ${d(fab[1])} × ${_br(p.baseNivel)} = ${d(segundoNoMercado)}. Comprar sai '
                      'mais barato que construir (a linha da proposta mostra quanto custaria), mas '
                      'empilhar não tem desconto.',
                    ),
                    _P(
                      'O preço anda: cada troca mexe até ${pct(p.passoIndice)} (o que se procura '
                      'sobe, o que se oferece desce); proposta que vence sem negócio mexe a metade; e '
                      'o preço volta ao normal (metade do caminho em ${p.meiaVidaIndice.round()} s). '
                      'Limites: avião de ${d(p.valorAviao * p.limitesAviao.$1)} a '
                      '${d(p.valorAviao * p.limitesAviao.$2)}; nível de ${pct(p.limitesNivel.$1)} a '
                      '${pct(p.limitesNivel.$2)} do custo de construir.',
                    ),
                    _P(
                      'A IA aceita se ganhar, pelo valor dela: a fácil quer '
                      '${pct(p.margemMercado.facil)} de lucro, a normal ${pct(p.margemMercado.normal)} '
                      'e a difícil ${pct(p.margemMercado.dificil)}. Avião vale para ela o preço de '
                      'mercado, e ${pct(p.urgenciaAviao)} a mais se ela está sob ataque. Nível, ela só '
                      'compra até o preço de mercado (e se sai mais barato que construir) e só vende '
                      'acima do custo do nível que perde. As IAs também negociam entre si e põem até '
                      '${p.propostasPorIA} propostas cada uma, para quem aceitar: a atacada compra '
                      'aviões, a que tem aviões sobrando vende, a que tem dinheiro compra nível, e a '
                      'apertada (pela dívida, ou atacada e sem caixa) vende nível até '
                      '${pct(p.descontoPressa)} abaixo do preço de mercado de quem aceitar.',
                    ),
                    const _P(
                      'O nível comprado cai no país que o jogo escolhe: a Fábrica no seu país que '
                      'mais produz e não está cheio; a Infraestrutura na sua maior base.',
                    ),
                    const _P(
                      'Aviões trocados voam de verdade, do aliado até o seu país que mais precisa. Se '
                      'esse país cair no caminho, eles seguem para outro país seu. Se a aliança '
                      'acabar no caminho, eles atacam você.',
                    ),
                    const _P(
                      'Os aviões que você dá saem dos seus 2 países com mais aviões, no máximo a '
                      'metade de cada (nenhum fica vazio), nunca de país sob ataque, e só quando a '
                      'troca acontece; a proposta mostra de onde ("Brasil 20 · Argentina 10"). Ao '
                      'montar a sua, o preço se põe sozinho no de mercado (o dinheiro; ou os aviões '
                      'contra um nível); no nível que você vende, no da IA que mais paga. O − e o + '
                      'mudam o preço, até o máximo que uma IA chegaria a pagar. Cada IA aparece pelo '
                      'símbolo: acesa se aceita agora (e o botão vira Trocar agora), apagada com o '
                      'quanto pagaria ou pediria; toque no símbolo para pôr esse preço. O selo diz '
                      'quanto a proposta está melhor ou pior que o mercado, para você.',
                    ),
                    const _P(
                      'A sua proposta tem o preço travado. Se o mercado andar, o botão de ajustar '
                      'põe o preço de agora, com o mesmo prazo. O dinheiro dela fica reservado: não '
                      'se gasta em evolução nem em outra proposta. Os aviões não ficam presos (a '
                      'defesa vem primeiro), mas você não promete mais do que pode dar.',
                    ),
                    _P(
                      'Quando abre: as IAs aceitam propostas desde que começam a jogar (fácil aos '
                      '${Dificuldade.facil.graca.round()} s, normal aos ${Dificuldade.normal.graca.round()} s, '
                      'difícil aos ${Dificuldade.dificil.graca.round()} s) e '
                      'põem as delas a partir dos ${p.inicioPropostasIA.round()} s, quando têm uma '
                      'troca que faça sentido: no começo, a IA atacada comprando aviões (a 1ª costuma '
                      'sair perto dos 40 s; no relógio, o dobro a 0,5×). Troca de aviões só um aliado '
                      'aceita: faça a aliança para pegar.',
                    ),
                    _P(
                      'Depois de uma troca, a mesma IA espera ${p.esperaMercado.round()} s para '
                      'trocar de novo com você. A sua proposta fica ${p.prazoProposta.round()} s na '
                      'mesa, e dá para ter ${p.propostasDoJogador} ao mesmo tempo. Ela sai sozinha, '
                      'com aviso, se você passar a estar sob ataque (a que dá aviões: a defesa vem '
                      'primeiro), se o mercado andar ${pct(p.retiradaMercado)} ou mais contra você ou '
                      'se a dívida levar o dinheiro reservado.',
                    ),
                  ],
                ),
                _Secao(
                  titulo: 'Banco: empréstimo',
                  icone: Icons.account_balance,
                  filhos: [
                    _P(
                      'Toque no dinheiro. Você pega até ${p.minutosDeRenda.round()} min da sua renda e '
                      'devolve ${pct(p.jurosIniciais)} a mais em ${(p.prazoDivida / 60).round()} min. '
                      'Ex.: com renda de \$6/s, pega ${d(pega)} e deve ${d(deve)}.',
                    ),
                    _P(
                      'Guarde uns ${pct(guardar)} da renda até o prazo: com o dinheiro na mão, a '
                      'dívida se paga sozinha.',
                    ),
                    _P(
                      'Com um aberto, dá para pegar um 2º: até '
                      '${(p.minutosDeRendaSegundo * 60).round()} s da renda, a '
                      '${pct(p.jurosSegundo)} (renovando, ${pct(p.jurosSegundo + p.jurosPorRenovacao)} '
                      'e ${pct(p.jurosSegundo + 2 * p.jurosPorRenovacao)}). É caro de propósito: '
                      'nenhuma evolução devolve ${pct(p.jurosSegundo)} do preço em '
                      '${(p.prazoDivida / 60).round()} min, então ele não enriquece ninguém; serve '
                      'para a pressa (segurar um ataque, não perder uma chance).',
                    ),
                    _P(
                      'Sem o dinheiro no prazo, a dívida renova e cresce '
                      '(${pct(p.jurosIniciais + p.jurosPorRenovacao)} na 1ª falta, '
                      '${pct(p.jurosIniciais + 2 * p.jurosPorRenovacao)} na 2ª); a '
                      '${p.faltasFimDeJogo}ª falta termina o jogo.',
                    ),
                    const _P(
                      'Vale cedo e sem ataque a caminho, para comprar antes o que se paga rápido '
                      '(Infraestrutura na base, Fábrica 1, Educação em Potência). Não vale para '
                      'comprar aviões nem quando você está perdendo países: a renda cai, a dívida não.',
                    ),
                  ],
                ),
                _Secao(
                  titulo: 'Um roteiro para começar',
                  icone: Icons.flag_outlined,
                  filhos: [
                    _Item(
                      '1. Primeiros ${Dificuldade.dificil.graca.round()} a ${Dificuldade.facil.graca.round()} s',
                      'as IAs ainda não jogam (fácil ${Dificuldade.facil.graca.round()} s, normal '
                          '${Dificuldade.normal.graca.round()} s, difícil ${Dificuldade.dificil.graca.round()} s): '
                          'pegue países sem dono.',
                    ),
                    _Item(
                      '2. Primeiros ${d(inf.first)}',
                      'Infraestrutura na sua base de ataque.',
                    ),
                    const _Item(
                      '3. Depois',
                      'Fábrica 1 nas 1 ou 2 bases que você mais esvazia (Potência primeiro) e '
                          'Educação 1 numa Potência longe da frente.',
                    ),
                    const _Item(
                      '4. Até o minuto ~5',
                      '2º nível só em Potência segura. Antes de construir, olhe o Mercado: '
                          'comprar de uma IA sai uns 15% mais barato, quando alguma vende.',
                    ),
                    const _Item(
                      '5. Sempre',
                      'não evolua país prestes a apanhar e não deixe país parado em 99 (ataque ou '
                          'venda os aviões).',
                    ),
                    const _Item(
                      '6. Últimos ~3 min',
                      'nada que leve mais que isso para se pagar. O dinheiro vira aviões de aliado.',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "1,3", "1,25", "120": até [casas] casas, com vírgula e sem zero sobrando no fim.
String _br(num v, [int casas = 2]) {
  var s = v.toStringAsFixed(casas);
  if (s.contains('.')) {
    while (s.endsWith('0')) {
      s = s.substring(0, s.length - 1);
    }
    if (s.endsWith('.')) s = s.substring(0, s.length - 1);
  }
  return s.replaceAll('.', ',');
}

class _Secao extends StatelessWidget {
  const _Secao({
    required this.titulo,
    required this.icone,
    required this.filhos,
  });

  final String titulo;
  final IconData icone;
  final List<Widget> filhos;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icone, size: 20, color: const Color(0xFF3F7FD6)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                titulo,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: Cores.texto,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ...filhos,
      ],
    ),
  );
}

class _P extends StatelessWidget {
  const _P(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      texto,
      style: const TextStyle(fontSize: 14, height: 1.35, color: Cores.texto),
    ),
  );
}

class _Item extends StatelessWidget {
  const _Item(this.titulo, this.texto);

  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$titulo: ',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          TextSpan(text: texto),
        ],
      ),
      style: const TextStyle(fontSize: 14, height: 1.35, color: Cores.texto),
    ),
  );
}

class _Tabela extends StatelessWidget {
  const _Tabela({required this.cabecalho, required this.linhas});

  final List<String> cabecalho;
  final List<List<String>> linhas;

  @override
  Widget build(BuildContext context) {
    Widget cel(String s, {bool forte = false, bool primeira = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          child: Text(
            s,
            textAlign: primeira ? TextAlign.left : TextAlign.right,
            style: TextStyle(
              fontSize: 13,
              fontWeight: forte ? FontWeight.w800 : FontWeight.w400,
              color: Cores.texto,
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Table(
        columnWidths: const {0: FlexColumnWidth(1.5)},
        border: const TableBorder(
          horizontalInside: BorderSide(color: Color(0xFFE3E8EF)),
        ),
        children: [
          TableRow(
            decoration: const BoxDecoration(color: Color(0xFFEEF3FA)),
            children: [
              for (var k = 0; k < cabecalho.length; k++)
                cel(cabecalho[k], forte: true, primeira: k == 0),
            ],
          ),
          for (final l in linhas)
            TableRow(
              children: [
                for (var k = 0; k < l.length; k++)
                  cel(l[k], forte: k == 0, primeira: k == 0),
              ],
            ),
        ],
      ),
    );
  }
}
