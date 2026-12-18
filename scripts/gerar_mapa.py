#!/usr/bin/env python3
"""Gera app/assets/mundo.json a partir do Natural Earth 50m (países, domínio público).

Uso: python3 -I scripts/gerar_mapa.py <ne_50m_admin_0_countries.geojson> [saida.json]
     python3 -I scripts/gerar_mapa.py <geojson> app/assets/mundo_economia.json --dividir app/assets/mundo.json \
         --estados <ne_50m_admin_1_states_provinces.geojson>
Fonte: https://github.com/nvkelso/natural-earth-vector (geojson/ne_50m_admin_0_countries.geojson e, para o
mapa do Economia, geojson/ne_50m_admin_1_states_provinces.geojson; baixados na hora, fora do repositório)

O que faz (só biblioteca padrão, para rodar na VPS sem instalar nada):
 1. descarta a Antártida;
 2. projeta lon/lat com a projeção Natural Earth (Šavrič et al.), que distorce menos os polos
    que a Mercator (Rússia e Canadá não viram gigantes);
 3. simplifica cada anel (Douglas-Peucker) e some com ilhotas minúsculas;
 4. escolhe o "âncora" de cada país: o ponto interno mais afastado das bordas, no maior anel
    (é ali que ficam o emblema e a contagem de tropas);
 5. marca como jogável (j=1) o país cujo maior anel passa de MIN_AREA; os pequenos demais
    continuam no desenho, mas sem dono (fundo).

Países menores que a Bolívia são juntados (`unir`): primeiro ao vizinho com quem mais dividem fronteira;
ilha sem fronteira, ao vizinho mais perto do mesmo continente (até DIST_MAX). O território leva o nome e o
id do maior membro, e "m" lista todos os ids do grupo.

Formato (coordenadas em décimos de unidade, inteiros, para o arquivo ficar pequeno; "cv" = janela de
cada continente, de VISTAS, para o botão Continentes):
  {"v":2,"w":<largura>,"h":<altura>,"cv":{"africa":[x0,y0,x1,y1],...},"t":[{"id":"BRA","n":"Brasil","c":"South America","j":1,
    "a":[x,y],"p":[[x0,y0,x1,y1,...],...]}]}
Com --dividir <mapa de hoje>, os países de DIVISOES saem cortados pela fronteira real entre grupos de
estados (só o mapa do modo Economia; dono, 16/12/2026; fronteira real e turvada desde 18/12/2026;
docs/DIVISAO_PAISES_PLANO.md), e o arquivo leva "ar": a maior área
jogável do mapa de hoje, régua dos aviões neutros iniciais (sem ela, as partes menores mudariam os neutros
do mundo todo).
Cada "p" é um anel externo; buracos (lagos, Lesoto dentro da África do Sul) são ignorados de
propósito: o jogo é de áreas grandes, e o buraco do Lesoto é desenhado por cima, como país.
"""
import json
import math
import random
import sys

