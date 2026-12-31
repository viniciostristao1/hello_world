# Junta as partes de um portão (várias saídas do mede_valor no mesmo arquivo): média dos pontos com o erro.
import re,sys,math,collections
d=collections.OrderedDict()
for l in open(sys.argv[1]):
    m=re.match(r'VAR\|([^|]+)\|vence (\d+)% sai (\d+)% nota (\d+)%(?: \[(-?[\d.]+) ± ([\d.]+); forca (-?[\d.]+) ± ([\d.]+) vs)?.*?dura ([\d.]+)\|lucro (-?\d+).*?prejuízo (\d+)%\) renda (\d+).*?toques/min ([\d.]+)',l)
    if m: d.setdefault(m.group(1),[]).append([float(x) if x else 0 for x in m.groups()[1:]])
for n,v in d.items():
    k=len(v); md=[sum(x[i] for x in v)/k for i in range(12)]
    ep=math.sqrt(sum(x[4]**2 for x in v))/k; ef=math.sqrt(sum(x[6]**2 for x in v))/k
    print(f'{n:28s} vence {md[0]:.0f}% nota {md[2]:.1f} [{md[3]:+.1f} ± {ep:.1f}; forca {md[5]:+.1f} ± {ef:.1f}] dura {md[7]:.1f} lucro {md[8]:.0f} (prejuizo em {md[9]:.0f}%) renda {md[10]:.0f} toques/min {md[11]:.1f} ({k} partes)')
