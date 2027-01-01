"""Prepara a cópia das regras do jogo para compilar sem o Flutter (chamado pelo roda.sh)."""
import glob
import re
import sys

R = sys.argv[1] + '/src'
for f in glob.glob(R + '/**/*.dart', recursive=True):
    if f.endswith('/ui.dart'):
        continue
    s = open(f).read()
    fundo = '../' if f.count('/') - R.count('/') == 2 else ''
    s = re.sub(r"import 'dart:ui'[^;]*;", f"import '{fundo}ui.dart';", s)
    s = re.sub(r"import 'package:flutter/(foundation|services|material|widgets|painting)\.dart'[^;]*;", '', s)
    s = re.sub(r"import 'package:flutter_test/flutter_test\.dart';", '', s)
    s = s.replace('package:conquista_mundo/', fundo).replace('@visibleForTesting', '')
    open(f, 'w').write(s)

# os números da Bolsa viram variáveis, para o simulador trocar sem compilar de novo
f = R + '/game/bolsa.dart'
s = open(f).read()
troca = []
for n in re.findall(r'static const (\w+) = [\d./ ]+;', s):
    if n in ('intervalo', 'amostras', 'maxNegocios', 'lote', 'loteAcoes'):
        continue
    m = re.search(r'static const ' + n + r' = ([\d./ ]+);', s)
    t = 'double' if '.' in m.group(1) else 'int'
    s = s.replace(m.group(0), f'static {t} {n} = {m.group(1)};')
    troca.append((t, n))
open(f, 'w').write(s)
casos = '\n'.join(
    f"      case '{n}': NumerosBolsa.{n} = double.parse(v){'.round()' if t == 'int' else ''};"
    for t, n in troca)
open(R + '/sim/mudar.dart', 'w').write(
    "import '../game/partida.dart';\n\nvoid mudar(String p) {\n"
    "  for (final x in p.split(';').where((x) => x.isNotEmpty)) {\n"
    "    final [n, v] = x.split('=');\n    switch (n) {\n" + casos +
    "\n      default: throw n;\n    }\n  }\n}\n")

# do simulador do valor fica só a lista de jeitos; o main dele é teste do Flutter
f = R + '/sim/mercado_valor_sim.dart'
s = open(f).read()
open(f, 'w').write(s[:s.index('void main()')])