ESCALA = 330.0       # unidades do mapa por unidade de projeção (largura total ~ 2000)
TOL = 0.9            # tolerância do Douglas-Peucker, em unidades do mapa
MIN_RING = 4.0       # anel com menos área que isto (unidades²) some, exceto o maior do país
PAIS_REFERENCIA = 'BOL'  # país menor que a Bolívia é juntado a um vizinho (dono, 13/12/2026: era o Paraguai; "tamanho da Bolívia pra mais")
DIST_MAX = 450.0     # ilha sem fronteira só se junta a vizinho do mesmo continente a até isto (unidades)
# Janela geográfica de cada continente (lon0, lon1, lat0, lat1) para o botão Continentes do jogo: o
# zoom enquadra esta janela e o desenho em miniatura recorta o mapa nela. Janela, e não a caixa dos
# territórios: a Rússia é "Europa" no Natural Earth mas vai até o Pacífico.
VISTAS = {
    'americaSul': (-82, -34, -56, 13),
    'americaNorte': (-170, -50, 7, 72),  # com a América Central e o Caribe
    'africa': (-20, 52, -36, 38),
    'europa': (-25, 45, 34, 72),
    'oceania': (112, 180, -48, 2),
    'asia': (26, 170, -11, 77),
}
MIN_AREA = 14.0      # maior anel com menos área que isto: país não jogável (pequeno demais para tocar)
# Países grandes divididos no mapa do Economia (dono, 16/12/2026: "os países você pode dividir apenas no
# modo economia"; sem Cazaquistão nem Índia/Paquistão). Desde 18/12/2026 (dono: "quero uma noção de
# realidade, nem que seja simulando fronteira, turvando") o corte segue a fronteira real entre grupos de
# estados do Natural Earth admin-1 (`--estados`), e não mais um meridiano ou paralelo; os trechos retos
# longos (o paralelo 60° do Canadá, as divisas dos EUA, a da Austrália Ocidental) são turvados (`turva`).
# Por país: as partes (id, nome, continente) na ordem dos cortes; o campo do admin-1 que agrupa; os
# grupos de estados de cada parte, menos a última (o resto); e, por corte, como a linha sai do país:
# 'perto' = ponto perto da ponta onde ela começa, 'ini'/'fim' = pontos fora do país (na água ou no
# vizinho) depois de cada ponta, 'saidas' = direção em que cada ponta segue até o fim do mundo.
# A parte que fica com o id do país mantém o tipo dele e os países juntados (UKR em RUS, por exemplo).
DIVISOES = {
    'RUS': ([('RUS', 'Rússia Europeia', 'Europe'), ('RUS_SIB', 'Sibéria', 'Asia'),
             ('RUS_ORI', 'Extremo Oriente', 'Asia')], 'region',
            [{'Central', 'Northwestern', 'Volga'}, {'Urals', 'Siberian'}],
            # Urais: do Mar de Kara (entre a Nova Zembla, europeia, e Yamal, asiática) ao Cazaquistão
            [{'perto': (65, 69), 'ini': [(66.6, 69.9), (67.0, 72.0), (70.0, 75.0), (72.0, 78.0)],
              # no sul, a linha acaba num recorte do Cazaquistão: contorna o leste de Oremburgo (europeu)
              'fim': [(60.6, 52.05), (62.2, 51.6), (62.2, 49.0)],
              'saidas': ('N', 'S')},
             # Sibéria × Extremo Oriente (limite de Krasnoyarsk, Irkutsk e Chita com Sakha e Amur): do Mar
             # de Laptev à China
             # (no norte, o fim da fronteira real atravessa um canal e uma faixa de terra; dali, pela água do
             # golfo de Khatanga, entre a ilha Begichev e a costa)
             {'perto': (111, 74), 'ini': [(110.8, 73.76), (111.3, 73.88), (111.7, 73.86), (112.5, 73.9),
                                          (113.3, 73.95), (114.2, 74.4)],
              'fim': [(122.1, 52.8)], 'saidas': ('N', 'S')}]),
    'USA': ([('USA_O', 'EUA Oeste', 'North America'), ('USA', 'EUA Leste', 'North America')], 'region',
            [{'West'}], [{'perto': (-104, 49), 'ini': [(-104.0, 49.6)], 'fim': [(-106.7, 31.4)], 'saidas': ('N', 'S')}]),
    'CAN': ([('CAN_N', 'Canadá Norte', 'North America'), ('CAN', 'Canadá Sul', 'North America')], 'name',
            [{'Yukon', 'Northwest Territories', 'Nunavut'}],
            # o paralelo 60° vai do Alasca à Baía de Hudson; dali a linha segue pela água, entre as ilhas do
            # norte e o Quebec, até o mar do Labrador
            [{'perto': (-139, 60), 'ini': [(-139.8, 60.1)], 'fim': [(-93.0, 60.6), (-88.0, 61.3), (-82.5, 61.3),
                                                      (-79.0, 61.55), (-78.6, 62.75), (-77.0, 62.85),
                                                      (-74.0, 62.6), (-71.0, 62.15), (-68.0, 61.3),
                                                      (-65.5, 61.0), (-63.0, 61.0), (-58.0, 61.0)],
              'saidas': ('W', 'E')}]),
    'BRA': ([('BRA_N', 'Brasil Norte', 'South America'), ('BRA', 'Brasil Sul', 'South America')], 'name',
            [{'Acre', 'Amapá', 'Amazonas', 'Pará', 'Rondônia', 'Roraima', 'Tocantins', 'Maranhão', 'Piauí',
              'Ceará', 'Rio Grande do Norte', 'Paraíba', 'Pernambuco', 'Alagoas', 'Sergipe', 'Bahia'}],
            [{'perto': (-60.7, -13.7), 'ini': [(-61.2, -14.0)], 'fim': [(-38.5, -18.6)], 'saidas': ('W', 'E')}]),
    'AUS': ([('AUS_O', 'Austrália Ocidental', 'Oceania'), ('AUS', 'Austrália Oriental', 'Oceania')], 'name',
            [{'Western Australia'}], [{'perto': (129, -15), 'ini': [(129.0, -14.0)], 'fim': [(129.0, -32.5)],
                                     'saidas': ('N', 'S')}]),
    'CHN': ([('CHN_O', 'China Oeste', 'Asia'), ('CHN', 'China Leste', 'Asia')], 'name',
            [{'Xinjiang', 'Xizang', 'Qinghai'}], [{'perto': (96.4, 42.7), 'ini': [(96.4, 43.3)], 'fim': [(97.6, 27.9), (96.0, 26.0)],
                                                  'saidas': ('N', 'S')}]),
}
TURVA_MIN = 1.0      # trecho reto da fronteira com mais que isto (graus) é turvado
TURVA_AMP = 0.25     # desvio de cada ponto do meio, em fração do trecho (máx. TURVA_MAX graus)
TURVA_MAX = 0.9
TURVA_PASSO = 0.15   # o turvado para quando o trecho fica menor que isto (graus)
FIM_DO_MUNDO = (-260.0, -89.9, 260.0, 89.9)  # caixa por onde a região do corte se fecha, longe de tudo


