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

// Menu no layout B escolhido pelo dono (v0.23.0): no início, uma lista à esquerda (como menu de
// videogame) e o título sobre o mapa; o NOVO JOGO em 4 passos com os passos numa coluna à esquerda.
const Color _laranja = Color(0xFFFFB020);
const Color _verde = Color(0xFF2FBF71);
const Color _azul = Color(0xFF2F7BEA);
const Color _roxo = Color(0xFF7E57C2);
const Color _ouro = Color(0xFFD99A00);
const Color _tijolo = Color(0xFFE5602B);

/// Fundo das janelas do menu (Campanha, Recordes, Jogos salvos e as perguntas).
const Color _noite = Color(0xFF0B1F3A);

/// Texto escuro sobre o laranja da escolha marcada.
const Color _tinta = Color(0xFF2B1A00);
const Color _b70 = Color(0xB3FFFFFF);
const Color _b54 = Color(0x8AFFFFFF);
const Color _b24 = Color(0x3DFFFFFF);
const Color _b12 = Color(0x1FFFFFFF);
const Color _b08 = Color(0x14FFFFFF);

TextStyle _est(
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

/// 1240 → "1.240".
String _milhar(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

const _nomesModo = {
  Modo.classico: 'Simples',
  Modo.realista: 'Realista',
  Modo.economia: 'Economia',
};

/// Tema escuro das janelas do menu, no azul do painel (o mesmo estilo da lista do início).
ThemeData _temaJanela(BuildContext context) {
  final cores =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF3F7FD6),
        brightness: Brightness.dark,
      ).copyWith(
        primary: _laranja,
        onPrimary: _tinta,
        surface: _noite,
        surfaceContainerHigh: _noite,
        onSurface: Colors.white,
        onSurfaceVariant: _b70,
      );
  return ThemeData(
    colorScheme: cores,
    fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
    dialogTheme: DialogThemeData(
      backgroundColor: _noite,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: _b24, width: 2),
      ),
    ),
  );
}

/// Título das janelas: o quadradinho colorido com o ícone, como na lista do início.
Widget _tituloJanela(IconData icone, Color cor, String texto) => Row(
  children: [
    _Quadrado(icone: icone, cor: cor, lado: 30),
    const SizedBox(width: 10),
    Flexible(child: Text(texto, style: _est(20))),
  ],
);

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

/// O mapa de [jogo] (salvo) entre [mapas], pela assinatura; null se nenhum bate (outra versão do
/// mapa). v0.27.0: o Economia salvo antes da divisão continua no mapa de 37.
Mundo? mapaDoJogo(Map<String, dynamic> jogo, List<Mundo> mapas) {
  if (jogo['v'] != 1) return null;
  for (final m in mapas) {
    if (jogo['sig'] == Partida.assinaturaDe(m)) return m;
  }
  return null;
}

class _MenuScreenState extends State<MenuScreen> {
  /// O mapa, assim que carrega (os botões Jogar e Retomar esperam por ele).
  Mundo? _mundo;

  /// O mapa dividido do Economia (`kMapaEconomia`, v0.27.0), carregado junto com o de hoje.
  Mundo? _mundoEco;

  /// O mapa de um jogo salvo, pela assinatura (o Economia salvo antes da v0.27.0 continua no mapa de
  /// 37); null se nenhum bate.
  Mundo? _mapaDo(Map<String, dynamic> jogo) =>
      mapaDoJogo(jogo, [?_mundo, ?_mundoEco]);

  /// Total de jogadores, contando você: de 4 a 18 (pedido do dono, 31/12/2026; eram de 2 a 15).
  static const _opcoes = [4, 6, 8, 10, 12, 15, kMaxAdversarios + 1];
  int _jogadores = _opcoes.first;

  /// Passo do NOVO JOGO: 0 = início; 1 modo, 2 rivais, 3 você, 4 ritmo (e JOGAR).
  int _passo = 0;

  /// Cor e emblema do jogador (0 a 17).
  int _cor = 0;
  Modo _modo = Modo.classico;

  /// Neblina de guerra (só no Realista e no Economia).
  bool _neblina = false;

  /// Duração da partida em segundos de jogo (0 = sem limite; 300 = Relâmpago).
  double _limite = 0;
  Dificuldade _dificuldade = Dificuldade.normal;

  /// Aviões a mais no país inicial (0, 25, 50 ou 100).
  int _bonus = 25;

  /// Velocidade do jogo com que a partida começa (uma das `kVelocidades`; lembra a última).
  double _velocidade = 1;

  /// Jogo em andamento salvo (botão Retomar); nulo se não há.
  Map<String, dynamic>? _salvo;

  /// Quantos jogos o jogador guardou pelo disquete (botão JOGOS SALVOS).
  int _guardados = 0;

  /// Estrelas de cada missão da campanha (o item CAMPANHA mostra a soma).
  List<int> _estrelas = List.filled(kMissoes.length, 0);

  /// Melhor pontuação da tabela de recordes (nula sem partidas).
  int? _melhor;

