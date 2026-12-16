import 'package:conquista_mundo/game/partida.dart';
import 'package:conquista_mundo/models/continente.dart';
import 'package:conquista_mundo/models/mundo.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ajuda.dart';

void main() {
  final mundo = carregarMundoDeTeste();

  test(
    'o mapa tem o mundo todo, com países pequenos juntados: ids únicos, continentes',
    () {
      expect(mundo.jogaveis.length, inInclusiveRange(25, 60));
      expect(
        mundo.territorios.map((t) => t.id).toSet().length,
        mundo.territorios.length,
      );
      for (final id in [
        'BRA',
        'USA',
        'RUS',
        'CHN',
        'AUS',
        'ZAF',
        'EGY',
        'IND',
      ]) {
        expect(mundo.indiceDe(id), isNotNull, reason: id);
        expect(
          mundo.territorios[mundo.indiceDe(id)!].jogavel,
          isTrue,
          reason: id,
        );
      }
      final continentes = mundo.territorios.map((t) => t.continente).toSet();
      expect(
        continentes,
        containsAll([
          'Africa',
          'Asia',
          'Europe',
          'North America',
          'South America',
          'Oceania',
        ]),
      );
      expect(
        mundo.territorios.any((t) => t.id == 'ATA'),
        isFalse,
        reason: 'sem Antártida',
      );
    },
  );

  test('a âncora de todo território jogável está dentro do próprio país', () {
    final fora = [
      for (final i in mundo.jogaveis)
        if (!mundo.territorios[i].contem(mundo.territorios[i].ancora))
          mundo.territorios[i].id,
    ];
    expect(fora, isEmpty);
  });

  test(
    'ondeToca acerta o país certo, o pequeno vence o grande e o oceano não é nada',
    () {
      final bra = idx(mundo, 'BRA');
      expect(mundo.ondeToca(mundo.territorios[bra].ancora), bra);
      expect(mundo.ondeToca(const Offset(5, 5)), isNull);
      // perto de um país pequeno, a tolerância acha a âncora
      final perto = mundo.territorios[bra].ancora + const Offset(2, 2);
      expect(mundo.ondeToca(perto, tolerancia: 10), bra);
    },
  );

  test(
    'países menores que a Bolívia foram juntados ao vizinho (os membros apontam para o grupo)',
    () {
      final bol = mundo.territorios[idx(mundo, 'BOL')].area;
      expect(
        idx(mundo, 'LSO'),
        idx(mundo, 'ZAF'),
        reason: 'Lesoto virou parte da África do Sul',
      );
      expect(idx(mundo, 'LUX'), idx(mundo, 'FRA'));
      expect(idx(mundo, 'URY'), idx(mundo, 'BRA'));
      expect(
        mundo.territorios[idx(mundo, 'ZAF')].membros,
        containsAll(['ZAF', 'LSO', 'SWZ']),
      );
      expect(
        idx(mundo, 'PRY'),
        idx(mundo, 'BRA'),
        reason: 'o Paraguai (menor que a Bolívia) entrou no grupo do Brasil',
      );
      // quem ficou sozinho é do tamanho da Bolívia para cima (a área do maior anel, ~da Bolívia)
      for (final i in mundo.jogaveis) {
        final t = mundo.territorios[i];
        if (t.membros.length == 1) {
          expect(
            t.area,
            greaterThanOrEqualTo(bol * 0.85),
            reason: '${t.id} é menor que a Bolívia e não foi juntado',
          );
        }
      }
    },
  );

  test(
    'a união some com as fronteiras de dentro: nenhum anel fica dentro do maior do mesmo território',
    () {
      for (final t in mundo.territorios) {
        for (final r in t.aneis.skip(1)) {
          final dentro = Territorio(
            indice: 0,
            id: 'x',
            nome: 'x',
            continente: 'x',
            jogavel: true,
            ancora: r.first,
            aneis: [t.aneis.first],
          );
          expect(
            dentro.contem(r.first),
            isFalse,
            reason: '${t.id} tem enclave desenhado por dentro',
          );
        }
      }
    },
  );

  test(
    'cada continente tem a sua janela no mapa, e os países conhecidos caem na janela certa',
    () {
      for (final c in Continente.values) {
        final v = mundo.vistas[c]!;
        expect(v.width, greaterThan(200), reason: c.nome);
        expect(v.height, greaterThan(200), reason: c.nome);
      }
      bool dentro(String id, Continente c) =>
          mundo.vistas[c]!.contains(mundo.territorios[idx(mundo, id)].ancora);
      const certos = {
        Continente.americaSul: [
          'BRA',
          'ARG',
          'PER',
          'COL',
          'CHL',
          'BOL',
          'VEN',
        ],
        Continente.americaNorte: ['USA', 'CAN', 'MEX', 'NIC', 'CUB'],
        Continente.africa: [
          'EGY',
          'NGA',
          'ZAF',
          'COD',
          'DZA',
          'ETH',
          'SDN',
          'MDG',
          'AGO',
        ],
        Continente.europa: ['FRA', 'DEU', 'POL', 'ESP', 'GBR', 'SWE', 'NOR'],
        Continente.oceania: ['AUS', 'PNG', 'NZL', 'IDN'],
        Continente.asia: [
          'IND',
          'CHN',
          'SAU',
          'KAZ',
          'IRN',
          'TUR',
          'JPN',
          'MNG',
          'RUS',
          'AFG',
        ],
      };
      certos.forEach((c, ids) {
        for (final id in ids) {
          final i = mundo.indiceDe(id);
          if (i == null) continue;
          expect(
            dentro(id, c),
            isTrue,
            reason: '$id deveria estar na janela de ${c.nome}',
          );
        }
      });
      expect(
        dentro('RUS', Continente.europa),
        isFalse,
        reason: 'a Rússia é Ásia no zoom: o território dela vai até o Pacífico',
      );
    },
  );

  group('mapa dividido do Economia (v0.27.0, docs/DIVISAO_PAISES_PLANO.md)', () {
    final eco = carregarMundoEconomiaDeTeste();
    const partes = {
      'RUS': 'Rússia Europeia',
      'RUS_SIB': 'Sibéria',
      'RUS_ORI': 'Extremo Oriente',
      'USA': 'EUA Leste',
      'USA_O': 'EUA Oeste',
      'CAN': 'Canadá Sul',
      'CAN_N': 'Canadá Norte',
      'BRA': 'Brasil Sul',
      'BRA_N': 'Brasil Norte',
      'AUS': 'Austrália Oriental',
      'AUS_O': 'Austrália Ocidental',
      'CHN': 'China Leste',
      'CHN_O': 'China Oeste',
    };

    test(
      '44 jogáveis: as 13 partes, cada uma maior que a Bolívia e com a âncora dentro',
      () {
        expect(eco.territorios, hasLength(mundo.territorios.length + 7));
        expect(eco.jogaveis, hasLength(44));
        final bol = eco.territorios[idx(eco, 'BOL')].area;
        for (final MapEntry(key: id, value: nome) in partes.entries) {
          final t = eco.territorios.firstWhere((x) => x.id == id);
          expect(t.nome, nome, reason: id);
          expect(t.jogavel, isTrue, reason: id);
          expect(t.area, greaterThan(bol), reason: id);
          expect(t.contem(t.ancora), isTrue, reason: id);
        }
        // os outros países são os mesmos do mapa de hoje
        for (final t in mundo.territorios) {
          if (partes.containsKey(t.id)) continue;
          final e = eco.territorios.firstWhere((x) => x.id == t.id);
          expect(e.membros, t.membros, reason: t.id);
          expect(e.area, closeTo(t.area, 1e-6), reason: t.id);
        }
      },
    );

    test('os países juntados ficam com a parte certa', () {
      expect(eco.territorios[idx(eco, 'UKR')].id, 'RUS');
      expect(eco.territorios[idx(eco, 'GEO')].id, 'RUS');
      expect(eco.territorios[idx(eco, 'VEN')].id, 'BRA_N');
      expect(eco.territorios[idx(eco, 'URY')].id, 'BRA');
      expect(eco.territorios[idx(eco, 'JPN')].id, 'CHN');
      expect(eco.territorios[idx(eco, 'NZL')].id, 'AUS');
    });

    test('a régua dos neutros é a do mapa de hoje, e a assinatura é outra', () {
      expect(eco.areaRef, closeTo(mundo.areaMax, 0.01));
      expect(mundo.areaRef, mundo.areaMax);
      expect(eco.areaMax, lessThan(mundo.areaMax / 2));
      expect(Partida.assinaturaDe(eco), isNot(Partida.assinaturaDe(mundo)));
    });

    test(
      'a parte vizinha encosta pelo corte (mesmos pontos dos dois lados)',
      () {
        Set<Offset> pontos(String id) => {
          for (final r in eco.territorios.firstWhere((x) => x.id == id).aneis)
            ...r,
        };
        for (final (a, b) in [
          ('RUS', 'RUS_SIB'),
          ('RUS_SIB', 'RUS_ORI'),
          ('USA', 'USA_O'),
          ('CAN', 'CAN_N'),
          ('BRA', 'BRA_N'),
          ('AUS', 'AUS_O'),
          ('CHN', 'CHN_O'),
        ]) {
          expect(
            pontos(a).intersection(pontos(b)).length,
            greaterThanOrEqualTo(2),
            reason: '$a e $b',
          );
        }
      },
    );
  });
}
