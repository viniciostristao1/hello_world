import 'package:flutter/material.dart';

import '../../game/partida.dart';
import '../../models/mundo.dart';
import '../../util/versao.dart';
import '../jogo/jogo_screen.dart';

const Color _laranja = Color(0xFFFFB020);
const Color _verde = Color(0xFF2FBF71);
const Color _painel = Color(0x99071A33);

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  late final Future<Mundo> _mundo = Mundo.carregar();
  int _jogadores = 4; // total, contando você (até 12)
  Dificuldade _dificuldade = Dificuldade.normal;

  static const _nomesNivel = {
    Dificuldade.facil: 'Fácil',
    Dificuldade.normal: 'Normal',
    Dificuldade.dificil: 'Difícil',
  };

  void _jogar(Mundo mundo) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => JogoScreen(
        mundo: mundo,
        config: Config(
          adversarios: _jogadores - 1,
          dificuldade: _dificuldade,
          semente: DateTime.now().millisecondsSinceEpoch & 0xFFFFFF,
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B2A52),
      body: Stack(fit: StackFit.expand, children: [
        Image.asset('assets/fundo_menu.jpg', fit: BoxFit.cover),
        // escurece o fundo para o título e o painel ficarem legíveis sobre a arte
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0x33000000), Color(0x99000000)],
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Row(children: [
              const Expanded(flex: 5, child: _Titulo()),
              const SizedBox(width: 16),
              Expanded(
                flex: 4,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _Painel(
                      jogadores: _jogadores,
                      dificuldade: _dificuldade,
                      nomesNivel: _nomesNivel,
                      aoMudarJogadores: (n) => setState(() => _jogadores = n),
                      aoMudarNivel: (d) => setState(() => _dificuldade = d),
                      mundo: _mundo,
                      aoJogar: _jogar,
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
        Positioned(
          left: 16,
          bottom: 8,
          child: SafeArea(
            child: Text('v$kVersao', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
          ),
        ),
      ]),
    );
  }
}

/// "HELLO WORLD" com contorno branco, como logotipo de jogo.
class _Titulo extends StatelessWidget {
  const _Titulo();

  @override
  Widget build(BuildContext context) => const Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _TextoContornado('HELLO', 84, Color(0xFFE23B3B)),
            _TextoContornado('WORLD', 58, Color(0xFF3F8CFF)),
          ]),
        ),
      );
}

class _TextoContornado extends StatelessWidget {
  const _TextoContornado(this.texto, this.tamanho, this.cor);

  final String texto;
  final double tamanho;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(fontSize: tamanho, fontWeight: FontWeight.w900, height: 1, letterSpacing: 2);
    return Stack(children: [
      Text(
        texto,
        style: base.copyWith(
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = tamanho * 0.14
            ..strokeJoin = StrokeJoin.round
            ..color = Colors.white,
          shadows: const [Shadow(color: Color(0x99000000), blurRadius: 12, offset: Offset(0, 4))],
        ),
      ),
      Text(texto, style: base.copyWith(color: cor)),
    ]);
  }
}

class _Painel extends StatelessWidget {
  const _Painel({
    required this.jogadores,
    required this.dificuldade,
    required this.nomesNivel,
    required this.aoMudarJogadores,
    required this.aoMudarNivel,
    required this.mundo,
    required this.aoJogar,
  });

  final int jogadores;
  final Dificuldade dificuldade;
  final Map<Dificuldade, String> nomesNivel;
  final ValueChanged<int> aoMudarJogadores;
  final ValueChanged<Dificuldade> aoMudarNivel;
  final Future<Mundo> mundo;
  final ValueChanged<Mundo> aoJogar;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 360,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _painel,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white24, width: 2),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _Rotulo('JOGADORES'),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (final n in const [2, 3, 4, 6, 9, 12])
            _Opcao(
              key: Key('jogadores_$n'),
              texto: '$n',
              marcada: jogadores == n,
              aoTocar: () => aoMudarJogadores(n),
              largura: 46,
            ),
        ]),
        const SizedBox(height: 16),
        const _Rotulo('NÍVEL'),
        const SizedBox(height: 8),
        Row(children: [
          for (final d in Dificuldade.values) ...[
            if (d != Dificuldade.values.first) const SizedBox(width: 8),
            Expanded(
              child: _Opcao(
                key: Key('nivel_${d.name}'),
                texto: nomesNivel[d]!,
                marcada: dificuldade == d,
                aoTocar: () => aoMudarNivel(d),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 20),
        FutureBuilder<Mundo>(
          future: mundo,
          builder: (context, snap) => SizedBox(
            height: 60,
            child: FilledButton.icon(
              key: const Key('jogar'),
              style: FilledButton.styleFrom(
                backgroundColor: _verde,
                disabledBackgroundColor: Colors.white24,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                textStyle: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 2),
              ),
              onPressed: snap.hasData ? () => aoJogar(snap.data!) : null,
              icon: Icon(snap.hasData ? Icons.play_arrow_rounded : Icons.hourglass_top, size: 34),
              label: Text(snap.hasData ? 'JOGAR' : 'CARREGANDO'),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Text(
        texto,
        style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 3),
      );
}

class _Opcao extends StatelessWidget {
  const _Opcao({super.key, required this.texto, required this.marcada, required this.aoTocar, this.largura});

  final String texto;
  final bool marcada;
  final VoidCallback aoTocar;
  final double? largura;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: aoTocar,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: largura,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: marcada ? _laranja : const Color(0x26FFFFFF),
            borderRadius: BorderRadius.circular(23),
            border: Border.all(color: marcada ? Colors.white : Colors.white24, width: 2),
          ),
          child: Text(
            texto,
            style: TextStyle(
              color: marcada ? const Color(0xFF2B1A00) : Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      );
}
