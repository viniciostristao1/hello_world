---
name: publicar-conquista
description: Publica uma versão nova do Hello World: checagens do PROTOCOLO_VPS, versão sincronizada, docs, push, CI verde, release.sh, conferência do APK e entrega do link direto. Usar ao terminar uma mudança do app ("publica", "manda o APK"). Não usar para mudança só de documentação, skills ou scripts (commit e push, sem versão) nem para republicar tag já publicada.
---

# Publicar — Hello World

Fonte da verdade: `AGENTS.md` §4 e §5, `PROTOCOLO_VPS.md`, `scripts/release.sh`. Se esta skill divergir do AGENTS, vale o AGENTS e a skill é corrigida na hora.

## 0. Portão
- Mudança só de documentação, skills ou scripts: `git add` por caminho, commit e push, sem versão e sem release (a CI só roda com mudança em `app/**`).
- Mudança em `app/**` com o repositório remoto já criado: fecha o ciclo sem pedir (decisão do dono para os apps). Sem o remoto criado: commit local e parar (AGENTS §7).

## 1. Verificar (PROTOCOLO_VPS)
1. `free -h` e `ps aux | grep -Ei "dart|flutter|gradle" | grep -v grep`: nada rodando.
2. Um comando por vez, em `app/`: `flutter analyze lib/ test/` limpo; depois `flutter test --concurrency=1` com a suíte inteira.
3. Mexeu em tela ou no desenho do mapa: prévia em PNG antes de publicar (AGENTS §3).
4. Nunca `flutter build apk` local. Falhou por memória: parar e relatar.

## 2. Versão (nos dois lugares; o `+N` sempre cresce)
- `app/pubspec.yaml` (`X.Y.Z+N`) e `app/lib/util/versao.dart` (`kVersao`). O `versao_test` trava a igualdade.
- `ATUALIZACOES.md` (topo, linguagem para o jogador) e `APRENDIZADOS.md` (topo, nota técnica).

## 3. Commit, push, CI
1. `git add` pelos caminhos do diff; mensagem `vX.Y.Z — resumo`, com a linha de atribuição do ambiente. Nunca adicionar tudo de uma vez (levaria segredo, build ou mudança de outra sessão).
2. `git push`; achar o run: `gh run list -L3 --json databaseId,headSha,status,displayTitle`.
3. `gh run watch <id> --exit-status`. Com a CI vermelha ou em andamento, não cortar release.

## 4. Release e conferência
1. **Antes, confirmar que a CI do commit terminou com sucesso** (`gh run view <id> --json conclusion` = `success`). Nunca encadear `gh run watch ... | tail && release.sh`: o pipe esconde a falha e o `release.sh` publica o APK antigo de `ci-latest` com o nome novo (aconteceu na v0.15.0, por falha passageira de rede do Gradle). Depois do release, conferir que o `sha256sum` do APK novo difere do anterior.
2. `scripts/release.sh vX.Y.Z "nota de uma linha"` (não é idempotente: tag existente pede ordem do dono).
2. `gh release view vX.Y.Z --json assets,isPrerelease`: 2 assets (`hello-world-X.Y.Z.apk` e `hello-world.apk`), `isPrerelease:false`.
3. Link fixo: `curl -sIL` com HTTP 200 e `application/vnd.android.package-archive`.
4. Baixar o `.apk` versionado no scratchpad e abrir como zip (`python3 -I`): `assets/flutter_assets/assets/mundo.json` presente e as ABIs de `lib/` (esperado: universal).

## 5. Estado
`AGENTS.md` §7 com versão, nº de testes, data e pendências; `python3 scripts/guarda_docs.py` imprimindo "ok". Commit e push só de docs.

## 6. Entrega
Terminar com o link direto do `.apk` (o arquivo, não a página de releases), nome, versão (+build), arquitetura e tamanho. Se não deu para gerar o link, dizer isso e o motivo.
