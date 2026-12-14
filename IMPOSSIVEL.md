# IMPOSSIVEL.md — o que se tentou e não deu certo

Antes de propor algo novo, ler. Cada entrada: o que foi tentado, o que mediu, por que travou e se vale tentar de novo.

## IA difícil que prevê a produção do alvo (2026-12-14)
- **Tentado:** a defesa estimada do alvo somava a produção dele durante o voo (distância ÷ 32,5) e descontava os aviões que a IA já tinha a caminho; alvo já "coberto" por ataque em voo recebia +60 de nota.
- **Medido:** duelo difícil × normal (16 sementes, 420 s): sozinho esse recurso derrubava o difícil de 13–3 a favor para 1–15 contra. Sem ele, 23 a 1 a favor em 24 sementes.
- **Por que falhou:** a IA ficava tímida com alvos de inimigos (a produção prevista encarece o alvo) e deixava passar o território que o rival acabou de esvaziar, que é justamente o alvo de maior valor; o normal, que ignora isso, pegava essas capitais vazias.
- **Vale tentar de novo?** Só como ajuste fino em cima da defesa, medindo com duelo, e não para escolher alvo.

## IA difícil que remaneja tropas do interior para a fronteira (2026-12-14)
- **Tentado:** território de interior com 25+ aviões, longe de qualquer outro dono, manda tudo para o território mais fraco da fronteira (a produção para no teto de 99).
- **Medido:** com o recurso, 20 vitórias do difícil em 24 contra 23 sem ele; sem efeito positivo mensurável (a produção rara vez chega ao teto, porque o ataque esvazia os territórios).
- **Vale tentar de novo?** Não, a não ser que o teto de produção volte a importar (mudança de regra).

## Evacuar território condenado (2026-12-14)
- **Tentado:** território com aviões hostis a caminho em maior número que os seus mandava tudo para o território seguro mais próximo.
- **Medido:** o difícil com evacuação perdia (2 a 14 contra o normal) e fazia 15 evacuações em 300 s no lugar de atacar.
- **Por que falhou:** defender mata um atacante por defensor; fugir só poupa os defensores e entrega ao atacante o território com todos os aviões dele. É troca igual, com atraso de voo. Reforçar a tempo (`_defender`) funciona: mantém o território e o produtor.
- **Vale tentar de novo?** Não. O que funcionou foi o reforço.