def natural_earth(lon, lat):
    lam = math.radians(lon)
    phi = math.radians(lat)
    p2, p4 = phi * phi, phi ** 4
    x = lam * (0.8707 - 0.131979 * p2 + p4 * (-0.013791 + p4 * (0.003971 * p2 - 0.001529 * p4)))
    y = phi * (1.007226 + p2 * (0.015085 + p4 * (-0.044475 + 0.028874 * p2 - 0.005916 * p4)))
    return x * ESCALA, -y * ESCALA   # y para baixo (tela)


def area(r):
    s = 0.0
    for i in range(len(r)):
        x1, y1 = r[i]
        x2, y2 = r[(i + 1) % len(r)]
        s += x1 * y2 - x2 * y1
    return abs(s) / 2


def dp(pts, tol):
    if len(pts) < 3:
        return pts
    (x1, y1), (x2, y2) = pts[0], pts[-1]
    dx, dy = x2 - x1, y2 - y1
    n = math.hypot(dx, dy) or 1e-9
    idx, dmax = 0, 0.0
    for i in range(1, len(pts) - 1):
        d = abs(dy * pts[i][0] - dx * pts[i][1] + x2 * y1 - y2 * x1) / n
        if d > dmax:
            idx, dmax = i, d
    if dmax <= tol:
        return [pts[0], pts[-1]]
    return dp(pts[:idx + 1], tol)[:-1] + dp(pts[idx:], tol)


def simplifica(ring):
    r = ring[:-1] if ring[0] == ring[-1] else ring
    s = dp(r + [r[0]], TOL)[:-1]
    return s if len(s) >= 3 else r


