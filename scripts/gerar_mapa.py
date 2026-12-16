#!/usr/bin/env python3
"""Gera app/assets/mundo.json a partir do Natural Earth 50m (países, domínio público).

Uso: python3 -I scripts/gerar_mapa.py <ne_50m_admin_0_countries.geojson> [saida.json]
     python3 -I scripts/gerar_mapa.py <geojson> app/assets/mundo_economia.json --dividir app/assets/mundo.json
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

Países menores que a Bolívia são juntados (`unir`): primeiro ao vizinho com quem mais dividem fronteira;
ilha sem fronteira, ao vizinho mais perto do mesmo continente (até DIST_MAX). O território leva o nome e o
id do maior membro, e "m" lista todos os ids do grupo.

Formato (coordenadas em décimos de unidade, inteiros, para o arquivo ficar pequeno; "cv" = janela de
cada continente, de VISTAS, para o botão Continentes):
  {"v":2,"w":<largura>,"h":<altura>,"cv":{"africa":[x0,y0,x1,y1],...},"t":[{"id":"BRA","n":"Brasil","c":"South America","j":1,
    "a":[x,y],"p":[[x0,y0,x1,y1,...],...]}]}
Com --dividir <mapa de hoje>, os países de DIVISOES saem cortados por meridianos e paralelos (só o mapa
do modo Economia; dono, 16/12/2026; docs/DIVISAO_PAISES_PLANO.md), e o arquivo leva "ar": a maior área
jogável do mapa de hoje, régua dos aviões neutros iniciais (sem ela, as partes menores mudariam os neutros
do mundo todo).
Cada "p" é um anel externo; buracos (lagos, Lesoto dentro da África do Sul) são ignorados de
propósito: o jogo é de áreas grandes, e o buraco do Lesoto é desenhado por cima, como país.
"""
import json
import math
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
# modo economia"; sem Cazaquistão nem Índia/Paquistão). Eixo do corte ('lon' = meridiano, 'lat' =
# paralelo), os valores em ordem crescente e as partes do menor para o maior valor: (id, nome, continente).
# A parte que fica com o id do país mantém o tipo dele e os países juntados (UKR em RUS, por exemplo).
DIVISOES = {
    'RUS': ('lon', [60, 110], [('RUS', 'Rússia Europeia', 'Europe'), ('RUS_SIB', 'Sibéria', 'Asia'),
                                ('RUS_ORI', 'Extremo Oriente', 'Asia')]),
    'USA': ('lon', [-100], [('USA_O', 'EUA Oeste', 'North America'), ('USA', 'EUA Leste', 'North America')]),
    'CAN': ('lat', [60], [('CAN', 'Canadá Sul', 'North America'), ('CAN_N', 'Canadá Norte', 'North America')]),
    'BRA': ('lat', [-10], [('BRA', 'Brasil Sul', 'South America'), ('BRA_N', 'Brasil Norte', 'South America')]),
    'AUS': ('lon', [129], [('AUS_O', 'Austrália Ocidental', 'Oceania'),
                           ('AUS', 'Austrália Oriental', 'Oceania')]),
    'CHN': ('lon', [100], [('CHN_O', 'China Oeste', 'Asia'), ('CHN', 'China Leste', 'Asia')]),
}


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


def corta(anel, k, v):
    """Divide o anel (lon/lat) pela reta coordenada k = v: (lado menor, lado maior), cada um uma lista
    de anéis. Sutherland-Hodgman em cada lado; as "pontes" de ida e volta sobre a reta (anel côncavo
    que cruza a reta várias vezes) somem quebrando as arestas da reta em todos os cruzamentos e
    costurando (`costura`). O ponto do cruzamento é calculado igual para os dois lados."""
    def cruza(a, b):
        p, q = (a, b) if a < b else (b, a)
        s = (v - p[k]) / (q[k] - p[k])
        o = p[1 - k] + s * (q[1 - k] - p[1 - k])
        return (v, o) if k == 0 else (o, v)

    lados = []
    for maior in (False, True):
        def dentro_(p):
            return p[k] >= v if maior else p[k] < v
        out = []
        for i in range(len(anel)):
            a, b = anel[i], anel[(i + 1) % len(anel)]
            if dentro_(a):
                out.append(a)
                if not dentro_(b):
                    out.append(cruza(a, b))
            elif dentro_(b):
                out.append(cruza(a, b))
        if len(out) < 3:
            lados.append([])
            continue
        na_reta = sorted({p[1 - k] for p in out if p[k] == v})
        arestas = []
        for i in range(len(out)):
            a, b = out[i], out[(i + 1) % len(out)]
            if a == b:
                continue
            if a[k] == v and b[k] == v:
                lo, hi = sorted((a[1 - k], b[1 - k]))
                meio = sorted((c for c in na_reta if lo < c < hi), reverse=a[1 - k] > b[1 - k])
                pts = [a] + [((v, c) if k == 0 else (c, v)) for c in meio] + [b]
                arestas += list(zip(pts, pts[1:]))
            else:
                arestas.append((a, b))
        lados.append([orienta(r) for r in costura(arestas) if abs(area(r)) > 1e-9])
    return lados


def densifica(anel, k, v):
    """Põe um ponto a cada grau inteiro nas arestas sobre a reta do corte, para ela seguir a curva da
    projeção; os dois lados ganham os mesmos pontos."""
    out = []
    for i in range(len(anel)):
        a, b = anel[i], anel[(i + 1) % len(anel)]
        out.append(a)
        if a[k] == v and b[k] == v:
            lo, hi = sorted((a[1 - k], b[1 - k]))
            graus = [g for g in range(math.ceil(lo), math.floor(hi) + 1) if lo < g < hi]
            for g in sorted(graus, reverse=a[1 - k] > b[1 - k]):
                out.append((v, float(g)) if k == 0 else (float(g), v))
    return out


def dividir(pais, aneis):
    """Os anéis de um país de DIVISOES repartidos entre as partes, na ordem de DIVISOES."""
    eixo, valores, partes = DIVISOES[pais]
    k = 0 if eixo == 'lon' else 1
    def norm(x):
        # linha de data: Chukotka (lon < 0) é o leste da Rússia; as Aleutas (lon > 0), o oeste dos EUA
        if k == 0 and pais == 'RUS' and x < 0:
            return x + 360
        if k == 0 and pais == 'USA' and x > 0:
            return x - 360
        return x
    por_parte = [[] for _ in partes]
    for r in aneis:
        resto = [r]
        for j, v in enumerate(valores):
            prox = []
            for q in resto:
                cs = [norm(p[k]) for p in q]
                if max(cs) < v:
                    por_parte[j].append(q)
                elif min(cs) >= v:
                    prox.append(q)
                else:
                    abaixo, acima = corta(q, k, v)
                    por_parte[j] += [densifica(x, k, v) for x in abaixo]
                    prox += [densifica(x, k, v) for x in acima]
            resto = prox
        por_parte[-1] += resto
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
            pedacos = zip(DIVISOES[p['ADM0_A3']][2], dividir(p['ADM0_A3'], aneis))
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
