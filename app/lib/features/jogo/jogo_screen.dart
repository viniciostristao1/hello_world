import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show DisplayFeatureType, lerpDouble;

import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/scheduler.dart';

import '../../game/campanha.dart';
import '../../game/partida.dart';
import '../../models/continente.dart';
import '../../models/mundo.dart';
import '../../game/pontuacao.dart';
import '../../services/jogo_salvo.dart';
import '../../services/jogos_salvos.dart';
import '../../services/primeira_compra.dart';
import '../../services/progresso_campanha.dart';
import '../../services/recordes.dart';
import '../../services/som.dart';
import '../../services/velocidade_salva.dart';
import '../../theme/cores.dart';
import 'camera.dart';
import 'como_jogar_economia.dart';
import 'continentes_bar.dart';
import 'desenho.dart';
import 'jogadores_panel.dart';
import 'mapa_painter.dart';
import 'estilo_jogo.dart';
import 'recados.dart';
import 'relogio_sessao.dart';

part 'bolsa_tela.dart';
part 'pregao.dart';

/// Velocidades escolhíveis no jogo (a de 1× é a padrão).
const List<double> kVelocidades = [0.25, 0.5, 1, 1.5, 2, 3];

/// Quanto tempo o dedo fica parado num país seu para marcá-lo sem tocar (é como se marca no modo
/// automático, onde o toque divide os aviões). Mais longo que o padrão do Flutter (0,5 s) para não
/// confundir com o início de um arrasto para atacar. Os 50% vêm do 2º toque, não daqui (v0.19.1).
const Duration kTempoSegurar = Duration(milliseconds: 900);

/// Economia: largura a partir da qual o dinheiro e o Mercado (com os preços, v0.36.0) cabem na linha do
/// topo, ao lado do voltar. Abaixo disso (celular pequeno deitado) os dois vão para uma 2ª linha.
const double kLarguraEconomiaNoTopo = 800;

/// Margem dos botões num lado da tela. O furo da câmera quase sempre fica no meio da lateral, com os cantos
/// livres (pedido do dono, 31/12/2026: o voltar encosta no canto): só conta se está na altura dos botões, no
/// alto ou embaixo. Sem furo desse lado, vale a margem que o aparelho pedir.
double margemDaCamera(
  MediaQueryData m, {
  required bool esquerda,
  required bool noAlto,
}) {
  const altura = 64.0;
  final meio = m.size.width / 2;
  final furos = [
    for (final x in m.displayFeatures)
      if (x.type == DisplayFeatureType.cutout &&
          (x.bounds.center.dx < meio) == esquerda)
        x.bounds,
  ];
  final cantoLivre =
      furos.isNotEmpty &&
      !furos.any(
        (b) => noAlto ? b.top < altura : b.bottom > m.size.height - altura,
      );
  if (cantoLivre) return 0;
  return esquerda ? m.padding.left : m.padding.right;
}

/// Velocidades dos aviões novos (produção) escolhíveis no jogo.
const List<double> kProducoes = [0.25, 0.5, 1, 1.5, 2.5];

String rotuloVelocidade(double v) =>
    '${v.toString().replaceAll('.', ',').replaceAll(RegExp(r',0$'), '')}×';

/// Zoom animado da câmera até um continente (0,7 s).
class _AnimacaoCamera {
  _AnimacaoCamera(
    this.deEscala,
    this.deDesloc,
    this.paraEscala,
    this.paraDesloc,
  );

  final double deEscala;
  final Offset deDesloc;
  final double paraEscala;
  final Offset paraDesloc;
  double t = 0;
}

/// Tela da partida. Um dedo começando num país seu arrasta a seta; começando fora, move o mapa;
/// dois dedos dão zoom.
class JogoScreen extends StatefulWidget {
  const JogoScreen({
    super.key,
    required this.mundo,
    required this.config,
    this.retomada,
    this.jogadoInicial = 0,
    this.velocidadeInicial = 1,
  });

  final Mundo mundo;
  final Config config;

  /// Jogo salvo que continua de onde parou (botão Retomar do menu); nulo = jogo novo.
  final Partida? retomada;

  /// Segundos já jogados antes de retomar (o menu mostra em minutos).
  final double jogadoInicial;
  final double velocidadeInicial;

  @override
  State<JogoScreen> createState() => JogoScreenState();
}

