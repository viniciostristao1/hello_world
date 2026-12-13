# PROTOCOLO_VPS.md — rodar verificação sem derrubar a VPS

A VPS tem 3,9 GB de RAM e é dividida com o robô do trading (dinheiro real) e as sessões de IA. Um `flutter analyze` com memória curta já levou o `systemd-oomd` a matar as sessões. Vale para qualquer agente.

1. **Antes de comando pesado:** `free -h` (meta: ~2 GB livres, com a ressalva de que a VPS costuma estar com ~1,7 GB) e `ps aux | grep -Ei "dart|flutter|gradle" | grep -v grep` (nada rodando). Só encerre processo órfão desta sessão, um por vez, e relate. Nunca `killall`, nunca mexa em processo alheio.
2. **Um comando por vez.** Nunca dois `flutter` juntos. Testes com `--concurrency=1`.
3. **Em segundo plano, com log**, para sobreviver a uma queda da conversa:
   ```bash
   cd /root/conquista_mundo/app
   nohup /root/flutter/bin/flutter analyze lib/ test/ > /tmp/cm-analyze.log 2>&1 &
   nohup /root/flutter/bin/flutter test --concurrency=1 > /tmp/cm-test.log 2>&1 &   # só depois do analyze terminar
   ```
4. **Nunca `flutter build apk` local.** O APK sai só pela CI (AGENTS §4).
5. Faltou memória (OOM, `dart` morto): parar e relatar antes de tentar de novo.
6. **Prévia em PNG** (`test/_previa_*.dart`, temporário): uma captura por processo; apagar o teste no fim (AGENTS §3).
