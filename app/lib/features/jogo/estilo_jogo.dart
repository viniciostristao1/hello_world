import 'package:flutter/material.dart';

import '../../game/partida.dart';

/// Cores e peças do estilo escuro das janelas do jogo (v0.24.0), o mesmo do menu novo (layout B):
/// azul-noite, laranja na escolha e verde na ação. Escolhido pelo dono em 15/12/2026 (V-A, B-B, J-B).
const Color kNoite = Color(0xFF0B1F3A);
const Color kNoiteJanela = Color(0xF20B1F3A);
const Color kHudFundo = Color(0xE00B1F3A);
const Color kHudAtivo = Color(0xFF173A66);
const Color kLaranja = Color(0xFFFFB020);
const Color kVerde = Color(0xFF2FBF71);
const Color kVerdeClaro = Color(0xFF7CE38B);
const Color kAzul = Color(0xFF2F7BEA);
const Color kAzulAlianca = Color(0xFF4C8DFF);
const Color kOuro = Color(0xFFD99A00);
const Color kVermelho = Color(0xFFE5484D);
const Color kTinta = Color(0xFF2B1A00);
const Color kB70 = Color(0xB3FFFFFF);
const Color kB54 = Color(0x8AFFFFFF);
const Color kB24 = Color(0x3DFFFFFF);
const Color kB12 = Color(0x1FFFFFFF);
const Color kB08 = Color(0x14FFFFFF);

/// Fundo da caixa que diz "dá para fechar" (a proposta montada que alguma IA aceita).
const Color kCaixaVerde = Color(0x472FBF71);

/// Ícone e cor de cada recurso da Bolsa (Economia), na janela, na faixa e no mapa.
const Map<Recurso, IconData> iconeRecurso = {
  Recurso.petroleo: Icons.local_gas_station,
  Recurso.alimentos: Icons.agriculture,
  Recurso.minerios: Icons.diamond,
};

const Map<Recurso, Color> corRecurso = {
  Recurso.petroleo: Color(0xFFFF8A3D),
  Recurso.alimentos: Color(0xFF7CE38B),
  Recurso.minerios: Color(0xFF3DD6E0),
};

TextStyle estiloJogo(
  double tamanho, {
  Color cor = Colors.white,
  FontWeight peso = FontWeight.w900,
  double espaco = 0,
}) => TextStyle(
  fontSize: tamanho,
  color: cor,
  fontWeight: peso,
  letterSpacing: espaco,
  height: 1.15,
);

/// Rótulo pequeno em maiúsculas espaçadas ("PEGAR EMPRESTADO").
Widget rotuloJogo(String t) => Text(
  t,
  style: estiloJogo(11, cor: kB70, peso: FontWeight.w800, espaco: 2),
);

/// Quadradinho colorido com o ícone da janela.
Widget quadradoJogo(IconData icone, Color cor, {double lado = 30}) => Container(
  width: lado,
  height: lado,
  decoration: BoxDecoration(
    color: cor,
    borderRadius: BorderRadius.circular(lado * 0.28),
  ),
  child: Icon(icone, color: Colors.white, size: lado * 0.64),
);

/// Altura de tudo o que se toca nas barras de cima e de baixo do jogo, a dos botões redondos (pedido do
/// dono, 31/12/2026: "alguns botões estão mais altos do que outros"). O toque vale até [kAlturaToque].
const double kAlturaBarra = 40;
const double kAlturaToque = 48;

/// Pílula das barras do jogo: dinheiro, Mercado, ritmo e coração. [realce] = borda laranja ou vermelha.
/// Faltando largura, encolhe o que está dentro; a altura é sempre a mesma.
class PilulaBarra extends StatelessWidget {
  const PilulaBarra({
    super.key,
    required this.chave,
    required this.aoTocar,
    required this.child,
    this.fundo = kHudFundo,
    this.realce,
    this.margem = 12,
  });