class JogoScreenState extends State<JogoScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late Partida partida =
      widget.retomada ?? Partida.nova(widget.mundo, widget.config);
  final Camera camera = Camera();
  final ValueNotifier<int> _quadro = ValueNotifier(0);
  late final Ticker _ticker;

  GestoSeta? _gesto;
  final Set<int> _selecao = {};

  /// Parte dos aviões que o próximo envio por toque manda (1 = todos; 0,5 = metade). O 2º toque no
  /// país marcado passa para 0,5 (pedido do dono, 15/12/2026: segurar era difícil).
  double _fracao = 1;
  Efeitos _efeitos = Efeitos();

  /// País tocado para começar, à espera da confirmação. Antes, o toque iniciava o jogo na hora, e
  /// toques perdidos no mapa (depois de escolher um continente, por exemplo) começavam o jogo sem o jogador.
  int? _candidato;

  /// Barra inferior com os continentes aberta?
  bool barraContinentes = false;
  _AnimacaoCamera? _animCamera;

  /// Onde o último dedo encostou. O `onScaleStart` só chega depois de o dedo já ter andado alguns
  /// pixels; a origem do arrasto tem de ser decidida pelo ponto do toque, não por esse.
  Offset? _toqueInicial;
  bool _pausado = false;

  /// O jogo parou sozinho porque uma IA convidou o jogador: ao responder, volta a correr.
  bool _pausouPeloConvite = false;

  @visibleForTesting
  bool get pausado => _pausado;

  /// Modo automático (botão do topo, pedido do dono, 14/12/2026): tocar num país seu divide os
  /// aviões dele entre os 2 seus com menos (`Partida.distribuir`). Arrastar continua mandando tudo
  /// para onde o dedo soltar, e segurar continua marcando o país (é por aí que se usa o ⬆ de
  /// melhorias com o automático ligado).
  bool automatico = false;

  /// Segundos (de relógio, não de jogo) que faltam para sumir a mensagem que explica o automático.
  double _avisoAuto = 0;

  /// Dica curta na linha de mensagens (⬆ tocado sem país marcado; começo do Economia) e os segundos de
  /// relógio que ainda fica.
  String? _dica;
  double _dicaPor = 0;

  /// Há quantos segundos a dica está no ar: a comprida (8 ou 9 s) passa 4 s na frente dos fatos e depois
  /// espera por eles.
  double _dicaHa = 0;

  void _mostrarDica(String texto, {double segundos = 4}) {
    _dica = texto;
    _dicaPor = segundos;
    _dicaHa = 0;
  }

  /// A linha de mensagens, embaixo (v0.36.0), e o último fato de cada lista já posto nela.
  final FilaDeRecados _recados = FilaDeRecados();
  Aviso? _ultimoAviso;
  EventoEconomia? _ultimaDivida;
  EventoMercado? _ultimoNoMercado;
  Noticia? _ultimaNoticia;
  double _ultimaEncomenda =
      0; // o prazo dela: cada uma vence depois da anterior

  /// A janela por cima do mapa para o relógio das mensagens: elas esperam o jogador voltar.
  ModalRoute<void>? _rota;

  /// O Mercado está aberto, com o jogo andando por baixo: o que é dele passa no letreiro de lá, e o convite
  /// de aliança aparece por cima da janela.
  bool _mercadoAberto = false;

  /// O que está marcado (países e 100% ou 50%), há quantos segundos e quantas marcas esta partida já teve:
  /// a instrução passa na frente dos fatos nas primeiras [_marcasGuiadas] (depois o jogador já sabe) e
  /// sempre que ele escolhe 50%, que não aparece no mapa.
  int? _marca;
  double _marcaHa = 0;
  int _marcas = 0;
  static const _marcasGuiadas = 6;

  /// Velocidade do jogo (a produção de 1 tropa/s, o voo e a IA andam juntos). Uma das `kVelocidades`.
  double velocidade = 1;
  Duration _ultimo = Duration.zero;
  Size _tela = Size.zero;
  bool _ajustado = false;
  double _escalaInicio = 1;
  bool _zoom = false;
  bool _avisouFim = false;

  /// Pontuação da partida terminada e a posição nos recordes (nulo = fora dos 10 melhores).
  int _pontos = 0;
  int? _posicao;

  /// Estrelas ganhas na missão que acabou (0 = não venceu).
  int _estrelas = 0;

  /// Segundos de jogo de verdade (sem contar pausa nem painel aberto nem a velocidade escolhida).
  late double jogado = widget.jogadoInicial;
  double _desdeSalvar = 0;

  @override
  void initState() {
    super.initState();
    Cores.escolher(widget.config.cor);
    velocidade = widget.velocidadeInicial;
    // jogo retomado começa pausado: o jogador se situa antes de o relógio correr
    _pausado = widget.retomada != null;
    WidgetsBinding.instance.addObserver(this);
    _marcarFatos(); // jogo retomado: o que já aconteceu não é novidade
    _ticker = createTicker(_aCadaQuadro)..start();
    if (partida.economia) {
      PrimeiraCompra.feita().then((v) {
        if (mounted) setState(() => _guia = !v);
      });
    }
  }

  /// Ainda não comprou nada na Bolsa neste aparelho: quando o dinheiro der para o recurso mais
  /// barato, a loja acende e a dica chama uma vez.
  bool _guia = false;
  bool _chamou = false;

  void _chamarParaABolsa() {
    if (!_guia || _chamou || !mounted || partida.acabou || !partida.iniciada) {
      return;
    }
    if (partida.podeComprar(kJogador, Recurso.alimentos) !=
        RespostaBolsa.feito) {
      return;
    }
    setState(() => _chamou = true); // a loja acende
    _mostrarDica(
      'Você já pode comprar na Bolsa: toque na loja, no alto',
      segundos: 8,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rota = ModalRoute.of(context);
  }

  // ---- a linha de mensagens (v0.36.0) ----

  void _marcarFatos() {
    final e = partida.eco;
    _ultimoAviso = partida.avisos.lastOrNull;
    _ultimaDivida = e?.eventos.lastOrNull;
    _ultimoNoMercado = e?.eventosMercado.lastOrNull;
    _ultimaNoticia = e?.bolsa.noticias.lastOrNull;
    for (final x in e?.bolsa.encomendas ?? const <Encomenda>[]) {
      _ultimaEncomenda = math.max(_ultimaEncomenda, x.expira);
    }
  }

  static Iterable<T> _depoisDe<T extends Object>(List<T> l, T? ultimo) {
    var i = l.length;
    while (i > 0 && !identical(l[i - 1], ultimo)) {
      i--;
    }
    return l.skip(i);
  }

  /// Põe na fila o que aconteceu desde o último quadro.
  void _juntarFatos() {
    for (final a in _depoisDe(partida.avisos, _ultimoAviso)) {
      final seu = a.a == kJogador || a.b == kJogador;
      final guerra = a.tipo == TipoAviso.guerra;
      _recados.por(
        Recado(
          textoDoAviso(a),
          icone: guerra ? Icons.local_fire_department : Icons.handshake,
          corIcone: guerra ? kVermelho : kAzulAlianca,
          vez: seu ? Vez.urgente : Vez.outros,
          segundos: seu ? 5 : 3,
        ),
      );
    }
    final e = partida.eco;
    if (e != null) {
      for (final x in _depoisDe(e.eventos, _ultimaDivida)) {
        _recados.por(
          Recado(
            textoDoEventoEco(x),
            chave: 'aviso_divida',
            icone: Icons.account_balance,
            fundo: x.tipo == EventoDivida.paga
                ? const Color(0xE61B5E20)
                : const Color(0xE6B71C1C),
            vez: Vez.urgente,
            segundos: 6,
          ),
        );
      }
      for (final x in _depoisDe(e.eventosMercado, _ultimoNoMercado)) {
        if (_mercadoAberto) break;
        _recados.por(
          Recado(
            textoDoEventoMercado(x),
            chave: 'aviso_mercado',
            icone: Icons.storefront,
            fundo: switch (x.tipo) {
              TipoEventoMercado.aceita => const Color(0xE61B5E20),
              TipoEventoMercado.nova => const Color(0xE60D47A1),
              TipoEventoMercado.retirada ||
              TipoEventoMercado.mercadoContra ||
              TipoEventoMercado.semDinheiro => const Color(0xE6B34700),
            },
            vez: Vez.seu,
            aoTocar: () => _abrirMercado(AbaDoMercado.trocas),
          ),
        );
      }
      for (final n in _depoisDe(e.bolsa.noticias, _ultimaNoticia)) {
        if (n.tipo == TipoNoticia.dividendos) Som.tocar(Efeito.moeda);
        if (!_mercadoAberto && noticiaNaLinha(n)) {
          _recados.por(recadoDaNoticia(partida, n, abrirMercado));
        }
      }
      for (final x in e.bolsa.encomendas) {
        if (_mercadoAberto) break;
        if (x.expira > _ultimaEncomenda) _recados.por(_encomenda(x));
      }
    }
    _marcarFatos();
  }

  Recado _encomenda(Encomenda x) =>
      recadoDaEncomenda(partida, x, () => _abrirMercado(AbaDoMercado.trocas));

  Recado get _instrucaoDoMarcado => Recado(
    _fracao < 1
        ? '${(_fracao * 100).round()}% dos aviões: toque no destino (no seu país de novo desmarca)'
        : 'Agora toque no destino. Tocar de novo no seu país manda só 50%',
  );

  /// Passaram [real] segundos de verdade: decide o que a linha mostra.
  void _passarRecados(double real) {
    _juntarFatos();
    if (!partida.iniciada || partida.acabou) {
      _recados.limpar();
      return;
    }
    final marca = _selecao.isEmpty
        ? null
        : Object.hash(Object.hashAll(_selecao), _fracao);
    if (marca == _marca) {
      _marcaHa += real;
    } else {
      _marca = marca;
      _marcaHa = 0;
      if (marca != null) _marcas++;
    }
    final guia =
        marca != null &&
        _marcaHa < 4 &&
        (_fracao < 1 || _marcas <= _marcasGuiadas);
    final dica = _dica == null ? null : Recado(_dica!, chave: 'dica');
    final dicaNova =
        dica != null &&
        (_dicaHa < 4 || _recados.correndo && dica.mesmoQue(_recados.atual));
    final encomenda = partida.economia ? encomendaParaEntregar(partida) : null;
    _recados.passar(
      _rota?.isCurrent ?? true ? real : 0,
      resposta: guia
          ? _instrucaoDoMarcado
          : _avisoAuto > 0
          ? const Recado(
              'Modo automático ligado: toque num país seu para dividir os aviões entre os 2 mais fracos',
            )
          : dicaNova
          ? dica
          : null,
      fixos: [
        if (marca != null) _instrucaoDoMarcado,
        ?dica,
        if (_pausado && partida.pedido == null)
          const Recado(
            'Jogo pausado. Você pode dar ordens: elas saem ao continuar ▶',
          ),
        if (partida.missaoPedeGuerra)
          const Recado(
            'Só falta tirar dos aliados: toque em Jogadores e declare guerra',
            icone: Icons.flag,
            corIcone: kLaranja,
          ),
        if (encomenda != null) _encomenda(encomenda),
      ],
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      // saiu do app (ou puxou a barra do sistema): pausa, para voltar com o jogo parado
      if (partida.iniciada && !partida.acabou) _pausado = true;
      _salvar();
      if (mounted) setState(() {});
    }
  }

  /// Guarda o jogo para o botão Retomar; jogo acabado apaga o salvo. Não faz nada antes de o jogador
  /// escolher o país inicial.
  void _salvar() {
    if (!partida.iniciada) return;
    if (partida.acabou) {
      JogoSalvo.apagar();
      return;
    }
    JogoSalvo.salvar(_paraSalvar());
  }

  /// O jogo como fica guardado (o mesmo para o Retomar e para o disquete): a partida, o tempo
  /// jogado, quanto do mundo é seu e a velocidade.
  Map<String, dynamic> _paraSalvar() => {
    ...partida.toJson(),
    'jogado': jogado,
    'dom': partida.dominio(kJogador),
    'vel': velocidade,
  };

  /// Disquete (pedido do dono, v0.22.0): guarda uma cópia do jogo agora na lista JOGOS SALVOS do
  /// menu. O desafio do dia não se salva: ele vale uma tentativa, e com cópias daria para voltar atrás.
  Future<void> salvarJogo() async {
    if (partida.config.desafio != null) {
      _mostrarDica('O desafio do dia não se salva: vale uma tentativa só');
      return;
    }
    if (!partida.iniciada || partida.acabou) return;
    final r = await JogosSalvos.salvar(_paraSalvar());
    if (!mounted) return;
    _mostrarDica(
      !r.ok
          ? 'Não deu para salvar o jogo neste aparelho'
          : r.saiu
          ? 'Jogo salvo. O mais antigo saiu da lista (cabem ${JogosSalvos.maximo}). No menu: JOGOS SALVOS'
          : 'Jogo salvo. Para abrir depois: JOGOS SALVOS, no menu',
    );
  }

  @override
  void dispose() {
    _salvar();
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _quadro.dispose();
    super.dispose();
  }

  void _aCadaQuadro(Duration t) {
    final real = (t - _ultimo).inMicroseconds / 1e6;
    final dt = real.clamp(0.0, 0.05);
    _ultimo = t;
    if (!_pausado) {
      partida.avancar(dt * velocidade);
      _sons();
      _chamarParaABolsa();
      if (partida.pedido != null && mounted) {
        // convite de aliança: o jogo para até o jogador responder
        _pausado = true;
        _pausouPeloConvite = true;
        setState(() {});
      }
      if (partida.iniciada && !partida.acabou) {
        jogado += dt;
        _desdeSalvar += dt;
      }
    }
    final anim = _animCamera;
    if (anim != null) {
      anim.t = math.min(1, anim.t + dt / 0.7);
      final k = Curves.easeInOutCubic.transform(anim.t);
      camera.escala = lerpDouble(anim.deEscala, anim.paraEscala, k)!;
      camera.desloc = Offset.lerp(anim.deDesloc, anim.paraDesloc, k)!;
      if (anim.t >= 1) _animCamera = null;
    }
    // tempo de relógio (o dt do jogo é limitado a 0,05 s por quadro); a que corre fica até o fim do texto
    final correndo = _recados.correndo;
    if (_dica != null && !_recados.mostraFato) {
      _dicaHa += real;
      _dicaPor -= real;
      if (_dicaPor <= 0 && !correndo) _dica = null;
    }
    if (_avisoAuto > 0) {
      _avisoAuto = math.max(correndo ? 0.01 : 0, _avisoAuto - real);
    }
    if (_desdeSalvar >= 5) {
      _desdeSalvar = 0;
      _salvar();
    }
    // país marcado que foi conquistado sai da seleção; a mensagem "toque no destino" e o botão de
    // melhorias dependem dela, então a tela se refaz
    final marcados = _selecao.length;
    _selecao.removeWhere((i) => partida.estado[i].dono != kJogador);
    if (_selecao.length != marcados && mounted) {
      setState(() {
        if (_selecao.isEmpty) _fracao = 1;
      });
    }
    _passarRecados(real);
    _quadro.value++;
    if (partida.acabou && !_avisouFim && mounted) {
      _avisouFim = true;
      // acabou com o Mercado aberto: ele (e o que estiver por cima dele) sai da frente do placar
      if (_mercadoAberto && _rota != null) {
        Navigator.of(context).popUntil((r) => identical(r, _rota));
      }
      JogoSalvo.apagar();
      Som.tocar(
        partida.resultado == Resultado.vitoria
            ? Efeito.vitoria
            : Efeito.derrota,
      );
      _pontos = calcularPontos(partida);
      if (partida.missao != null) {
        _estrelas = partida.resultado == Resultado.vitoria
            ? estrelasDaVitoria(partida.missao!, partida.tempo)
            : 0;
        if (_estrelas > 0) {
          ProgressoCampanha.registrar(partida.config.missao!, _estrelas);
        }
      } else {
        _registrarRecorde();
      }
      setState(() {});
    }
  }

  /// Países do jogador no quadro anterior (nulo até o 1º quadro da partida: o país inicial e os
  /// países de um jogo retomado não são conquista).
  int? _contagemAnterior;
  int _ataquesAnteriores = 0;

  /// Fatos da dívida já vistos (Economia): renovar toca o alerta.
  int _eventosEco = 0;
  double _ultimoAlerta = -10;

  /// Sons e vibração: país conquistado, país perdido, ataque novo a caminho (no máximo um alerta a
  /// cada 3 s de jogo) e o fim da partida.
  void _sons() {
    if (!partida.iniciada) return;
    final agora = partida.contagem[kJogador];
    final antes = _contagemAnterior;
    _contagemAnterior = agora;
    if (antes != null) {
      if (agora > antes) Som.tocar(Efeito.conquista);
      if (agora < antes && agora > 0) Som.tocar(Efeito.perda);
    }
    final ataques = partida.ataquesA(kJogador).length;
    if (ataques > _ataquesAnteriores && partida.tempo - _ultimoAlerta >= 3) {
      _ultimoAlerta = partida.tempo;
      Som.tocar(Efeito.alerta);
    }
    _ataquesAnteriores = ataques;
    final eventos = partida.eco?.eventos;
    if (eventos != null && eventos.length > _eventosEco) {
      _eventosEco = eventos.length;
      if (eventos.last.tipo == EventoDivida.renovada) Som.tocar(Efeito.alerta);
    }
  }

  /// Parte do mapa em jogo: o mundo inteiro ou, na missão de uma região, a janela dela (o resto
  /// nem é desenhado). A câmera não deixa essa área sair da tela.
  late final Rect _areaDoMapa = partida.regiao == null
      ? Offset.zero & Size(widget.mundo.largura, widget.mundo.altura)
      : widget.mundo.caixaDaRegiao(partida.regiao!);

  /// Tolerância do toque: o dedo acerta o país pequeno se estiver a até 22 px da âncora. Na missão,
  /// país de fora da região conta como mar (toque limpa a seleção, a seta não aponta para ele).
  int? _ondeToca(Offset telaPos) {
    final i = widget.mundo.ondeToca(
      camera.paraMundo(telaPos),
      tolerancia: 22 / camera.escala,
    );
    return i != null && partida.naRegiao(i) ? i : null;
  }

  @visibleForTesting
  Offset telaDe(int territorio) =>
      camera.paraTela(widget.mundo.territorios[territorio].ancora);

  @visibleForTesting
  GestoSeta? get gestoAtual => _gesto;

  @visibleForTesting
  Set<int> get selecao => _selecao;

  @visibleForTesting
  int? get candidatoInicio => _candidato;

  void _comecar() {
    final i = _candidato;
    if (i == null || partida.iniciada) return;
    setState(() {
      _candidato = null;
      partida.iniciar(i);
    });
    if (partida.economia) {
      _mostrarDica(
        'Toque no dinheiro (banco), na loja (Mercado), no ⬆ com um país marcado (evoluir) e no ? (como jogar)',
        segundos: 9,
      );
    } else if (partida.missao?.avioesDosRivais == 0) {
      _mostrarDica(
        'Ataque logo: os rivais começam sem aviões, só com a guarda',
        segundos: 7,
      );
    }
  }

  /// Toque: antes de começar marca o país inicial (o botão Começar confirma); depois é a segunda
  /// maneira de mandar aviões, além do arrasto: tocar num país seu o marca, e tocar em qualquer outro
  /// país manda para lá todos os aviões do marcado (ataque, ou reforço se o destino é seu ou de aliado).
  /// Tocar de novo no marcado (rápido, como um duplo clique, ou devagar) passa a mandar só 50%; um 3º
  /// toque desmarca. Sem detector de toque duplo de propósito: ele atrasaria todo toque simples.
  void _toque(Offset pos) {
    final i = _ondeToca(pos);
    if (!partida.iniciada) {
      // o toque só marca o país; quem começa o jogo é o botão Começar. Na missão, só vale país dela
      // (`_ondeToca` trata o de fora como mar).
      setState(() => _candidato = i);
      return;
    }
    if (partida.acabou) return;
    setState(() {
      if (i == null) {
        _selecao.clear();
        _fracao = 1;
      } else if (_selecao.contains(i)) {
        if (_fracao == 1) {
          _fracao = 0.5; // 2º toque no marcado: metade dos aviões
        } else {
          _selecao.remove(i); // 3º toque desmarca
          _fracao = 1;
        }
      } else if (_selecao.isNotEmpty) {
        // destino: inimigo, neutro, aliado ou outro país seu (remanejar tropas)
        _enviar(_selecao, i, fracao: _fracao);
        _selecao.clear();
        _fracao = 1;
      } else if (partida.estado[i].dono == kJogador) {
        if (automatico) {
          for (final d in partida.distribuir(i, kJogador)) {
            _efeitos.destacar(d, reforco: true);
          }
        } else {
          _selecao.add(i);
        }
      }
    });
  }

  void _alternarAutomatico() => setState(() {
    automatico = !automatico;
    _avisoAuto = automatico ? 4 : 0;
    _selecao.clear();
    _fracao = 1;
  });

  /// Manda os aviões e pisca o contorno do destino (vermelho se ataque, verde se reforço).
  void _enviar(Iterable<int> origens, int destino, {double fracao = 1}) {
    final n = partida.enviar(origens, destino, kJogador, fracao: fracao);
    if (n > 0) {
      final d = partida.estado[destino].dono;
      _efeitos.destacar(
        destino,
        reforco: d != kNeutro && partida.aliados(d, kJogador),
      );
    }
  }

  /// Segurar o dedo num país seu só o marca (100%), sem menu: é como se marca com o automático
  /// ligado (lá o toque divide os aviões) para usar o ⬆. Até a v0.19.0 abria "100% / 50%"; o dono
  /// achou difícil e os 50% passaram para o 2º toque.
  void _segurar(Offset pos) {
    if (!partida.iniciada || partida.acabou || _gesto != null || _zoom) return;
    final i = _ondeToca(pos);
    if (i == null || partida.estado[i].dono != kJogador) return;
    setState(() {
      _selecao
        ..clear()
        ..add(i);
      _fracao = 1;
    });
  }

  void _inicio(ScaleStartDetails d) {
    _animCamera = null; // o dedo manda: cancela o zoom automático
    _escalaInicio = camera.escala;
    _zoom = d.pointerCount >= 2;
    _gesto = null;
    if (_zoom || !partida.iniciada || partida.acabou) return;
    _fracao = 1;
    _selecao
        .clear(); // começou um arrasto: ele manda, e a seleção por toque é descartada
    final i = _ondeToca(_toqueInicial ?? d.localFocalPoint);
    if (i != null && partida.estado[i].dono == kJogador) {
      _gesto = GestoSeta(i)..dedo = camera.paraMundo(d.localFocalPoint);
    }
  }

  void _atualiza(ScaleUpdateDetails d) {
    if (d.pointerCount >= 2) {
      _zoom = true;
      _gesto = null;
    }
    final g = _gesto;
    if (g != null) {
      g.dedo = camera.paraMundo(d.localFocalPoint);
      final i = _ondeToca(d.localFocalPoint);
      // O destino é o país que está sob o dedo (de qualquer dono, inclusive seu: remanejar tropas).
      // Um país seu por onde o dedo passou e seguiu adiante vira origem: arrastar por A, B e soltar em
      // C ataca C com A e B; arrastar de A e soltar em B (seu) manda as tropas de A para B.
      final novo = i != null && !g.origens.contains(i) ? i : null;
      if (novo != g.alvo) {
        final antigo = g.alvo;
        if (antigo != null && partida.estado[antigo].dono == kJogador) {
          g.origens.add(antigo);
        }
        g.alvo = novo;
      }
      g.reforco =
          g.alvo != null &&
          partida.aliados(kJogador, partida.estado[g.alvo!].dono);
      return;
    }
    camera.desloc += d.focalPointDelta;
    if (_zoom) camera.zoomEm(d.localFocalPoint, _escalaInicio * d.scale);
    camera.limitar(_tela, _areaDoMapa);
  }

  void _fim(ScaleEndDetails d) {
    final g = _gesto;
    if (g != null && d.pointerCount == 0 && g.alvo != null) {
      _enviar(g.origens, g.alvo!);
    }
    if (d.pointerCount == 0) _gesto = null;
  }

  /// Zoom animado no continente. A barra de continentes se fecha ao escolher: assim o continente usa a
  /// tela inteira (abaixo dos botões do topo); com a barra aberta sobraria pouca altura e o zoom ficaria tímido.
  void irParaContinente(Continente c) {
    final v = widget.mundo.vistas[c]!;
    final area = Rect.fromLTRB(8, 60, _tela.width - 8, _tela.height - 8);
    final e = math
        .min(area.width / v.width, area.height / v.height)
        .clamp(camera.escalaMin, camera.escalaMax)
        .toDouble();
    _animCamera = _AnimacaoCamera(
      camera.escala,
      camera.desloc,
      e,
      area.center - v.center * e,
    );
    setState(() => barraContinentes = false);
  }

  /// Abre o menu de melhorias do país marcado (modo realista) e pausa o jogo, como o painel de jogadores.
  Future<void> abrirMelhorias() async {
    if (_selecao.length != 1) return;
    final i = _selecao.first;
    setState(() => _pausado = true);
    await showDialog<void>(
      context: context,
      builder: (_) => _MelhoriasDialog(partida: partida, territorio: i),
    );
    if (mounted) setState(() {});
  }

  /// Economia: abre as evoluções do país marcado (Fábrica, Infraestrutura, Educação) e pausa o jogo.
  Future<void> abrirEvolucoes() async {
    if (_selecao.length != 1) return;
    final i = _selecao.first;
    setState(() => _pausado = true);
    await showDialog<void>(
      context: context,
      builder: (_) => _EvolucoesDialog(partida: partida, territorio: i),
    );
    if (mounted) setState(() {});
  }

  /// Economia: abre o Mercado, com o jogo como estava (v0.39.0: antes ele pausava sempre, e o Mercado era
  /// uma fotografia). Só na primeira compra o jogo espera, porque há muito o que ler.
  Future<void> abrirMercado() => _abrirMercado(AbaDoMercado.bolsa);

  Future<void> _abrirMercado(AbaDoMercado aba) async {
    final corria = !_pausado, espera = _guia;
    setState(() {
      _mercadoAberto = true;
      if (espera) _pausado = true;
    });
    await showDialog<void>(
      context: context,
      builder: (_) => Stack(
        children: [
          _MercadoDialog(
            partida: partida,
            parado: () => _pausado,
            aoParar: (v) => setState(() => _pausado = v),
            guia: _guia,
            aba: aba,
          ),
          Positioned(
            left: 12,
            bottom: 12,
            child: _Convite(
              partida: partida,
              repaint: _quadro,
              aoResponder: _responderConvite,
            ),
          ),
        ],
      ),
    );
    _mercadoAberto = false;
    if (!mounted) return;
    if (espera && corria) _pausado = false;
    if (_guia && partida.bolsa.comprasDoJogador > 0) {
      _guia = false;
      unawaited(PrimeiraCompra.marcar());
    }
    if (mounted) setState(() {});
  }

  /// Economia: o dinheiro (toque abre o banco) e o Mercado, com os preços. Vão na linha do topo ou, em
  /// celular pequeno, numa 2ª linha; se não couberem, encolhem em vez de estourar.
  Widget _bancoEMercado() => LayoutBuilder(
    builder: (_, c) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // o dinheiro inteiro; os preços encolhem quando ele cresce (e a altura, nunca)
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: c.maxWidth * 0.55),
          child: _Caixa(
            partida: partida,
            repaint: _quadro,
            aoTocar: partida.acabou ? null : abrirBanco,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: _BotaoMercado(
            partida: partida,
            repaint: _quadro,
            chamar: _guia && _chamou,
            aoTocar: partida.acabou ? null : abrirMercado,
          ),
        ),
      ],
    ),
  );

  /// Economia: abre o guia "Como jogar o Economia" e pausa o jogo.
  Future<void> abrirComoJogar() async {
    setState(() => _pausado = true);
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ComoJogarEconomia()));
    if (mounted) setState(() {});
  }

  /// Economia: abre o banco (empréstimo, pagar, renovar) e pausa o jogo.
  Future<void> abrirBanco() async {
    setState(() => _pausado = true);
    await showDialog<void>(
      context: context,
      builder: (_) => _BancoDialog(partida: partida),
    );
    if (mounted) setState(() {});
  }

  /// O coração do canto: quanto tempo você joga e o aviso de tempo de jogo. Não pausa o jogo.
  Future<void> abrirTempoDeJogo() async {
    await showDialog<void>(
      context: context,
      builder: (_) => const TempoDeJogoDialog(),
    );
    if (mounted) setState(() {});
  }

  /// Ritmo (V-A, v0.24.0): a velocidade do jogo e a dos aviões novos num painel só, embaixo do
  /// botão do topo. Não pausa o jogo; tocar fora fecha.
  Future<void> abrirRitmo() async {
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fechar',
      barrierColor: Colors.black26,
      transitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (ctx, _, _) => SafeArea(
        child: Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 62, 10, 8),
            child: _PainelRitmo(
              velocidade: () => velocidade,
              producao: () => partida.producaoVivo,
              aoVelocidade: (v) {
                setState(() => velocidade = v);
                VelocidadeSalva.guardar(v);
              },
              aoProducao: (v) => setState(() => partida.producaoVivo = v),
            ),
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  /// Abre o painel de jogadores e **pausa o jogo** (o botão de pausa vira ▶ e o aviso "Jogo pausado"
  /// aparece). O jogo continua pausado ao fechar o painel, até o jogador tocar em continuar: ele
  /// decidiu alianças e guerras com calma e volta sabendo que o relógio está parado.
  Future<void> abrirJogadores() async {
    setState(() => _pausado = true);
    await showDialog<void>(
      context: context,
      builder: (_) => JogadoresPanel(partida: partida),
    );
  }

  void _responderConvite(bool aceitar) {
    partida.responderPedido(aceitar);
    setState(() {
      if (_pausouPeloConvite) _pausado = false;
      _pausouPeloConvite = false;
    });
  }

  /// Guarda a pontuação na tabela de recordes (só neste aparelho).
  Future<void> _registrarRecorde() async {
    final p = partida;
    final pos = await Recordes.registrar(
      Recorde(
        pontos: _pontos,
        data: DateTime.now(),
        vitoria: p.resultado == Resultado.vitoria,
        nivel: p.config.dificuldade.name,
        jogadores: p.faccoes,
        modo: p.config.modo.name,
        segundos: p.tempo.round(),
        desafio: p.config.desafio,
      ),
    );
    if (mounted && identical(p, partida)) setState(() => _posicao = pos);
  }

  /// "Jogar de novo": partida nova com a mesma configuração. Tudo o que a tela guarda da partida
  /// anterior volta ao começo (o relógio do alerta e o tempo jogado usavam o tempo da partida velha).
  void _reiniciar() => setState(() {
    _pontos = 0;
    _posicao = null;
    _estrelas = 0;
    partida = Partida.nova(widget.mundo, widget.config);
    _gesto = null;
    _selecao.clear();
    _candidato = null;
    _fracao = 1;
    _pausado = false;
    _pausouPeloConvite = false;
    _avisouFim = false;
    jogado = 0;
    _desdeSalvar = 0;
    _contagemAnterior = null;
    _ataquesAnteriores = 0;
    _eventosEco = 0;
    _chamou = false;
    _ultimoAlerta = -10;
    _avisoAuto = 0; // o modo automático em si fica como o jogador deixou
    _dica = null;
    _recados.limpar();
    _ultimaEncomenda = 0;
    _marcas = 0;
    _marcarFatos();
    _efeitos = Efeitos();
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Cores.oceano,
      body: LayoutBuilder(
        builder: (context, caixa) {
          _tela = caixa.biggest;
          if (!_ajustado) {
            // todos os emblemas e números à vista: abaixo dos botões do topo e acima das mensagens
            final alturas = [
              for (final i in widget.mundo.jogaveis)
                widget.mundo.territorios[i].ancora.dy,
            ];
            final duasLinhas =
                partida.economia && _tela.width < kLarguraEconomiaNoTopo;
            camera.ajustar(
              _tela,
              Size(widget.mundo.largura, widget.mundo.altura),
              miolo: (
                de: alturas.reduce(math.min),
                ate: alturas.reduce(math.max),
              ),
              livre: (de: duasLinhas ? 126 : 70, ate: _tela.height - 68),
            );
            // missão de uma região: abre enquadrada nela, abaixo dos botões do topo
            if (partida.regiao != null) {
              camera.enquadrar(
                Rect.fromLTRB(8, 60, _tela.width - 8, _tela.height - 8),
                _areaDoMapa,
              );
            }
            _ajustado = true;
          }
          final mq = MediaQuery.of(context);
          double margem({required bool esquerda, required bool noAlto}) =>
              margemDaCamera(mq, esquerda: esquerda, noAlto: noAlto);
          final altoEsq = margem(esquerda: true, noAlto: true);
          final altoDir = margem(esquerda: false, noAlto: true);
          // Economia: dinheiro e Mercado na linha do topo quando cabem (pedido do dono, v0.21.1); num
          // celular pequeno deitado (< kLarguraEconomiaNoTopo) ficam numa 2ª linha
          final economia = partida.economia && partida.iniciada;
          final ecoNoTopo =
              economia &&
              caixa.maxWidth - altoEsq - altoDir >= kLarguraEconomiaNoTopo;
          // com os preços na linha do topo (v0.36.0), os botões ficam mais juntos
          final vao = ecoNoTopo ? 2.0 : 8.0;
          final rodape = barraContinentes ? ContinentesBar.altura : 0.0;
          // expand: sem isso a pilha encolhe para o maior filho não posicionado (a barra do topo, 64 px)
          // assim que o aviso "toque no país" some, e o mapa só pinta e só recebe toque nessa faixa
          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: (e) => _toqueInicial = e.localPosition,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => _toque(d.localPosition),
                    onScaleStart: _inicio,
                    onScaleUpdate: _atualiza,
                    onScaleEnd: _fim,
                    child: RawGestureDetector(
                      behavior: HitTestBehavior.opaque,
                      gestures: {
                        LongPressGestureRecognizer:
                            GestureRecognizerFactoryWithHandlers<
                              LongPressGestureRecognizer
                            >(
                              () => LongPressGestureRecognizer(
                                duration: kTempoSegurar,
                              ),
                              (r) =>
                                  r.onLongPressStart = (d) =>
                                      _segurar(d.localPosition),
                            ),
                      },
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: MapaPainter(
                            partida: partida,
                            camera: camera,
                            gesto: () => _gesto,
                            selecao: () => {..._selecao, ?_candidato},
                            efeitos: _efeitos,
                            convidante: () => partida.pedido?.de,
                            ameacados: () => {
                              for (final a in partida.ataquesA(kJogador))
                                a.destino,
                            },
                            repaint: _quadro,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    altoEsq + 8,
                    mq.padding.top + 8,
                    altoDir + 8,
                    8,
                  ),
                  child: Row(
                    children: [
                      // topo escuro (v0.24.0), no estilo das janelas novas
                      IconButton.filled(
                        style: estiloBotaoTopo(),
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.arrow_back),
                        tooltip: 'Menu',
                      ),
                      if (ecoNoTopo)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(left: 2, right: 4),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: _bancoEMercado(),
                            ),
                          ),
                        )
                      else
                        const Spacer(),
                      if (partida.iniciada) ...[
                        IconButton.filled(
                          key: const Key('automatico'),
                          style: estiloBotaoTopo(ativo: automatico),
                          onPressed: _alternarAutomatico,
                          icon: const Icon(Icons.call_split),
                          tooltip: automatico
                              ? 'Modo automático: ligado'
                              : 'Modo automático',
                        ),
                        SizedBox(width: vao),
                      ],
                      // ⬆ sempre no lugar (pedido do dono, 15/12/2026: sumir e aparecer
                      // confundia): apagado sem país marcado, amarelo com um país seu marcado
                      if (partida.iniciada &&
                          (partida.realista || partida.economia) &&
                          !partida.acabou) ...[
                        IconButton.filled(
                          key: const Key('melhorar'),
                          style: _selecao.length == 1
                              ? IconButton.styleFrom(
                                  backgroundColor: const Color(0xFFFFD84D),
                                  foregroundColor: Cores.texto,
                                  side: const BorderSide(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                )
                              : estiloBotaoTopo().copyWith(
                                  foregroundColor: const WidgetStatePropertyAll(
                                    kB54,
                                  ),
                                ),
                          onPressed: _selecao.length == 1
                              ? (partida.economia
                                    ? abrirEvolucoes
                                    : abrirMelhorias)
                              : () => _mostrarDica(
                                  partida.economia
                                      ? 'Toque num país seu primeiro: o ⬆ evolui o país marcado'
                                      : 'Toque num país seu primeiro: o ⬆ melhora o país marcado',
                                ),
                          icon: const Icon(Icons.upgrade),
                          tooltip: partida.economia
                              ? 'Evoluir o país marcado'
                              : 'Melhorar o país marcado',
                        ),
                        SizedBox(width: vao),
                      ],
                      // na missão de uma região os outros continentes nem são desenhados
                      if (partida.regiao == null) ...[
                        IconButton.filled(
                          key: const Key('continentes'),
                          style: estiloBotaoTopo(ativo: barraContinentes),
                          onPressed: () => setState(
                            () => barraContinentes = !barraContinentes,
                          ),
                          icon: const Icon(Icons.public),
                          tooltip: 'Continentes',
                        ),
                        SizedBox(width: vao),
                      ],
                      ListenableBuilder(
                        listenable: _quadro,
                        builder: (_, filho) => _Pulsar(
                          key: const Key('jogadores_pulsa'),
                          ativo: partida.missaoPedeGuerra,
                          child: filho!,
                        ),
                        child: IconButton.filled(
                          key: const Key('jogadores'),
                          style: estiloBotaoTopo(),
                          onPressed: partida.iniciada ? abrirJogadores : null,
                          icon: const Icon(Icons.groups),
                          tooltip: 'Jogadores',
                        ),
                      ),
                      SizedBox(width: vao),
                      if (partida.iniciada && partida.restante != null) ...[
                        _Relogio(partida: partida, repaint: _quadro),
                        SizedBox(width: vao),
                      ],
                      // V-A (v0.24.0): um botão só, com a velocidade do jogo e a dos aviões
                      // novos; tocado, abre o painel Ritmo
                      PilulaBarra(
                        chave: 'ritmo',
                        aoTocar: abrirRitmo,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.speed,
                              size: 20,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              rotuloVelocidade(velocidade),
                              key: const Key('rotulo_velocidade'),
                              style: estiloJogo(15),
                            ),
                            Container(
                              width: 1.5,
                              height: 20,
                              color: kB24,
                              margin: const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            const Icon(
                              Icons.flight_takeoff,
                              size: 18,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              rotuloVelocidade(partida.producaoVivo),
                              key: const Key('rotulo_producao'),
                              style: estiloJogo(15),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: vao),
                      IconButton.filled(
                        key: const Key('pausar'),
                        style: estiloBotaoTopo(),
                        onPressed: () => setState(() => _pausado = !_pausado),
                        icon: Icon(_pausado ? Icons.play_arrow : Icons.pause),
                        tooltip: _pausado ? 'Continuar' : 'Pausar',
                      ),
                    ],
                  ),
                ),
              ),
              // celular pequeno deitado: dinheiro e Mercado numa 2ª linha, embaixo do voltar
              if (economia && !ecoNoTopo)
                Positioned(
                  top: 64,
                  left: 8,
                  right: 8,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    heightFactor: 1,
                    child: _bancoEMercado(),
                  ),
                ),
              // o convite fica no canto de baixo, pequeno: o mapa (com os territórios de quem convida
              // pulsando) continua à vista
              Positioned(
                left: 12,
                // em cima do disquete (e do ?, no Economia) do canto
                bottom: 12 + rodape + (partida.iniciada ? 56 : 0),
                child: _mercadoAberto
                    ? const SizedBox.shrink()
                    : _Convite(
                        partida: partida,
                        repaint: _quadro,
                        aoResponder: _responderConvite,
                      ),
              ),
              // na altura das mensagens (v0.36.0), entre as margens do coração: mais alto, o painel de
              // começar cobria a Argentina
              if (!partida.iniciada)
                Positioned(
                  left: 90,
                  right: 90,
                  bottom: 8 + rodape,
                  height: 48,
                  child: Center(
                    child: _candidato == null
                        ? FittedBox(
                            fit: BoxFit.scaleDown,
                            child: _Faixa(
                              partida.missao == null
                                  ? 'Toque no país onde você quer começar'
                                  : 'Missão ${partida.missao!.nome}: toque no país dela onde quer começar',
                            ),
                          )
                        : _ConfirmaInicio(
                            nome: widget.mundo.territorios[_candidato!].nome,
                            aoComecar: _comecar,
                            aoCancelar: () => setState(() => _candidato = null),
                          ),
                  ),
                ),
              if (barraContinentes)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ContinentesBar(
                      mundo: widget.mundo,
                      aoEscolher: irParaContinente,
                    ),
                  ),
                ),
              // embaixo, numa linha só (v0.36.0): o guia do Economia (v0.21.1), o disquete (v0.22.0; apagado
              // no desafio do dia, em que explica, e no fim da partida), as mensagens do jogo e, à direita, o
              // coração com o cronômetro da sessão (tocado, programa o tempo de jogo; v0.24.0). Acima dele,
              // os segundos dos ataques que vêm para você
              Positioned(
                left: 8 + margem(esquerda: true, noAlto: false),
                right: 10 + margem(esquerda: false, noAlto: false),
                bottom: 8 + rodape,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (partida.iniciada) ...[
                      if (economia) ...[
                        IconButton.filled(
                          key: const Key('como_jogar'),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white70,
                            foregroundColor: Cores.texto,
                          ),
                          onPressed: abrirComoJogar,
                          icon: const Icon(Icons.question_mark),
                          tooltip: 'Como jogar o Economia',
                        ),
                        const SizedBox(width: 8),
                      ],
                      IconButton.filled(
                        key: const Key('salvar_jogo'),
                        style: IconButton.styleFrom(
                          backgroundColor:
                              partida.config.desafio == null && !partida.acabou
                              ? Colors.white70
                              : Colors.white38,
                          foregroundColor:
                              partida.config.desafio == null && !partida.acabou
                              ? Cores.texto
                              : Colors.black38,
                        ),
                        onPressed: partida.acabou ? null : salvarJogo,
                        icon: const Icon(Icons.save),
                        tooltip: 'Salvar o jogo',
                      ),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: CantoSessao(
                        aoTocar: abrirTempoDeJogo,
                        meio: _AlertaAtaque(partida: partida, repaint: _quadro),
                        aoLado: partida.iniciada && !partida.acabou
                            ? Row(
                                children: [
                                  if (partida.missao != null)
                                    _ProgressoDaMissao(
                                      partida: partida,
                                      repaint: _quadro,
                                    ),
                                  Expanded(
                                    child: LinhaDeRecados(
                                      fila: _recados,
                                      repaint: _quadro,
                                    ),
                                  ),
                                ],
                              )
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
              // o tempo programado acabou: aviso no meio da tela, com "+1 min" (uma vez)
              const Positioned.fill(child: AvisoTempoTerminou()),
              if (partida.acabou)
                _FimDeJogo(
                  venceu: partida.resultado == Resultado.vitoria,
                  sozinho: partida
                      .membrosAlianca(kJogador)
                      .every((m) => m == kJogador || !partida.viva(m)),
                  tempoEsgotado: partida.tempoEsgotado,
                  faliu: partida.eco?.jogadorFaliu ?? false,
                  pontos: _pontos,
                  posicao: _posicao,
                  aoJogar: _reiniciar,
                  missao: partida.missao?.nome,
                  estrelas: _estrelas,
                  historico: [...partida.historico, partida.contagem],
                  faccoes: partida.faccoes,
                  duracao: partida.tempo,
                  lucroMercado: partida.economia
                      ? partida.resultadoNoMercado()
                      : null,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Faixa extends StatelessWidget {
  const _Faixa(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    // só informa: não pode engolir o toque no mapa por baixo (dá ordens com o jogo pausado)
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Text(
          texto,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
  );
}

class _FimDeJogo extends StatelessWidget {
  const _FimDeJogo({
    required this.venceu,
    required this.sozinho,
    required this.tempoEsgotado,
    this.faliu = false,
    required this.pontos,
    required this.posicao,
    required this.aoJogar,
    this.missao,
    this.estrelas = 0,
    required this.historico,
    required this.faccoes,
    required this.duracao,
    this.lucroMercado,
  });

  /// Economia: o que o jogador ganhou (ou perdeu) com recursos, ações e acordos.
  final double? lucroMercado;

  final bool venceu;

  /// Territórios de cada facção a cada 5 s de jogo (mais a amostra final): o gráfico do resumo.
  final List<List<int>> historico;
  final int faccoes;

  /// Segundos de jogo que a partida durou.
  final double duracao;

  /// Na vitória: o jogador não tem aliado vivo (senão a vitória foi com os aliados). Países neutros
  /// podem sobrar: a vitória é não restar inimigo vivo.
  final bool sozinho;
  final bool tempoEsgotado;

  /// Economia: o jogador perdeu pela 3ª falta da dívida.
  final bool faliu;
  final int pontos;
  final int? posicao;
  final VoidCallback aoJogar;

  /// Nome da missão da campanha, se a partida era uma (o título e as estrelas mudam).
  final String? missao;
  final int estrelas;

  @override
  Widget build(BuildContext context) {
    final titulo = Text(
      faliu
          ? 'Dívida impagável: você perdeu'
          : missao != null
          ? (venceu
                ? 'Missão cumprida: $missao!'
                : tempoEsgotado
                ? 'Tempo esgotado: a missão $missao não foi cumprida'
                : 'Missão $missao fracassou')
          : tempoEsgotado
          ? (venceu
                ? 'Tempo esgotado: você é o maior do mundo!'
                : 'Tempo esgotado: alguém dominou mais que você')
          : venceu
          ? (sozinho
                ? 'Você conquistou o mundo!'
                : 'Você e seus aliados conquistaram o mundo!')
          : 'Você perdeu todos os seus territórios',
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 26,
        fontWeight: FontWeight.w900,
      ),
    );
    final maior = historico.fold<int>(0, (m, h) => math.max(m, h[kJogador]));
    final min = duracao ~/ 60, seg = (duracao % 60).floor();
    final dados = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (missao != null)
          Text(
            '${'★' * estrelas}${'☆' * (3 - estrelas)}',
            key: const Key('estrelas_missao'),
            style: const TextStyle(color: Color(0xFFFFD84D), fontSize: 30),
          )
        else
          Text(
            'Pontuação: $pontos',
            key: const Key('pontuacao'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
        if (posicao != null)
          Text(
            posicao == 1 ? 'Novo recorde!' : '$posicaoº nos recordes',
            key: const Key('posicao_recorde'),
            style: const TextStyle(
              color: Color(0xFFFFD84D),
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        const SizedBox(height: 6),
        Text(
          'Duração $min:${seg.toString().padLeft(2, '0')} · seu maior domínio: $maior territórios',
          key: const Key('resumo_texto'),
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
        if (lucroMercado != null)
          Text(
            lucroMercado! < -0.5
                ? 'Mercado: prejuízo de \$${(-lucroMercado!).round()}'
                : 'Mercado: lucro de \$${lucroMercado!.abs().round()}',
            key: const Key('resumo_mercado'),
            style: TextStyle(
              color: lucroMercado! < -0.5 ? kLaranja : kVerdeClaro,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        const SizedBox(height: 10),
        FilledButton(onPressed: aoJogar, child: const Text('Jogar de novo')),
        TextButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('Menu', style: TextStyle(color: Colors.white)),
        ),
      ],
    );
    return ColoredBox(
      color: Colors.black54,
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              titulo,
              const SizedBox(height: 8),
              Container(
                key: const Key('grafico_resumo'),
                width: 420,
                height: 150,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white12,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: CustomPaint(
                  painter: GraficoHistorico(historico, faccoes, duracao),
                ),
              ),
              const SizedBox(height: 8),
              dados,
            ],
          ),
        ),
      ),
    );
  }
}

/// Gráfico de linhas do mundo (territórios) de cada facção ao longo da partida; a do jogador é
/// mais grossa. Cada facção usa a cor dela.
class GraficoHistorico extends CustomPainter {
  GraficoHistorico(this.historico, this.faccoes, this.duracao);

  final List<List<int>> historico;
  final int faccoes;
  final double duracao;

  @override
  void paint(Canvas canvas, Size size) {
    if (historico.length < 2) return;
    final maxY = math.max(
      1,
      historico.fold<int>(0, (m, h) => math.max(m, h.fold(0, math.max))),
    );
    final n = historico.length;
    Offset ponto(int k, int v) =>
        Offset(size.width * k / (n - 1), size.height - size.height * v / maxY);
    final grade = Paint()
      ..color = Colors.white24
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, size.height),
      grade,
    );
    canvas.drawLine(Offset.zero, Offset(size.width, 0), grade);
    for (var f = faccoes - 1; f >= 0; f--) {
      final traco = Path();
      for (var k = 0; k < n; k++) {
        final pt = ponto(k, historico[k][f]);
        k == 0 ? traco.moveTo(pt.dx, pt.dy) : traco.lineTo(pt.dx, pt.dy);
      }
      canvas.drawPath(
        traco,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = f == kJogador ? 3.5 : 1.8
          ..color = Cores.emblema(f),
      );
    }
    final tp = TextPainter(
      text: TextSpan(
        text: '$maxY territórios',
        style: const TextStyle(color: Colors.white70, fontSize: 10),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, const Offset(2, 2));
  }

  @override
  bool shouldRepaint(GraficoHistorico o) =>
      o.historico.length != historico.length || o.duracao != duracao;
}

/// "Azuis convidam você para uma aliança" ou, se quem convida já tem aliado,
/// "Azuis e Verdes convidam você para a aliança deles" (um da dupla convida o terceiro).
String _textoDoConvite(Partida p, PedidoAlianca ped) {
  final outros = p.membrosAlianca(ped.de).where((m) => m != ped.de).toList();
  if (outros.isEmpty) return '${nomeDe(ped.de)} convidam você para uma aliança';
  return '${[ped.de, ...outros].map(nomeDe).join(' e ')} convidam você para a aliança deles';
}

/// "Começar em X?" com Começar e Cancelar: o jogo só inicia depois do Começar.
class _ConfirmaInicio extends StatelessWidget {
  const _ConfirmaInicio({
    required this.nome,
    required this.aoComecar,
    required this.aoCancelar,
  });

  final String nome;
  final VoidCallback aoComecar;
  final VoidCallback aoCancelar;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.black87,
      borderRadius: BorderRadius.circular(28),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              'Começar em $nome?',
              key: const Key('confirma_inicio'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          FilledButton(
            key: const Key('comecar'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF2FBF71),
            ),
            onPressed: aoComecar,
            child: const Text('Começar'),
          ),
          TextButton(
            key: const Key('cancelar_inicio'),
            onPressed: aoCancelar,
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Colors.white70),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Convite de aliança de uma IA: cartão pequeno no canto de baixo, com Aceitar e Recusar.
class _Convite extends StatelessWidget {
  const _Convite({
    required this.partida,
    required this.repaint,
    required this.aoResponder,
  });

  final Partida partida;
  final Listenable repaint;
  final ValueChanged<bool> aoResponder;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: repaint,
    builder: (context, _) {
      final ped = partida.pedido;
      if (ped == null) return const SizedBox.shrink();
      return Card(
        key: const Key('pedido'),
        color: Colors.white,
        child: Container(
          width: 270,
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  EmblemaIcone(ped.de, tamanho: 28),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _textoDoConvite(partida, ped),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              Wrap(
                alignment: WrapAlignment.end,
                children: [
                  TextButton(
                    key: const Key('recusar'),
                    onPressed: () => aoResponder(false),
                    child: const Text('Recusar'),
                  ),
                  FilledButton(
                    key: const Key('aceitar'),
                    onPressed: () => aoResponder(true),
                    child: const Text('Aceitar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Tempo que falta nas partidas com limite (Relâmpago e desafio do dia).
class _Relogio extends StatelessWidget {
  const _Relogio({required this.partida, required this.repaint});

  final Partida partida;
  final Listenable repaint;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: repaint,
    builder: (context, _) {
      final r = (partida.restante ?? 0).ceil();
      return Container(
        key: const Key('relogio'),
        height: kAlturaBarra,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: r <= 30 ? const Color(0xFF8B1E1E) : kHudFundo,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: r <= 30 ? kVermelho : kB24, width: 1.5),
        ),
        child: Text(
          '${r ~/ 60}:${(r % 60).toString().padLeft(2, '0')}',
          style: estiloJogo(16),
        ),
      );
    },
  );
}

/// Painel Ritmo (V-A, v0.24.0): as duas velocidades em pílulas, cada uma com uma frase do que faz.
/// Escolher não fecha (dá para mudar as duas); o ✕ ou um toque fora fecham.
class _PainelRitmo extends StatefulWidget {
  const _PainelRitmo({
    required this.velocidade,
    required this.producao,
    required this.aoVelocidade,
    required this.aoProducao,
  });

  final double Function() velocidade;
  final double Function() producao;
  final ValueChanged<double> aoVelocidade;
  final ValueChanged<double> aoProducao;

  @override
  State<_PainelRitmo> createState() => _PainelRitmoState();
}

class _PainelRitmoState extends State<_PainelRitmo> {
  Widget _linha({
    required String prefixo,
    required IconData icone,
    required Color cor,
    required String nome,
    required String dica,
    required List<double> valores,
    required double atual,
    required ValueChanged<double> aoEscolher,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          quadradoJogo(icone, cor, lado: 26),
          const SizedBox(width: 8),
          Text(nome, style: estiloJogo(15)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              dica,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: estiloJogo(11.5, cor: kB70, peso: FontWeight.w600),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          for (var i = 0; i < valores.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: PilulaJogo(
                key: Key('${prefixo}_${rotuloVelocidade(valores[i])}'),
                texto: rotuloVelocidade(valores[i]),
                escolhida: valores[i] == atual,
                aoTocar: () => setState(() => aoEscolher(valores[i])),
              ),
            ),
          ],
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Material(
    key: const Key('painel_ritmo'),
    color: kNoiteJanela,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: const BorderSide(color: kB24, width: 2),
    ),
    elevation: 0,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 470,
        maxHeight: MediaQuery.sizeOf(context).height - 80,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 10, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                quadradoJogo(Icons.speed, kAzul),
                const SizedBox(width: 10),
                Text('Ritmo', style: estiloJogo(20)),
                const Spacer(),
                IconButton(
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
            const SizedBox(height: 4),
            _linha(
              prefixo: 'velocidade',
              icone: Icons.speed,
              cor: kAzul,
              nome: 'Jogo',
              dica: 'tudo acelera: aviões, voo e rivais',
              valores: kVelocidades,
              atual: widget.velocidade(),
              aoEscolher: widget.aoVelocidade,
            ),
            const SizedBox(height: 14),
            _linha(
              prefixo: 'producao',
              icone: Icons.flight_takeoff,
              cor: kVerde,
              nome: 'Aviões novos',
              dica: 'só a produção, para todos',
              valores: kProducoes,
              atual: widget.producao(),
              aoEscolher: widget.aoProducao,
            ),
          ],
        ),
      ),
    ),
  );
}

/// Menu de melhorias de um território seu: cada opção mostra o efeito e o custo de agora.
class _MelhoriasDialog extends StatefulWidget {
  const _MelhoriasDialog({required this.partida, required this.territorio});

  final Partida partida;
  final int territorio;

  @override
  State<_MelhoriasDialog> createState() => _MelhoriasDialogState();
}

class _MelhoriasDialogState extends State<_MelhoriasDialog> {
  String? _mensagem;

  void _comprar(Melhoria m) => setState(() {
    final r = widget.partida.melhorar(widget.territorio, m, kJogador);
    _mensagem = switch (r) {
      RespostaMelhoria.comprou => '${m.nome} comprado(a)!',
      RespostaMelhoria.semAvioes =>
        'Aviões insuficientes (somando todos os seus países).',
      RespostaMelhoria.jaTem => 'Este país já tem ${m.nome}.',
      RespostaMelhoria.naoEhSeu => 'Este país não é mais seu.',
      RespostaMelhoria.modoSimples => 'Melhorias só existem no modo Realista.',
    };
  });

  @override
  Widget build(BuildContext context) {
    final p = widget.partida;
    final nome = p.mundo.territorios[widget.territorio].nome;
    return AlertDialog(
      title: Text('Melhorar $nome'),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final m in Melhoria.values)
                Builder(
                  builder: (_) {
                    final custo = p.custoMelhoria(widget.territorio, m);
                    return ListTile(
                      key: Key('melhoria_${m.name}'),
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      enabled: custo != null,
                      title: Text(m.nome),
                      subtitle: Text(m.efeito),
                      trailing: Text(
                        custo == null ? 'Já tem' : '$custo aviões',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      onTap: custo == null ? null : () => _comprar(m),
                    );
                  },
                ),
              if (_mensagem != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_mensagem!, key: const Key('melhoria_msg')),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fechar'),
        ),
      ],
    );
  }
}

/// Segundos até chegar o ataque a cada país seu atacado: números bem pequenos na parte de baixo
/// do mapa (o país atacado pisca em vermelho no mapa). Não pega toque nem cobre o mapa.
class _AlertaAtaque extends StatelessWidget {
  const _AlertaAtaque({required this.partida, required this.repaint});

  final Partida partida;
  final Listenable repaint;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: repaint,
      builder: (context, _) {
        if (!partida.iniciada || partida.acabou) return const SizedBox.shrink();
        final lista = partida.ataquesA(kJogador);
        if (lista.isEmpty) return const SizedBox.shrink();
        return Wrap(
          key: const Key('alerta_ataque'),
          spacing: 6,
          children: [
            for (final a in lista.take(12))
              Text(
                '${a.restante.ceil()}',
                style: const TextStyle(
                  color: Color(0xFFFF8A80),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
          ],
        );
      },
    ),
  );
}

/// Faz o [child] pulsar (cresce e encolhe, com um halo amarelo) enquanto [ativo]: chama a atenção
/// para o botão Jogadores quando a missão só espera uma declaração de guerra a um aliado.
class _Pulsar extends StatefulWidget {
  const _Pulsar({super.key, required this.ativo, required this.child});

  final bool ativo;
  final Widget child;

  @override
  State<_Pulsar> createState() => _PulsarState();
}

class _PulsarState extends State<_Pulsar> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.ativo) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(_Pulsar velho) {
    super.didUpdateWidget(velho);
    if (widget.ativo && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!widget.ativo && _c.isAnimating) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (_, filho) => Transform.scale(
      scale: 1 + 0.25 * _c.value,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: widget.ativo
              ? [
                  BoxShadow(
                    color: const Color(0xFFFFD84D).withValues(alpha: _c.value),
                    blurRadius: 14,
                    spreadRadius: 4 * _c.value,
                  ),
                ]
              : const [],
        ),
        child: filho,
      ),
    ),
  );
}

