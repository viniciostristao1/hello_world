import 'package:flutter/material.dart';

import '../../game/partida.dart';
import '../../models/mundo.dart';
import '../../theme/cores.dart';
import '../../util/versao.dart';
import '../jogo/jogo_screen.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  late final Future<Mundo> _mundo = Mundo.carregar();
  int _adversarios = 3;
  Dificuldade _dificuldade = Dificuldade.normal;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Cores.oceano,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('CONQUISTA',
                  style: TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: Color(0xFFD94040), height: 1)),
              const Text('MUNDO',
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Color(0xFF3F7FD6), height: 1.1)),
              const SizedBox(height: 14),
              Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                const Text('Rivais:', style: TextStyle(fontWeight: FontWeight.w700)),
                for (final n in [1, 2, 3, 4, 6])
                  ChoiceChip(label: Text('$n'), selected: _adversarios == n, onSelected: (_) => setState(() => _adversarios = n)),
              ]),
              const SizedBox(height: 6),
              Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                const Text('Nível:', style: TextStyle(fontWeight: FontWeight.w700)),
                for (final d in Dificuldade.values)
                  ChoiceChip(
                    label: Text(switch (d) {
                      Dificuldade.facil => 'Fácil',
                      Dificuldade.normal => 'Normal',
                      Dificuldade.dificil => 'Difícil',
                    }),
                    selected: _dificuldade == d,
                    onSelected: (_) => setState(() => _dificuldade = d),
                  ),
              ]),
              const SizedBox(height: 14),
              FutureBuilder<Mundo>(
                future: _mundo,
                builder: (context, snap) => FilledButton(
                  onPressed: snap.hasData
                      ? () => Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (_) => JogoScreen(
                              mundo: snap.data!,
                              config: Config(
                                adversarios: _adversarios,
                                dificuldade: _dificuldade,
                                semente: DateTime.now().millisecondsSinceEpoch & 0xFFFFFF,
                              ),
                            ),
                          ))
                      : null,
                  child: Text(snap.hasData ? 'Jogar' : 'Carregando…'),
                ),
              ),
              const SizedBox(height: 8),
              Text('v$kVersao', style: const TextStyle(color: Colors.black45)),
            ]),
          ),
        ),
      ),
    );
  }
}