def dentro(r, x, y):
    c = False
    j = len(r) - 1
    for i in range(len(r)):
        xi, yi = r[i]
        xj, yj = r[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            c = not c
        j = i
    return c


def dist_borda(r, x, y):
    m = 1e18
    for i in range(len(r)):
        x1, y1 = r[i]
        x2, y2 = r[(i + 1) % len(r)]
        dx, dy = x2 - x1, y2 - y1
        t = 0.0 if dx == dy == 0 else max(0.0, min(1.0, ((x - x1) * dx + (y - y1) * dy) / (dx * dx + dy * dy)))
        m = min(m, math.hypot(x - (x1 + t * dx), y - (y1 + t * dy)))
    return m


def ancora(r):
    xs = [p[0] for p in r]
    ys = [p[1] for p in r]
    x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
    melhor, bx, by = -1.0, (x0 + x1) / 2, (y0 + y1) / 2
    n = 24
    for i in range(n + 1):
        for j in range(n + 1):
            x = x0 + (x1 - x0) * i / n
            y = y0 + (y1 - y0) * j / n
            if dentro(r, x, y):
                d = dist_borda(r, x, y)
                if d > melhor:
                    melhor, bx, by = d, x, y
    return bx, by


def orienta(r):
    """Anel em sentido anti-horário (lon/lat), sem o ponto de fechamento: vizinhos passam a
    percorrer a fronteira em sentidos opostos, e é isso que permite cancelar a aresta comum."""
    if r[0] == r[-1]:
        r = r[:-1]
    s = sum(r[i][0] * r[(i + 1) % len(r)][1] - r[(i + 1) % len(r)][0] * r[i][1] for i in range(len(r)))
    return r if s > 0 else r[::-1]


def chave(p):
    return (round(p[0] * 1e5), round(p[1] * 1e5))


def unir(aneis):
    """União de anéis vizinhos: arestas percorridas nos dois sentidos (fronteira comum) somem e o
    que sobra é costurado em contornos novos. Anel inteiro dentro de outro (enclave: Lesoto na
    África do Sul, San Marino na Itália) é descartado, senão o contorno dele aparece por dentro."""
    return costura([(r[i], r[(i + 1) % len(r)]) for r in aneis for i in range(len(r))])


def costura(lista):
    """Junta arestas (a, b) em anéis: as percorridas nos dois sentidos somem (fronteira comum)."""
    arestas = {}
    for a, b in lista:
        arestas[(chave(a), chave(b))] = (a, b)
    for k in list(arestas):
        if k in arestas and (k[1], k[0]) in arestas:
            del arestas[k]
            del arestas[(k[1], k[0])]
    saem = {}
    pts = {}
    for (ka, kb), (a, b) in arestas.items():
        saem.setdefault(ka, []).append(kb)
        pts[ka], pts[kb] = a, b
    out = []
    while saem:
        ini = next(iter(saem))
        ring, cur = [pts[ini]], ini
        while True:
            prox = saem.get(cur)
            if not prox:
                break
            nxt = prox.pop()
            if not prox:
                del saem[cur]
            if nxt == ini:
                break
            ring.append(pts[nxt])
            cur = nxt
        if len(ring) >= 3:
            out.append(ring)
    out.sort(key=lambda r: -abs(area(r)))
    return [r for k, r in enumerate(out) if not any(j != k and abs(area(out[j])) > abs(area(r)) and dentro(out[j], *r[0]) for j in range(len(out)))]


def aneis_de(feat):
    g = feat['geometry']
    polys = g['coordinates'] if g['type'] == 'MultiPolygon' else [g['coordinates']]
    return [[tuple(q) for q in poly[0]] for poly in polys]


def fronteira(ga, gb):
    """A fronteira comum entre os estados de ga e os de gb (arestas percorridas em sentidos opostos),
    encadeada; devolve a cadeia mais longa (a fronteira de verdade; sobram pedacinhos no litoral)."""
    de_a = {}
    for f in ga:
        for r in aneis_de(f):
            for i in range(len(r) - 1):
                de_a[(chave(r[i]), chave(r[i + 1]))] = (r[i], r[i + 1])
    comuns = []
    for f in gb:
        for r in aneis_de(f):
            for i in range(len(r) - 1):
                k = (chave(r[i + 1]), chave(r[i]))
                if k in de_a:
                    comuns.append(de_a[k])
    saem = {}
    for p, q in comuns:
        saem.setdefault(chave(p), []).append(q)
    entram = {chave(q) for _, q in comuns}
    cadeias = []
    for ini in [p for p, _ in comuns if chave(p) not in entram]:
        c, k = [ini], chave(ini)
        while saem.get(k):
            q = saem[k].pop()
            c.append(q)
            k = chave(q)
        cadeias.append(c)
    if not cadeias:
        raise SystemExit('fronteira: os dois grupos de estados não se tocam')
    return max(cadeias, key=len)


def turva(linha, rng):
    """Trecho reto longo da fronteira (mais que TURVA_MIN graus depois de simplificar) vira uma linha
    irregular (deslocamento do ponto do meio, recursivo), como um rio ou uma serra; as pontas de cada
    trecho não mudam. O resto da fronteira, que já é irregular, fica como está."""
    base = dp(linha, 0.02)
    out = [base[0]]

    def meio(a, b):
        n = math.dist(a, b)
        if n < TURVA_PASSO:
            return [b]
        d = rng.uniform(-1, 1) * min(TURVA_AMP * n, TURVA_MAX)
        m = ((a[0] + b[0]) / 2 - (b[1] - a[1]) / n * d, (a[1] + b[1]) / 2 + (b[0] - a[0]) / n * d)
        return meio(a, m) + meio(m, b)

    # os pontos de `linha` entre dois pontos da base continuam (detalhe real); só o trecho reto turva
    k = 0
    for a, b in zip(base, base[1:]):
        j = linha.index(b, k)
        if math.dist(a, b) > TURVA_MIN:
            out += meio(a, b)
        else:
            out += linha[k + 1:j + 1]
        k = j
    return out


def ponto_dentro(feats):
    """Um ponto bem dentro do maior estado do grupo (lon/lat)."""
    r = max((r for f in feats for r in aneis_de(f)), key=area)
    return ancora(r)


def regiao(linha, corte, ref_a, ref_b):
    """O polígono do lado da parte a: a linha (com as pontas de fora do país) e, para fechar, cada ponta
    segue reto até a caixa FIM_DO_MUNDO e a caixa é contornada pelo lado em que fica ref_a."""
    x0, y0, x1, y1 = FIM_DO_MUNDO
    pts = list(reversed(corte['ini'])) + linha + corte['fim']

    def sai(p, d):
        return {'N': (p[0], y1), 'S': (p[0], y0), 'W': (x0, p[1]), 'E': (x1, p[1])}[d]

    a, b = sai(pts[0], corte['saidas'][0]), sai(pts[-1], corte['saidas'][1])
    caminho = [a] + pts + [b]

    def pos(p):  # posição no contorno da caixa, sentido anti-horário a partir do canto de baixo à esquerda
        if p[1] == y0:
            return (p[0] - x0) / (x1 - x0)
        if p[0] == x1:
            return 1 + (p[1] - y0) / (y1 - y0)
        if p[1] == y1:
            return 2 + (x1 - p[0]) / (x1 - x0)
        return 3 + (y1 - p[1]) / (y1 - y0)

    cantos = [(0.0, (x0, y0)), (1.0, (x1, y0)), (2.0, (x1, y1)), (3.0, (x0, y1))]
    candidatos = []
    for sentido in (1, -1):
        volta, t, fim = [], pos(b), pos(a)
        if sentido == 1:
            ordem = sorted(cantos, key=lambda c: (c[0] - t) % 4)
            volta = [p for c, p in ordem if 0 < (c - t) % 4 < (fim - t) % 4]
        else:
            ordem = sorted(cantos, key=lambda c: (t - c[0]) % 4)
            volta = [p for c, p in ordem if 0 < (t - c) % 4 < (t - fim) % 4]
        candidatos.append(caminho + volta)
    for r in candidatos:
        if dentro(r, *ref_a) and not dentro(r, *ref_b):
            # um empurrão de centímetros: nenhum ponto do corte cai em cima de um ponto do país
            def mexe(p):
                return (p[0] + 3.1e-7, p[1] + 7.3e-7)
            return orienta([mexe(p) for p in r]), {chave(mexe(p)) for p in pts}
    raise SystemExit('regiao: nenhum lado separa os dois grupos (conferir as saídas do corte)')


def recorta(aneis, reg, da_linha, norm):
    """Os anéis do país (lon/lat) repartidos pela região reg: (dentro, fora). As arestas do país e as da
    região são quebradas em todos os cruzamentos (o mesmo ponto para as duas); dentro = arestas do país
    dentro da região + arestas da região dentro do país; fora = as do país fora + as da região dentro do
    país, ao contrário. Anel sem cruzamento vai inteiro para o lado de um ponto dele (com `norm`, para a
    linha de data). Cruzamento fora da linha do corte (nas saídas ou na caixa) é erro."""
    lados = ([], [])
    caixas = [(min(reg[j][0], reg[(j + 1) % len(reg)][0]), max(reg[j][0], reg[(j + 1) % len(reg)][0]),
               min(reg[j][1], reg[(j + 1) % len(reg)][1]), max(reg[j][1], reg[(j + 1) % len(reg)][1]))
              for j in range(len(reg))]
    for anel in aneis:
        por_p, por_r = {}, {}
        for i in range(len(anel)):
            a, b = anel[i], anel[(i + 1) % len(anel)]
            bx0, bx1, by0, by1 = min(a[0], b[0]), max(a[0], b[0]), min(a[1], b[1]), max(a[1], b[1])
            for j, (cx0, cx1, cy0, cy1) in enumerate(caixas):
                if cx1 < bx0 or cx0 > bx1 or cy1 < by0 or cy0 > by1:
                    continue
                c, d = reg[j], reg[(j + 1) % len(reg)]
                den = (b[0] - a[0]) * (d[1] - c[1]) - (b[1] - a[1]) * (d[0] - c[0])
                if den == 0:
                    continue
                t = ((c[0] - a[0]) * (d[1] - c[1]) - (c[1] - a[1]) * (d[0] - c[0])) / den
                u = ((c[0] - a[0]) * (b[1] - a[1]) - (c[1] - a[1]) * (b[0] - a[0])) / den
                if 0 < t < 1 and 0 < u < 1:
                    if chave(c) not in da_linha or chave(d) not in da_linha:
                        raise SystemExit(f'recorta: a saída do corte cruza o país perto de {c} -> {d}')
                    q = (a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1]))
                    por_p.setdefault(i, []).append((t, q))
                    por_r.setdefault(j, []).append((u, q))
        if not por_p:
            lados[0 if dentro(reg, *norm(anel[0])) else 1].append(anel)
            continue

        def quebra(r, por, outro):
            out = []
            for i in range(len(r)):
                ps = [r[i]] + [q for _, q in sorted(por.get(i, []))] + [r[(i + 1) % len(r)]]
                for u, v in zip(ps, ps[1:]):
                    if chave(u) != chave(v):
                        out.append((u, v, dentro(outro, (u[0] + v[0]) / 2, (u[1] + v[1]) / 2)))
            return out

        ap = quebra(anel, por_p, reg)
        ar = quebra(reg, por_r, anel)
        den = [(u, v) for u, v, x in ap if x] + [(u, v) for u, v, x in ar if x]
        fora = [(u, v) for u, v, x in ap if not x] + [(v, u) for u, v, x in ar if x]
        for k, arestas in enumerate((den, fora)):
            lados[k].extend(orienta(r) for r in costura(arestas) if abs(area(r)) > 1e-9)
    return lados