/// Da missão: quantos alvos já são seus, ao lado do disquete.
class _ProgressoDaMissao extends StatelessWidget {
  const _ProgressoDaMissao({required this.partida, required this.repaint});

  final Partida partida;
  final Listenable repaint;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: repaint,
      builder: (_, _) => Padding(
        padding: const EdgeInsets.only(left: 2, right: 10),
        child: Text(
          '${partida.missao!.nome}: ${partida.alvosMeus}/${partida.alvos.length}',
          key: const Key('missao_progresso'),
          style: const TextStyle(
            color: Color(0xFFFFD84D),
            fontSize: 13,
            fontWeight: FontWeight.w800,
            shadows: [Shadow(blurRadius: 3)],
          ),
        ),
      ),
    ),
  );
}

/// Dinheiro sem centavos ("$152").
String _dinheiro(double v) => '\$${v.floor()}';

/// "$2,10": preço com centavos (o avião no Mercado vivo).
String _centavos(double v) => '\$${v.toStringAsFixed(2).replaceAll('.', ',')}';

/// "1:05" (minutos e segundos de jogo).
String _mmss(double s) {
  final t = s.ceil().clamp(0, 99 * 60);
  return '${t ~/ 60}:${(t % 60).toString().padLeft(2, '0')}';
}

