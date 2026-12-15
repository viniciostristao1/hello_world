import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../game/campanha.dart';
import '../../game/partida.dart';
import '../../models/mundo.dart';
import '../../services/jogo_salvo.dart';
import '../../services/jogos_salvos.dart';
import '../../services/progresso_campanha.dart';
import '../../services/recordes.dart';
import '../../services/som.dart';
import '../../services/velocidade_salva.dart';
import '../../theme/cores.dart';
import '../../util/versao.dart';
import '../jogo/como_jogar_economia.dart';
import '../jogo/jogadores_panel.dart' show EmblemaIcone;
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
  /// O mapa, assim que carrega (os botões Jogar e Retomar esperam por ele).
  Mundo? _mundo;
  int _jogadores = 4; // total, contando você (até 15)

  /// Passo do NOVO JOGO: 0 = início (Retomar / Novo jogo), 1 a 3 = as escolhas, duas por vez.
  int _passo = 0;

  /// Cor e emblema do jogador (0 a 14).
  int _cor = 0;
  Modo _modo = Modo.classico;

  /// Neblina de guerra (só no Realista).
  bool _neblina = false;

  /// Duração da partida em segundos de jogo (0 = sem limite; 300 = Relâmpago).
  double _limite = 0;
  Dificuldade _dificuldade = Dificuldade.normal;

  /// Aviões a mais no país inicial (10, 20, 30 ou 50).
  int _bonus = 25;

  /// Velocidade do jogo com que a partida começa (uma das `kVelocidades`; lembra a última).
  double _velocidade = 1;

  /// Jogo em andamento salvo (botão Retomar); nulo se não há.
  Map<String, dynamic>? _salvo;

  /// Quantos jogos o jogador guardou pelo disquete (botão JOGOS SALVOS).
  int _guardados = 0;

  @override
  void initState() {
    super.initState();
    Mundo.carregar().then((m) {
      if (!mounted) return;
      setState(() => _mundo = m);
      _validarSalvo();
    });
    _recarregarSalvo();
    VelocidadeSalva.carregar(kVelocidades).then((v) {
      if (v != null && mounted) setState(() => _velocidade = v);
    });
  }

  void _mudarVelocidade(double v) {
    setState(() => _velocidade = v);
    VelocidadeSalva.guardar(v);
  }

  /// Um jogo salvo de outro mapa (índices que mudaram) não pode ser retomado: some do menu em vez de
  /// mostrar um cartão que não funciona.
  Future<void> _validarSalvo() async {
    final m = _mundo, s = _salvo;
    if (m == null || s == null || Partida.deJson(m, s) != null) return;
    await JogoSalvo.apagar();
    if (mounted) setState(() => _salvo = null);
  }

  Future<void> _recarregarSalvo() async {
    final s = await JogoSalvo.carregar();
    final g = await JogosSalvos.carregar();
    if (!mounted) return;
    setState(() {
      _salvo = s;
      _guardados = g.length;
    });
    await _validarSalvo();
  }

  static const _nomesNivel = {
    Dificuldade.facil: 'Fácil',
    Dificuldade.normal: 'Normal',
    Dificuldade.dificil: 'Difícil',
  };

  Future<void> _abrir(Widget tela) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => tela));
    // ao voltar do jogo, o menu mostra o jogo salvo atualizado (ou sem ele, se acabou)
    await _recarregarSalvo();
  }

  /// NOVO JOGO começa um jogo novo; se há um salvo, pergunta antes, porque ele será apagado.
  Future<void> _jogar(Mundo mundo, {Config? config}) async {
    if (_salvo != null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Começar um jogo novo?'),
          content: Text(
            'O jogo em andamento (${JogoSalvo.resumo(_salvo!)}) será apagado. Para guardá-lo, '
            'retome e toque no disquete.',
          ),
          actions: [
            TextButton(
              key: const Key('cancelar_novo'),
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('confirmar_novo'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Jogo novo'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      await JogoSalvo.apagar();
      setState(() => _salvo = null);
    }
    setState(() => _passo = 0);
    await _abrir(
      JogoScreen(
        mundo: mundo,
        config:
            config ??
            Config(
              modo: _modo,
              // o Economia é só sem limite de tempo (decisão do dono)
              limite: _modo == Modo.economia ? 0 : _limite,
              adversarios: _jogadores - 1,
              dificuldade: _dificuldade,
              bonusAvioes: _bonus,
              neblina: _neblina && _modo != Modo.classico,
              cor: _cor,
              semente: DateTime.now().millisecondsSinceEpoch & 0xFFFFFF,
            ),
        velocidadeInicial: _velocidade,
      ),
    );
    // a velocidade pode ter mudado no botão do topo do jogo
    final v = await VelocidadeSalva.carregar(kVelocidades);
    if (v != null && mounted) setState(() => _velocidade = v);
  }

  /// Desafio do dia: mesma semente e regras para todo mundo, 10 minutos.
  Future<void> _desafioDoDia(Mundo mundo) =>
      _jogar(mundo, config: Config.doDia(DateTime.now()));

  /// Lista das missões da campanha: a primeira sempre aberta, as outras depois de vencer a anterior.
  Future<void> _campanha(Mundo mundo) async {
    final estrelas = await ProgressoCampanha.carregar();
    if (!mounted) return;
    final i = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Campanha'),
        content: SizedBox(
          width: 420,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (var k = 0; k < kMissoes.length; k++)
                ListTile(
                  key: Key('missao_$k'),
                  dense: true,
                  enabled: ProgressoCampanha.aberta(estrelas, k),
                  leading: Icon(
                    ProgressoCampanha.aberta(estrelas, k)
                        ? Icons.flag
                        : Icons.lock,
                  ),
                  title: Text(
                    '${k + 1}. ${kMissoes[k].nome}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(kMissoes[k].resumo),
                  trailing: Text(
                    '${'★' * estrelas[k]}${'☆' * (3 - estrelas[k])}',
                    key: Key('estrelas_$k'),
                    style: const TextStyle(
                      color: Color(0xFFE0A800),
                      fontSize: 18,
                    ),
                  ),
                  onTap: () => Navigator.pop(ctx, k),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
    if (i == null || !mounted) return;
    await _jogar(mundo, config: configDaMissao(i));
  }

  Future<void> _mostrarRecordes() async {
    final lista = await Recordes.carregar();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Recordes'),
        content: SizedBox(
          width: 360,
          child: lista.isEmpty
              ? const Text(
                  'Ainda não há partidas. Termine uma para entrar na tabela.',
                  key: Key('sem_recordes'),
                )
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (var i = 0; i < lista.length; i++)
                      ListTile(
                        key: Key('recorde_$i'),
                        dense: true,
                        leading: Text(
                          '${i + 1}º',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                        title: Text(
                          '${lista[i].pontos} pontos',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(_descricao(lista[i])),
                      ),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  static String _descricao(Recorde r) {
    final nivel = {
      'facil': 'Fácil',
      'normal': 'Normal',
      'dificil': 'Difícil',
    }[r.nivel];
    return [
      r.vitoria ? 'Vitória' : 'Derrota',
      '$nivel',
      '${r.jogadores} jogadores',
      if (r.modo == 'realista') 'Realista',
      if (r.modo == 'economia') 'Economia',
      '${(r.segundos / 60).round()} min',
      if (r.desafio != null) 'Desafio ${r.desafio}',
    ].join(' · ');
  }

  /// JOGOS SALVOS (pedido do dono, v0.22.0): a lista dos jogos guardados pelo disquete; tocar num
  /// abre o jogo, e cada um pode ser apagado.
  Future<void> _jogosSalvos(Mundo mundo) async {
    final lista = await JogosSalvos.carregar();
    if (!mounted) return;
    final g = await showDialog<JogoGuardado>(
      context: context,
      builder: (_) => _JogosSalvosDialog(lista: lista, mundo: mundo),
    );
    await _recarregarSalvo(); // a lista pode ter perdido jogos apagados
    if (g == null || !mounted) return;
    final p = Partida.deJson(mundo, g.jogo);
    if (p == null) return;
    if (_salvo != null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Abrir o jogo salvo?'),
          content: Text(
            'Ele toma o lugar do jogo em andamento (${JogoSalvo.resumo(_salvo!)}), que será '
            'apagado. Para guardá-lo, retome e toque no disquete.',
          ),
          actions: [
            TextButton(
              key: const Key('cancelar_abrir'),
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('confirmar_abrir'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Abrir'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      await JogoSalvo.apagar();
      setState(() => _salvo = null);
    }
    await _abrir(
      JogoScreen(
        mundo: mundo,
        config: p.config,
        retomada: p,
        jogadoInicial: ((g.jogo['jogado'] as num?) ?? 0).toDouble(),
        velocidadeInicial: ((g.jogo['vel'] as num?) ?? 1).toDouble(),
      ),
    );
  }

  /// RETOMAR continua o jogo salvo de onde parou.
  Future<void> _retomar(Mundo mundo) async {
    final salvo = _salvo;
    final p = salvo == null ? null : Partida.deJson(mundo, salvo);
    if (salvo == null || p == null) {
      // salvo de outra versão do mapa ou corrompido: não dá para retomar
      await JogoSalvo.apagar();
      if (mounted) setState(() => _salvo = null);
      return;
    }
    await _abrir(
      JogoScreen(
        mundo: mundo,
        config: p.config,
        retomada: p,
        jogadoInicial: ((salvo['jogado'] as num?) ?? 0).toDouble(),
        velocidadeInicial: ((salvo['vel'] as num?) ?? 1).toDouble(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B2A52),
      body: Stack(
        fit: StackFit.expand,
        children: [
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
              child: Row(
                children: [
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
                          bonus: _bonus,
                          modo: _modo,
                          aoMudarModo: (m) => setState(() => _modo = m),
                          limite: _limite,
                          aoMudarLimite: (v) => setState(() => _limite = v),
                          velocidade: _velocidade,
                          aoMudarVelocidade: _mudarVelocidade,
                          aoDesafio: _desafioDoDia,
                          aoCampanha: _campanha,
                          aoRecordes: _mostrarRecordes,
                          passo: _passo,
                          aoMudarPasso: (p) => setState(() => _passo = p),
                          cor: _cor,
                          aoMudarCor: (c) => setState(() => _cor = c),
                          neblina: _neblina,
                          aoMudarNeblina: (v) => setState(() => _neblina = v),
                          aoMudarBonus: (b) => setState(() => _bonus = b),
                          nomesNivel: _nomesNivel,
                          aoMudarJogadores: (n) =>
                              setState(() => _jogadores = n),
                          aoMudarNivel: (d) => setState(() => _dificuldade = d),
                          mundo: _mundo,
                          aoJogar: _jogar,
                          salvo: _salvo,
                          aoRetomar: _retomar,
                          guardados: _guardados,
                          aoJogosSalvos: _jogosSalvos,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 16,
            bottom: 8,
            child: SafeArea(
              child: Text(
                'v$kVersao',
                style: const TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _TextoContornado('HELLO', 84, Color(0xFFE23B3B)),
          _TextoContornado('WORLD', 58, Color(0xFF3F8CFF)),
        ],
      ),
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
    final base = TextStyle(
      fontSize: tamanho,
      fontWeight: FontWeight.w900,
      height: 1,
      letterSpacing: 2,
    );
    return Stack(
      children: [
        Text(
          texto,
          style: base.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = tamanho * 0.14
              ..strokeJoin = StrokeJoin.round
              ..color = Colors.white,
            shadows: const [
              Shadow(
                color: Color(0x99000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
        ),
        Text(texto, style: base.copyWith(color: cor)),
      ],
    );
  }
}

class _Painel extends StatelessWidget {
  const _Painel({
    required this.jogadores,
    required this.dificuldade,
    required this.nomesNivel,
    required this.aoMudarJogadores,
    required this.aoMudarNivel,
    required this.bonus,
    required this.aoMudarBonus,
    required this.modo,
    required this.aoMudarModo,
    required this.limite,
    required this.aoMudarLimite,
    required this.velocidade,
    required this.aoMudarVelocidade,
    required this.aoDesafio,
    required this.aoCampanha,
    required this.aoRecordes,
    required this.passo,
    required this.aoMudarPasso,
    required this.cor,
    required this.aoMudarCor,
    required this.neblina,
    required this.aoMudarNeblina,
    required this.mundo,
    required this.aoJogar,
    required this.salvo,
    required this.aoRetomar,
    required this.guardados,
    required this.aoJogosSalvos,
  });

  final int jogadores;
  final Dificuldade dificuldade;
  final Map<Dificuldade, String> nomesNivel;
  final ValueChanged<int> aoMudarJogadores;
  final ValueChanged<Dificuldade> aoMudarNivel;
  final int bonus;
  final ValueChanged<int> aoMudarBonus;
  final Modo modo;
  final ValueChanged<Modo> aoMudarModo;
  final double limite;
  final ValueChanged<double> aoMudarLimite;
  final double velocidade;
  final ValueChanged<double> aoMudarVelocidade;
  final ValueChanged<Mundo> aoDesafio;
  final ValueChanged<Mundo> aoCampanha;
  final VoidCallback aoRecordes;
  final int passo;
  final ValueChanged<int> aoMudarPasso;
  final int cor;
  final ValueChanged<int> aoMudarCor;
  final bool neblina;
  final ValueChanged<bool> aoMudarNeblina;
  final Mundo? mundo;
  final ValueChanged<Mundo> aoJogar;
  final Map<String, dynamic>? salvo;
  final ValueChanged<Mundo> aoRetomar;
  final int guardados;
  final ValueChanged<Mundo> aoJogosSalvos;

  @override
  Widget build(BuildContext context) {
    return Container(
      // um pouco mais larga para os três botões pequenos caberem com a mesma fonte
      width: math.min(420, MediaQuery.of(context).size.width - 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _painel,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white24, width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (passo == 0) ..._inicio(),
          if (passo == 1) ..._passo1(),
          if (passo == 2) ..._passo2(),
          if (passo == 3) ..._passo3(),
          if (passo == 4) ..._passo4(),
        ],
      ),
    );
  }

  /// Botão grande verde (NOVO JOGO, PRÓXIMO, JOGAR).
  Widget _grande(
    Key key,
    String texto,
    IconData icone,
    VoidCallback? aoTocar,
  ) => SizedBox(
    height: 60,
    child: FilledButton.icon(
      key: key,
      style: FilledButton.styleFrom(
        backgroundColor: _verde,
        disabledBackgroundColor: Colors.white24,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        textStyle: const TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w900,
          letterSpacing: 2,
        ),
      ),
      onPressed: aoTocar,
      icon: Icon(icone, size: 34),
      label: Text(texto),
    ),
  );

  /// Cabeçalho dos passos: "Voltar" e "1/3".
  Widget _topo(int n) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      children: [
        TextButton.icon(
          key: const Key('voltar'),
          style: TextButton.styleFrom(foregroundColor: Colors.white70),
          onPressed: () => aoMudarPasso(n - 1),
          icon: const Icon(Icons.arrow_back, size: 20),
          label: const Text('Voltar'),
        ),
        const Spacer(),
        Text(
          '$n/4',
          key: const Key('passo'),
          style: const TextStyle(
            color: Colors.white70,
            fontWeight: FontWeight.w800,
            letterSpacing: 2,
          ),
        ),
      ],
    ),
  );

  List<Widget> _inicio() => [
    if (salvo != null)
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: _BotaoRetomar(
          resumo: JogoSalvo.resumo(salvo!),
          aoTocar: mundo == null ? null : () => aoRetomar(mundo!),
        ),
      ),
    _grande(
      const Key('novo_jogo'),
      mundo != null ? 'NOVO JOGO' : 'CARREGANDO',
      mundo != null ? Icons.play_arrow_rounded : Icons.hourglass_top,
      mundo == null ? null : () => aoMudarPasso(1),
    ),
    const SizedBox(height: 10),
    Row(
      children: [
        Expanded(
          child: _Pequeno(
            key: const Key('campanha'),
            texto: 'CAMPANHA',
            icone: Icons.flag,
            aoTocar: mundo == null ? null : () => aoCampanha(mundo!),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Pequeno(
            key: const Key('desafio_dia'),
            texto: 'DESAFIO DO DIA',
            icone: Icons.today,
            aoTocar: mundo == null ? null : () => aoDesafio(mundo!),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Pequeno(
            key: const Key('recordes'),
            texto: 'RECORDES',
            icone: Icons.emoji_events,
            aoTocar: aoRecordes,
          ),
        ),
      ],
    ),
    const SizedBox(height: 8),
    // sempre à vista (com 0 jogos, a lista explica como salvar)
    _Pequeno(
      key: const Key('jogos_salvos'),
      texto: guardados > 0 ? 'JOGOS SALVOS · $guardados' : 'JOGOS SALVOS',
      icone: Icons.save,
      aoTocar: mundo == null ? null : () => aoJogosSalvos(mundo!),
    ),
    const _BotaoSom(),
  ];

  List<Widget> _passo1() => [
    _topo(1),
    const _Rotulo('JOGADORES'),
    const SizedBox(height: 8),
    Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final n in const [2, 3, 4, 6, 9, 12, 15])
          _Opcao(
            key: Key('jogadores_$n'),
            texto: '$n',
            marcada: jogadores == n,
            aoTocar: () => aoMudarJogadores(n),
            largura: 40,
          ),
      ],
    ),
    const SizedBox(height: 16),
    const _Rotulo('NÍVEL'),
    const SizedBox(height: 8),
    Row(
      children: [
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
      ],
    ),
    const SizedBox(height: 18),
    _grande(
      const Key('proximo'),
      'PRÓXIMO',
      Icons.arrow_forward_rounded,
      () => aoMudarPasso(2),
    ),
  ];

  List<Widget> _passo2() => [
    _topo(2),
    const _Rotulo('SUA COR E ÍCONE'),
    const SizedBox(height: 10),
    Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        for (var i = 0; i < Cores.faccoes.length; i++)
          GestureDetector(
            key: Key('cor_$i'),
            onTap: () => aoMudarCor(i),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: cor == i ? _laranja : Colors.transparent,
                  width: 3,
                ),
              ),
              child: EmblemaIcone(i, tamanho: 38, bruto: true),
            ),
          ),
      ],
    ),
    const SizedBox(height: 16),
    const _Rotulo('AVIÕES BÔNUS NO SEU PAÍS'),
    const SizedBox(height: 8),
    Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final b in const [0, 25, 50, 100])
          _Opcao(
            key: Key('bonus_$b'),
            texto: b == 0 ? '0' : '+$b',
            marcada: bonus == b,
            aoTocar: () => aoMudarBonus(b),
            largura: 72,
          ),
      ],
    ),
    const SizedBox(height: 18),
    _grande(
      const Key('proximo'),
      'PRÓXIMO',
      Icons.arrow_forward_rounded,
      () => aoMudarPasso(3),
    ),
  ];

  List<Widget> _passo3() => [
    _topo(3),
    const _Rotulo('MODO DE JOGO'),
    const SizedBox(height: 8),
    Row(
      children: [
        Expanded(
          child: _Opcao(
            key: const Key('modo_classico'),
            texto: 'Simples',
            marcada: modo == Modo.classico,
            aoTocar: () => aoMudarModo(Modo.classico),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Opcao(
            key: const Key('modo_realista'),
            texto: 'Realista',
            marcada: modo == Modo.realista,
            aoTocar: () => aoMudarModo(Modo.realista),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Opcao(
            key: const Key('modo_economia'),
            texto: 'Economia',
            marcada: modo == Modo.economia,
            aoTocar: () => aoMudarModo(Modo.economia),
          ),
        ),
      ],
    ),
    const SizedBox(height: 4),
    Text(
      switch (modo) {
        Modo.realista =>
          'Territórios de 3 tipos (Potência, Comum, Remoto): produzem e defendem diferente.',
        Modo.economia =>
          'Como o Realista, com dinheiro: compre Fábrica, Infraestrutura e Educação, pegue empréstimo com juros e negocie no Mercado. Sem limite de tempo.',
        Modo.classico => 'Todos os territórios iguais.',
      },
      key: const Key('descricao_modo'),
      style: const TextStyle(color: Colors.white60, fontSize: 12),
    ),
    if (modo == Modo.economia)
      Builder(
        builder: (context) => Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('como_jogar_economia_menu'),
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
            ),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ComoJogarEconomia(),
              ),
            ),
            icon: const Icon(Icons.menu_book, size: 18),
            label: const Text('Como jogar o Economia'),
          ),
        ),
      ),
    if (modo != Modo.classico) ...[
      const SizedBox(height: 14),
      const _Rotulo('NEBLINA DE GUERRA'),
      const SizedBox(height: 4),
      const Text(
        'Com neblina, o número de aviões dos países longe de você e de seus aliados fica escondido.',
        style: TextStyle(color: Colors.white60, fontSize: 12),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: _Opcao(
              key: const Key('neblina_nao'),
              texto: 'Sem neblina',
              marcada: !neblina,
              aoTocar: () => aoMudarNeblina(false),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _Opcao(
              key: const Key('neblina_sim'),
              texto: 'Com neblina',
              marcada: neblina,
              aoTocar: () => aoMudarNeblina(true),
            ),
          ),
        ],
      ),
    ],
    const SizedBox(height: 18),
    _grande(
      const Key('proximo'),
      'PRÓXIMO',
      Icons.arrow_forward_rounded,
      () => aoMudarPasso(4),
    ),
  ];

  static const _duracoes = [
    (0.0, 'Sem limite'),
    (600.0, '10 min'),
    (300.0, 'Relâmpago 5 min'),
  ];

  List<Widget> _passo4() => [
    _topo(4),
    const _Rotulo('DURAÇÃO DA PARTIDA'),
    const SizedBox(height: 4),
    Text(
      modo == Modo.economia
          ? 'No modo Economia a partida é sem limite de tempo.'
          : 'Com limite, no fim vence quem tem mais mundo (você e aliados contra cada rival).',
      style: const TextStyle(color: Colors.white60, fontSize: 12),
    ),
    const SizedBox(height: 10),
    Row(
      children: [
        for (final (v, nome)
            in modo == Modo.economia ? _duracoes.take(1) : _duracoes) ...[
          if (v != _duracoes.first.$1) const SizedBox(width: 8),
          Expanded(
            child: _Opcao(
              key: Key('duracao_${v.round()}'),
              texto: nome,
              marcada: limite == v || modo == Modo.economia,
              aoTocar: () => aoMudarLimite(v),
              fonte: 15,
            ),
          ),
        ],
      ],
    ),
    const SizedBox(height: 16),
    const _Rotulo('VELOCIDADE DO JOGO'),
    const SizedBox(height: 4),
    const Text(
      'Acelera tudo: produção, aviões e rivais. Dá para mudar no jogo, no botão do topo.',
      style: TextStyle(color: Colors.white60, fontSize: 12),
    ),
    const SizedBox(height: 10),
    Row(
      children: [
        for (final v in kVelocidades) ...[
          if (v != kVelocidades.first) const SizedBox(width: 6),
          Expanded(
            child: _Opcao(
              key: Key('velocidade_$v'),
              texto: rotuloVelocidade(v),
              marcada: velocidade == v,
              aoTocar: () => aoMudarVelocidade(v),
              fonte: 15,
            ),
          ),
        ],
      ],
    ),
    const SizedBox(height: 18),
    _grande(
      const Key('jogar'),
      'JOGAR',
      Icons.play_arrow_rounded,
      mundo == null ? null : () => aoJogar(mundo!),
    ),
  ];
}

/// Botão pequeno (Desafio do dia, Recordes).
class _Pequeno extends StatelessWidget {
  const _Pequeno({
    super.key,
    required this.texto,
    required this.icone,
    required this.aoTocar,
  });

  final String texto;
  final IconData icone;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(
      foregroundColor: Colors.white,
      side: const BorderSide(color: Colors.white54, width: 2),
      minimumSize: const Size(0, 46),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      textStyle: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.4,
      ),
    ),
    onPressed: aoTocar,
    icon: Icon(icone, size: 16),
    // numa linha só: se faltar largura, o texto encolhe em vez de quebrar
    label: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(texto, maxLines: 1, softWrap: false),
    ),
  );
}

