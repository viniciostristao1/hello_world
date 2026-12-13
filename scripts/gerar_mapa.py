#!/usr/bin/env python3
"""Gera app/assets/mundo.json a partir do Natural Earth 50m (países, domínio público).

Uso: python3 -I scripts/gerar_mapa.py <ne_50m_admin_0_countries.geojson> [saida.json]
Fonte: https://github.com/nvkelso/natural-earth-vector (geojson/ne_50m_admin_0_countries.geojson)

O que faz (só biblioteca padrão, para rodar na VPS sem instalar nada):
 1. descarta a Antártida;
 2. projeta lon/lat com a projeção Natural Earth (Šavrič et al.), que distorce menos os polos
    que a Mercator (Rússia e Canadá não viram gigantes);
 3. simplifica cada anel (Douglas-Peucker) e some com ilhotas minúsculas;
 4. escolhe o "âncora" de cada país: o ponto interno mais afastado das bordas, no maior anel
    (é ali que ficam o emblema e a contagem de tropas);
 5. marca como jogável (j=1) o país cujo maior anel passa de MIN_AREA; os pequenos demais
    continuam no desenho, mas sem dono (fundo).

Formato (coordenadas em décimos de unidade, inteiros, para o arquivo ficar pequeno):
  {"v":1,"w":<largura>,"h":<altura>,"t":[{"id":"BRA","n":"Brasil","c":"South America","j":1,
    "a":[x,y],"p":[[x0,y0,x1,y1,...],...]}]}
Cada "p" é um anel externo; buracos (lagos, Lesoto dentro da África do Sul) são ignorados de
propósito: o jogo é de áreas grandes, e o buraco do Lesoto é desenhado por cima, como país.
"""
import json
import math
import sys

ESCALA = 330.0       # unidades do mapa por unidade de projeção (largura total ~ 2000)
TOL = 0.9            # tolerância do Douglas-Peucker, em unidades do mapa
MIN_RING = 4.0       # anel com menos área que isto (unidades²) some, exceto o maior do país
MIN_AREA = 14.0      # maior anel com menos área que isto: país não jogável (pequeno demais para tocar)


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


def main():
    src = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else 'app/assets/mundo.json'
    feats = json.load(open(src, encoding='utf-8'))['features']
    paises = []
    for f in feats:
        p = f['properties']
        if p['ADM0_A3'] == 'ATA':
            continue
        g = f['geometry']
        polys = g['coordinates'] if g['type'] == 'MultiPolygon' else [g['coordinates']]
        aneis = []
        for poly in polys:
            ring = [natural_earth(lon, lat) for lon, lat in poly[0]]
            aneis.append(simplifica(ring))
        aneis.sort(key=area, reverse=True)
        maior = aneis[0]
        aneis = [maior] + [r for r in aneis[1:] if area(r) >= MIN_RING]
        paises.append({'id': p['ADM0_A3'], 'n': p.get('NAME_PT') or p['NAME'], 'c': p['CONTINENT'],
                       'ring': aneis, 'area': area(maior)})
    xs = [x for c in paises for r in c['ring'] for x, _ in r]
    ys = [y for c in paises for r in c['ring'] for _, y in r]
    x0, y0 = min(xs), min(ys)
    t = []
    for c in paises:
        ax, ay = ancora(c['ring'][0])
        t.append({
            'id': c['id'], 'n': c['n'], 'c': c['c'], 'j': 1 if c['area'] >= MIN_AREA else 0,
            'a': [round((ax - x0) * 10), round((ay - y0) * 10)],
            'p': [[round(v * 10) for x, y in r for v in (x - x0, y - y0)] for r in c['ring']],
        })
    t.sort(key=lambda c: c['id'])
    dados = {'v': 1, 'w': round((max(xs) - x0) * 10), 'h': round((max(ys) - y0) * 10), 't': t}
    with open(out, 'w', encoding='utf-8') as fh:
        json.dump(dados, fh, ensure_ascii=False, separators=(',', ':'))
    print(f'{len(t)} países, {sum(c["j"] for c in t)} jogáveis, {dados["w"]}x{dados["h"]}, '
          f'{sum(len(c["p"]) for c in t)} anéis, {len(open(out, "rb").read()) // 1024} KB -> {out}')


main()