/// "3,2" (uma casa, com vírgula).
String _umaCasa(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

/// Texto do aviso de um fato da dívida do jogador (Economia).
String textoDoEventoEco(EventoEconomia e) => switch (e.tipo) {
  EventoDivida.paga => 'Dívida paga: ${_dinheiro(e.valor)}',
  EventoDivida.renovada =>
    e.faltas >= 2
        ? 'Última chance: deve ${_dinheiro(e.valor)}. Não pagar em 2 min termina o jogo!'
        : 'Sem dinheiro no vencimento: a dívida subiu para ${_dinheiro(e.valor)} (${e.faltas}ª falta)',
};

/// Economia: o dinheiro do jogador (+ por segundo) no topo e, se houver, a dívida com a contagem até
/// vencer. Pisca em vermelho quando o próximo vencimento sem pagar termina o jogo. Toque abre o banco.
class _Caixa extends StatelessWidget {
  const _Caixa({
    required this.partida,
    required this.repaint,
    required this.aoTocar,
  });

  final Partida partida;
  final Listenable repaint;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: repaint,
    builder: (context, _) {
      final e = partida.eco!;
      // as duas dívidas (v0.25.0): o total e o vencimento mais perto
      final ds = [e.divida[kJogador], e.segunda[kJogador]].whereType<Divida>();
      final d = ds.isEmpty
          ? null
          : ds.reduce((a, b) => a.vence <= b.vence ? a : b);
      final ultima = ds.any((x) => x.faltas >= e.p.faltasFimDeJogo - 1);
      final pisca = ultima && (partida.tempo * 2).floor().isEven;
      // sem o ícone do banco (pedido do dono, v0.21.1): tocar no dinheiro abre o banco
      return PilulaBarra(
        chave: 'caixa',
        aoTocar: aoTocar,
        fundo: pisca ? const Color(0xFF8B1E1E) : kHudFundo,
        realce: ultima ? kVermelho : null,
        margem: 14,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: _dinheiro(e.dinheiro[kJogador])),
                  TextSpan(
                    text:
                        '  +${_umaCasa(partida.rendaDe(kJogador) + partida.rendaDoMercado())}/s',
                    style: estiloJogo(13, cor: kVerdeClaro),
                  ),
                ],
              ),
              key: const Key('dinheiro'),
              style: estiloJogo(15),
            ),
            if (d != null)
              Text(
                'Deve ${_dinheiro(partida.devidoTotal(kJogador))} · ${_mmss(d.vence - partida.tempo)}',
                key: const Key('divida'),
                style: estiloJogo(
                  11,
                  cor: ultima ? const Color(0xFFFF8A80) : kLaranja,
                  peso: FontWeight.w800,
                ),
              ),
          ],
        ),
      );
    },
  );
}

/// Economia: evoluções de um país seu. Cada uma mostra o nível, o efeito e o preço do próximo nível
/// (em dinheiro; evoluir não custa aviões).
class _EvolucoesDialog extends StatefulWidget {
  const _EvolucoesDialog({required this.partida, required this.territorio});

  final Partida partida;
  final int territorio;

  @override
  State<_EvolucoesDialog> createState() => _EvolucoesDialogState();
}

class _EvolucoesDialogState extends State<_EvolucoesDialog> {
  /// O resultado do último toque, no rodapé: verde se comprou, laranja se não deu.
  String? _mensagem;
  bool _ok = true;

  /// O país à mostra e a fila das setas: o que abriu e, depois, os seus outros, os menos evoluídos
  /// primeiro (v0.35.0: gastar o dinheiro parado era abrir país por país).
  late int _i = widget.territorio;
  late final List<int> _fila;

  @override
  void initState() {
    super.initState();
    final p = widget.partida, e = p.eco!;
    int niveis(int i) => Evolucao.values.fold(0, (s, ev) => s + e.nivel(ev, i));
    final outros = [
      for (final i in p.mundo.jogaveis)
        if (p.estado[i].dono == kJogador && i != widget.territorio) i,
    ];
    outros.sort((a, b) {
      final n = niveis(a).compareTo(niveis(b));
      return n != 0 ? n : p.tipo(b).producao.compareTo(p.tipo(a).producao);
    });
    _fila = [widget.territorio, ...outros];
  }

  void _passar(int passo) => setState(() {
    _negada = null;
    _ok = false;
    if (_fila.length == 1) {
      _mensagem = 'Por enquanto, este é o seu único país.';
      return;
    }
    _mensagem = null;
    _i = _fila[(_fila.indexOf(_i) + passo) % _fila.length];
  });

  /// A evolução tocada sem dar para comprar: o botão dela acende por 2 s. Nada cobre a linha (pedido do
  /// dono, 01/01/2027): comprada, quem confirma é a trilha, que anda um nível.
  Evolucao? _negada;
  Timer? _fimNegada;

  @override
  void dispose() {
    _fimNegada?.cancel();
    super.dispose();
  }

