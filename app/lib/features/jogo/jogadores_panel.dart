import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../game/partida.dart';
import '../../theme/cores.dart';
import 'desenho.dart';
import 'estilo_jogo.dart';

String nomeDe(int f) => Cores.nome(f);

/// Texto curto de um fato diplomático (sem verbo, para não errar a concordância com "Você").
String textoDoAviso(Aviso a) => switch (a.tipo) {
  TipoAviso.alianca => '${nomeDe(a.a)} + ${nomeDe(a.b)}: aliança formada',
  TipoAviso.guerra => '${nomeDe(a.a)} → guerra contra ${nomeDe(a.b)}',
  TipoAviso.saiu => '${nomeDe(a.a)} saiu da aliança',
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

/// Painel "Jogadores" como placar (J-B, escolhido pelo dono em 15/12/2026): uma linha por jogador,
/// você incluído, do maior para o menor em territórios. As alianças ficam marcadas na borda da
/// linha (verde: as suas; laranja, rosa ou ciano: as dos rivais). Cada linha tem dois botões
/// redondos fixos: Aliar-se (ou Reforços, num aliado) e Guerra. As ações valem para o grupo todo:
/// aliar-se pede à aliança inteira, Guerra vale para todos os membros dela.
class JogadoresPanel extends StatefulWidget {
  const JogadoresPanel({super.key, required this.partida});

  final Partida partida;

  @override
  State<JogadoresPanel> createState() => _JogadoresPanelState();
}

class _JogadoresPanelState extends State<JogadoresPanel> {
  String? _mensagem;

  /// 0: jogadores; 1: alianças (soma de territórios, aviões e dinheiro de cada uma).
  int _aba = 0;

  Partida get p => widget.partida;

  String _nomes(List<int> fs) => fs.map(nomeDe).join(' e ');

  List<_Grupo> _grupos() {
    final meusAliados = [
      for (final m in p.membrosAlianca(kJogador))
        if (m != kJogador && p.viva(m)) m,
    ]..sort((a, b) => p.contagem[b].compareTo(p.contagem[a]));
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

  /// Sem território: só tem aviões no ar (ou nem isso). Fica apagado no painel (pedido do dono,
  /// v0.21.2: "deveria ficar marcado mais fraco, demonstrando que não joga mais").
  bool _fora(int f) => p.contagem[f] == 0;

  /// Aliado (da aliança do jogador), em guerra, inimigo (numa aliança de outros) ou neutro; sem
  /// território, "Sem território".
  String _estado(int f, _Grupo g) {
    if (_fora(f)) return 'Sem território';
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

  void _explicar(String texto) => setState(() => _mensagem = texto);

  static const _coresAliancas = [
    Color(0xFFFF8A3D),
    Color(0xFFFF6FB5),
    Color(0xFF3DD6E0),
  ];

  @override
  Widget build(BuildContext context) {
    final grupos = _grupos();
    final grupoDe = <int, _Grupo>{
      for (final g in grupos)
        for (final m in g.membros) m: g,
    };
    var outra = 0;
    final borda = <int, Color>{};
    for (final g in grupos) {
      if (g.meu) {
        for (final m in g.membros) {
          borda[m] = kVerde;
        }
      } else if (g.membros.length > 1) {
        final c = _coresAliancas[outra++ % _coresAliancas.length];
        for (final m in g.membros) {
          borda[m] = c;
        }
      }
    }
    final vivos = [
      for (var f = 0; f < p.faccoes; f++)
        if (f == kJogador || p.viva(f)) f,
    ]..sort((a, b) => p.contagem[b].compareTo(p.contagem[a]));
    final mortos = [
      for (var f = 1; f < p.faccoes; f++)
        if (!p.viva(f)) f,
    ];
    final maior = vivos.isEmpty
        ? 1
        : vivos.map((f) => p.contagem[f]).reduce((a, b) => a > b ? a : b);
    return JanelaJogo(
      icone: Icons.leaderboard,
      cor: kAzul,
      titulo: 'Jogadores',
      largura: 880,
      extra: Row(
        children: [
          _botaoAba('jogadores', 'Jogadores', 0),
          const SizedBox(width: 8),
          _botaoAba('aliancas', 'Alianças', 1),
        ],
      ),
      rolar: false,
      corpo: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_mensagem != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
              child: Text(
                _mensagem!,
                key: const Key('mensagem'),
                style: estiloJogo(13, cor: kLaranja, peso: FontWeight.w800),
              ),
            ),
          // o placar dá a altura da janela nas duas abas: trocar de aba não muda o tamanho dela (pedido
          // do dono, 01/01/2027)
          Flexible(
            child: Stack(
              children: [
                Visibility(
                  visible: _aba == 0,
                  maintainState: true,
                  maintainAnimation: true,
                  maintainSize: true,
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _cabecalho(),
                        for (var i = 0; i < vivos.length; i++)
                          _linha(
                            i + 1,
                            vivos[i],
                            grupoDe[vivos[i]],
                            borda[vivos[i]],
                            maior,
                          ),
                        if (mortos.isNotEmpty) _eliminados(mortos, maior),
                        if (p.realista || p.economia) _legendaTipos(),
                      ],
                    ),
                  ),
                ),
                if (_aba == 1) Positioned.fill(child: _aliancas()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _eliminados(List<int> mortos, int maior) => Padding(
    key: const Key('eliminados'),
    padding: const EdgeInsets.only(top: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 4),
          child: rotuloJogo('ELIMINADOS'),
        ),
        for (final m in mortos) _linha(null, m, null, null, maior),
      ],
    ),
  );

  Widget _botaoAba(String chave, String texto, int i) {
    final ativa = _aba == i;
    return GestureDetector(
      key: Key('aba_$chave'),
      onTap: () => setState(() => _aba = i),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: ativa ? kAzul.withValues(alpha: 0.28) : kB08,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: ativa ? kAzul : kB24, width: 1.5),
        ),
        child: Text(
          texto,
          style: estiloJogo(13, cor: ativa ? Colors.white : kB70),
        ),
      ),
    );
  }

  /// Aba Alianças: cada aliança (2 ou 3 jogadores vivos) com o total dos membros, da maior para a
  /// menor em territórios, para ver qual é a mais forte.
  Widget _aliancas() {
    final vistos = <int>{};
    final lista = <List<int>>[];
    for (var f = 0; f < p.faccoes; f++) {
      if (vistos.contains(f) || !(f == kJogador || p.viva(f))) continue;
      final m = [
        for (final x in p.membrosAlianca(f))
          if (x == kJogador || p.viva(x)) x,
      ];
      vistos.addAll(m);
      if (m.length > 1) lista.add(m);
    }
    int terr(List<int> m) => m.fold(0, (a, x) => a + p.contagem[x]);
    lista.sort((a, b) => terr(b).compareTo(terr(a)));
    if (lista.isEmpty) {
      return Center(
        key: const Key('sem_aliancas'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.handshake, size: 48, color: kB24),
            const SizedBox(height: 8),
            Text(
              'Nenhuma aliança formada ainda.',
              style: estiloJogo(14, cor: kB70, peso: FontWeight.w700),
            ),
          ],
        ),
      );
    }
    final maior = terr(lista.first);
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 8, 4),
            child: Row(
              children: [
                const SizedBox(width: 20 + 8),
                SizedBox(width: 220, child: rotuloJogo('ALIANÇA')),
                Expanded(child: rotuloJogo('TERRITÓRIOS')),
                const SizedBox(width: 10),
                SizedBox(width: 62, child: rotuloJogo('AVIÕES')),
                if (_dinheiroVisivel)
                  SizedBox(width: 96, child: rotuloJogo('DINHEIRO')),
              ],
            ),
          ),
          for (var i = 0; i < lista.length; i++)
            _linhaAlianca(i + 1, lista[i], maior),
        ],
      ),
    );
  }

  Widget _linhaAlianca(int pos, List<int> m, int maior) {
    final minha = m.contains(kJogador);
    // com neblina, só se vê o total de uma aliança que tem você ou seus aliados
    final visivel =
        !p.neblina || m.any((x) => x == kJogador || p.aliados(kJogador, x));
    final terr = m.fold(0, (a, x) => a + p.contagem[x]);
    final avioes = m.fold(0.0, (a, x) => a + p.forca(x));
    final grana = p.economia
        ? m.fold(0.0, (a, x) => a + p.eco!.dinheiro[x])
        : 0.0;
    final renda = p.economia ? m.fold(0.0, (a, x) => a + p.rendaDe(x)) : 0.0;
    return Container(
      key: Key('alianca_${m.first}'),
      height: 46,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.only(left: 8, right: 8),
      decoration: BoxDecoration(
        color: minha ? const Color(0x33FFB020) : kB08,
        borderRadius: BorderRadius.circular(10),
        border: Border(
          left: BorderSide(
            color: minha ? kVerde : _coresAliancas.first,
            width: 4,
          ),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            child: Text('$pos', style: estiloJogo(13, cor: kB54)),
          ),
          SizedBox(
            width: 220,
            child: Row(
              children: [
                for (final x in m)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: EmblemaIcone(x, tamanho: 24),
                  ),
                Expanded(
                  child: Text(
                    minha ? 'Sua aliança' : m.map(nomeDe).join(' e '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: estiloJogo(
                      12,
                      cor: minha ? kLaranja : kB70,
                      peso: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _barra(terr, maior, kAzul)),
          const SizedBox(width: 10),
          SizedBox(
            width: 62,
            child: _dado(Icons.flight, visivel ? '${avioes.round()}' : '?'),
          ),
          if (_dinheiroVisivel)
            SizedBox(
              width: 96,
              child: _dado(
                Icons.attach_money,
                visivel
                    ? '${grana.floor()} +${renda.toStringAsFixed(1).replaceAll('.', ',')}/s'
                    : '?',
                cor: const Color(0xFFFFD54F),
              ),
            ),
        ],
      ),
    );
  }

  bool get _dinheiroVisivel => p.economia;

  Widget _cabecalho() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 2, 8, 4),
    child: Row(
      children: [
        const SizedBox(width: 20 + 24 + 8),
        SizedBox(width: 96, child: rotuloJogo('JOGADOR')),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: rotuloJogo('TERRITÓRIOS'),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(width: 62, child: rotuloJogo('AVIÕES')),
        if (_dinheiroVisivel)
          SizedBox(width: 96, child: rotuloJogo('DINHEIRO')),
        SizedBox(width: 104, child: rotuloJogo('RELAÇÃO')),
        const SizedBox(width: 78),
      ],
    ),
  );

  /// Uma linha do placar: posição, emblema, nome, territórios (barra), aviões, dinheiro (Economia),
  /// a relação e os dois botões. [pos] nulo: eliminado.
  Widget _linha(int? pos, int f, _Grupo? g, Color? borda, int maior) {
    final eu = f == kJogador;
    final fora = _fora(f);
    final visivel = eu || !p.neblina || p.aliados(kJogador, f);
    final estado = eu
        ? 'Você'
        : pos == null
        ? 'Eliminado'
        : _estado(f, g!);
    final linha = Container(
      key: Key('jogador_$f'),
      height: 40,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.only(left: 8, right: 4),
      decoration: BoxDecoration(
        color: eu ? const Color(0x33FFB020) : kB08,
        borderRadius: BorderRadius.circular(10),
        border: Border(
          left: BorderSide(color: borda ?? Colors.transparent, width: 4),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            child: Text(
              pos == null ? '' : '$pos',
              style: estiloJogo(13, cor: kB54),
            ),
          ),
          EmblemaIcone(f, tamanho: 24),
          const SizedBox(width: 8),
          SizedBox(
            width: 96,
            child: Text(
              nomeDe(f),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: estiloJogo(13.5),
            ),
          ),
          Expanded(
            child: fora
                ? Text(
                    p.viva(f) ? 'só aviões no ar' : 'eliminado',
                    maxLines: 1,
                    style: estiloJogo(12, cor: kB70, peso: FontWeight.w700),
                  )
                : _barra(p.contagem[f], maior, Cores.cor(f)),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 62,
            child: _dado(
              Icons.flight,
              p.viva(f) && visivel ? '${p.forca(f).round()}' : '?',
            ),
          ),
          if (_dinheiroVisivel)
            SizedBox(
              width: 96,
              child: p.viva(f) && visivel
                  ? KeyedSubtree(
                      key: Key('dinheiro_$f'),
                      child: _dado(
                        Icons.attach_money,
                        '${p.eco!.dinheiro[f].floor()} +${p.rendaDe(f).toStringAsFixed(1).replaceAll('.', ',')}/s',
                        cor: const Color(0xFFFFD54F),
                      ),
                    )
                  : _dado(
                      Icons.attach_money,
                      '?',
                      cor: const Color(0xFFFFD54F),
                    ),
            ),
          SizedBox(
            width: 104,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(fit: BoxFit.scaleDown, child: _chip(estado, f)),
            ),
          ),
          SizedBox(
            width: 78,
            child: eu || pos == null || g == null
                ? null
                : Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: _botoes(f, g),
                  ),
          ),
        ],
      ),
    );
    return fora || pos == null
        ? Opacity(key: Key('fora_$f'), opacity: 0.4, child: linha)
        : linha;
  }

  /// Os dois botões fixos da linha. Apagados quando não valem; tocados, explicam (regra dos botões
  /// fixos).
  List<Widget> _botoes(int f, _Grupo g) {
    final ativo = !g.membros.every(_fora);
    final nomes = _nomes(g.membros);
    VoidCallback? se(bool vale, VoidCallback acao, String porque) =>
        vale ? acao : () => _explicar(porque);
    final semTerritorio = '$nomes não tem mais território: não joga mais.';
    if (g.meu) {
      return [
        _redondo(
          Key('reforcos_$f'),
          Icons.volunteer_activism,
          kVerde,
          'Pedir reforços',
          apagado: !ativo,
          aoTocar: se(ativo, _reforcos, semTerritorio),
        ),
        const SizedBox(width: 6),
        _redondo(
          Key('guerra_$f'),
          Icons.local_fire_department,
          kVermelho,
          'Romper e declarar guerra',
          apagado: !ativo,
          aoTocar: se(ativo, () => _guerra(g), semTerritorio),
        ),
      ];
    }
    final emGuerraComTodos = g.membros.every((m) => p.emGuerra(kJogador, m));
    return [
      _redondo(
        Key('aliar_$f'),
        Icons.handshake,
        kAzulAlianca,
        'Aliar-se',
        apagado: !ativo,
        aoTocar: se(ativo, () => _aliar(g), semTerritorio),
      ),
      const SizedBox(width: 6),
      _redondo(
        Key('guerra_$f'),
        Icons.local_fire_department,
        kVermelho,
        'Guerra',
        apagado: !ativo || emGuerraComTodos,
        aoTocar: !ativo
            ? () => _explicar(semTerritorio)
            : emGuerraComTodos
            ? () => _explicar('Você já está em guerra com $nomes.')
            : () => _guerra(g),
      ),
    ];
  }

  Widget _redondo(
    Key chave,
    IconData icone,
    Color cor,
    String dica, {
    required bool apagado,
    required VoidCallback? aoTocar,
  }) => Opacity(
    opacity: apagado ? 0.35 : 1,
    child: IconButton(
      key: chave,
      onPressed: aoTocar,
      tooltip: dica,
      style: IconButton.styleFrom(
        backgroundColor: cor.withValues(alpha: 0.2),
        side: BorderSide(color: cor, width: 1.5),
        fixedSize: const Size(34, 34),
        minimumSize: const Size(34, 34),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(icone, size: 18, color: Color.lerp(cor, Colors.white, 0.3)),
    ),
  );

  Widget _barra(int n, int maior, Color cor) => Row(
    children: [
      Expanded(
        child: Stack(
          children: [
            Container(
              height: 10,
              decoration: BoxDecoration(
                color: kB08,
                borderRadius: BorderRadius.circular(5),
              ),
            ),
            FractionallySizedBox(
              widthFactor: maior == 0 ? 0 : n / maior,
              child: Container(
                height: 10,
                decoration: BoxDecoration(
                  color: cor,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(width: 6),
      SizedBox(
        width: 22,
        child: Text('$n', textAlign: TextAlign.right, style: estiloJogo(12.5)),
      ),
    ],
  );

  Widget _dado(IconData icone, String texto, {Color cor = kB70}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icone, color: cor, size: 14),
      const SizedBox(width: 3),
      Flexible(
        child: Text(
          texto,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: estiloJogo(12, peso: FontWeight.w800),
        ),
      ),
    ],
  );

  Widget _chip(String estado, int f) {
    final c = switch (estado) {
      'Aliado' => kVerde,
      'Em guerra' => kVermelho,
      'Inimigo' => const Color(0xFFFF8A3D),
      'Você' => kLaranja,
      _ => const Color(0xFF8193A8),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: c, width: 1.5),
      ),
      child: Text(
        estado,
        key: Key('estado_$f'),
        style: estiloJogo(11, cor: Color.lerp(c, Colors.white, 0.35)!),
      ),
    );
  }

  /// Legenda do Realista e do Economia: os tipos (com os países de cada um) e as melhorias (Realista)
  /// ou as evoluções (Economia).
  Widget _legendaTipos() {
    String fmt(double v) => v.toString().replaceAll('.', ',');
    String paises(TipoTerritorio t) => [
      for (final i in p.mundo.jogaveis)
        if (p.tipo(i) == t) p.mundo.territorios[i].nome,
    ].join(', ');
    final linhas = [
      for (final t in TipoTerritorio.values)
        if (t == TipoTerritorio.comum)
          '${t.nome}: todos os outros países.'
        else
          '${t.nome} (produz ×${fmt(t.producao)}, defende ×${fmt(t.defesa)}): ${paises(t)}.',
      if (p.economia) ...[
        'Evoluções: marque um país seu e toque no botão ⬆ do topo. Fábrica (+25% de aviões), Infraestrutura (aviões 25% mais rápidos) e Educação (+35% de dinheiro e +10% de aviões), 3 níveis cada, pagas com dinheiro.',
        'Dinheiro e empréstimo: toque no seu dinheiro, embaixo do voltar. Conquistar um país apaga as evoluções dele.',
        'Mercado: o botão da loja, ao lado do dinheiro. Aliado troca aviões, dinheiro e níveis de Fábrica e Infraestrutura; neutro, só nível por dinheiro; em guerra, nada. Educação não se negocia.',
      ] else
        'Melhorias: marque um país seu e toque no botão ⬆ do topo. Fortaleza, Porto e Aeroporto custam 30, 60 e 100 (na ordem em que comprar); Depósito custa 150.',
    ];
    return Padding(
      key: const Key('legenda_tipos'),
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 4),
      child: Text(
        linhas.join('\n'),
        style: estiloJogo(12, cor: kB70, peso: FontWeight.w500),
      ),
    );
  }
}