  final String chave;
  final VoidCallback? aoTocar;
  final Widget child;
  final Color fundo;
  final Color? realce;
  final double margem;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: aoTocar,
    child: SizedBox(
      height: kAlturaToque,
      child: Center(
        widthFactor: 1,
        child: Material(
          color: fundo,
          shape: StadiumBorder(
            side: BorderSide(
              color: realce ?? kB24,
              width: realce == null ? 1.5 : 2,
            ),
          ),
          child: InkWell(
            key: Key(chave),
            customBorder: const StadiumBorder(),
            onTap: aoTocar,
            child: Container(
              height: kAlturaBarra,
              padding: EdgeInsets.symmetric(horizontal: margem),
              child: FittedBox(fit: BoxFit.scaleDown, child: child),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Botão redondo e escuro do topo do jogo; [ativo] = ligado (borda laranja).
ButtonStyle estiloBotaoTopo({bool ativo = false}) => IconButton.styleFrom(
  backgroundColor: ativo ? kHudAtivo : kHudFundo,
  foregroundColor: Colors.white,
  disabledBackgroundColor: kHudFundo,
  disabledForegroundColor: kB54,
  side: BorderSide(color: ativo ? kLaranja : kB24, width: ativo ? 2 : 1.5),
);

/// Pílula de escolha: laranja quando escolhida.
class PilulaJogo extends StatelessWidget {
  const PilulaJogo({
    super.key,
    required this.texto,
    required this.escolhida,
    required this.aoTocar,
    this.altura = 38,
    this.embaixo,
  });

  final String texto;
  final bool escolhida;
  final VoidCallback? aoTocar;
  final double altura;

  /// Segunda linha, pequena (a hora em que termina, no tempo de jogo).
  final String? embaixo;

  @override
  Widget build(BuildContext context) => Material(
    color: escolhida ? kLaranja : const Color(0x26FFFFFF),
    shape: StadiumBorder(
      side: BorderSide(color: escolhida ? Colors.white : kB24, width: 2),
    ),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: aoTocar,
      child: Container(
        height: altura,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              texto,
              maxLines: 1,
              style: estiloJogo(14, cor: escolhida ? kTinta : Colors.white),
            ),
            if (embaixo != null)
              Text(
                embaixo!,
                maxLines: 1,
                style: estiloJogo(
                  10.5,
                  cor: escolhida ? kTinta : kB70,
                  peso: FontWeight.w700,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Botão grande e cheio de uma ação (PAGAR AGORA, AVISAR…).
class BotaoJogo extends StatelessWidget {
  const BotaoJogo({
    super.key,
    required this.texto,
    required this.icone,
    required this.aoTocar,
    this.cor = kVerde,
    this.contorno = false,
    this.altura = 44,
    this.justo = false,
  });

  final String texto;
  final IconData icone;
  final VoidCallback? aoTocar;
  final Color cor;
  final bool contorno;
  final double altura;

  /// Sem a margem de toque do Material (48 de altura): para linhas apertadas, como as duas dívidas
  /// do banco na tela deitada.
  final bool justo;

  @override
  Widget build(BuildContext context) {
    final frente = contorno ? cor : Colors.white;
    final estilo = estiloJogo(altura * 0.34, cor: frente, espaco: 0.8);
    final fonte = Theme.of(context).textTheme.labelLarge?.fontFamily;
    final forma = StadiumBorder(
      side: contorno ? BorderSide(color: cor, width: 2) : BorderSide.none,
    );
    return FilledButton.icon(
      onPressed: aoTocar,
      style: FilledButton.styleFrom(
        backgroundColor: contorno ? Colors.transparent : cor,
        foregroundColor: frente,
        disabledBackgroundColor: contorno
            ? Colors.transparent
            : cor.withValues(alpha: 0.35),
        disabledForegroundColor: kB54,
        minimumSize: Size(0, altura),
        padding: EdgeInsets.symmetric(horizontal: justo ? 12 : 16),
        tapTargetSize: justo ? MaterialTapTargetSize.shrinkWrap : null,
        shape: forma,
        elevation: 0,
        textStyle: estilo.copyWith(fontFamily: fonte),
      ),
      icon: Icon(icone, size: altura * 0.5),
      label: Text(texto),
    );
  }
}

/// Janela escura do jogo: título com o ícone colorido, ✕ para fechar e o [corpo].
class JanelaJogo extends StatelessWidget {
  const JanelaJogo({
    super.key,
    required this.icone,
    required this.cor,
    required this.titulo,
    required this.corpo,
    this.extra,
    this.largura = 640,
    this.rodape,
    this.rolar = true,
    this.chaveFechar,
    this.acoes = const [],
  });

  final IconData icone;
  final Color cor;
  final String titulo;
  final Widget corpo;

  /// Ao lado do título (legenda curta).
  final Widget? extra;
  final double largura;

  /// Fica sempre à vista, embaixo do corpo (que rola).
  final Widget? rodape;

  /// Falso quando o [corpo] cuida da própria rolagem.
  final bool rolar;
  final Key? chaveFechar;

  /// Botões redondos ao lado do ✕. Com eles, em tela pequena o título dá lugar ao [extra].
  final List<Widget> acoes;

  @override
  Widget build(BuildContext context) => Dialog(
    // com botões de jogo (o Mercado), a partida segue por baixo: cor cheia, para o mapa não mexer atrás
    backgroundColor: acoes.isEmpty ? kNoiteJanela : kNoite,
    surfaceTintColor: Colors.transparent,
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: const BorderSide(color: kB24, width: 2),
    ),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: largura,
        maxHeight: MediaQuery.sizeOf(context).height - 20,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 10, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                quadradoJogo(icone, cor),
                const SizedBox(width: 10),
                if (acoes.isEmpty || MediaQuery.sizeOf(context).width >= 760)
                  Text(titulo, style: estiloJogo(20)),
                if (extra != null) ...[
                  const SizedBox(width: 12),
                  Expanded(child: extra!),
                ] else
                  const Spacer(),
                ...acoes,
                IconButton(
                  key: chaveFechar,
                  onPressed: () => Navigator.of(context).pop(),
                  style: IconButton.styleFrom(
                    backgroundColor: kB12,
                    foregroundColor: kB70,
                  ),
                  icon: const Icon(Icons.close),
                  tooltip: 'Fechar',
                ),
              ],
            ),
            const SizedBox(height: 6),
            Flexible(
              child: rolar ? SingleChildScrollView(child: corpo) : corpo,
            ),
            if (rodape != null) ...[const SizedBox(height: 10), rodape!],
          ],
        ),
      ),
    ),
  );
}