  void _negar(Evolucao ev, String porque) {
    _ok = false;
    _mensagem = porque;
    _negada = ev;
    _fimNegada?.cancel();
    _fimNegada = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _negada = null);
    });
  }

  void _comprar(Evolucao ev) => setState(() {
    final p = widget.partida, i = _i, e = p.eco!;
    final custo = widget.partida.custoPara(kJogador, ev, i);
    if (p.evoluir(i, ev, kJogador)) {
      _ok = true;
      _mensagem = '${ev.nome} nível ${e.nivel(ev, i)} comprada!';
      _negada = null;
    } else if (p.estado[i].dono != kJogador) {
      _negar(ev, 'Este país não é mais seu.');
    } else if (custo == null) {
      _negar(ev, '${ev.nome} já está no máximo.');
    } else {
      final livre = p.dinheiroLivre(kJogador);
      final falta = _dinheiro((custo - livre).ceilToDouble());
      // o dinheiro reservado no Mercado não se gasta (v0.28.0)
      _negar(
        ev,
        livre < e.dinheiro[kJogador] - 0.5
            ? 'Dinheiro insuficiente: faltam $falta (o resto está reservado no Mercado).'
            : 'Dinheiro insuficiente: faltam $falta.',
      );
    }
  });

  static const _cores = {
    Evolucao.fabrica: Color(0xFFFF8A3D),
    Evolucao.infra: Color(0xFF3DD6E0),
    Evolucao.educacao: Color(0xFFFF6FB5),
  };
  static const _icones = {
    Evolucao.fabrica: Icons.factory,
    Evolucao.infra: Icons.add_road,
    Evolucao.educacao: Icons.school,
  };

  /// Quanto o nível [n] (1 a 3) já soma em tudo, para o rótulo da trilha (cada nível soma o mesmo).
  String _ganho(Evolucao ev, int n) {
    final q = widget.partida.eco!.p;
    final por = switch (ev) {
      Evolucao.fabrica => q.producaoPorFabrica,
      Evolucao.infra => q.velocidadePorInfra,
      Evolucao.educacao => q.rendaPorEducacao,
    };
    return '+${(por * n * 100).round()}%';
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.partida, i = _i, e = p.eco!;
    final nome = p.mundo.territorios[i].nome;
    // trilha de níveis (layout B escolhido pelo dono em 19/12/2026): uma linha por evolução, com os
    // 3 níveis, o ganho de cada um, o atual aceso e o preço do próximo
    return JanelaJogo(
      icone: Icons.trending_up,
      cor: kAzul,
      titulo: 'Evoluir $nome',
      largura: 760,
      extra: Align(
        alignment: Alignment.centerRight,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (chave, passo, icone, dica) in const [
                ('evoluir_anterior', -1, Icons.chevron_left, 'País anterior'),
                ('evoluir_proximo', 1, Icons.chevron_right, 'Próximo país'),
              ])
                IconButton(
                  key: Key(chave),
                  tooltip: dica,
                  visualDensity: VisualDensity.compact,
                  color: _fila.length > 1 ? Colors.white : kB24,
                  onPressed: () => _passar(passo),
                  icon: Icon(icone, size: 28),
                ),
              const SizedBox(width: 6),
              _pilula(
                _dinheiro(e.dinheiro[kJogador]),
                kLaranja,
                const Key('evolucao_topo'),
              ),
              const SizedBox(width: 8),
              _pilula(
                'povo ${(e.povo[i] * 100).round()}%',
                kVerdeClaro,
                const Key('evolucao_povo'),
              ),
            ],
          ),
        ),
      ),
      corpo: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final ev in Evolucao.values) _linha(ev),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
            child: Row(
              children: [
                // uma linha só, sempre no lugar: o resultado do toque ou uma orientação curta
                Expanded(
                  child: _mensagem != null
                      ? Text(
                          _mensagem!,
                          key: const Key('evolucao_msg'),
                          style: estiloJogo(
                            13,
                            cor: _ok ? kVerdeClaro : kLaranja,
                            peso: FontWeight.w800,
                          ),
                        )
                      : Text(
                          p.bolsa.desconto[kJogador]
                              ? 'Minérios usados: a próxima evolução sai ${_pct(NumerosBolsa.descontoMinerios)} mais barata.'
                              : 'Cada nível soma o mesmo ganho. Conquistado, o país perde as evoluções e 60% do povo (a revolta).',
                          style: estiloJogo(
                            11.5,
                            cor: kB54,
                            peso: FontWeight.w600,
                          ),
                        ),
                ),
                const SizedBox(width: 10),
                _usarMinerios(p),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Os minérios do armazém barateiam a próxima evolução, sem precisar abrir o Mercado (v0.35.0).
  Widget _usarMinerios(Partida p) {
    const r = Recurso.minerios;
    final gasto = p.gastoDe(kJogador, r), tem = p.estoqueDe(kJogador, r);
    final pode = p.podeUsar(kJogador, r) == RespostaBolsa.feito;
    return Material(
      color: pode ? kAzul : kAzul.withValues(alpha: 0.28),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: const Key('evoluir_minerios'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() {
          final resposta = p.usarRecurso(kJogador, r);
          _ok = resposta == RespostaBolsa.feito;
          _mensagem = switch (resposta) {
            RespostaBolsa.feito => 'Minérios usados: escolha a evolução.',
            RespostaBolsa.jaAtivo => 'O desconto já está valendo.',
            _ =>
              'Você tem $tem de $gasto minérios: compre na Bolsa (a loja, no alto).',
          };
        }),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(iconeRecurso[r], size: 16, color: corRecurso[r]),
              const SizedBox(width: 5),
              Text(
                'Usar $gasto: −${_pct(NumerosBolsa.descontoMinerios)}',
                style: estiloJogo(12, cor: pode ? Colors.white : kB70),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pilula(String texto, Color cor, Key chave) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: kB08,
      borderRadius: BorderRadius.circular(99),
      border: Border.all(color: cor, width: 1.5),
    ),
    child: Text(
      texto,
      key: chave,
      style: estiloJogo(14, cor: cor, peso: FontWeight.w800),
    ),
  );

  /// Uma evolução: ícone, nome com o nível que já tem, efeito, a trilha dos 3 níveis e o preço do
  /// próximo (o toque na linha compra). Sem dinheiro, o botão fica apagado, mas o toque explica
  /// quanto falta (botão fixo, nunca some).
  Widget _linha(Evolucao ev) {
    final e = widget.partida.eco!, i = _i;
    final custo = widget.partida.custoPara(kJogador, ev, i);
    final nivel = e.nivel(ev, i);
    final cor = _cores[ev]!;
    final semDinheiro =
        custo != null && widget.partida.dinheiroLivre(kJogador) < custo;
    // celular pequeno deitado: linhas mais baixas, para o botão dos minérios caber na tela
    final baixa = MediaQuery.sizeOf(context).height < 400;
    return Container(
      margin: EdgeInsets.only(bottom: baixa ? 5 : 8),
      decoration: BoxDecoration(
        color: kB08,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: custo == null ? kLaranja : kB24,
          width: custo == null ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('evolucao_${ev.name}'),
          onTap: () => _comprar(ev),
          // brilho do toque leve e na cor dela: o cinza padrão cobria a trilha andando
          splashFactory: InkRipple.splashFactory,
          splashColor: cor.withValues(alpha: 0.14),
          highlightColor: cor.withValues(alpha: 0.06),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 10,
              vertical: baixa ? 5 : 10,
            ),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Color.lerp(kNoite, cor, 0.22),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(_icones[ev], color: cor, size: 34),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              ev.nome,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: estiloJogo(17),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            key: Key('nivel_${ev.name}'),
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: nivel > 0 ? cor : Colors.transparent,
                              border: Border.all(color: cor, width: 2),
                            ),
                            child: Text(
                              '$nivel',
                              style: estiloJogo(
                                12,
                                cor: nivel > 0 ? const Color(0xFF08180F) : cor,
                                peso: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        ev.efeito,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: estiloJogo(
                          11.5,
                          cor: kB70,
                          peso: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 190,
                  child: _Trilha(
                    // outro país, outra trilha: as setas não a fazem andar
                    key: ValueKey((i, ev)),
                    nivel: nivel,
                    cor: cor,
                    ganhos: [for (var n = 1; n <= 3; n++) _ganho(ev, n)],
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 128,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: custo == null
                                    ? 'Máximo'
                                    : _dinheiro(custo.toDouble()),
                                style: estiloJogo(
                                  custo == null ? 16 : 22,
                                  cor: custo == null
                                      ? kLaranja
                                      : semDinheiro
                                      ? kB54
                                      : kLaranja,
                                  peso: FontWeight.w900,
                                ),
                              ),
                              if (custo != null)
                                TextSpan(
                                  text: '  pelo ${nivel + 1}º nível',
                                  style: estiloJogo(
                                    11,
                                    cor: kB54,
                                    peso: FontWeight.w700,
                                  ),
                                ),
                            ],
                          ),
                          key: Key('preco_${ev.name}'),
                          maxLines: 1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _botaoEvoluir(ev, custo, semDinheiro),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Apagado quando não dá; tocado assim, acende em laranja por 2 s, e o rodapé diz por quê.
  Widget _botaoEvoluir(Evolucao ev, int? custo, bool semDinheiro) {
    final falta = custo == null
        ? 0
        : (custo - widget.partida.dinheiroLivre(kJogador)).ceil();
    final texto = custo == null
        ? '★ MÁXIMO'
        : semDinheiro
        ? 'faltam \$$falta'
        : 'EVOLUIR';
    final ativo = custo != null && !semDinheiro;
    final aceso = custo == null || _negada == ev;
    return Container(
      key: Key('botao_${ev.name}'),
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: ativo
            ? kVerde
            : aceso
            ? kLaranja.withValues(alpha: 0.18)
            : kB08,
        borderRadius: BorderRadius.circular(10),
        border: ativo
            ? null
            : Border.all(color: aceso ? kLaranja : kB24, width: 1.5),
      ),
      child: Text(
        texto,
        style: estiloJogo(
          13,
          cor: ativo
              ? const Color(0xFF08180F)
              : aceso
              ? kLaranja
              : kB54,
          peso: FontWeight.w900,
        ),
      ),
    );
  }
}

/// Os 3 níveis ligados por uma trilha, com o ganho acumulado em cima de cada um: feito (cheio, com ✓), o
/// próximo (aceso, com o número) e os que faltam (vazios). Comprado um nível, ela anda como num jogo
/// (v0.38.1, pedido do dono): o ✓ entra, a ligação enche e o próximo acende.
class _Trilha extends StatelessWidget {
  const _Trilha({
    super.key,
    required this.nivel,
    required this.cor,
    required this.ganhos,
  });

  final int nivel;
  final Color cor;
  final List<String> ganhos;

  static const _w = 40.0;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    // sem começo, abre já no nível; comprando, vai do nível antigo ao novo
    tween: Tween(end: nivel.toDouble()),
    duration: const Duration(milliseconds: 800),
    curve: Curves.easeInOut,
    builder: (_, v, _) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            _rotulo(0, v),
            const Spacer(),
            _rotulo(1, v),
            const Spacer(),
            _rotulo(2, v),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [_no(0, v), _liga(0, v), _no(1, v), _liga(1, v), _no(2, v)],
        ),
      ],
    ),
  );

  /// Do nível k ao k + 1: o ✓ entra no 1º terço, a ligação enche no meio e o próximo acende no fim.
  static double _feito(int k, double v) => ((v - k) / 0.35).clamp(0.0, 1.0);
  static double _cheia(int k, double v) =>
      ((v - k - 0.25) / 0.5).clamp(0.0, 1.0);
  static double _aceso(int k, double v) =>
      ((v - k) / 0.25 + 1).clamp(0.0, 1.0) * (1 - _feito(k, v));

  Widget _no(int k, double v) {
    final feito = _feito(k, v), aceso = _aceso(k, v), lado = 26 + 4 * aceso;
    return SizedBox(
      width: _w,
      height: 30,
      child: Center(
        child: Container(
          width: lado,
          height: lado,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Color.lerp(kNoite, cor, feito),
            border: Border.all(
              color: Color.lerp(kB24, cor, math.max(feito, aceso))!,
              width: 2 + aceso,
            ),
            boxShadow: [
              if (aceso > 0)
                BoxShadow(
                  color: cor.withValues(alpha: 0.5 * aceso),
                  blurRadius: 8,
                ),
            ],
          ),
          child: feito > 0
              ? Transform.scale(
                  scale: Curves.easeOutBack.transform(feito),
                  child: const Icon(
                    Icons.check,
                    size: 16,
                    color: Color(0xFF08180F),
                  ),
                )
              : Text(
                  '${k + 1}',
                  style: estiloJogo(
                    12,
                    cor: Color.lerp(kB54, cor, aceso)!,
                    peso: FontWeight.w900,
                  ),
                ),
        ),
      ),
    );
  }

  Widget _liga(int k, double v) => Expanded(
    child: Container(
      height: 5,
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: kB12,
        borderRadius: BorderRadius.circular(3),
      ),
      child: FractionallySizedBox(
        widthFactor: _cheia(k, v),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: cor,
            borderRadius: BorderRadius.circular(3),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    ),
  );

  Widget _rotulo(int k, double v) => SizedBox(
    width: _w,
    child: Center(
      child: Text(
        ganhos[k],
        maxLines: 1,
        style: estiloJogo(
          11.5,
          cor: Color.lerp(
            kB54,
            Colors.white,
            math.max(_feito(k, v), _aceso(k, v)),
          )!,
          peso: FontWeight.w800,
        ),
      ),
    ),
  );
}

/// Economia: o banco. Sem dívida, oferece o empréstimo (até 1 min da renda, a 20%, 2 min de prazo);
/// com dívida, mostra quanto deve e quando vence, e deixa pagar agora ou renovar no vencimento. Com o
/// 1º aberto, oferece o 2º (v0.25.0: metade, a 40%); com os dois, cada um tem a sua linha.
class _BancoDialog extends StatefulWidget {
  const _BancoDialog({required this.partida});

  final Partida partida;

  @override
  State<_BancoDialog> createState() => _BancoDialogState();
}

class _BancoDialogState extends State<_BancoDialog> {
  String? _mensagem;