def dividir(pais, aneis, estados):
    """Os anéis de um país de DIVISOES repartidos entre as partes, na ordem de DIVISOES: cada corte
    separa um grupo de estados do resto, pela fronteira real (turvada nos trechos retos)."""
    partes, campo, grupos, cortes = DIVISOES[pais]
    feats = [f for f in estados if f['properties']['adm0_a3'] == pais]
    rng = random.Random(f'divisa-{pais}')

    def norm(p):
        # linha de data: Chukotka (lon < 0) é o leste da Rússia; as Aleutas (lon > 0), o oeste dos EUA
        if pais == 'RUS' and p[0] < 0:
            return (p[0] + 360, p[1])
        if pais == 'USA' and p[0] > 0:
            return (p[0] - 360, p[1])
        return p

    por_parte, resto, usados = [], aneis, set()
    for grupo, corte in zip(grupos, cortes):
        ga = [f for f in feats if f['properties'][campo] in grupo]
        usados |= grupo
        gb = [f for f in feats if f['properties'][campo] not in usados]
        linha = fronteira(ga, gb)
        if math.dist(linha[-1], corte['perto']) < math.dist(linha[0], corte['perto']):
            linha.reverse()
        reg, da_linha = regiao(turva(linha, rng), corte, ponto_dentro(ga), ponto_dentro(gb))
        dentro_, resto = recorta(resto, reg, da_linha, norm)
        por_parte.append(dentro_)
    por_parte.append(resto)
    return por_parte


