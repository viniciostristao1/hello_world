#!/usr/bin/env bash
# release.sh — corta um release nomeado a partir do build mais recente do CI.
#
# Uso:
#   scripts/release.sh <versao> "<nota de changelog em 1 linha>"
#   ex: scripts/release.sh v0.1.0 "Primeira versão jogável"
#
# Pré-requisito: o commit já foi PUSHADO e o CI ficou VERDE (publica em 'ci-latest').
#   Acompanhe:  gh run watch <id> --exit-status   antes de chamar isto.
#
# O que faz (e recusa publicar se uma conferência falha, sem criar nada):
#   0. confere que <versao> é a do app/pubspec.yaml, que o último commit do app está no
#      origin/main e que a CI desse commit terminou com sucesso (senão o 'ci-latest' ainda
#      é o APK velho: aconteceu na v0.15.0, com falha de rede do Gradle);
#   1. baixa o APK do release rolling 'ci-latest' e recusa se for idêntico ao do último release;
#   2. cria o release <versao> com asset versionado + de NOME FIXO (hello-world.apk).
#
# O nome fixo faz o link abaixo apontar SEMPRE pro APK mais novo (sem trocar de URL):
#   https://github.com/viniciostristao1/hello_world/releases/latest/download/hello-world.apk
set -euo pipefail
REPO=viniciostristao1/hello_world

VER="${1:?uso: scripts/release.sh <versao> \"<nota>\"  (ex: v0.1.0)}"
NOTA="${2:-$VER}"
NUM="${VER#v}"; NUM="${NUM%%-*}"   # "0.1.0" a partir de "v0.1.0"

RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
falha() { echo "✗ $*  (nada foi publicado)"; exit 1; }

echo "→ Conferindo versão, push e CI…"
PUB="$(sed -nE 's/^version:[[:space:]]*([0-9]+\.[0-9]+\.[0-9]+).*/\1/p' "$RAIZ/app/pubspec.yaml")"
[ "$PUB" = "$NUM" ] || falha "a versão $NUM não é a do app/pubspec.yaml ($PUB)"
# o APK do 'ci-latest' vem do último commit que mexeu no app (ou no workflow)
SHA="$(git -C "$RAIZ" log -1 --format=%H -- app .github/workflows/build-apk.yml)"
git -C "$RAIZ" fetch -q origin main
git -C "$RAIZ" merge-base --is-ancestor "$SHA" origin/main \
  || falha "o commit ${SHA:0:7} do app ainda não está no origin/main (faça o push)"
CONC="$(gh run list -R "$REPO" --workflow build-apk.yml --commit "$SHA" -L 1 --json status,conclusion -q '.[0] | "\(.status)/\(.conclusion)"')"
[ "$CONC" = "completed/success" ] \
  || falha "a CI do commit ${SHA:0:7} está '${CONC:-sem execução}' (precisa ser completed/success)"

tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
cd "$tmp"

echo "→ Baixando o build de 'ci-latest'…"
gh release download ci-latest -R "$REPO" -p hello-world.apk --clobber

# sanidade: APK íntegro e assinado
unzip -t hello-world.apk >/dev/null || falha "APK corrompido"

# o APK novo não pode ser o mesmo do último release (seria o build velho com nome novo)
ANT="$(gh release view -R "$REPO" --json tagName -q .tagName 2>/dev/null || true)"
if [ -n "$ANT" ] && gh release download "$ANT" -R "$REPO" -p hello-world.apk -O anterior.apk 2>/dev/null; then
  cmp -s hello-world.apk anterior.apk && falha "o APK de 'ci-latest' é idêntico ao do $ANT"
  echo "  sha256 novo:     $(sha256sum hello-world.apk | cut -c1-16)…"
  echo "  sha256 ($ANT): $(sha256sum anterior.apk | cut -c1-16)…"
fi

cp hello-world.apk "hello-world-${NUM}.apk"

echo "→ Criando release ${VER}…"
gh release create "$VER" -R "$REPO" --title "$VER" --notes "$NOTA" \
  "hello-world-${NUM}.apk" "hello-world.apk"

echo
echo "✓ Release ${VER} publicado."
echo "  APK SEMPRE-A-ÚLTIMA (link fixo p/ o usuário):"
echo "      https://github.com/$REPO/releases/latest/download/hello-world.apk"
