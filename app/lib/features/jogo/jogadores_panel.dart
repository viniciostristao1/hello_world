import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../game/partida.dart';
import '../../theme/cores.dart';
import 'desenho.dart';

String nomeDe(int f) => Cores.nome(f);

/// Texto curto de um fato diplomático (sem verbo, para não errar a concordância com "Você").
String textoDoAviso(Aviso a) => switch (a.tipo) {
  TipoAviso.alianca => '${nomeDe(a.a)} + ${nomeDe(a.b)}: aliança formada',
  TipoAviso.guerra => '${nomeDe(a.a)} → guerra contra ${nomeDe(a.b)}',
  TipoAviso.saiu => '${nomeDe(a.a)} saiu da aliança',
  TipoAviso.tratado => '${nomeDe(a.a)} + ${nomeDe(a.b)}: tratado de paz',
  TipoAviso.fimTratado =>
    'Tratado de paz entre ${nomeDe(a.a)} e ${nomeDe(a.b)} terminou',
  TipoAviso.quebrou => '${nomeDe(a.a)} → tratado rompido com ${nomeDe(a.b)}',
  TipoAviso.traicao => '${nomeDe(a.a)} → traição contra ${nomeDe(a.b)}!',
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
  RespostaAlianca.desconfiam =>
    'Ninguém confia em você depois da traição. Espere um pouco.',
};

/// Resposta a um pedido de tratado de paz (modo realista).
String textoDoTratado(
  RespostaTratado r,
  String outro, {
  double espera = 0,
}) => switch (r) {
  RespostaTratado.aceitou =>
    'Tratado de paz com $outro por ${(Partida.kDuracaoTratado / 60).round()} min. Atacar quebra o tratado.',
  RespostaTratado.recusou =>
    '$outro: paz recusada. Tente de novo em ${espera.ceil()} s.',
  RespostaTratado.aguarde =>
    '$outro: paz recusada há pouco. Tente de novo em ${espera.ceil()} s.',
  RespostaTratado.jaTem => 'Já há um tratado de paz com $outro.',
  RespostaTratado.jaAliados => 'Vocês já são aliados.',
  RespostaTratado.eliminado => '$outro: já eliminado.',
  RespostaTratado.desconfiam =>
    'Ninguém confia em você depois da traição. Espere um pouco.',
  RespostaTratado.modoClassico => 'Tratados só existem no modo realista.',
};

/// Bolinha na cor da facção com o emblema dela.
class EmblemaIcone extends StatelessWidget {
  const EmblemaIcone(
    this.faccao, {
    super.key,
    this.tamanho = 34,
    this.bruto = false,
  });

  /// Facção (ou, com [bruto], a identidade de cor e emblema diretamente: o menu escolhe assim).
  final int faccao;
  final bool bruto;
  final double tamanho;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(tamanho),
    painter: _EmblemaIconePainter(bruto ? faccao : Cores.identidade(faccao)),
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
  _Grupo(this.membros, {this.meu = false});

  final List<int> membros;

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
      if (meusAliados.isNotEmpty) _Grupo(meusAliados, meu: true),
    ];
    for (final f in porTamanho) {
      if (feitos.contains(f) || !p.viva(f)) continue;
      final membros = [
        for (final m in p.membrosAlianca(f))
          if (p.viva(m) && !feitos.contains(m)) m,
      ]..sort((a, b) => p.contagem[b].compareTo(p.contagem[a]));
      feitos.addAll(membros);
      grupos.add(_Grupo(membros));
    }
    return grupos;
  }

  /// Aliado (da aliança do jogador), em guerra, inimigo (numa aliança de outros) ou neutro.
  String _estado(_Grupo g) {
    if (g.meu) return 'Aliado';
    if (g.membros.every((m) => p.tratado(kJogador, m))) return 'Em paz';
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

  void _paz(_Grupo g) => setState(() {
    final r = p.proporTratado(kJogador, g.representante);
    _mensagem = textoDoTratado(
      r,
      _nomes(g.membros),
      espera: p.esperaTratadoPara(g.representante),
    );
  });

  void _guerra(_Grupo g) => setState(() {
    for (final m in g.membros) {
      p.declararGuerra(kJogador, m);
    }
    _mensagem = g.meu
        ? 'Aliança rompida. Guerra declarada a ${_nomes(g.membros)}.${p.realista ? ' Foi traição: ninguém confia em você por 4 min.' : ''}'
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
    final grupos = _grupos();
    final mortos = [
      for (var f = 1; f < p.faccoes; f++)
        if (!p.viva(f)) f,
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
                  if (p.realista) _legendaTipos(),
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
      'Em paz' => Colors.blue.shade700,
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
              children: [for (final m in g.membros) _coluna(m)],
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
                    if (p.realista &&
                        !g.membros.every((m) => p.tratado(kJogador, m)))
                      OutlinedButton(
                        key: Key('paz_${g.representante}'),
                        style: _estiloBotao(Colors.teal.shade700),
                        onPressed: () => _paz(g),
                        child: const Text('Paz'),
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

  /// Legenda dos tipos de território do modo realista.
  Widget _legendaTipos() => Padding(
    key: const Key('legenda_tipos'),
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
    child: Text(
      'Tipos: ${[for (final t in TipoTerritorio.values) '${t.letra.isEmpty ? '·' : t.letra} ${t.nome} (produz ×${t.producao.toString().replaceAll('.', ',')}, defende ×${t.defesa.toString().replaceAll('.', ',')})'].join(' · ')}',
      style: const TextStyle(fontSize: 12, color: Colors.black54),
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