def area_ref(caminho):
    """Maior área jogável do mapa [caminho], como o jogo calcula (`Territorio.area`: o 1º anel)."""
    d = json.load(open(caminho, encoding='utf-8'))
    def a(p):
        r = [(p[i] / 10, p[i + 1] / 10) for i in range(0, len(p), 2)]
        return area(r)
    return max(a(c['p'][0]) for c in d['t'] if c['j'])


def main():
    args = sys.argv[1:]
    ref = None
    if '--dividir' in args:
        i = args.index('--dividir')
        ref = args[i + 1]
        del args[i:i + 2]
    estados = None
    if '--estados' in args:
        i = args.index('--estados')
        estados = json.load(open(args[i + 1], encoding='utf-8'))['features']
        del args[i:i + 2]
    if ref and not estados:
        raise SystemExit('--dividir pede --estados <ne_50m_admin_1_states_provinces.geojson>')
    src = args[0]
    out = args[1] if len(args) > 1 else 'app/assets/mundo.json'
    feats = json.load(open(src, encoding='utf-8'))['features']
    cs = []
    for f in feats:
        p = f['properties']
        if p['ADM0_A3'] == 'ATA':
            continue
        g = f['geometry']
        polys = g['coordinates'] if g['type'] == 'MultiPolygon' else [g['coordinates']]
        aneis = [orienta([tuple(q) for q in poly[0]]) for poly in polys]
        if ref and p['ADM0_A3'] in DIVISOES:
            pedacos = zip(DIVISOES[p['ADM0_A3']][0], dividir(p['ADM0_A3'], aneis, estados))
        else:
            pedacos = [((p['ADM0_A3'], p.get('NAME_PT') or p['NAME'], p['CONTINENT']), aneis)]
        for (cid, nome, cont), aneis in pedacos:
            proj = [[natural_earth(*q) for q in r] for r in aneis]
            areas = sorted((area(r) for r in proj), reverse=True)
            maior = max(proj, key=area)
            xs, ys = [q[0] for q in maior], [q[1] for q in maior]
            cs.append({'id': cid, 'n': nome, 'c': cont,
                       'aneis': aneis, 'area': sum(areas), 'maior': areas[0],
                       'centro': ((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2)})
    por_id = {c['id']: k for k, c in enumerate(cs)}
    limite = cs[por_id[PAIS_REFERENCIA]]['area']

    # fronteiras: quantos vértices dois países compartilham
    donos = {}
    for k, c in enumerate(cs):
        for r in c['aneis']:
            for q in r:
                donos.setdefault(chave(q), set()).add(k)
    adj = {}
    for ks in donos.values():
        if len(ks) > 1:
            for a in ks:
                for b in ks:
                    if a != b:
                        adj.setdefault(a, {}).setdefault(b, 0)
                        adj[a][b] += 1

    grupos = {k: {'ids': [k], 'area': c['area'], 'maior': c['maior']} for k, c in enumerate(cs)}
    de = {k: k for k in grupos}
    fixos = set()
    while True:
        cand = [g for g in grupos if g not in fixos and grupos[g]['area'] < limite]
        if not cand:
            break
        g = min(cand, key=lambda k: grupos[k]['area'])
        soma = {}
        for a in grupos[g]['ids']:
            for b, n in adj.get(a, {}).items():
                if de[b] != g:
                    soma[de[b]] = soma.get(de[b], 0) + n
        if soma:
            h = max(soma, key=soma.get)
        else:
            if grupos[g]['maior'] < MIN_AREA:
                fixos.add(g)  # ilhotas sem vizinho: só desenho
                continue
            cont = cs[g]['c']
            ops = sorted((math.dist(cs[g]['centro'], cs[h]['centro']), h) for h in grupos
                         if h != g and cs[h]['c'] == cont and grupos[h]['maior'] >= MIN_AREA)
            if not ops or ops[0][0] > DIST_MAX:
                fixos.add(g)  # ilha longe de tudo: fica sozinha
                continue
            h = ops[0][1]
        # o nome e o centro do grupo são os do maior membro
        principal = max(grupos[g]['ids'] + grupos[h]['ids'], key=lambda k: cs[k]['area'])
        grupos[h]['ids'] += grupos[g]['ids']
        grupos[h]['area'] += grupos[g]['area']
        grupos[h]['maior'] = max(grupos[h]['maior'], grupos[g]['maior'])
        grupos[h]['principal'] = principal
        for k in grupos[g]['ids']:
            de[k] = h
        del grupos[g]
        fixos.discard(h)

    brutos = []
    for g, d in grupos.items():
        ids = d['ids']
        principal = d.get('principal', ids[0])
        aneis = unir([r for k in ids for r in cs[k]['aneis']]) if len(ids) > 1 else cs[ids[0]]['aneis']
        aneis = [simplifica([natural_earth(*q) for q in r]) for r in aneis]
        aneis.sort(key=area, reverse=True)
        maior = aneis[0]
        aneis = [maior] + [r for r in aneis[1:] if area(r) >= MIN_RING]
        brutos.append({'id': cs[principal]['id'], 'n': cs[principal]['n'], 'c': cs[principal]['c'],
                       'm': sorted(cs[k]['id'] for k in ids), 'ring': aneis, 'area': area(maior), 'total': d['area']})
    xs = [x for c in brutos for r in c['ring'] for x, _ in r]
    ys = [y for c in brutos for r in c['ring'] for _, y in r]
    x0, y0 = min(xs), min(ys)
    t = []
    for c in brutos:
        ax, ay = ancora(c['ring'][0])
        t.append({
            'id': c['id'], 'n': c['n'], 'c': c['c'], 'j': 1 if c['area'] >= MIN_AREA and (len(c['m']) > 1 or c['total'] >= limite * 0.25) else 0, 'm': c['m'],
            'a': [round((ax - x0) * 10), round((ay - y0) * 10)],
            'p': [[round(v * 10) for x, y in r for v in (x - x0, y - y0)] for r in c['ring']],
        })
    t.sort(key=lambda c: c['id'])
    cv = {}
    for nome, (lo0, lo1, la0, la1) in VISTAS.items():
        amostras = [natural_earth(lo0 + (lo1 - lo0) * i / 20, la0 + (la1 - la0) * j / 20)
                    for i in range(21) for j in range(21)]
        px = [q[0] - x0 for q in amostras]
        py = [q[1] - y0 for q in amostras]
        cv[nome] = [round(min(px) * 10), round(min(py) * 10), round(max(px) * 10), round(max(py) * 10)]
    dados = {'v': 2, 'w': round((max(xs) - x0) * 10), 'h': round((max(ys) - y0) * 10), 'cv': cv, 't': t}
    if ref:
        dados['ar'] = round(area_ref(ref), 2)
    with open(out, 'w', encoding='utf-8') as fh:
        json.dump(dados, fh, ensure_ascii=False, separators=(',', ':'))
    print(f'{len(t)} territórios, {sum(c["j"] for c in t)} jogáveis, {dados["w"]}x{dados["h"]}, '
          f'{sum(len(c["p"]) for c in t)} anéis, {len(open(out, "rb").read()) // 1024} KB -> {out}')
    for c in t:
        if len(c['m']) > 1 and c['j']:
            print('  junta:', c['n'], '<-', ', '.join(c['m']))


main()
