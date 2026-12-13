# Conquista Mundo

Jogo de conquista de territórios no mapa-múndi inteiro, no estilo do State.io: arraste de um país seu até outro e seus aviões decolam. Flutter, Android, offline.

**Comece por [`AGENTS.md`](AGENTS.md)** (regras, estado e referência). Como o jogo é montado: [`ARQUITETURA.md`](ARQUITETURA.md).

## Rodar e verificar
Na VPS, pelo [`PROTOCOLO_VPS.md`](PROTOCOLO_VPS.md) (um comando por vez):
```bash
cd app
flutter analyze lib/ test/
flutter test --concurrency=1
python3 ../scripts/guarda_docs.py
```
O APK sai só pela CI (`.github/workflows/build-apk.yml`). Estado atual e pendências: §7 do `AGENTS.md`.

## Mapa
`scripts/gerar_mapa.py` gera `app/assets/mundo.json` a partir do Natural Earth 50m (domínio público).