  /// O cartão dourado (B-B, v0.24.0): o saldo, ou quanto deve, com o seu emblema.
  Widget _cartao(Partida p) {
    final e = p.eco!;
    final deve = p.devidoTotal(kJogador);
    final d = deve > 0 ? deve : null;
    const escuro = Color(0xFF3A2A00);
    return Container(
      key: const Key('cartao_banco'),
      width: 250,
      height: 156,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF2C14E), Color(0xFFB8860B), Color(0xFF7A5A0B)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'HELLO BANK',
                style: estiloJogo(12, cor: escuro, espaco: 2.4),
              ),
              const Spacer(),
              const Icon(Icons.contactless, color: escuro, size: 20),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: 34,
            height: 25,
            decoration: BoxDecoration(
              color: const Color(0xFFE8D9A0),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFF9C7A1E)),
            ),
          ),
          const Spacer(),
          Text(
            d == null
                ? _dinheiro(e.dinheiro[kJogador])
                : 'DEVE ${_dinheiro(d)}',
            maxLines: 1,
            style: estiloJogo(
              d == null ? 32 : 26,
              cor: d == null ? kTinta : const Color(0xFF7A0E0E),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  d == null
                      ? '+${_umaCasa(p.rendaDe(kJogador))} por segundo'
                      : 'você tem ${_dinheiro(e.dinheiro[kJogador])} · +${_umaCasa(p.rendaDe(kJogador))}/s',
                  maxLines: 1,
                  style: estiloJogo(12, cor: escuro, peso: FontWeight.w800),
                ),
              ),
              EmblemaIcone(kJogador, tamanho: 24),
            ],
          ),
        ],
      ),
    );
  }

  /// A linha do prazo: do momento em que pegou até o vencimento.
  Widget _linhaPrazo(double feito, String esquerda, Widget direita) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        height: 20,
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            Container(
              height: 8,
              decoration: BoxDecoration(
                color: kB12,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            FractionallySizedBox(
              widthFactor: feito.clamp(0.03, 1.0),
              child: Container(
                height: 8,
                decoration: BoxDecoration(
                  color: kLaranja,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: kNoite,
                  shape: BoxShape.circle,
                  border: Border.all(color: kLaranja, width: 3),
                ),
              ),
            ),
          ],
        ),
      ),
      Row(
        children: [
          Text(
            esquerda,
            style: estiloJogo(11, cor: kB54, peso: FontWeight.w700),
          ),
          const Spacer(),
          direita,
        ],
      ),
    ],
  );

  /// As chances antes de o jogo acabar: um coração por falta que ainda cabe.
  Widget _coracoes(int faltas, int limite, String texto, {Key? chave}) => Row(
    children: [
      for (var i = 0; i < limite; i++)
        Padding(
          padding: const EdgeInsets.only(right: 2),
          child: Icon(
            i < limite - faltas ? Icons.favorite : Icons.favorite_border,
            color: const Color(0xFFFF6B6B),
            size: 20,
          ),
        ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          texto,
          key: chave,
          style: estiloJogo(11.5, cor: kB70, peso: FontWeight.w600),
        ),
      ),
    ],
  );

  /// O botão de pegar emprestado: o 1º (grande, sem dívida) ou o 2º (com o 1º aberto). Fica à vista
  /// e apagado quando não dá, e tocado explica (sem renda; já com os dois).
  Widget _pegar(Partida p, {required bool grande}) {
    final e = p.eco!;
    final segundo = p.proximoEhSegundo(kJogador);
    final cheio = e.divida[kJogador] != null && e.segunda[kJogador] != null;
    final limite = p.limiteEmprestimo(kJogador);
    final juros = p.jurosDoProximo(kJogador);
    final prazo = _mmss(e.p.prazoDivida);
    final pode = limite >= 1 && !p.acabou;
    return Opacity(
      opacity: pode ? 1 : 0.4,
      child: Material(
        color: kVerde.withValues(alpha: 0.16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: kVerde, width: 2),
        ),
        child: InkWell(
          key: Key(segundo || cheio ? 'pegar_segundo' : 'pegar_emprestimo'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() {
            if (!pode) {
              _mensagem = cheio
                  ? 'Já são 2 empréstimos: pague um para pegar outro.'
                  : 'Sem dinheiro por segundo, o banco não empresta.';
              return;
            }
            final v = p.pegarEmprestimo(kJogador);
            final d = segundo ? e.segunda[kJogador]! : e.divida[kJogador]!;
            _mensagem =
                'Você pegou ${_dinheiro(v)}. Deve ${_dinheiro(d.devido)} em $prazo.';
          }),
          child: Padding(
            padding: grande
                ? const EdgeInsets.fromLTRB(12, 8, 12, 8)
                : const EdgeInsets.fromLTRB(10, 5, 10, 5),
            child: Row(
              children: [
                Icon(
                  Icons.add_circle,
                  color: kVerdeClaro,
                  size: grande ? 28 : 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cheio
                            ? 'MÁXIMO: 2 EMPRÉSTIMOS'
                            : limite < 1
                            ? 'Sem renda'
                            : segundo
                            ? 'PEGAR MAIS ${_dinheiro(limite)}'
                            : 'PEGAR ${_dinheiro(limite)}',
                        style: estiloJogo(grande ? 19 : 15),
                      ),
                      Text(
                        cheio
                            ? 'pague um para pegar outro'
                            : limite < 1
                            ? 'sem dinheiro por segundo, o banco não empresta'
                            : 'devolve ${_dinheiro((limite * (1 + juros)).ceilToDouble())} em $prazo · '
                                  'juros de ${(juros * 100).round()}%${segundo ? ' (2º empréstimo)' : ''}',
                        style: estiloJogo(
                          grande ? 11.5 : 10.5,
                          cor: kB70,
                          peso: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Uma dívida aberta: o prazo, os corações e os botões de pagar e renovar. [qual] = 1 ou 2 quando
  /// há mais de uma (ou só o 2º), para dizer qual e quanto.
  Widget _divida(Partida p, Divida d, {required bool segunda, int? qual}) {
    final e = p.eco!;
    final faltasMax = e.p.faltasFimDeJogo;
    final sufixo = segunda ? '_2' : '';
    final compacto = qual != null;
    if (compacto) {
      // duas dívidas na tela deitada (~340 de altura): três linhas curtas cada
      final curto = d.renovar
          ? 'vai renovar'
          : d.faltas >= faltasMax - 1
          ? 'última chance'
          : d.faltas > 0
          ? '${d.faltas}ª falta'
          : '';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: rotuloJogo(
                    '$qualº EMPRÉSTIMO · DEVE ${_dinheiro(d.devido)}',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'vence em ${_mmss(d.vence - p.tempo)}',
                key: Key('banco_divida$sufixo'),
                style: estiloJogo(11.5, cor: kB70, peso: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Stack(
            children: [
              Container(
                height: 6,
                decoration: BoxDecoration(
                  color: kB12,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              FractionallySizedBox(
                widthFactor: (1 - (d.vence - p.tempo) / e.p.prazoDivida).clamp(
                  0.03,
                  1.0,
                ),
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: kLaranja,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < faltasMax; i++)
                Icon(
                  i < faltasMax - d.faltas
                      ? Icons.favorite
                      : Icons.favorite_border,
                  color: const Color(0xFFFF6B6B),
                  size: 16,
                ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  curto,
                  key: d.renovar ? Key('vai_renovar$sufixo') : null,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: estiloJogo(
                    11,
                    cor: d.faltas >= faltasMax - 1
                        ? const Color(0xFFFF8A80)
                        : kLaranja,
                    peso: FontWeight.w800,
                  ),
                ),
              ),
              BotaoJogo(
                key: Key('pagar_divida$sufixo'),
                texto: 'PAGAR',
                icone: Icons.check_circle,
                altura: 32,
                justo: true,
                aoTocar: e.dinheiro[kJogador] >= d.devido
                    ? () => setState(() {
                        p.pagarDivida(kJogador, segunda: segunda);
                        _mensagem = 'Dívida paga!';
                      })
                    : null,
              ),
              const SizedBox(width: 6),
              BotaoJogo(
                key: Key('renovar_divida$sufixo'),
                texto: d.renovar ? 'Não renovar' : 'Renovar',
                icone: Icons.autorenew,
                cor: d.renovar ? const Color(0xFFFF8A80) : kB70,
                contorno: true,
                altura: 32,
                justo: true,
                aoTocar: () => setState(
                  () =>
                      p.pedirRenovacao(kJogador, !d.renovar, segunda: segunda),
                ),
              ),
            ],
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        rotuloJogo(
          qual == null
              ? 'VENCIMENTO'
              : '$qualº EMPRÉSTIMO · DEVE ${_dinheiro(d.devido)}',
        ),
        const SizedBox(height: 6),
        _linhaPrazo(
          1 - (d.vence - p.tempo) / e.p.prazoDivida,
          'pegou',
          Text(
            'vence em ${_mmss(d.vence - p.tempo)}',
            key: Key('banco_divida$sufixo'),
            style: estiloJogo(11.5, cor: kB70, peso: FontWeight.w800),
          ),
        ),
        SizedBox(height: compacto ? 4 : 8),
        _coracoes(
          d.faltas,
          faltasMax,
          d.renovar
              ? 'Vai renovar no vencimento, mesmo com dinheiro: conta como falta.'
              : d.faltas >= faltasMax - 1
              ? 'Última chance: não pagar no vencimento termina o jogo.'
              : d.faltas > 0
              ? '${d.faltas}ª falta: sem dinheiro no próximo vencimento, os juros sobem de novo.'
              : 'No vencimento, paga sozinho se houver dinheiro.',
          chave: d.renovar ? Key('vai_renovar$sufixo') : null,
        ),
        SizedBox(height: compacto ? 6 : 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            BotaoJogo(
              key: Key('pagar_divida$sufixo'),
              texto: 'PAGAR AGORA',
              icone: Icons.check_circle,
              altura: compacto ? 36 : 42,
              aoTocar: e.dinheiro[kJogador] >= d.devido
                  ? () => setState(() {
                      p.pagarDivida(kJogador, segunda: segunda);
                      _mensagem = 'Dívida paga!';
                    })
                  : null,
            ),
            BotaoJogo(
              key: Key('renovar_divida$sufixo'),
              texto: d.renovar ? 'Não renovar' : 'Renovar',
              icone: Icons.autorenew,
              cor: d.renovar ? const Color(0xFFFF8A80) : kB70,
              contorno: true,
              altura: compacto ? 36 : 42,
              aoTocar: () => setState(
                () => p.pedirRenovacao(kJogador, !d.renovar, segunda: segunda),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.partida, e = p.eco!;
    final d1 = e.divida[kJogador], d2 = e.segunda[kJogador];
    final prazo = _mmss(e.p.prazoDivida);
    final faltasMax = e.p.faltasFimDeJogo;
    final segundoPct = (e.p.jurosSegundo * 100).round();
    final direita = <Widget>[
      if (d1 == null && d2 == null) ...[
        rotuloJogo('PEGAR EMPRESTADO'),
        const SizedBox(height: 8),
        _pegar(p, grande: true),
        const SizedBox(height: 10),
        _linhaPrazo(
          0,
          'agora',
          Text(
            prazo,
            style: estiloJogo(11, cor: kB70, peso: FontWeight.w800),
          ),
        ),
        const SizedBox(height: 6),
        _coracoes(
          0,
          faltasMax,
          'Até 2 ao mesmo tempo: o 2º é metade e custa $segundoPct%. Sem dinheiro no prazo, '
          'renova com juros maiores. Na $faltasMaxª falta, o jogo acaba.',
        ),
      ] else ...[
        if (d1 != null)
          _divida(p, d1, segunda: false, qual: d2 == null ? null : 1),
        if (d1 != null && d2 != null) const SizedBox(height: 12),
        if (d2 != null) _divida(p, d2, segunda: true, qual: 2),
        const SizedBox(height: 10),
        _pegar(p, grande: false),
      ],
      if (_mensagem != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            _mensagem!,
            key: const Key('banco_msg'),
            style: estiloJogo(13, cor: kVerdeClaro, peso: FontWeight.w800),
          ),
        ),
    ];
    return JanelaJogo(
      icone: Icons.account_balance,
      cor: kOuro,
      titulo: 'Banco',
      largura: 660,
      corpo: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cartao(p),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: direita,
            ),
          ),
        ],
      ),
    );
  }
}

/// O que outros querem de você agora (o número no botão do Mercado): as encomendas e as propostas que
/// a relação deixa aceitar.
int propostasParaVoce(Partida p) {
  final e = p.eco;
  if (e == null) return 0;
  return e.bolsa.encomendas.length +
      e.propostas
          .where(
            (x) =>
                x.de != kJogador &&
                p.podeTrocar(x.de, kJogador, x.da.item, x.quer.item),
          )
          .length;
}

/// Texto do aviso de um fato do Mercado.
String textoDoEventoMercado(EventoMercado e) => switch (e.tipo) {
  TipoEventoMercado.aceita =>
    '${nomeDe(e.faccao)} aceitaram: você deu ${e.proposta.da} e recebeu ${e.proposta.quer}',
  TipoEventoMercado.nova =>
    '${nomeDe(e.faccao)} dão ${e.proposta.da} e querem ${e.proposta.quer}: está no Mercado',
  TipoEventoMercado.retirada =>
    'Você está sob ataque: a sua proposta que dava ${e.proposta.da} saiu do Mercado',
  TipoEventoMercado.mercadoContra =>
    'O mercado andou contra você: a sua proposta que dava ${e.proposta.da} saiu do Mercado',
  TipoEventoMercado.semDinheiro =>
    'O dinheiro reservado foi para a dívida: a sua proposta que dava ${e.proposta.da} saiu do Mercado',
};

/// Por que o jogador não pode aceitar uma proposta agora (texto curto ao lado dela).
String _motivoMercado(Partida p, Proposta x, RespostaMercado r) => switch (r) {
  RespostaMercado.naoPode =>
    p.emGuerra(x.de, kJogador)
        ? 'Em guerra com você'
        : 'Só um aliado pode aceitar (painel Jogadores)',
  RespostaMercado.aguarde =>
    'Trocaram há pouco: ${_mmss(p.esperaMercado(x.de, kJogador))}',
  RespostaMercado.semRecurso => 'Você não tem ${x.quer}',
  RespostaMercado.semLugar => 'Sem país seu com lugar para o nível',
  RespostaMercado.outroSemRecurso => 'Ele não tem mais o que oferece',
  RespostaMercado.outroSemLugar => 'Ele não tem mais onde pôr o nível',
  _ => '',
};

/// Resposta ao publicar uma proposta.
String _textoPublicar(RespostaMercado r) => switch (r) {
  RespostaMercado.publicada => 'Na mesa. Quem achar justo aceita.',
  RespostaMercado.semRecurso => 'Você não tem o que está oferecendo.',
  RespostaMercado.semLugar => 'Você não tem país com lugar para esse nível.',
  RespostaMercado.cheia => 'Você já tem 3 propostas na mesa: retire uma.',
  RespostaMercado.mesmoItem => 'Escolha itens diferentes.',
  RespostaMercado.quantidade => 'Quantidade inválida.',
  _ => 'O jogo acabou.',
};

/// Cor e ícone de cada item do Mercado. Pedido do dono (v0.21.4, layout A escolhido entre 3
/// desenhos): menos escrito e mais figura; as IAs só pelo símbolo.
const Map<ItemMercado, Color> _corItem = {
  ItemMercado.avioes: Color(0xFF1E88E5),
  ItemMercado.dinheiro: Color(0xFF2E7D32),
  ItemMercado.fabrica: Color(0xFFE65100),
  ItemMercado.infra: Color(0xFF00897B),
};

const Map<ItemMercado, IconData> _iconeItem = {
  ItemMercado.avioes: Icons.flight,
  ItemMercado.dinheiro: Icons.attach_money,
  ItemMercado.fabrica: Icons.factory,
  ItemMercado.infra: Icons.add_road,
};

const Map<ItemMercado, String> _rotuloItem = {
  ItemMercado.avioes: 'Aviões',
  ItemMercado.dinheiro: 'Dinheiro',
  ItemMercado.fabrica: 'Fábrica',
  ItemMercado.infra: 'Infraestrutura',
};

/// A quantidade de uma oferta ao lado do ícone: "$110", "30", "1".
String _qtdDaOferta(Oferta o) =>
    o.item == ItemMercado.dinheiro ? '\$${o.qtd}' : '${o.qtd}';

/// Ícone de um item num quadradinho da cor dele, com a quantidade ao lado.
class _Ficha extends StatelessWidget {
  const _Ficha(
    this.item,
    this.texto, {
    super.key,
    this.tamanho = 24,
    this.fonte = 15,
  });

  final ItemMercado item;
  final String texto;
  final double tamanho;
  final double fonte;

  @override
  Widget build(BuildContext context) =>
      _ficha(_iconeItem[item]!, _corItem[item]!, texto, tamanho, fonte);
}

/// O mesmo para um recurso da Bolsa (as encomendas): quanto falta aparece como "7/20", em laranja.
class _FichaRecurso extends StatelessWidget {
  const _FichaRecurso(this.recurso, this.tem, this.precisa);

  final Recurso recurso;
  final int tem;
  final int precisa;

  @override
  Widget build(BuildContext context) => _ficha(
    iconeRecurso[recurso]!,
    Color.lerp(corRecurso[recurso], kNoite, 0.35)!,
    tem < precisa ? '$tem/$precisa' : '$precisa',
    24,
    15,
    corTexto: tem < precisa ? kLaranja : null,
  );
}

Widget _ficha(
  IconData icone,
  Color cor,
  String texto,
  double tamanho,
  double fonte, {
  Color? corTexto,
}) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Container(
      width: tamanho,
      height: tamanho,
      decoration: BoxDecoration(
        color: cor,
        borderRadius: BorderRadius.circular(tamanho * 0.28),
      ),
      child: Icon(icone, color: Colors.white, size: tamanho * 0.7),
    ),
    if (texto.isNotEmpty) ...[
      SizedBox(width: tamanho * 0.22),
      Text(
        texto,
        style: TextStyle(
          fontWeight: FontWeight.w900,
          fontSize: fonte,
          color: corTexto,
        ),
      ),
    ],
  ],
);

/// Símbolo de uma IA (o nome aparece ao segurar o dedo), com o visto azul de aliado.
class _EmblemaMercado extends StatelessWidget {
  const _EmblemaMercado(
    this.f, {
    this.aliado = false,
    this.apagado = false,
    this.tamanho = 28,
  });

  final int f;
  final bool aliado;
  final bool apagado;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: aliado ? '${nomeDe(f)} (aliado)' : nomeDe(f),
    child: Opacity(
      opacity: apagado ? 0.35 : 1,
      child: SizedBox(
        width: tamanho + 5,
        height: tamanho + 3,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            EmblemaIcone(f, tamanho: tamanho),
            if (aliado)
              Positioned(
                right: 0,
                top: -2,
                child: Container(
                  width: tamanho * 0.45,
                  height: tamanho * 0.45,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E88E5),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Icon(
                    Icons.check,
                    size: tamanho * 0.32,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Quanto a troca está melhor (ou pior) que o preço de mercado para você: [g] em dinheiro contra o lado que
/// vale mais ([recebe] ou o que você dá). Menos de $1 é o preço de mercado: o sugerido arredonda a favor do
/// outro lado.
int _porCento(double g, double recebe) => g.abs() < 1
    ? 0
    : (100 * g / math.max(1, math.max(recebe, recebe - g))).round();

/// O selo da troca: polegar para cima (verde) e quantos % ela é melhor que o mercado, para baixo (laranja)
/// e quantos % é pior, ou "justo". Nunca em dinheiro: o dono leu "+$60" como o que ia receber (v0.25.0).
Widget _seloGanho(int v, {double fonte = 13, Key? key}) => Container(
  key: key,
  padding: EdgeInsets.symmetric(horizontal: fonte * 0.55, vertical: 2),
  decoration: BoxDecoration(
    color: v > 0
        ? const Color(0xFF2E7D32)
        : v < 0
        ? const Color(0xFFE65100)
        : kB24,
    borderRadius: BorderRadius.circular(20),
  ),
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (v != 0) ...[
        Icon(
          v > 0 ? Icons.thumb_up : Icons.thumb_down,
          size: fonte,
          color: Colors.white,
        ),
        SizedBox(width: fonte * 0.3),
      ],
      Text(
        v == 0 ? 'justo' : '${v.abs()}%',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: fonte,
        ),
      ),
    ],
  ),
);

/// O selo por extenso, para o toque na linha.
String _seloPorExtenso(int v) => v == 0
    ? 'Preço de mercado'
    : '${v.abs()}% ${v > 0 ? 'melhor' : 'pior'} que o mercado';

/// "Brasil 20 · Argentina 10": de onde saem os seus aviões.
String _textoOrigens(Partida p, List<(int, int)> o) =>
    o.map((x) => '${p.mundo.territorios[x.$1].nome} ${x.$2}').join(' · ');

/// Economia: a aba Trocas do Mercado (layout A do dono, v0.21.4; aba desde a v0.34.0). À esquerda, a mesa:
/// cada proposta numa linha só (v0.37.0): quem propõe, o que dá ⇄ o que quer, o seu ganho, o tempo que
/// falta e Aceitar; o toque na linha conta o resto. À direita, montar a sua: Dou e Quero pelos ícones, o
/// seu ganho e quais IAs aceitariam.
/// Regras do dono: aliado troca tudo; neutro, só nível por dinheiro; em guerra, nada; Educação nunca.
/// Com o jogo andando (v0.39.0), cada proposta fica no lugar em que apareceu ([_Vaga]).
class _Trocas extends StatefulWidget {
  const _Trocas({
    required this.partida,
    required this.relogio,
    required this.faixa,
    required this.aoDizer,
    required this.aoMexer,
    required this.aoExplicar,
  });

  final Partida partida;

  /// Segundos de verdade com a janela aberta.
  final ValueListenable<double> relogio;

  /// O letreiro da janela, com a resposta do último toque por cima.
  final Widget faixa;
  final ValueChanged<String> aoDizer;

  /// Entrou (ou saiu) dinheiro numa troca.
  final ValueChanged<double> aoMexer;

  /// Mostra uma janela por cima com o jogo parado.
  final Future<void> Function(Future<void> Function()) aoExplicar;

  @override
  State<_Trocas> createState() => _TrocasState();
}

/// Um lugar na mesa (v0.39.0). Quem sai deixa o lugar apagado por uns segundos, com quem levou a proposta, e
/// a próxima entra nele: as outras linhas não se mexem embaixo do dedo.
class _Vaga {
  _Vaga(this.coisa, this.desde);

  /// O `id` da proposta ou a encomenda.
  Object coisa;

  /// Quando entrou e quando saiu, no relógio da janela.
  double desde;
  double? saiu;

  /// Quem propôs, para a linha apagada.
  int de = kJogador;

  static const double apagada = 2.5;
  bool livre(double agora) => saiu != null && agora - saiu! > apagada;
}

class _TrocasState extends State<_Trocas> {
  final List<_Vaga> _vagas = [];
  bool _abriu = false;

  /// A conferência da proposta montada, refeita até 3 vezes por segundo: pergunta o preço a cada IA.
  Object? _conferida;
  Widget? _conferencia;

  /// Altura de uma linha da mesa: cinco cabem inteiras na tela deitada.
  double _alturaLinha = 49;

  void _dizer(String texto) => widget.aoDizer(texto);

  // padrão: dinheiro por 1 nível de Fábrica, com o preço posto sozinho (`_ajustarPreco`)
  ItemMercado _da = ItemMercado.dinheiro, _quer = ItemMercado.fabrica;
  int _qtdDa = 100, _qtdQuer = 1;

  static final _caixaLaranja = kLaranja.withValues(alpha: 0.2);

  static int _passo(ItemMercado i) => 10;

  @override
  void initState() {
    super.initState();
    _abrirNaMelhor();
  }

  /// Abre no melhor negócio de nível que uma IA fecha agora (v0.35.0: abria em "Ninguém aceita esse
  /// preço"): comprar mais barato que construir ou vender por mais do que custa refazer.
  void _abrirNaMelhor() {
    final p = widget.partida, e = p.eco!;
    const dinheiro = ItemMercado.dinheiro;
    var melhor = 0;
    ({ItemMercado da, int qtdDa, ItemMercado quer, int qtdQuer})? negocio;
    for (final i in [ItemMercado.fabrica, ItemMercado.infra]) {
      final nivel = Oferta(i, 1), ev = i.evolucao!;
      final onde = p.paisQueGanha(kJogador, ev);
      final compra = p.precoDaProposta(const Oferta(dinheiro, 1), nivel);
      if (onde != null && compra != null) {
        final da = Oferta(dinheiro, compra.sugerido);
        final ganho = e.custo(ev, onde)! - da.qtd;
        if (ganho > melhor &&
            p.temParaTrocar(kJogador, da) &&
            p.previaProposta(da, nivel).aceitam.isNotEmpty) {
          melhor = ganho;
          negocio = (da: dinheiro, qtdDa: da.qtd, quer: i, qtdQuer: 1);
        }
      }
      final sai = p.paisQuePerde(kJogador, ev);
      if (sai != null && p.temParaTrocar(kJogador, nivel)) {
        final paga = [
          for (final x
              in p.previaProposta(nivel, const Oferta(dinheiro, 1)).porIA)
            x.receberAte ?? 0,
        ].fold(0, math.max);
        final ganho = paga - e.p.custos(ev)[e.nivel(ev, sai) - 1];
        if (ganho > melhor) {
          melhor = ganho;
          negocio = (da: i, qtdDa: 1, quer: dinheiro, qtdQuer: paga);
        }
      }
    }
    if (negocio == null) return _ajustarPreco();
    _da = negocio.da;
    _qtdDa = negocio.qtdDa;
    _quer = negocio.quer;
    _qtdQuer = negocio.qtdQuer;
  }

  /// Põe o preço sozinho (v0.25.0, pedido do dono: "dou 20 aviões ganho $60, dou 40 e ganho $20?"):
  /// o lado do preço (`precoNoQuero`: o dinheiro; senão os aviões contra um nível) vai para o
  /// sugerido de `precoDaProposta` sempre que muda o item ou a quantidade do outro lado. Mexer no
  /// próprio preço (− e +) não é desfeito.
  void _ajustarPreco() {
    final noQuero = precoNoQuero(_da, _quer);
    final r = widget.partida.precoDaProposta(
      Oferta(_da, _qtdDa),
      Oferta(_quer, _qtdQuer),
    );
    if (noQuero == null || r == null) return;
    if (noQuero) {
      _qtdQuer = r.sugerido;
    } else {
      _qtdDa = r.sugerido;
    }
  }

  static int _inicial(ItemMercado i) => switch (i) {
    ItemMercado.avioes => 20,
    ItemMercado.dinheiro => 100,
    _ => 1,
  };

  @override
  Widget build(BuildContext context) {
    final p = widget.partida;
    final da = Oferta(_da, _qtdDa), quer = Oferta(_quer, _qtdQuer);
    // alguém fecha agora? Então o botão troca na hora; senão, a proposta espera na mesa
    final agora =
        !p.acabou && _bloqueio(p) == null && p.quemFecha(da, quer) != null;
    return Material(
      color: Colors.transparent,
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: LayoutBuilder(
                  builder: (context, c) {
                    _alturaLinha = c.maxWidth < 560 || !c.hasBoundedHeight
                        ? 49
                        : ((c.maxHeight - 1) / 5).floorToDouble().clamp(40, 49);
                    final mesa = _mesa(p);
                    final nova = _nova(p);
                    if (c.maxWidth < 560) {
                      return SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            mesa,
                            const Divider(color: kB24),
                            nova,
                          ],
                        ),
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: SingleChildScrollView(child: mesa)),
                        const VerticalDivider(width: 18, color: kB24),
                        Expanded(
                          child: SingleChildScrollView(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: nova,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              // rodapé fixo: os preços de mercado, o letreiro (ou o último resultado), as regras e o botão de
              // pôr na mesa, que não pode sumir embaixo quando o corpo rola
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    _precos(p),
                    const SizedBox(width: 8),
                    Expanded(child: widget.faixa),
                    IconButton(
                      key: const Key('regras_mercado'),
                      tooltip: 'Como funciona',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _regras(context, p),
                      color: kB70,
                      icon: const Icon(Icons.help_outline),
                    ),
                    const SizedBox(width: 4),
                    FilledButton(
                      key: const Key('publicar_proposta'),
                      style: _estiloBotao(agora ? kVerde : kAzul),
                      onPressed: _da == _quer || p.acabou
                          ? null
                          : () => setState(() {
                              final antes = p.eco!.dinheiro[kJogador];
                              final r = p.publicarProposta(kJogador, da, quer);
                              final com = r == RespostaMercado.publicada
                                  ? p.fecharAgora()
                                  : null;
                              _dizer(
                                com == null
                                    ? _textoPublicar(r)
                                    : 'Troca feita com ${nomeDe(com)}: você deu $da e recebeu $quer.',
                              );
                              if (com != null) {
                                widget.aoMexer(
                                  p.eco!.dinheiro[kJogador] - antes,
                                );
                              }
                            }),
                      child: Text(agora ? 'Trocar agora' : 'Pôr na mesa'),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Os preços de mercado de agora (v0.28.0): o avião em dinheiro e os níveis em % do custo de construir,
  /// com a seta de para onde andaram desde o normal.
  Widget _precos(Partida p) {
    final e = p.eco!;
    List<Widget> um(IconData icone, String valor, double v, double normal) => [
      const SizedBox(width: 8),
      Icon(icone, size: 16, color: kB70),
      const SizedBox(width: 3),
      Text(valor, style: estiloJogo(13, cor: kB70)),
      const SizedBox(width: 2),
      SetaDoPreco(v / normal - 1, lado: 7),
    ];
    final f = p.indiceDe(ItemMercado.fabrica),
        i = p.indiceDe(ItemMercado.infra);
    return Tooltip(
      message:
          'Preços de mercado: um avião, e um nível de Fábrica ou de '
          'Infraestrutura em % do que custa construir',
      triggerMode: TooltipTriggerMode.tap,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          key: const Key('precos_mercado'),
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.sell, size: 16, color: kOuro),
            ...um(
              Icons.flight,
              _centavos(p.precoAviao),
              p.indiceDe(ItemMercado.avioes),
              e.p.baseAviao,
            ),
            ...um(Icons.factory, _pct(f), f, e.p.baseNivel),
            ...um(Icons.add_road, _pct(i), i, e.p.baseNivel),
          ],
        ),
      ),
    );
  }

  /// As regras em poucas linhas, no botão ?.
  void _regras(BuildContext context, Partida p) {
    final e = p.eco!;
    final linhas = [
      (Icons.handshake, 'Aliado troca tudo. Neutro, só nível por dinheiro. Em guerra, nada.'),
      (Icons.sell, 'Embaixo, o preço de mercado de um avião e de um nível (em % do que custa construir). O que se procura sobe; o que se oferece desce.'),
      (Icons.thumb_up, 'Quanto a troca é melhor (ou pior) que o mercado para você. O anel é o tempo que falta. Toque na linha para saber mais.'),
      (Icons.inventory_2, 'Encomenda: uma potência com pressa paga ${_pct(NumerosBolsa.premioEncomenda)} acima da Bolsa pelo recurso.'),
      (Icons.touch_app, 'Ao montar a sua, o preço se põe sozinho. Toque no símbolo de uma potência para pôr o preço que ela aceita.'),
      (Icons.lock, 'O dinheiro da sua proposta fica reservado. Ela sai da mesa se o mercado andar ${_pct(e.p.retiradaMercado)} contra você.'),
      (Icons.flight_takeoff, 'Os aviões que você dá saem dos seus 2 países com mais aviões, até a metade de cada, e voam de verdade.'),
    ];
    widget.aoExplicar(() => showDialog<void>(
      context: context,
      builder: (_) => JanelaJogo(
        icone: Icons.help_outline,
        cor: kAzul,
        titulo: 'Como funcionam as trocas',
        largura: 680,
        corpo: Column(
          key: const Key('regras_mercado_texto'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (icone, texto) in linhas)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icone, size: 18, color: kOuro),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        texto,
                        style: estiloJogo(13, peso: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ));
  }

  /// Quem está na mesa agora: as encomendas, as propostas dos outros (as que dá para aceitar primeiro) e as
  /// suas. É a ordem ao abrir; depois, cada uma fica no lugar dela.
  List<(Object, int)> _naMesa(Partida p) {
    final propostas = p.eco!.propostas;
    int ordem(Proposta x) => x.de == kJogador
        ? 2
        : p.podeAceitar(x, kJogador) == RespostaMercado.trocou
        ? 0
        : 1;
    return [
      for (final x in p.bolsa.encomendas) (x, x.de),
      for (var k = 0; k < 3; k++)
        for (final x in propostas)
          if (ordem(x) == k) (x.id, x.de),
    ];
  }

  /// Quem saiu apaga a linha dele; quem chegou entra na primeira livre ou no fim.
  void _arrumar(Partida p) {
    final agora = widget.relogio.value;
    final mesa = _naMesa(p), ids = {for (final (x, _) in mesa) x};
    for (final v in _vagas) {
      if (!ids.contains(v.coisa)) v.saiu ??= agora;
    }
    final postas = {for (final v in _vagas) v.coisa};
    for (final (x, de) in mesa) {
      if (postas.contains(x)) continue;
      // as que já estavam na mesa ao abrir não são novidade
      final nova = _Vaga(x, _abriu ? agora : -9)..de = de;
      final i = _vagas.indexWhere((v) => v.livre(agora));
      i < 0 ? _vagas.add(nova) : _vagas[i] = nova;
    }
    _abriu = true;
    while (_vagas.isNotEmpty && _vagas.last.livre(agora)) {
      _vagas.removeLast();
    }
  }

  /// A mesa: uma linha por lugar.
  Widget _mesa(Partida p) {
    _arrumar(p);
    final propostas = {for (final x in p.eco!.propostas) x.id: x};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_vagas.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Nenhuma proposta agora. Monte a sua ao lado.',
              style: TextStyle(fontSize: 13, color: kB70),
            ),
          ),
        for (final v in _vagas)
          SizedBox(
            height: _alturaLinha,
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: switch (v.coisa) {
                final Encomenda x when v.saiu == null => _encomenda(p, x, v),
                final int id when v.saiu == null => _linha(p, propostas[id]!, v),
                _ => _saiu(p, v),
              },
            ),
          ),
      ],
    );
  }

  /// A linha de quem saiu: quem levou a proposta, apagada, até outra entrar no lugar.
  Widget _saiu(Partida p, _Vaga v) {
    final t = p.eco!.fechadas.where((t) => t.id == v.coisa).lastOrNull;
    return Opacity(
      opacity: v.livre(widget.relogio.value) ? 0.25 : 0.55,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: kB08,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kB12),
        ),
        child: v.livre(widget.relogio.value)
            ? null
            : FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  children: t == null
                      ? [
                          EmblemaIcone(v.de, tamanho: 26),
                          const SizedBox(width: 8),
                          Text('saiu da mesa', style: estiloJogo(13, cor: kB70)),
                        ]
                      : [
                          EmblemaIcone(t.de, tamanho: 26),
                          const SizedBox(width: 8),
                          _Ficha(t.da.item, _qtdDaOferta(t.da)),
                          const SizedBox(width: 5),
                          const Icon(Icons.swap_horiz, size: 18, color: kB54),
                          const SizedBox(width: 5),
                          _Ficha(t.quer.item, _qtdDaOferta(t.quer)),
                          const SizedBox(width: 8),
                          EmblemaIcone(t.com, tamanho: 26),
                          const SizedBox(width: 8),
                          const Icon(Icons.check, size: 18, color: kVerdeClaro),
                          const SizedBox(width: 3),
                          Text(
                            'fechada',
                            style: estiloJogo(13, cor: kVerdeClaro),
                          ),
                        ],
                ),
              ),
      ),
    );
  }

  /// Uma proposta na mesa: quem, o quê, o seu ganho, o tempo e o botão. O toque na linha conta onde o nível
  /// cai ou de onde saem os seus aviões; o botão apagado diz por que não dá.
  Widget _linha(Partida p, Proposta x, _Vaga v) {
    final e = p.eco!;
    final minha = x.de == kJogador;
    final r = minha ? RespostaMercado.naoPode : p.podeAceitar(x, kJogador);
    final pode = r == RespostaMercado.trocou;
    final soAlianca =
        !minha &&
        r == RespostaMercado.naoPode &&
        !p.emGuerra(x.de, kJogador) &&
        p.viva(x.de);
    // o seu ganho contra o mercado; na venda de nível "a preço de mercado" da IA, o preço é o seu
    final g = _porCento(
      p.ganhoMercadoDa(x),
      p.valorDeMercado(minha ? x.quer : x.da, recebe: kJogador),
    );
    final quer = minha ? x.quer : p.querPara(x, kJogador);
    final seus = minha ? x.da : quer;
    // a sua no preço de mercado de agora? senão, o botão "ajustar" (decisão 5 do dono)
    final noQuero = precoNoQuero(x.da.item, x.quer.item);
    final mercado = minha ? p.precoDaProposta(x.da, x.quer) : null;
    final ajustavel =
        mercado != null &&
        noQuero != null &&
        mercado.sugerido != (noQuero ? x.quer.qtd : x.da.qtd);
    final origens = seus.item == ItemMercado.avioes
        ? p.origensDosAvioes(kJogador, seus.qtd)
        : const <(int, int)>[];
    final nivel = _nivelNaTroca(
      p,
      da: minha ? x.da : quer,
      recebe: minha ? x.quer : x.da,
    );
    return _cartaoDaMesa(
      vaga: v,
      chave: Key('proposta_${x.id}'),
      cor: minha
          ? kAzul
          : pode
          ? kVerde
          : null,
      quem: minha
          ? Tooltip(
              message: 'Sua proposta',
              child: CircleAvatar(
                radius: 14,
                backgroundColor: Cores.cor(kJogador),
                child: const Icon(Icons.person, size: 17, color: Colors.white),
              ),
            )
          : _EmblemaMercado(x.de, aliado: p.aliados(kJogador, x.de)),
      da: _Ficha(x.da.item, _qtdDaOferta(x.da)),
      quer: _Ficha(quer.item, _qtdDaOferta(quer)),
      selo: _seloGanho(g, fonte: 12.5, key: Key('ganho_${x.id}')),
      anel: Key('prazo_${x.id}'),
      falta: x.expira - p.tempo,
      prazo: e.p.prazoProposta,
      detalhe: [
        _seloPorExtenso(g),
        if (nivel.isNotEmpty) nivel,
        if (origens.isNotEmpty) 'saem de ${_textoOrigens(p, origens)}',
      ].join(' · '),
      botoes: [
        if (minha) ...[
          IconButton(
            key: Key('ajustar_${x.id}'),
            tooltip: 'Ajustar ao preço de mercado (o prazo continua)',
            visualDensity: VisualDensity.compact,
            color: Colors.white,
            disabledColor: kB24,
            onPressed: ajustavel
                ? () => setState(() {
                    _dizer(
                      p.ajustarProposta(x.id)
                          ? 'Proposta no preço de mercado.'
                          : 'Não deu para ajustar: falta dinheiro livre.',
                    );
                  })
                : null,
            icon: const Icon(Icons.sync),
          ),
          IconButton(
            key: Key('retirar_${x.id}'),
            tooltip: 'Retirar da mesa',
            visualDensity: VisualDensity.compact,
            color: Colors.white,
            onPressed: () => setState(() {
              p.retirarProposta(x.id, kJogador);
              _dizer('Proposta retirada.');
            }),
            icon: const Icon(Icons.delete_outline),
          ),
        ] else
          _botaoDaMesa(
            Key('aceitar_${x.id}'),
            soAlianca ? Icons.lock : Icons.check,
            soAlianca ? null : 'Aceitar',
            pode,
            () => setState(() {
              if (_acabouDeEntrar(v)) return;
              if (!pode) return _dizer('${_motivoMercado(p, x, r)}.');
              final antes = p.eco!.dinheiro[kJogador];
              final feita =
                  p.aceitarProposta(x.id, kJogador) == RespostaMercado.trocou;
              _dizer(
                feita
                    ? 'Troca feita: você deu $quer e recebeu ${x.da}.'
                    : 'Não deu para trocar.',
              );
              if (feita) widget.aoMexer(p.eco!.dinheiro[kJogador] - antes);
            }),
          ),
      ],
    );
  }

  /// Uma encomenda (v0.35.0): quem precisa, quanto paga ⇄ o recurso (com o que você já tem), o ganho contra
  /// vender na Bolsa, o tempo e Entregar.
  Widget _encomenda(Partida p, Encomenda x, _Vaga v) {
    final pode = p.podeEntregar(x) == RespostaBolsa.feito;
    final nome = x.recurso.nome.toLowerCase();
    final tem = p.estoqueDe(kJogador, x.recurso), falta = x.qtd - tem;
    final ganho = _porCento(p.ganhoDaEncomenda(x), x.paga.toDouble());
    final semEstoque = 'Faltam $falta de $nome no seu armazém: compre na aba Bolsa.';
    return _cartaoDaMesa(
      vaga: v,
      chave: Key('encomenda_${x.de}'),
      cor: pode ? kVerde : kOuro,
      quem: _EmblemaMercado(x.de, aliado: p.aliados(kJogador, x.de)),
      da: _Ficha(ItemMercado.dinheiro, '\$${x.paga}'),
      quer: _FichaRecurso(x.recurso, tem, x.qtd),
      selo: _seloGanho(
        ganho,
        fonte: 12.5,
        key: Key('ganho_encomenda_${x.de}'),
      ),
      anel: Key('prazo_encomenda_${x.de}'),
      falta: x.expira - p.tempo,
      prazo: NumerosBolsa.prazoEncomenda,
      detalhe: pode
          ? ganho == 0
                ? 'Pagam o mesmo que a Bolsa.'
                : 'Pagam ${ganho.abs()}% ${ganho < 0 ? 'menos' : 'mais'} que a Bolsa.'
          : semEstoque,
      botoes: [
        _botaoDaMesa(
          Key('entregar_${x.de}'),
          Icons.local_shipping,
          'Entregar',
          pode,
          () => setState(() {
            final feita = p.entregar(x) == RespostaBolsa.feito;
            _dizer(
              feita
                  ? 'Entrega feita: ${nomeDe(x.de)} pagaram \$${x.paga}.'
                  : semEstoque,
            );
            if (feita) widget.aoMexer(x.paga.toDouble());
          }),
        ),
      ],
    );
  }

  /// O botão de uma linha, do mesmo tamanho em todas (na tela pequena, só o ícone). Apagado quando não dá:
  /// o toque diz por quê.
  Widget _botaoDaMesa(
    Key chave,
    IconData icone,
    String? texto,
    bool pode,
    VoidCallback aoTocar,
  ) {
    final pequena = MediaQuery.sizeOf(context).width < 760;
    return SizedBox(
      width: pequena ? 46 : 84,
      height: math.min(36, _alturaLinha - 12),
      child: FilledButton(
        key: chave,
        style: _estiloBotao(kVerde, apagado: !pode).copyWith(
          padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        ),
        onPressed: aoTocar,
        child: pequena || texto == null
            ? Icon(icone, size: 20)
            : FittedBox(fit: BoxFit.scaleDown, child: Text(texto)),
      ),
    );
  }

  static ButtonStyle _estiloBotao(Color cor, {bool apagado = false}) =>
      FilledButton.styleFrom(
        backgroundColor: apagado ? kB12 : cor,
        foregroundColor: apagado ? kB54 : Colors.white,
        disabledBackgroundColor: kB12,
        disabledForegroundColor: kB54,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 12),
      );

  /// Uma linha da mesa: quem, o que dá ⇄ o que quer, o seu ganho, o tempo que falta e os botões. O toque
  /// mostra o [detalhe] embaixo. [cor]: a borda de quem dá para fechar agora.
  Widget _cartaoDaMesa({
    required _Vaga vaga,
    required Key chave,
    required Color? cor,
    required Widget quem,
    required Widget da,
    required Widget quer,
    required Widget selo,
    required Key anel,
    required double falta,
    required double prazo,
    required List<Widget> botoes,
    required String detalhe,
  }) {
    // quem acabou de chegar acende e vai apagando
    final novo = (1 - (widget.relogio.value - vaga.desde) / 1.2).clamp(0.0, 1.0);
    final fundo = cor?.withValues(alpha: 0.16) ?? kB08;
    return Material(
      key: chave,
      color: Color.lerp(fundo, kB54, novo * 0.6),
      textStyle: DefaultTextStyle.of(
        context,
      ).style.copyWith(color: Colors.white),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: Color.lerp(
            cor?.withValues(alpha: 0.7) ?? kB12,
            Colors.white,
            novo,
          )!,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _dizer(detalhe),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 6, 0),
          child: Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    children: [
                      quem,
                      const SizedBox(width: 8),
                      da,
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 5),
                        child: Icon(Icons.swap_horiz, size: 18, color: kB54),
                      ),
                      quer,
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              selo,
              const SizedBox(width: 8),
              Tooltip(
                message: 'Sai da mesa em ${_mmss(math.max(0, falta))}',
                triggerMode: TooltipTriggerMode.tap,
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    key: anel,
                    value: (falta / prazo).clamp(0.0, 1.0),
                    strokeWidth: 2.5,
                    backgroundColor: kB12,
                    color: kB70,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ...botoes,
            ],
          ),
        ),
      ),
    );
  }

  /// Entrou no lugar de outra agora mesmo: um toque neste instante era para a que saiu.
  bool _acabouDeEntrar(_Vaga v) => widget.relogio.value - v.desde < 0.6;

  /// Nível na troca: onde ele cai ou de onde sai e a vantagem de verdade, contra construir ou refazer
  /// (v0.35.0: o selo só compara com o preço de mercado).
  String _nivelNaTroca(
    Partida p, {
    required Oferta da,
    required Oferta recebe,
  }) {
    final e = p.eco!;
    String contra(int diferenca, String o) => diferenca == 0
        ? 'o mesmo que $o'
        : diferenca > 0
        ? '\$$diferenca a mais que $o'
        : '\$${-diferenca} a menos que $o';
    final partes = <String>[];
    if (recebe.item.nivel) {
      final ev = recebe.item.evolucao!, i = p.paisQueGanha(kJogador, ev);
      if (i != null) {
        final custo = e.custo(ev, i)!;
        partes.add(
          'vira o ${e.nivel(ev, i) + 1}º nível em '
          '${p.mundo.territorios[i].nome}: '
          '${da.item == ItemMercado.dinheiro ? contra(da.qtd - custo, 'construir') : 'construir custa \$$custo'}',
        );
      }
    }
    if (da.item.nivel) {
      final ev = da.item.evolucao!, i = p.paisQuePerde(kJogador, ev);
      if (i != null) {
        final n = e.nivel(ev, i), custo = e.p.custos(ev)[n - 1];
        partes.add(
          'sai o $nº nível de '
          '${p.mundo.territorios[i].nome}: '
          '${recebe.item == ItemMercado.dinheiro ? contra(recebe.qtd - custo, 'refazer') : 'refazer custa \$$custo'}',
        );
      }
    }
    return partes.join(' · ');
  }

  /// Montar uma proposta: Dou e Quero pelos ícones, o seu ganho e quem aceitaria. O lado do preço
  /// (`precoNoQuero`) se põe sozinho quando muda o outro lado (`_ajustarPreco`).
  Widget _nova(Partida p) {
    final noQuero = precoNoQuero(_da, _quer);
    final preco = p.precoDaProposta(
      Oferta(_da, _qtdDa),
      Oferta(_quer, _qtdQuer),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        _lado(
          'Dou',
          'da',
          _da,
          _qtdDa,
          // trocar o item recomeça os dois lados do padrão (o preço de antes não vale mais)
          (i) => setState(() {
            _da = i;
            _qtdDa = _inicial(i);
            _qtdQuer = _inicial(_quer);
            _ajustarPreco();
          }),
          (q) => setState(() {
            _qtdDa = q;
            if (noQuero == true) _ajustarPreco();
          }),
          minimo: noQuero == false ? 1 : _passo(_da),
          maximo: switch (_da) {
            ItemMercado.avioes =>
              p.avioesParaTroca(kJogador) - p.avioesPrometidos(kJogador),
            ItemMercado.dinheiro => p.dinheiroParaTroca(kJogador).floor(),
            _ => null,
          },
        ),
        const SizedBox(height: 6),
        _lado(
          'Quero',
          'quer',
          _quer,
          _qtdQuer,
          (i) => setState(() {
            _quer = i;
            _qtdQuer = _inicial(i);
            _qtdDa = _inicial(_da);
            _ajustarPreco();
          }),
          (q) => setState(() {
            _qtdQuer = q;
            if (noQuero == false) _ajustarPreco();
          }),
          minimo: noQuero == true ? 1 : _passo(_quer),
          // pedindo o preço: até o máximo que uma IA chegaria a pagar ("10 aviões por $100" não)
          maximo: noQuero == true ? preco?.teto : null,
        ),
        const SizedBox(height: 8),
        _conferir(p),
      ],
    );
  }

  /// A conferência de há pouco, se nada mudou na montagem; os preços das IAs andam com o jogo, então ela se
  /// refaz 3 vezes por segundo.
  Widget _conferir(Partida p) {
    final agora = Object.hash(
      _da,
      _qtdDa,
      _quer,
      _qtdQuer,
      (widget.relogio.value * 3).floor(),
      p.eco!.trocas[kJogador],
    );
    if (agora != _conferida || _conferencia == null) {
      _conferida = agora;
      _conferencia = _montarConferencia(p);
    }
    return _conferencia!;
  }

  /// Por que a proposta nem dá para pôr na mesa (itens iguais, você não tem, sem lugar); null = dá.
  String? _bloqueio(Partida p) {
    if (_da == _quer) return 'Escolha itens diferentes.';
    if (!p.temParaTrocar(kJogador, Oferta(_da, _qtdDa))) {
      return switch (_da) {
        ItemMercado.avioes =>
          'Você pode dar só ${p.avioesParaTroca(kJogador) - p.avioesPrometidos(kJogador)} aviões agora.',
        ItemMercado.dinheiro =>
          'Você tem só ${_dinheiro(p.dinheiroParaTroca(kJogador))} livre.',
        _ when p.esperaParaVender(kJogador, _da.evolucao!) > 0 =>
          'Nível novo: dá para vender em '
              '${p.esperaParaVender(kJogador, _da.evolucao!).ceil()} s.',
        _ => 'Você não tem ${_da.nome} para dar.',
      };
    }
    if (_quer.nivel && p.paisQueGanha(kJogador, _quer.evolucao!) == null) {
      return 'Você não tem país com lugar para mais um ${_quer.nome}.';
    }
    return null;
  }

  /// O que acontece com você, em poucas palavras: "vira o 2º nível em Brasil", "saem de Brasil 20".
  String _detalhe(Partida p) {
    final nivel = _nivelNaTroca(
      p,
      da: Oferta(_da, _qtdDa),
      recebe: Oferta(_quer, _qtdQuer),
    );
    final origens = _da == ItemMercado.avioes
        ? p.origensDosAvioes(kJogador, _qtdDa)
        : const <(int, int)>[];
    return [
      if (nivel.isNotEmpty) nivel,
      if (origens.isNotEmpty) 'saem de ${_textoOrigens(p, origens)}',
    ].join(' · ');
  }

  /// O seu ganho com a proposta e, embaixo, cada IA que pode fazer a troca: acesa com o anel verde
  /// se aceita agora; apagada com o quanto pediria (ou "—" se nada a faz aceitar).
  Widget _montarConferencia(Partida p) {
    final bloqueio = _bloqueio(p);
    if (bloqueio != null) {
      return Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: _caixaLaranja,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          bloqueio,
          key: const Key('quem_aceita'),
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      );
    }
    final da = Oferta(_da, _qtdDa), quer = Oferta(_quer, _qtdQuer);
    final g = p.ganhoNoMercado(da: da, recebe: quer);
    final r = p.previaProposta(da, quer);
    final detalhe = _detalhe(p);
    final ias = [...r.porIA]
      ..sort((a, b) => (a.aceita ? 0 : 1).compareTo(b.aceita ? 0 : 1));
    // verde só se alguma IA aceita agora (v0.26.0: ficava verde no "justo" que ninguém aceitava)
    final aceitam = r.aceitam.isNotEmpty;
    final falta = aceitam || ias.isEmpty ? null : _quantoPedem(r);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const Key('conferencia'),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: aceitam && g > -1 ? kCaixaVerde : _caixaLaranja,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              _seloGanho(
                _porCento(g, p.valorDeMercado(quer, recebe: kJogador)),
                fonte: 16,
                key: const Key('ganho_proposta'),
              ),
              const SizedBox(width: 8),
              if (detalhe.isNotEmpty)
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      detalhe,
                      key: const Key('detalhe_proposta'),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (falta != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              falta,
              key: const Key('ninguem_aceita'),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: kLaranja,
              ),
            ),
          ),
        const SizedBox(height: 8),
        if (ias.isEmpty)
          Text(
            _ninguemPode(p, r.maxAvioes),
            key: const Key('quem_aceita'),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: kB70,
            ),
          )
        else
          Wrap(
            key: const Key('quem_aceita'),
            spacing: 6,
            runSpacing: 4,
            children: [for (final x in ias) _quem(p, x)],
          ),
      ],
    );
  }

  /// Ninguém aceita a proposta montada: o preço com que a IA mais perto aceitaria ("a mais barata
  /// pede $188"; pedido do dono, v0.26.0: o sugerido de compra é o justo, que às vezes nenhuma IA
  /// aceita).
  String _quantoPedem(
    ({
      List<int> aceitam,
      List<int> podem,
      int? maisPerto,
      double pede,
      double vale,
      int? precisa,
      int maxAvioes,
      List<({int f, bool aceita, int? darPeloMenos, int? receberAte})> porIA,
    })
    r,
  ) {
    String valor(ItemMercado i, int n) =>
        i == ItemMercado.dinheiro ? '\$$n' : '$n aviões';
    switch (precoNoQuero(_da, _quer)) {
      case false:
        final dar = [
          for (final x in r.porIA)
            if (x.darPeloMenos != null) x.darPeloMenos!,
        ];
        if (dar.isEmpty) break;
        final menor = dar.reduce(math.min);
        return 'Ninguém aceita: a mais barata pede ${valor(_da, menor)}.';
      case true:
        final ate = [
          for (final x in r.porIA)
            if (x.receberAte != null && x.receberAte! > 0) x.receberAte!,
        ];
        if (ate.isEmpty) break;
        final maior = ate.reduce(math.max);
        return 'Ninguém paga isso: o máximo é ${valor(_quer, maior)}.';
      case null:
        break;
    }
    return 'Ninguém aceita essa troca agora.';
  }

  /// Uma IA na conferência: o símbolo e "aceita" ou o quanto ela pediria.
  Widget _quem(
    Partida p,
    ({int f, bool aceita, int? darPeloMenos, int? receberAte}) x,
  ) {
    const cinza = TextStyle(
      fontSize: 10.5,
      fontWeight: FontWeight.w700,
      color: kB70,
    );
    Widget valor(String prefixo, ItemMercado item, int n) =>
        item == ItemMercado.dinheiro
        ? Text('$prefixo\$$n', style: cinza)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$prefixo$n', style: cinza),
              const Icon(Icons.flight, size: 11, color: kB70),
            ],
          );
    final Widget legenda = x.aceita
        ? const Text(
            'aceita',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: kVerdeClaro,
            ),
          )
        : precoNoQuero(_da, _quer) == true &&
              x.receberAte != null &&
              x.receberAte! > 0
        ? valor('até ', _quer, x.receberAte!)
        : precoNoQuero(_da, _quer) == false && x.darPeloMenos != null
        ? valor('', _da, x.darPeloMenos!)
        : const Text('—', style: cinza);
    return InkWell(
      key: Key('ia_${x.f}'),
      borderRadius: BorderRadius.circular(10),
      onTap: () => _precoDa(p, x),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: x.aceita ? kVerdeClaro : Colors.transparent,
                width: 2.5,
              ),
            ),
            child: _EmblemaMercado(
              x.f,
              aliado: p.aliados(kJogador, x.f),
              apagado: !x.aceita,
              tamanho: 24,
            ),
          ),
          legenda,
        ],
      ),
    );
  }

  /// Tocar numa IA põe na proposta o preço que ela aceita (v0.35.0: era subir de $10 em $10).
  void _precoDa(
    Partida p,
    ({int f, bool aceita, int? darPeloMenos, int? receberAte}) x,
  ) => setState(() {
    final n = precoNoQuero(_da, _quer) == true ? x.receberAte : x.darPeloMenos;
    if (n == null || n < 1 || precoNoQuero(_da, _quer) == null) {
      _dizer('${nomeDe(x.f)} não aceitam essa troca por preço nenhum agora.');
    } else if (precoNoQuero(_da, _quer) == true) {
      _qtdQuer = n;
    } else if (p.temParaTrocar(kJogador, Oferta(_da, n))) {
      _qtdDa = n;
    } else {
      _dizer(
        '${nomeDe(x.f)} pedem ${Oferta(_da, n)}, mais do que você tem livre.',
      );
    }
  });

  /// Nenhuma IA pode fazer a troca: por quê.
  String _ninguemPode(Partida p, int maxAvioes) {
    if (_quer == ItemMercado.avioes && maxAvioes > 0) {
      return 'Nenhum aliado tem $_qtdQuer aviões sobrando: no máximo $maxAvioes.';
    }
    final soAliado =
        !((_da == ItemMercado.dinheiro && _quer.nivel) ||
            (_quer == ItemMercado.dinheiro && _da.nivel));
    final temAliado = [
      for (var f = 1; f < p.faccoes; f++)
        if (p.viva(f) && p.aliados(kJogador, f)) f,
    ].isNotEmpty;
    if (soAliado && !temAliado) {
      return 'Só um aliado faz essa troca, e você não tem nenhum (painel Jogadores).';
    }
    return 'Ninguém tem ${Oferta(_quer, _qtdQuer)} para dar agora.';
  }

  /// Uma linha de Dou ou Quero: os 4 itens em botões de ícone e a quantidade (− e +).
  Widget _lado(
    String titulo,
    String chave,
    ItemMercado item,
    int qtd,
    ValueChanged<ItemMercado> aoItem,
    ValueChanged<int> aoQtd, {
    required int minimo,
    int? maximo,
  }) {
    final passo = _passo(item);
    final seletor = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final i in ItemMercado.values)
          Padding(
            padding: const EdgeInsets.only(right: 5),
            child: _botaoItem(chave, i, i == item, () => aoItem(i)),
          ),
      ],
    );
    final Widget quantidade = item.nivel
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            child: Text(
              '1 nível',
              key: Key('${chave}_qtd'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: Key('${chave}_menos'),
                visualDensity: VisualDensity.compact,
                color: Colors.white,
                disabledColor: kB24,
                onPressed: qtd > minimo
                    ? () => aoQtd(math.max(minimo, qtd - passo))
                    : null,
                icon: const Icon(Icons.remove_circle_outline),
              ),
              // a quantidade com a unidade: "$140" ou o avião e "30" (o dono leu "70" sozinho
              // como preço por avião)
              if (item == ItemMercado.dinheiro)
                Text(
                  '\$$qtd',
                  key: Key('${chave}_qtd'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                )
              else
                _Ficha(
                  item,
                  maximo == null ? '$qtd' : '$qtd/${math.max(0, maximo)}',
                  key: Key('${chave}_qtd'),
                  tamanho: 20,
                  fonte: 16,
                ),
              IconButton(
                key: Key('${chave}_mais'),
                visualDensity: VisualDensity.compact,
                color: Colors.white,
                disabledColor: kB24,
                // do seu lado, para no que você tem; pedindo o preço, no que uma IA pagaria
                onPressed: maximo == null || qtd < maximo
                    ? () => aoQtd(
                        maximo == null
                            ? qtd + passo
                            : math.min(maximo, qtd + passo),
                      )
                    : null,
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          );
    final rotulo = SizedBox(
      width: 50,
      child: Text(
        titulo,
        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
      ),
    );
    // tudo numa linha (pedido do dono, v0.25.0: o − e o + desciam para baixo dos ícones): em tela
    // estreita, os ícones encolhem e a quantidade fica inteira, para o toque
    return Row(
      children: [
        rotulo,
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: seletor,
          ),
        ),
        quantidade,
      ],
    );
  }

  /// Botão de um item: o ícone na cor dele; escolhido, cheio.
  Widget _botaoItem(
    String chave,
    ItemMercado i,
    bool marcado,
    VoidCallback aoTocar,
  ) {
    final cor = _corItem[i]!;
    return Tooltip(
      message: _rotuloItem[i]!,
      child: Material(
        key: Key('${chave}_${i.name}'),
        color: marcado ? cor : kB08,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: marcado ? kLaranja : kB24, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: aoTocar,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(
              _iconeItem[i],
              size: 22,
              color: marcado ? Colors.white : Color.lerp(cor, Colors.white, .4),
            ),
          ),
        ),
      ),
    );
  }
}
