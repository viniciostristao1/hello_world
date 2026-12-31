#!/bin/bash
# Simulador rápido do Mercado: compila as regras do jogo sem o Flutter (~0,15 s de CPU por partida, umas
# 5 vezes mais rápido que o `flutter test`). Não é teste de regra. Uso, na raiz do projeto:
#   scripts/sim_rapida/roda.sh compila
#   scripts/sim_rapida/roda.sh vivo  "<numeros>" <partidas> [rivais]
#       concentração, preços, descobertas, empresas e tempo de encher o armazém
#   scripts/sim_rapida/roda.sh valor "<numeros>" <jeitos> <partidas> [rivais] [1ª semente] [nivel]
#       quem vence: os jeitos do mercado_valor_sim.dart contra quem só evolui
# <numeros> troca os de NumerosBolsa sem compilar de novo: "aVenda=800;elasticidade=5" ("" = os do jogo).
# Portão: 6 vezes 40 partidas, mudando a semente (1, 41, 81...), num arquivo só, e junta.py nesse arquivo.
RAIZ=$(cd "$(dirname "$0")/../.." && pwd); AQUI=$RAIZ/scripts/sim_rapida; A=$RAIZ/app; R=${SAIDA:-/tmp/hello_sim}
DART=${DART:-/root/flutter/bin/cache/dart-sdk/bin/dart}
qual=${1:-}; shift
case "$qual" in
  compila)
    mkdir -p "$R/src/game" "$R/src/models" "$R/src/sim"; ln -sfn "$A/assets" "$R/assets"
    cp "$A"/lib/game/*.dart "$R/src/game/"; cp "$A"/lib/models/{mundo,continente}.dart "$R/src/models/"
    cp "$A/test/ajuda.dart" "$AQUI/ui.dart" "$R/src/"
    cp "$A"/test/sim/{robo_mercado,mercado_valor_sim}.dart "$AQUI"/mede_*.dart "$R/src/sim/"
    python3 -I "$AQUI/prepara.py" "$R" || exit 1
    for f in mede_valor mede_vivo; do nice -n 19 "$DART" compile exe "$R/src/sim/$f.dart" -o "$R/$f" | grep -v '^Generated'; done
    [ -x "$R/mede_valor" ] && [ -x "$R/mede_vivo" ] && echo "pronto: $R" ;;
  vivo | valor)
    [ -x "$R/mede_$qual" ] || { echo "falta: $0 compila"; exit 1; }
    cd "$R" && nice -n 19 "./mede_$qual" "$@" ;;
  *) echo "uso: $0 compila | vivo | valor (no começo deste arquivo)"; exit 1 ;;
esac
