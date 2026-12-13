import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../game/partida.dart';
import '../../theme/cores.dart';
import 'desenho.dart';

String nomeDe(int f) => Cores.nomesFaccoes[f];

/// Texto curto de um fato diplomático (sem verbo, para não errar a concordância com "Você").
String textoDoAviso(Aviso a) => switch (a.tipo) {
  TipoAviso.alianca => '${nomeDe(a.a)} + ${nomeDe(a.b)}: aliança formada',
  TipoAviso.guerra => '${nomeDe(a.a)} → guerra contra ${nomeDe(a.b)}',
};

String textoDaResposta(
  RespostaAlianca r,
  int outro, {
  double espera = 0,
}) => switch (r) {
  RespostaAlianca.aceitou => '${nomeDe(outro)} aceitou a aliança!',
  RespostaAlianca.recusou =>
    '${nomeDe(outro)} recusou: queria um aliado com mais aviões. Tente de novo em ${espera.ceil()} s.',
  RespostaAlianca.aguarde =>
    '${nomeDe(outro)} recusou há pouco. Tente de novo em ${espera.ceil()} s.',
  RespostaAlianca.cheia => 'Uma aliança só pode ter $kMaxAlianca jogadores.',
  RespostaAlianca.jaAliados => 'Vocês já são aliados.',
  RespostaAlianca.eliminado => '${nomeDe(outro)} já foi eliminado.',
};

/// Bolinha na cor da facção com o emblema dela.
class EmblemaIcone extends StatelessWidget {
  const EmblemaIcone(this.faccao, {super.key, this.tamanho = 34});

  final int faccao;
  final double tamanho;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(tamanho),
    painter: _EmblemaIconePainter(faccao),
  );
}

class _EmblemaIconePainter extends CustomPainter {
  _EmblemaIconePainter(this.f);
  final int f;

  @override
  void paint(Canvas canvas, ui.Size size) {
    final c = size.center(Offset.zero);
    canvas.drawCircle(c, size.width / 2, Paint()..color = Cores.faccoes[f]);
    canvas.drawCircle(
      c,
      size.width / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white,
    );
    desenharEmblema(canvas, c, size.width * 0.28, f, Cores.emblemas[f]);
  }

  @override
  bool shouldRepaint(_EmblemaIconePainter old) => old.f != f;
}

/// Painel "Jogadores": estado de cada facção e, ao tocar numa, as opções Aliar-se e Declarar guerra.
class JogadoresPanel extends StatefulWidget {
  const JogadoresPanel({super.key, required this.partida});

  final Partida partida;

  @override
  State<JogadoresPanel> createState() => _JogadoresPanelState();
}

class _JogadoresPanelState extends State<JogadoresPanel> {
  String? _mensagem;

  Partida get p => widget.partida;

  Future<void> _acoes(int f) async {
    final escolha = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final rel = p.relacao(kJogador, f);
        return AlertDialog(
          icon: EmblemaIcone(f, tamanho: 44),
          title: Text(nomeDe(f)),
          content: Text(
            'Aviões: ${p.forca(f).round()} (você: ${p.forca(kJogador).round()})\n'
            'Territórios: ${p.contagem[f]}\n'
            'Relação: ${_rotulo(rel)}\n\n'
            'Aliar-se: ${(p.config.dificuldade.exigeAvioes * 100).round()}% das vezes ele só aceita '
            'se a sua aliança tiver mais aviões que ele.',
          ),
          actions: [
            TextButton(
              key: const Key('aliar'),
              onPressed: () => Navigator.pop(ctx, 'aliar'),
              child: const Text('Aliar-se'),
            ),
            TextButton(
              key: const Key('guerra'),
              style: TextButton.styleFrom(foregroundColor: Colors.red.shade700),
              onPressed: () => Navigator.pop(ctx, 'guerra'),
              child: Text(
                rel == Relacao.guerra ? 'Já em guerra' : 'Declarar guerra',
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Fechar'),
            ),
          ],
        );
      },
    );
    if (escolha == null) return;
    setState(() {
      if (escolha == 'aliar') {
        final r = p.propor(kJogador, f);
        _mensagem = textoDaResposta(r, f, espera: p.esperaPara(f));
      } else {
        p.declararGuerra(kJogador, f);
        _mensagem = 'Guerra declarada a ${nomeDe(f)}.';
      }
    });
  }

  static String _rotulo(Relacao r) => switch (r) {
    Relacao.aliada => 'Aliado',
    Relacao.guerra => 'Em guerra',
    Relacao.neutra => 'Neutro',
  };

  @override
  Widget build(BuildContext context) {
    final rivais = [for (var f = 1; f < p.faccoes; f++) f]
      ..sort((a, b) => p.contagem[b].compareTo(p.contagem[a]));
    final minha = p.membrosAlianca(kJogador);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 340),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Jogadores',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  minha.length > 1
                      ? 'Sua aliança: ${minha.map(nomeDe).join(', ')}'
                      : 'Você não tem aliança (máximo $kMaxAlianca jogadores). Para vencer é preciso eliminar todos os rivais, aliados inclusive.',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ),
            ),
            if (_mensagem != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                child: Text(
                  _mensagem!,
                  key: const Key('mensagem'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [for (final f in rivais) _linha(f)],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _linha(int f) {
    final viva = p.viva(f);
    final rel = p.relacao(kJogador, f);
    final cor = !viva
        ? Colors.black38
        : switch (rel) {
            Relacao.aliada => Colors.green.shade700,
            Relacao.guerra => Colors.red.shade700,
            Relacao.neutra => Colors.black54,
          };
    return ListTile(
      key: Key('jogador_$f'),
      enabled: viva,
      dense: true,
      visualDensity: VisualDensity.compact,
      leading: EmblemaIcone(f, tamanho: 30),
      title: Text(
        nomeDe(f),
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      subtitle: Text(
        viva
            ? '${p.contagem[f]} territórios · ${p.forca(f).round()} aviões'
            : 'Eliminado',
      ),
      trailing: Text(
        viva ? _rotulo(rel) : '—',
        style: TextStyle(fontWeight: FontWeight.w800, color: cor),
      ),
      onTap: viva ? () => _acoes(f) : null,
    );
  }
}
