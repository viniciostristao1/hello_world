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

/// Resposta a um pedido de aliança. [outro] é o nome (ou os nomes) de quem respondeu; as frases não
/// conjugam verbo no sujeito, porque pode ser um grupo ("Azuis e Rosas").
String textoDaResposta(
  RespostaAlianca r,
  String outro, {
  double espera = 0,
}) => switch (r) {
  RespostaAlianca.aceitou => 'Aliança fechada com $outro!',
  RespostaAlianca.recusou =>
    '$outro: pedido recusado (querem um aliado com mais aviões). Tente de novo em ${espera.ceil()} s.',
  RespostaAlianca.aguarde =>
    '$outro: pedido recusado há pouco. Tente de novo em ${espera.ceil()} s.',
  RespostaAlianca.cheia => 'Uma aliança só pode ter $kMaxAlianca jogadores.',
  RespostaAlianca.jaAliados => 'Vocês já são aliados.',
  RespostaAlianca.eliminado => '$outro: já eliminado.',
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

/// Quem aparece numa linha do painel: os aliados do jogador juntos, cada aliança de rivais junta, e
/// cada jogador sozinho. Aliados ficam lado a lado, em colunas.
class _Grupo {
  _Grupo(this.membros, {this.meu = false, this.eliminados = const []});

  final List<int> membros;

  /// Membros da aliança já eliminados: ficam na mesma linha, apagados, em vez de ir para o rodapé.
  final List<int> eliminados;

  /// A aliança do jogador (sem ele).
  final bool meu;

  int get representante => membros.first;
}

/// Painel "Jogadores": cada linha é um jogador (ou uma aliança, com os membros em colunas), com o
/// estado dele em relação ao jogador e os botões: Reforços (aliados), Aliar-se e Guerra (os demais).
class JogadoresPanel extends StatefulWidget {
  const JogadoresPanel({super.key, required this.partida});

  final Partida partida;

  @override
  State<JogadoresPanel> createState() => _JogadoresPanelState();
}

class _JogadoresPanelState extends State<JogadoresPanel> {
  String? _mensagem;

  Partida get p => widget.partida;

  String _nomes(List<int> fs) => fs.map(nomeDe).join(' e ');

  List<_Grupo> _grupos() {
    final meusAliados = [
      for (final m in p.membrosAlianca(kJogador))
        if (m != kJogador && p.viva(m)) m,
    ];
    final feitos = <int>{kJogador, ...meusAliados};
    final porTamanho = [for (var f = 1; f < p.faccoes; f++) f]
      ..sort((a, b) => p.contagem[b].compareTo(p.contagem[a]));
    final grupos = <_Grupo>[
      if (meusAliados.isNotEmpty)
        _Grupo(
          meusAliados,
          meu: true,
          eliminados: [
            for (final m in p.membrosAlianca(kJogador))
              if (m != kJogador && !p.viva(m)) m,
          ],
        ),
    ];
    for (final f in porTamanho) {
      if (feitos.contains(f) || !p.viva(f)) continue;
      final membros = [
        for (final m in p.membrosAlianca(f))
          if (p.viva(m) && !feitos.contains(m)) m,
      ]..sort((a, b) => p.contagem[b].compareTo(p.contagem[a]));
      feitos.addAll(membros);
      grupos.add(
        _Grupo(
          membros,
          eliminados: [
            for (final m in p.membrosAlianca(f))
              if (!p.viva(m)) m,
          ],
        ),
      );
    }
    return grupos;
  }

  /// Aliado (da aliança do jogador), em guerra, inimigo (numa aliança de outros) ou neutro.
  String _estado(_Grupo g) {
    if (g.meu) return 'Aliado';
    if (g.membros.any((m) => p.emGuerra(kJogador, m))) return 'Em guerra';
    return g.membros.length > 1 ? 'Inimigo' : 'Neutro';
  }

  void _aliar(_Grupo g) => setState(() {
    final r = p.propor(kJogador, g.representante);
    _mensagem = textoDaResposta(
      r,
      _nomes(g.membros),
      espera: p.esperaPara(g.representante),
    );
  });

  void _guerra(_Grupo g) => setState(() {
    for (final m in g.membros) {
      p.declararGuerra(kJogador, m);
    }
    _mensagem = g.meu
        ? 'Aliança rompida. Guerra declarada a ${_nomes(g.membros)}.'
        : 'Guerra declarada a ${_nomes(g.membros)}.';
  });

  void _reforcos() => setState(() {
    final r = p.pedirReforcos(kJogador);
    _mensagem = switch (r.resposta) {
      RespostaReforco.enviou =>
        '${_nomes(r.quem)} mandaram ${r.avioes} aviões para ${widget.partida.mundo.territorios[r.destino!].nome}.',
      RespostaReforco.aguarde =>
        'Seus aliados já ajudaram há pouco. Tente de novo em ${r.espera.ceil()} s.',
      RespostaReforco.semAvioes =>
        'Seus aliados não têm aviões sobrando agora.',
      RespostaReforco.semDestino =>
        'Você não tem território para receber reforços.',
      RespostaReforco.semAliados => 'Você não tem aliados.',
    };
  });

  @override
  Widget build(BuildContext context) {
    final minha = p.membrosAlianca(kJogador);
    final grupos = _grupos();
    final naLinha = {for (final g in grupos) ...g.eliminados};
    final mortos = [
      for (var f = 1; f < p.faccoes; f++)
        if (!p.viva(f) && !naLinha.contains(f)) f,
    ];
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 820,
          maxHeight: MediaQuery.of(context).size.height - 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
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
                      : 'Sem aliança (máximo $kMaxAlianca jogadores). Você vence com todos os territórios, seus e dos aliados.',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Aliar-se: em ${(p.config.dificuldade.exigeAvioes * 100).round()}% das vezes o rival só aceita se a sua aliança tiver mais aviões.',
                  key: const Key('dica_alianca'),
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
                padding: const EdgeInsets.symmetric(vertical: 4),
                children: [
                  for (final g in grupos) _linha(g),
                  if (mortos.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                      child: Text(
                        'Eliminados: ${mortos.map(nomeDe).join(', ')}',
                        style: const TextStyle(color: Colors.black45),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _linha(_Grupo g) {
    final estado = _estado(g);
    final cor = switch (estado) {
      'Aliado' => Colors.green.shade700,
      'Em guerra' || 'Inimigo' => Colors.red.shade700,
      _ => Colors.black54,
    };
    final emGuerraComTodos = g.membros.every((m) => p.emGuerra(kJogador, m));
    return Padding(
      key: Key('grupo_${g.representante}'),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Wrap(
              spacing: 22,
              runSpacing: 6,
              children: [
                for (final m in g.membros) _coluna(m),
                for (final m in g.eliminados) _eliminado(m),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                estado,
                key: Key('estado_${g.representante}'),
                style: TextStyle(fontWeight: FontWeight.w800, color: cor),
              ),
              const SizedBox(height: 2),
              Wrap(
                spacing: 6,
                children: [
                  if (g.meu) ...[
                    OutlinedButton(
                      key: const Key('reforcos'),
                      style: _estiloBotao(Colors.green.shade700),
                      onPressed: _reforcos,
                      child: const Text('Reforços'),
                    ),
                    OutlinedButton(
                      key: Key('guerra_${g.representante}'),
                      style: _estiloBotao(Colors.red.shade700),
                      onPressed: () => _guerra(g),
                      child: const Text('Guerra'),
                    ),
                  ] else ...[
                    OutlinedButton(
                      key: Key('aliar_${g.representante}'),
                      style: _estiloBotao(Colors.blue.shade700),
                      onPressed: () => _aliar(g),
                      child: const Text('Aliar-se'),
                    ),
                    if (!emGuerraComTodos)
                      OutlinedButton(
                        key: Key('guerra_${g.representante}'),
                        style: _estiloBotao(Colors.red.shade700),
                        onPressed: () => _guerra(g),
                        child: const Text('Guerra'),
                      ),
                  ],
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  static ButtonStyle _estiloBotao(Color cor) => OutlinedButton.styleFrom(
    foregroundColor: cor,
    side: BorderSide(color: cor),
    visualDensity: VisualDensity.compact,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    minimumSize: const Size(0, 34),
  );

  /// Aliado que já caiu: pequeno e apagado, na mesma linha da aliança.
  Widget _eliminado(int f) => Opacity(
    opacity: 0.5,
    child: Row(
      key: Key('eliminado_$f'),
      mainAxisSize: MainAxisSize.min,
      children: [
        EmblemaIcone(f, tamanho: 22),
        const SizedBox(width: 6),
        Text(
          '${nomeDe(f)} (eliminado)',
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );

  /// Uma coluna de jogador: ícone ao lado de nome, territórios e aviões.
  Widget _coluna(int f) => Row(
    key: Key('jogador_$f'),
    mainAxisSize: MainAxisSize.min,
    children: [
      EmblemaIcone(f, tamanho: 34),
      const SizedBox(width: 8),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            nomeDe(f),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          Text(
            '${p.contagem[f]} territórios',
            style: const TextStyle(fontSize: 12.5, color: Colors.black87),
          ),
          Text(
            '${p.forca(f).round()} aviões',
            style: const TextStyle(fontSize: 12.5, color: Colors.black87),
          ),
        ],
      ),
    ],
  );
}