  @override
  void initState() {
    super.initState();
    Future.wait([Mundo.carregar(), Mundo.carregar(kMapaEconomia)]).then((m) {
      if (!mounted) return;
      setState(() {
        _mundo = m[0];
        _mundoEco = m[1];
      });
      _validarSalvo();
    });
    _recarregarSalvo();
    // quem já terminou uma partida encontra o Economia marcado; o estreante começa no Simples
    Recordes.carregar().then((r) {
      if (r.isNotEmpty && mounted && _passo == 0) {
        setState(() => _modo = Modo.economia);
      }
    });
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
    final s = _salvo;
    if (_mundo == null || s == null) return;
    final m = _mapaDo(s);
    if (m != null && Partida.deJson(m, s) != null) return;
    await JogoSalvo.apagar();
    if (mounted) setState(() => _salvo = null);
  }

  /// Relê o que o início mostra: o jogo do Retomar, os jogos salvos, as estrelas e o recorde.
  Future<void> _recarregarSalvo() async {
    final s = await JogoSalvo.carregar();
    final g = await JogosSalvos.carregar();
    final e = await ProgressoCampanha.carregar();
    final r = await Recordes.carregar();
    if (!mounted) return;
    setState(() {
      _salvo = s;
      _guardados = g.length;
      _estrelas = e;
      _melhor = r.isEmpty ? null : r.map((x) => x.pontos).reduce(math.max);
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

  /// Pergunta de sim ou não no estilo do menu; devolve true só no [sim].
  Future<bool> _perguntar({
    required String titulo,
    required String texto,
    required Key chaveNao,
    required Key chaveSim,
    required String sim,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Theme(
        data: _temaJanela(context),
        child: AlertDialog(
          title: Text(titulo, style: _est(20)),
          content: Text(
            texto,
            style: _est(15, cor: _b70, peso: FontWeight.w500),
          ),
          actions: [
            TextButton(
              key: chaveNao,
              style: TextButton.styleFrom(foregroundColor: _b70),
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              key: chaveSim,
              style: FilledButton.styleFrom(
                backgroundColor: _verde,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(sim),
            ),
          ],
        ),
      ),
    );
    return ok == true;
  }

  /// NOVO JOGO começa um jogo novo; se há um salvo, pergunta antes, porque ele será apagado.
  Future<void> _jogar(Mundo mundo, {Config? config}) async {
    if (_salvo != null) {
      final ok = await _perguntar(
        titulo: 'Começar um jogo novo?',
        texto:
            'O jogo em andamento (${JogoSalvo.resumo(_salvo!)}) será apagado. Para guardá-lo, '
            'retome e toque no disquete.',
        chaveNao: const Key('cancelar_novo'),
        chaveSim: const Key('confirmar_novo'),
        sim: 'Jogo novo',
      );
      if (!ok || !mounted) return;
      await JogoSalvo.apagar();
      setState(() => _salvo = null);
    }
    setState(() => _passo = 0);
    await _abrir(
      JogoScreen(
        // o Economia joga no mapa dividido (dono, 16/12/2026: "os países você pode dividir apenas
        // no modo economia"); campanha e desafio do dia nunca são Economia
        mundo: (config?.modo ?? _modo) == Modo.economia
            ? (_mundoEco ?? mundo)
            : mundo,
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
      builder: (ctx) => Theme(
        data: _temaJanela(context),
        child: AlertDialog(
          title: _tituloJanela(Icons.flag, _tijolo, 'Campanha'),
          content: SizedBox(
            width: 460,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (var k = 0; k < kMissoes.length; k++)
                  ListTile(
                    key: Key('missao_$k'),
                    dense: true,
                    enabled: ProgressoCampanha.aberta(estrelas, k),
                    contentPadding: const EdgeInsets.only(left: 4, right: 8),
                    leading: _Quadrado(
                      icone: ProgressoCampanha.aberta(estrelas, k)
                          ? Icons.flag
                          : Icons.lock,
                      cor: ProgressoCampanha.aberta(estrelas, k)
                          ? _tijolo
                          : _b12,
                      lado: 32,
                    ),
                    title: Text(
                      '${k + 1}. ${kMissoes[k].nome}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(kMissoes[k].resumo),
                    trailing: Row(
                      key: Key('estrelas_$k'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var e = 0; e < 3; e++)
                          Icon(
                            e < estrelas[k]
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: const Color(0xFFFFD54F),
                            size: 20,
                          ),
                      ],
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
      builder: (ctx) => Theme(
        data: _temaJanela(context),
        child: AlertDialog(
          title: _tituloJanela(Icons.emoji_events, _ouro, 'Recordes'),
          content: SizedBox(
            width: 420,
            child: lista.isEmpty
                ? Text(
                    'Ainda não há partidas. Termine uma para entrar na tabela.',
                    key: const Key('sem_recordes'),
                    style: _est(15, cor: _b70, peso: FontWeight.w500),
                  )
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (var i = 0; i < lista.length; i++)
                        ListTile(
                          key: Key('recorde_$i'),
                          dense: true,
                          contentPadding: const EdgeInsets.only(left: 4),
                          leading: SizedBox(
                            width: 32,
                            child: Text(
                              '${i + 1}º',
                              textAlign: TextAlign.center,
                              style: _est(
                                16,
                                cor: i == 0 ? const Color(0xFFFFD54F) : _b70,
                              ),
                            ),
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
      builder: (_) => Theme(
        data: _temaJanela(context),
        child: _JogosSalvosDialog(lista: lista, mundos: [mundo, ?_mundoEco]),
      ),
    );
    await _recarregarSalvo(); // a lista pode ter perdido jogos apagados
    if (g == null || !mounted) return;
    final mapa = _mapaDo(g.jogo);
    final p = mapa == null ? null : Partida.deJson(mapa, g.jogo);
    if (mapa == null || p == null) return;
    if (_salvo != null) {
      final ok = await _perguntar(
        titulo: 'Abrir o jogo salvo?',
        texto:
            'Ele toma o lugar do jogo em andamento (${JogoSalvo.resumo(_salvo!)}), que será '
            'apagado. Para guardá-lo, retome e toque no disquete.',
        chaveNao: const Key('cancelar_abrir'),
        chaveSim: const Key('confirmar_abrir'),
        sim: 'Abrir',
      );
      if (!ok || !mounted) return;
      await JogoSalvo.apagar();
      setState(() => _salvo = null);
    }
    await _abrir(
      JogoScreen(
        mundo: mapa,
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
    final mapa = salvo == null ? null : _mapaDo(salvo);
    final p = salvo == null || mapa == null
        ? null
        : Partida.deJson(mapa, salvo);
    if (salvo == null || mapa == null || p == null) {
      // salvo de outra versão do mapa ou corrompido: não dá para retomar
      await JogoSalvo.apagar();
      if (mounted) setState(() => _salvo = null);
      return;
    }
    await _abrir(
      JogoScreen(
        mundo: mapa,
        config: p.config,
        retomada: p,
        jogadoInicial: ((salvo['jogado'] as num?) ?? 0).toDouble(),
        velocidadeInicial: ((salvo['vel'] as num?) ?? 1).toDouble(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inicio = _passo == 0;
    return PopScope(
      // o voltar do Android volta um passo do NOVO JOGO em vez de fechar o app
      canPop: inicio,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu && _passo > 0) setState(() => _passo--);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0B2A52),
        body: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset('assets/fundo_menu.jpg', fit: BoxFit.cover),
            // no início, a arte aparece; nos passos, fica escura para as escolhas se lerem bem
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: inicio
                      ? const [Color(0x00000000), Color(0x40000000)]
                      : const [Color(0xD9061428), Color(0xEB061428)],
                ),
              ),
            ),
            // o painel da esquerda vai até a borda; o recorte da câmera entra no espaço dele
            SafeArea(
              left: false,
              child: _Escala(child: inicio ? _inicio() : _novoJogo()),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ início

  Widget _inicio() {
    final mundo = _mundo;
    final dia = Config.doDia(DateTime.now());
    final estrelas = _estrelas.fold(0, (a, b) => a + b);
    final itens = <Widget>[
      if (_salvo != null)
        _ItemMenu(
          key: const Key('retomar'),
          icone: Icons.play_circle_fill,
          cor: _verde,
          texto: 'RETOMAR',
          sub: JogoSalvo.resumo(_salvo!),
          chaveSub: const Key('resumo_retomar'),
          estilo: _Estilo.destaque,
          aoTocar: mundo == null ? null : () => _retomar(mundo),
        ),
      _ItemMenu(
        key: const Key('novo_jogo'),
        icone: mundo != null ? Icons.play_arrow_rounded : Icons.hourglass_top,
        cor: _verde,
        texto: mundo != null ? 'NOVO JOGO' : 'CARREGANDO',
        estilo: _Estilo.cheio,
        aoTocar: mundo == null ? null : () => setState(() => _passo = 1),
      ),
      // sempre à vista (com 0 jogos, a lista explica como salvar)
      _ItemMenu(
        key: const Key('jogos_salvos'),
        icone: Icons.save,
        cor: _roxo,
        texto: 'JOGOS SALVOS',
        sub: _guardados > 0
            ? 'abrir ou apagar'
            : 'nenhum ainda: use o disquete no jogo',
        fim: _guardados > 0
            ? _Selo('$_guardados', key: const Key('n_jogos_salvos'), cor: _roxo)
            : null,
        aoTocar: mundo == null ? null : () => _jogosSalvos(mundo),
      ),
      _ItemMenu(
        key: const Key('campanha'),
        icone: Icons.flag,
        cor: _tijolo,
        texto: 'CAMPANHA',
        sub: '${kMissoes.length} missões',
        fim: _Estrelas(
          estrelas,
          3 * kMissoes.length,
          key: const Key('estrelas_campanha'),
        ),
        aoTocar: mundo == null ? null : () => _campanha(mundo),
      ),
      _ItemMenu(
        key: const Key('desafio_dia'),
        icone: Icons.today,
        cor: _azul,
        texto: 'DESAFIO DO DIA',
        sub:
            'hoje: ${dia.adversarios + 1} jogadores · ${(dia.limite / 60).round()} min',
        aoTocar: mundo == null ? null : () => _desafioDoDia(mundo),
      ),
      _ItemMenu(
        key: const Key('recordes'),
        icone: Icons.emoji_events,
        cor: _ouro,
        texto: 'RECORDES',
        sub: _melhor == null
            ? 'nenhuma partida ainda'
            : 'melhor: ${_milhar(_melhor!)} pontos',
        chaveSub: const Key('melhor_recorde'),
        aoTocar: _mostrarRecordes,
      ),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final margem = MediaQuery.paddingOf(context).left;
        return Row(
          children: [
            Container(
              width: (c.maxWidth * 0.42).clamp(300.0, 400.0) + margem,
              decoration: const BoxDecoration(
                color: Color(0xEB071A33),
                border: Border(right: BorderSide(color: _b24, width: 2)),
              ),
              padding: EdgeInsets.fromLTRB(16 + margem, 12, 16, 12),
              child: LayoutBuilder(
                builder: (context, c) {
                  const espaco = 7.0;
                  final n = itens.length;
                  // cada item cresce até 56 e encolhe até 40 para caber a lista inteira
                  final altura = ((c.maxHeight - espaco * (n - 1)) / n).clamp(
                    40.0,
                    56.0,
                  );
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < n; i++) ...[
                        if (i > 0) const SizedBox(height: espaco),
                        SizedBox(height: altura, child: itens[i]),
                      ],
                    ],
                  );
                },
              ),
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const Padding(padding: EdgeInsets.all(28), child: _Titulo()),
                  const Positioned(top: 10, right: 12, child: _BotaoSom()),
                  Positioned(
                    right: 16,
                    bottom: 8,
                    child: Text(
                      'v$kVersao',
                      style: _est(12, cor: _b70, peso: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  // ------------------------------------------------------------------ NOVO JOGO

  Widget _novoJogo() => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Etapas(
        passo: _passo,
        escolhas: [
          _nomesModo[_modo]!,
          '$_jogadores jogadores · ${_nomesNivel[_dificuldade]}',
          '${Cores.nomesFaccoes[_cor]} · ${_bonus == 0 ? 'sem bônus' : '+$_bonus aviões'}',
          '',
        ],
        aoVoltar: () => setState(() => _passo--),
        aoIr: (p) => setState(() => _passo = p),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
          child: switch (_passo) {
            1 => _passoModo(),
            2 => _passoRivais(),
            3 => _passoVoce(),
            _ => _passoRitmo(),
          },
        ),
      ),
    ],
  );

  /// Pergunta do passo, em letra grande (encolhe em vez de quebrar a linha).
  Widget _pergunta(String texto, [String? sub]) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(texto, style: _est(22)),
      ),
      if (sub != null) ...[
        const SizedBox(height: 3),
        Text(
          sub,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _est(13, cor: _b70, peso: FontWeight.w500),
        ),
      ],
      const SizedBox(height: 12),
    ],
  );

  /// Linha de baixo de cada passo: um link opcional à esquerda e o botão verde à direita.
  Widget _rodape(Widget botao, {Widget? esquerda}) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      children: [
        if (esquerda != null) Flexible(child: esquerda),
        const Spacer(),
        botao,
      ],
    ),
  );

  Widget _proximo(int para) => _BotaoVerde(
    key: const Key('proximo'),
    texto: 'PRÓXIMO',
    icone: Icons.arrow_forward_rounded,
    aoTocar: () => setState(() => _passo = para),
  );

  static const _modos = [
    (
      Modo.classico,
      Color(0xFF3F8CFF),
      Icons.public,
      'Todos os países iguais. O mais rápido de aprender.',
    ),
    (
      Modo.realista,
      Color(0xFF2FAF5A),
      Icons.terrain,
      'Países de 3 tipos (Potência, Comum e Remoto): cada um produz e defende diferente.',
    ),
    (
      Modo.economia,
      _ouro,
      Icons.attach_money,
      'A guerra mexe nos preços: compre na baixa, venda na alta, evolua países e conquiste.',
    ),
  ];

  /// Passo 1: o modo, em três cartazes.
  Widget _passoModo() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _pergunta('Como você quer jogar?', 'Toque num modo.'),
      Expanded(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (m, cor, icone, texto) in _modos) ...[
              if (m != Modo.classico) const SizedBox(width: 10),
              Expanded(
                child: _CartazModo(
                  key: Key('modo_${m.name}'),
                  cor: cor,
                  icone: icone,
                  nome: _nomesModo[m]!,
                  descricao: texto,
                  destaque: m == Modo.economia ? 'O MAIS COMPLETO' : null,
                  marcado: _modo == m,
                  aoTocar: () => setState(() => _modo = m),
                ),
              ),
            ],
          ],
        ),
      ),
      _rodape(
        _proximo(2),
        esquerda: TextButton.icon(
          key: const Key('como_jogar_economia_menu'),
          style: TextButton.styleFrom(
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 6),
          ),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const ComoJogarEconomia()),
          ),
          icon: const Icon(Icons.menu_book, size: 18),
          label: const Text(
            'Como jogar o Economia',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    ],
  );

  static const _niveis = [
    (
      Dificuldade.facil,
      Icons.sentiment_satisfied_alt,
      Color(0xFF7CE38B),
      'lentos',
    ),
    (Dificuldade.normal, Icons.sentiment_neutral, _laranja, 'espertos'),
    (
      Dificuldade.dificil,
      Icons.sentiment_very_dissatisfied,
      Color(0xFFFF7A6E),
      'rápidos e defendem',
    ),
  ];

  /// Passo 2: quantos jogadores e o nível dos rivais.
  Widget _passoRivais() {
    final rivais = _jogadores - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _pergunta('Contra quantos, e quão difíceis?'),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _Rotulo('JOGADORES (VOCÊ + RIVAIS)'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final n in _opcoes) ...[
                      if (n != _opcoes.first) const SizedBox(width: 8),
                      _Circulo(
                        key: Key('jogadores_$n'),
                        texto: '$n',
                        marcado: _jogadores == n,
                        aoTocar: () => setState(() => _jogadores = n),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _Grupo(cor: _cor, jogadores: _jogadores),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'você e $rivais rivais',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _est(13, cor: _b70, peso: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const _Rotulo('NÍVEL'),
                const SizedBox(height: 8),
                SizedBox(
                  height: 92,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (d, icone, cor, jeito) in _niveis) ...[
                        if (d != Dificuldade.facil) const SizedBox(width: 10),
                        Expanded(
                          child: _CartaoNivel(
                            key: Key('nivel_${d.name}'),
                            icone: icone,
                            cor: cor,
                            nome: _nomesNivel[d]!,
                            sub:
                                'rivais $jeito; começam aos ${d.graca.round()} s',
                            marcado: _dificuldade == d,
                            aoTocar: () => setState(() => _dificuldade = d),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        _rodape(_proximo(3)),
      ],
    );
  }

  /// Passo 3: a cor e o símbolo do jogador e os aviões bônus.
  Widget _passoVoce() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _pergunta('Quem é você?'),
      Expanded(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(
                builder: (_, c) {
                  // 9 + 9: duas linhas de símbolos. O escolhido, grande, só onde cabe do lado
                  const largura = 9 * 46.0 + 8 * 4;
                  final cabe = c.maxWidth >= largura + 100;
                  final nome = Text(
                    Cores.nomesFaccoes[_cor],
                    key: const Key('nome_cor'),
                    maxLines: 1,
                    style: _est(cabe ? 15 : 12),
                  );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const _Rotulo('SUA COR E SÍMBOLO'),
                          if (!cabe) ...[const SizedBox(width: 10), nome],
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: math.min(largura, c.maxWidth),
                            child: Wrap(
                              spacing: 4,
                              runSpacing: 6,
                              children: [
                                for (var i = 0; i < Cores.faccoes.length; i++)
                                  GestureDetector(
                                    key: Key('cor_$i'),
                                    onTap: () => setState(() => _cor = i),
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 120,
                                      ),
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: _cor == i
                                              ? _laranja
                                              : Colors.transparent,
                                          width: 3,
                                        ),
                                      ),
                                      child: EmblemaIcone(
                                        i,
                                        tamanho: 34,
                                        bruto: true,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (cabe) ...[
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                children: [
                                  EmblemaIcone(_cor, tamanho: 58, bruto: true),
                                  const SizedBox(height: 6),
                                  nome,
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),
              const _Rotulo('AVIÕES BÔNUS NO SEU PAÍS'),
              const SizedBox(height: 3),
              Text(
                'Os rivais começam com 25.',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _est(11.5, cor: _b70, peso: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final b in const [0, 25, 50, 100]) ...[
                    if (b != 0) const SizedBox(width: 8),
                    SizedBox(
                      width: 88,
                      child: _Opcao(
                        key: Key('bonus_$b'),
                        texto: b == 0 ? '0' : '+$b',
                        marcada: _bonus == b,
                        aoTocar: () => setState(() => _bonus = b),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
      _rodape(_proximo(4)),
    ],
  );

  static const _duracoes = [
    (0.0, 'Sem limite'),
    (600.0, '10 min'),
    (300.0, 'Relâmpago 5 min'),
  ];

  /// Passo 4: neblina, duração e velocidade, e o JOGAR. O que não vale no modo escolhido fica à
  /// vista, apagado, com o motivo embaixo (botão não some: pedido do dono).
  Widget _passoRitmo() {
    final mundo = _mundo;
    final simples = _modo == Modo.classico;
    final economia = _modo == Modo.economia;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _pergunta('Como vai ser a partida?'),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              children: [
                _LinhaAjuste(
                  rotulo: 'NEBLINA',
                  dica: simples
                      ? 'Só nos modos Realista e Economia.'
                      : 'Os aviões dos países longe de você e dos aliados ficam escondidos.',
                  opcoes: [
                    for (final sim in const [false, true])
                      _Opcao(
                        key: Key(sim ? 'neblina_sim' : 'neblina_nao'),
                        texto: sim ? 'Com neblina' : 'Sem neblina',
                        marcada: simples ? !sim : _neblina == sim,
                        aoTocar: simples
                            ? null
                            : () => setState(() => _neblina = sim),
                        fonte: 15,
                      ),
                  ],
                ),
                _LinhaAjuste(
                  rotulo: 'DURAÇÃO',
                  dica: economia
                      ? 'No Economia a partida é sem limite de tempo.'
                      : 'Com limite, no fim vence quem tem mais mundo.',
                  opcoes: [
                    for (final (v, nome) in _duracoes)
                      _Opcao(
                        key: Key('duracao_${v.round()}'),
                        texto: nome,
                        marcada: economia ? v == 0 : _limite == v,
                        aoTocar: economia && v != 0
                            ? null
                            : () => setState(() => _limite = v),
                        fonte: 15,
                      ),
                  ],
                ),
                _LinhaAjuste(
                  rotulo: 'VELOCIDADE',
                  dica:
                      'Acelera tudo: produção, aviões e rivais. Muda também no jogo.',
                  opcoes: [
                    for (final v in kVelocidades)
                      _Opcao(
                        key: Key('velocidade_$v'),
                        texto: rotuloVelocidade(v),
                        marcada: _velocidade == v,
                        aoTocar: () => _mudarVelocidade(v),
                        fonte: 15,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        _rodape(
          _BotaoVerde(
            key: const Key('jogar'),
            texto: 'JOGAR',
            icone: Icons.play_arrow_rounded,
            aoTocar: mundo == null ? null : () => _jogar(mundo),
          ),
        ),
      ],
    );
  }
}

/// Desenha o menu numa área de pelo menos 720×340 e, em tela menor, encolhe tudo por igual em vez
/// de estourar.
class _Escala extends StatelessWidget {
  const _Escala({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      // a escala que faz caber 720×340; a área desenhada tem o formato da tela (sem faixas vazias)
      final s = math.min(1.0, math.min(c.maxWidth / 720, c.maxHeight / 340));
      if (s == 1) return child;
      return FittedBox(
        child: SizedBox(
          width: c.maxWidth / s,
          height: c.maxHeight / s,
          child: child,
        ),
      );
    },
  );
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
          _TextoContornado('HELLO', 96, Color(0xFFE23B3B)),
          _TextoContornado('WORLD', 66, Color(0xFF3F8CFF)),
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

/// Quadradinho colorido com um ícone branco (cada item da lista tem o seu).
class _Quadrado extends StatelessWidget {
  const _Quadrado({required this.icone, required this.cor, this.lado = 36});

  final IconData icone;
  final Color cor;
  final double lado;

  @override
  Widget build(BuildContext context) => Container(
    width: lado,
    height: lado,
    decoration: BoxDecoration(
      color: cor,
      borderRadius: BorderRadius.circular(lado * 0.28),
    ),
    child: Icon(icone, color: Colors.white, size: lado * 0.64),
  );
}

enum _Estilo { normal, destaque, cheio }

/// Item da lista do início: quadradinho colorido, nome, uma linha de informação e a seta.
/// [_Estilo.cheio] é o NOVO JOGO (verde); [_Estilo.destaque], o RETOMAR (contorno verde).
class _ItemMenu extends StatelessWidget {
  const _ItemMenu({
    super.key,
    required this.icone,
    required this.cor,
    required this.texto,
    required this.aoTocar,
    this.sub,
    this.chaveSub,
    this.fim,
    this.estilo = _Estilo.normal,
  });

  final IconData icone;
  final Color cor;
  final String texto;
  final String? sub;
  final Key? chaveSub;
  final Widget? fim;
  final _Estilo estilo;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    final cheio = estilo == _Estilo.cheio;
    final destaque = estilo == _Estilo.destaque;
    final borda = BorderRadius.circular(14);
    return Opacity(
      opacity: aoTocar == null ? 0.5 : 1,
      child: Material(
        color: cheio ? _verde : (destaque ? const Color(0x332FBF71) : _b08),
        shape: RoundedRectangleBorder(
          borderRadius: borda,
          side: BorderSide(
            color: destaque ? _verde : (cheio ? Colors.white : _b12),
            width: destaque || cheio ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: aoTocar,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                _Quadrado(
                  icone: icone,
                  cor: cheio ? const Color(0x33FFFFFF) : cor,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        texto,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _est(cheio ? 18 : 15.5, espaco: 1),
                      ),
                      if (sub != null)
                        Text(
                          sub!,
                          key: chaveSub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _est(11.5, cor: _b70, peso: FontWeight.w600),
                        ),
                    ],
                  ),
                ),
                if (fim != null) ...[fim!, const SizedBox(width: 4)],
                const Icon(Icons.chevron_right, color: _b54, size: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Número num selo redondo (quantos jogos salvos há).
class _Selo extends StatelessWidget {
  const _Selo(this.texto, {super.key, required this.cor});

  final String texto;
  final Color cor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: cor,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(texto, style: _est(13)),
  );
}

/// Estrelas ganhas de quantas há (CAMPANHA).
class _Estrelas extends StatelessWidget {
  const _Estrelas(this.n, this.de, {super.key});

  final int n;
  final int de;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.star_rounded, color: Color(0xFFFFE066), size: 18),
      const SizedBox(width: 2),
      Text('$n/$de', style: _est(13)),
    ],
  );
}

/// Os 4 passos do NOVO JOGO numa coluna à esquerda: o atual em laranja, os feitos com visto e a
/// escolha embaixo; tocar num passo vai até ele.
class _Etapas extends StatelessWidget {
  const _Etapas({
    required this.passo,
    required this.escolhas,
    required this.aoVoltar,
    required this.aoIr,
  });

  final int passo;
  final List<String> escolhas;
  final VoidCallback aoVoltar;
  final ValueChanged<int> aoIr;

  static const _nomes = ['Modo', 'Rivais', 'Você', 'Ritmo'];
  static const _dicas = [
    'Simples, Realista, Economia',
    'quantos e qual nível',
    'cor e aviões bônus',
    'neblina, tempo, velocidade',
  ];

  @override
  Widget build(BuildContext context) {
    final margem = MediaQuery.paddingOf(context).left;
    return Container(
      width: 214 + margem,
      color: const Color(0xF2071A33),
      padding: EdgeInsets.fromLTRB(10 + margem, 8, 12, 10),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextButton.icon(
              key: const Key('voltar'),
              style: TextButton.styleFrom(
                foregroundColor: _b70,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                textStyle: _est(14, peso: FontWeight.w700).copyWith(
                  fontFamily: Theme.of(
                    context,
                  ).textTheme.labelLarge?.fontFamily,
                ),
              ),
              onPressed: aoVoltar,
              icon: const Icon(Icons.arrow_back, size: 20),
              label: Text(passo == 1 ? 'Menu' : 'Voltar'),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text('NOVO JOGO', style: _est(19, espaco: 2)),
            ),
            const SizedBox(height: 12),
            for (var k = 1; k <= 4; k++)
              _Etapa(
                key: Key('etapa_$k'),
                n: k,
                nome: _nomes[k - 1],
                sub: k < passo ? escolhas[k - 1] : _dicas[k - 1],
                atual: k == passo,
                feita: k < passo,
                aoTocar: k == passo ? null : () => aoIr(k),
              ),
          ],
        ),
      ),
    );
  }
}

class _Etapa extends StatelessWidget {
  const _Etapa({
    super.key,
    required this.n,
    required this.nome,
    required this.sub,
    required this.atual,
    required this.feita,
    required this.aoTocar,
  });

  final int n;
  final String nome;
  final String sub;
  final bool atual;
  final bool feita;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: aoTocar,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: atual ? _laranja : (feita ? _verde : _b12),
              shape: BoxShape.circle,
              border: Border.all(color: atual ? Colors.white : _b24, width: 2),
            ),
            child: feita
                ? const Icon(Icons.check, color: Colors.white, size: 18)
                : Text('$n', style: _est(15, cor: atual ? _tinta : _b70)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nome,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _est(15, cor: atual || feita ? Colors.white : _b54),
                ),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _est(
                    10.5,
                    cor: atual ? _b70 : _b54,
                    peso: FontWeight.w600,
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

/// Botão verde grande (PRÓXIMO, JOGAR).
class _BotaoVerde extends StatelessWidget {
  const _BotaoVerde({
    super.key,
    required this.texto,
    required this.icone,
    required this.aoTocar,
  });

  final String texto;
  final IconData icone;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: _verde,
        disabledBackgroundColor: Colors.white24,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        // o estilo do botão não herda a fonte do tema: ela vai junto
        textStyle: TextStyle(
          fontFamily: Theme.of(context).textTheme.labelLarge?.fontFamily,
          fontSize: 20,
          fontWeight: FontWeight.w900,
          letterSpacing: 2,
        ),
      ),
      onPressed: aoTocar,
      icon: Icon(icone, size: 30),
      label: Text(texto),
    ),
  );
}

/// Cartaz de um modo (passo 1): figura colorida em cima, nome e explicação embaixo.
class _CartazModo extends StatelessWidget {
  const _CartazModo({
    super.key,
    required this.cor,
    required this.icone,
    required this.nome,
    required this.descricao,
    required this.marcado,
    required this.aoTocar,
    this.destaque,
  });

  /// Selo no alto do cartaz.
  final String? destaque;
  final Color cor;
  final IconData icone;
  final String nome;
  final String descricao;
  final bool marcado;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 120),
    decoration: BoxDecoration(
      color: const Color(0xF2081830),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: marcado ? _laranja : _b24,
        width: marcado ? 3 : 2,
      ),
      boxShadow: marcado
          ? const [BoxShadow(color: Color(0x66FFB020), blurRadius: 14)]
          : null,
    ),
    clipBehavior: Clip.antiAlias,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: aoTocar,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color.lerp(cor, Colors.white, 0.15)!,
                      Color.lerp(cor, Colors.black, 0.30)!,
                    ],
                  ),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: FittedBox(
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(icone, color: Colors.white, size: 56),
                        ),
                      ),
                    ),
                    if (destaque != null)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xCC081830),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(destaque!, style: _est(10)),
                        ),
                      ),
                    if (marcado)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            color: _laranja,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check,
                            color: _tinta,
                            size: 18,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _est(18),
                  ),
                  const SizedBox(height: 4),
                  // 4 linhas fixas: as figuras dos três cartazes ficam do mesmo tamanho
                  SizedBox(
                    height: 56,
                    child: Text(
                      descricao,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: _est(12, cor: _b70, peso: FontWeight.w500),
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

/// Número de jogadores num círculo (passo 2).
class _Circulo extends StatelessWidget {
  const _Circulo({
    super.key,
    required this.texto,
    required this.marcado,
    required this.aoTocar,
  });

  final String texto;
  final bool marcado;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: aoTocar,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      width: 50,
      height: 50,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: marcado ? _laranja : _b12,
        shape: BoxShape.circle,
        border: Border.all(color: marcado ? Colors.white : _b24, width: 2),
      ),
      child: Text(texto, style: _est(19, cor: marcado ? _tinta : Colors.white)),
    ),
  );
}

/// Os símbolos de você e dos rivais, um sobre o outro (passo 2).
class _Grupo extends StatelessWidget {
  const _Grupo({required this.cor, required this.jogadores});

  /// Identidade escolhida pelo jogador: ela troca de lugar com a de quem a teria (`Cores.escolher`).
  final int cor;
  final int jogadores;

  @override
  Widget build(BuildContext context) {
    // muitos jogadores ficam mais juntos, para a fila caber
    const s = 30.0;
    final passo = math.min(s * 0.62, 270 / (jogadores - 1));
    final ids = [
      for (var f = 0; f < jogadores; f++) f == 0 ? cor : (f == cor ? 0 : f),
    ];
    return SizedBox(
      width: s + (jogadores - 1) * passo,
      height: s,
      child: Stack(
        children: [
          for (var k = jogadores - 1; k >= 0; k--)
            Positioned(
              left: k * passo,
              child: EmblemaIcone(ids[k], tamanho: s, bruto: true),
            ),
        ],
      ),
    );
  }
}

/// Cartão de um nível (passo 2): carinha, nome e quando os rivais começam.
class _CartaoNivel extends StatelessWidget {
  const _CartaoNivel({
    super.key,
    required this.icone,
    required this.cor,
    required this.nome,
    required this.sub,
    required this.marcado,
    required this.aoTocar,
  });

  final IconData icone;
  final Color cor;
  final String nome;
  final String sub;
  final bool marcado;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: aoTocar,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      decoration: BoxDecoration(
        color: marcado ? const Color(0x33FFB020) : _b08,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: marcado ? _laranja : _b24,
          width: marcado ? 3 : 2,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 6),
      // carinha e nome em cima, a explicação embaixo na largura toda (cabe em tela estreita)
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icone, color: cor, size: 28),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  nome,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _est(17),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Expanded(
            child: Text(
              sub,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: _est(11.5, cor: _b70, peso: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Uma linha do passo 4: o nome à esquerda, as opções lado a lado e, embaixo, a explicação.
class _LinhaAjuste extends StatelessWidget {
  const _LinhaAjuste({
    required this.rotulo,
    required this.dica,
    required this.opcoes,
  });

  final String rotulo;
  final String dica;
  final List<Widget> opcoes;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 104,
          height: 42,
          child: Align(alignment: Alignment.centerLeft, child: _Rotulo(rotulo)),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  for (var i = 0; i < opcoes.length; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(child: opcoes[i]),
                  ],
                ],
              ),
              const SizedBox(height: 3),
              Text(
                dica,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _est(11.5, cor: _b70, peso: FontWeight.w600),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Text(
    texto,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: _est(12, cor: _b70, peso: FontWeight.w800, espaco: 2.5),
  );
}

/// Pílula de escolha (bônus, neblina, duração, velocidade). Sem [aoTocar], fica apagada: a opção
/// não vale no modo escolhido.
class _Opcao extends StatelessWidget {
  const _Opcao({
    super.key,
    required this.texto,
    required this.marcada,
    required this.aoTocar,
    this.fonte = 18,
  });

  final String texto;
  final bool marcada;
  final VoidCallback? aoTocar;
  final double fonte;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: aoTocar == null ? 0.4 : 1,
    child: GestureDetector(
      onTap: aoTocar,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: marcada ? _laranja : const Color(0x26FFFFFF),
          borderRadius: BorderRadius.circular(21),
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
              color: marcada ? _tinta : Colors.white,
              fontSize: fonte,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Liga e desliga os sons e a vibração do jogo (fica guardado no aparelho): o botão redondo do
/// canto, sobre o mapa.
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
  Widget build(BuildContext context) => Tooltip(
    message: Som.ligado
        ? 'Som e vibração: ligados'
        : 'Som e vibração: desligados',
    child: Material(
      color: const Color(0x66000000),
      shape: const CircleBorder(side: BorderSide(color: _b24, width: 2)),
      child: InkWell(
        key: const Key('som'),
        customBorder: const CircleBorder(),
        onTap: () async {
          await Som.definir(!Som.ligado);
          if (mounted) setState(() {});
        },
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(
            Som.ligado ? Icons.volume_up : Icons.volume_off,
            color: Colors.white,
            size: 24,
          ),
        ),
      ),
    ),
  );
}

/// A lista dos jogos salvos pelo disquete: o símbolo do jogador, o tipo de jogo, quando foi salvo e
/// o resumo; tocar abre (devolve o jogo), a lixeira pede confirmação e apaga. Jogo de outra versão
/// do mapa aparece apagado ("não abre mais").
class _JogosSalvosDialog extends StatefulWidget {
  const _JogosSalvosDialog({required this.lista, required this.mundos});

  final List<JogoGuardado> lista;

  /// Os mapas do jogo (o de hoje e o dividido do Economia): o salvo abre no que tem a assinatura dele.
  final List<Mundo> mundos;

  @override
  State<_JogosSalvosDialog> createState() => _JogosSalvosDialogState();
}

class _JogosSalvosDialogState extends State<_JogosSalvosDialog> {
  late final List<JogoGuardado> _lista = [...widget.lista];

  /// Jogo com a lixeira já tocada, esperando o "Apagar".
  int? _confirmando;

  bool _abre(JogoGuardado g) => mapaDoJogo(g.jogo, widget.mundos) != null;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: _tituloJanela(Icons.save, _roxo, 'Jogos salvos'),
    content: SizedBox(
      width: 480,
      child: _lista.isEmpty
          ? Text(
              'Nenhum jogo salvo ainda. No jogo, toque no disquete (canto de baixo, à esquerda) '
              'para guardar o jogo daquele momento.',
              key: const Key('sem_jogos_salvos'),
              style: _est(15, cor: _b70, peso: FontWeight.w500),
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
                              foregroundColor: const Color(0xFFFF6B6B),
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
                            color: _b70,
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