class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Text(
    texto,
    style: const TextStyle(
      color: Colors.white70,
      fontSize: 13,
      fontWeight: FontWeight.w800,
      letterSpacing: 3,
    ),
  );
}

class _Opcao extends StatelessWidget {
  const _Opcao({
    super.key,
    required this.texto,
    required this.marcada,
    required this.aoTocar,
    this.largura,
    this.fonte = 18,
  });

  final String texto;
  final bool marcada;
  final VoidCallback aoTocar;
  final double? largura;
  final double fonte;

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
        border: Border.all(
          color: marcada ? Colors.white : Colors.white24,
          width: 2,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      // numa linha só: se faltar largura, o texto encolhe em vez de quebrar
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          texto,
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            color: marcada ? const Color(0xFF2B1A00) : Colors.white,
            fontSize: fonte,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    ),
  );
}

/// Cartão verde "Retomar" (como o Retomar partida do Mateflow): o jogo salvo e o seu resumo.
class _BotaoRetomar extends StatelessWidget {
  const _BotaoRetomar({required this.resumo, required this.aoTocar});

  final String resumo;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0x332FBF71),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: const BorderSide(color: _verde, width: 2),
    ),
    child: InkWell(
      key: const Key('retomar'),
      borderRadius: BorderRadius.circular(20),
      onTap: aoTocar,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            const Icon(Icons.play_circle_outline, color: _verde, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'RETOMAR',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                    ),
                  ),
                  Text(
                    resumo,
                    key: const Key('resumo_retomar'),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Liga e desliga os sons e a vibração do jogo (fica guardado no aparelho).
class _BotaoSom extends StatefulWidget {
  const _BotaoSom();

  @override
  State<_BotaoSom> createState() => _BotaoSomState();
}

class _BotaoSomState extends State<_BotaoSom> {
  @override
  void initState() {
    super.initState();
    // o valor guardado chega um instante depois de abrir o menu
    SharedPreferences.getInstance()
        .then((sp) {
          final v = sp.getBool(Som.chave);
          if (v != null && v != Som.ligado && mounted) {
            setState(() => Som.ligado = v);
          }
        })
        .catchError((_) {});
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
    key: const Key('som'),
    style: TextButton.styleFrom(foregroundColor: Colors.white70),
    onPressed: () async {
      await Som.definir(!Som.ligado);
      if (mounted) setState(() {});
    },
    icon: Icon(Som.ligado ? Icons.volume_up : Icons.volume_off, size: 18),
    label: Text(
      Som.ligado ? 'Som e vibração: ligados' : 'Som e vibração: desligados',
    ),
  );
}

/// A lista dos jogos salvos pelo disquete: o símbolo do jogador, o tipo de jogo, quando foi salvo e
/// o resumo; tocar abre (devolve o jogo), a lixeira pede confirmação e apaga. Jogo de outra versão
/// do mapa aparece apagado ("não abre mais").
class _JogosSalvosDialog extends StatefulWidget {
  const _JogosSalvosDialog({required this.lista, required this.mundo});

  final List<JogoGuardado> lista;
  final Mundo mundo;

  @override
  State<_JogosSalvosDialog> createState() => _JogosSalvosDialogState();
}

class _JogosSalvosDialogState extends State<_JogosSalvosDialog> {
  late final List<JogoGuardado> _lista = [...widget.lista];

  /// Jogo com a lixeira já tocada, esperando o "Apagar".
  int? _confirmando;

  bool _abre(JogoGuardado g) =>
      g.jogo['v'] == 1 && g.jogo['sig'] == Partida.assinaturaDe(widget.mundo);

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Jogos salvos'),
    content: SizedBox(
      width: 460,
      child: _lista.isEmpty
          ? const Text(
              'Nenhum jogo salvo ainda. No jogo, toque no disquete (canto de baixo, à esquerda) '
              'para guardar o jogo daquele momento.',
              key: Key('sem_jogos_salvos'),
            )
          : ListView(
              shrinkWrap: true,
              children: [
                for (final g in _lista)
                  ListTile(
                    key: Key('guardado_${g.id}'),
                    dense: true,
                    enabled: _abre(g),
                    contentPadding: const EdgeInsets.only(left: 4),
                    leading: EmblemaIcone(
                      ((g.jogo['cor'] as int?) ?? 0) % Cores.faccoes.length,
                      tamanho: 30,
                      bruto: true,
                    ),
                    title: Text(
                      JogosSalvos.tipo(g.jogo),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      _abre(g)
                          ? '${JogosSalvos.quando(g.data)} · ${JogoSalvo.resumo(g.jogo)}'
                          : '${JogosSalvos.quando(g.data)} · não abre mais (versão antiga do mapa)',
                    ),
                    trailing: _confirmando == g.id
                        ? TextButton(
                            key: Key('confirmar_apagar_${g.id}'),
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFFC62828),
                            ),
                            onPressed: () async {
                              await JogosSalvos.apagar(g.id);
                              if (!mounted) return;
                              setState(() {
                                _lista.remove(g);
                                _confirmando = null;
                              });
                            },
                            child: const Text('Apagar'),
                          )
                        : IconButton(
                            key: Key('apagar_${g.id}'),
                            tooltip: 'Apagar',
                            onPressed: () =>
                                setState(() => _confirmando = g.id),
                            icon: const Icon(Icons.delete_outline),
                          ),
                    onTap: () => Navigator.pop(context, g),
                  ),
              ],
            ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Fechar'),
      ),
    ],
  );
}
