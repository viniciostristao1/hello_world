import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'estilo_jogo.dart';

// A linha de mensagens da partida (v0.36.0, pedido do dono, 31/12/2026: mensagem grande não pode
// atrapalhar a tela do jogo). Tudo o que o jogo tem a dizer passa por um lugar só, embaixo, ao lado do
// disquete: uma mensagem por vez, numa linha; a que não cabe corre como letreiro, do começo ao fim.

/// De quem é a mensagem: o que é urgente para o jogador passa na frente do que é com ele, e isso, do que é
/// só entre as outras potências.
enum Vez { outros, seu, urgente }

/// Uma mensagem da linha.
class Recado {
  const Recado(
    this.texto, {
    this.destaque,
    this.icone,
    this.corIcone = Colors.white,
    this.fundo = kHudFundo,
    this.segundos = 5,
    this.vez = Vez.outros,
    this.chave,
    this.vale,
    this.aoTocar,
  });

  final String texto;

  /// O fim da frase, em laranja ("você tem 24").
  final String? destaque;
  final IconData? icone;
  final Color corIcone;
  final Color fundo;

  /// Segundos de verdade (não de jogo) no ar; mais, se o letreiro precisar.
  final double segundos;

  final Vez vez;
  final String? chave;

  /// Deixou de valer antes da hora (a encomenda foi entregue): sai.
  final bool Function()? vale;

  /// Nulo: só informa, e o toque passa para o mapa.
  final VoidCallback? aoTocar;

  bool mesmoQue(Recado? o) =>
      o != null &&
      o.chave == chave &&
      o.texto == texto &&
      (o.destaque == null) == (destaque == null);
}

/// Quem fala agora: a resposta ao que o jogador acabou de fazer; senão, os fatos, um por um, na ordem da
/// [Vez]; senão, o que continua valendo (jogo pausado, missão, encomenda que dá para entregar), em rodízio.
class FilaDeRecados {
  /// Fatos à espera. Passou disso, sai o mais velho dos menos importantes.
  static const maxEspera = 3;

  /// Fato que esperou mais que isto não é mais novidade (o urgente não vence).
  static const validade = 12.0;

  /// O mínimo de um fato no ar quando chega um mais importante.
  static const minimo = 1.5;

  /// Quanto fica cada um dos que continuam valendo, se há mais de um.
  static const rodizio = 5.0;

  final List<Recado> _espera = [];
  final List<double> _esperando = [];
  Recado? _fato;
  double _fatoHa = 0;
  String? _fixo;

  /// A mensagem no ar, e há quantos segundos (o letreiro anda por ele).
  Recado? atual;
  double ha = 0;

  /// Segundos que o letreiro da mensagem no ar leva para mostrar tudo: a tela mede e põe aqui.
  double letreiro = 0;
  bool get correndo => ha < letreiro;

  /// O que está no ar é um fato (e não uma resposta nem algo que continua valendo).
  bool get mostraFato => _fato != null && identical(_fato, atual);

  void por(Recado r) {
    final i = _espera.indexWhere((x) => x.vez.index < r.vez.index);
    final onde = i < 0 ? _espera.length : i;
    _espera.insert(onde, r);
    _esperando.insert(onde, 0);
    if (_espera.length <= maxEspera) return;
    final sai = _espera.indexWhere((x) => x.vez == _espera.last.vez);
    _espera.removeAt(sai);
    _esperando.removeAt(sai);
  }

  void limpar() {
    _espera.clear();
    _esperando.clear();
    _fato = null;
    _fixo = null;
    atual = null;
    ha = letreiro = 0;
  }

  /// Passaram [dt] segundos de verdade. Enquanto uma [resposta] está no ar, o fato espera a vez dele.
  void passar(double dt, {Recado? resposta, List<Recado> fixos = const []}) {
    for (var i = _espera.length - 1; i >= 0; i--) {
      _esperando[i] += dt;
      final velho = _esperando[i] > validade && _espera[i].vez != Vez.urgente;
      if (velho || !_vale(_espera[i])) {
        _espera.removeAt(i);
        _esperando.removeAt(i);
      }
    }
    if (_fato != null && !_vale(_fato!)) _fato = null;
    var novo = resposta;
    if (novo == null) {
      if (_fato != null) {
        if (mostraFato) _fatoHa += dt;
        final cede =
            _espera.isNotEmpty && _espera.first.vez.index > _fato!.vez.index;
        if (_fatoHa >= (cede ? minimo : math.max(_fato!.segundos, letreiro))) {
          _fato = null;
        }
      }
      if (_fato == null && _espera.isNotEmpty) {
        _fato = _espera.removeAt(0);
        _esperando.removeAt(0);
        _fatoHa = 0;
      }
      novo = _fato ?? _daVez(fixos, dt);
    }
    final segue = novo != null && novo.mesmoQue(atual);
    ha = segue ? ha + dt : 0;
    if (!segue) letreiro = 0;
    atual = novo;
  }

  static bool _vale(Recado r) => r.vale?.call() ?? true;

  Recado? _daVez(List<Recado> fixos, double dt) {
    if (fixos.isEmpty) return null;
    var i = fixos.indexWhere((x) => x.texto == _fixo);
    if (i < 0) {
      i = 0;
    } else if (fixos[i].mesmoQue(atual) &&
        ha + dt >= math.max(rodizio, letreiro)) {
      i = (i + 1) % fixos.length;
    }
    _fixo = fixos[i].texto;
    return fixos[i];
  }
}

/// O letreiro para no começo e no fim (para dar tempo de ler) e anda nesta velocidade.
const double kLetreiroParado = 1.2;
const double kLetreiroPorSegundo = 80;

/// Segundos para mostrar tudo, se faltam [sobra] pixels para o texto caber.
double tempoDoLetreiro(double sobra) =>
    sobra <= 0 ? 0 : 2 * kLetreiroParado + sobra / kLetreiroPorSegundo;

/// Quanto o texto já correu depois de [ha] segundos no ar. Mostrou tudo: recomeça.
double deslocamentoDoLetreiro(double ha, double sobra) {
  if (sobra <= 0) return 0;
  final t = ha % tempoDoLetreiro(sobra);
  return ((t - kLetreiroParado) * kLetreiroPorSegundo).clamp(0.0, sobra);
}

/// A mensagem no ar, à esquerda do espaço que tiver.
class LinhaDeRecados extends StatelessWidget {
  const LinhaDeRecados({super.key, required this.fila, required this.repaint});

  final FilaDeRecados fila;
  final Listenable repaint;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: repaint,
    builder: (context, _) {
      final r = fila.atual;
      if (r == null) return const SizedBox.shrink();
      return Align(
        alignment: Alignment.centerLeft,
        child: IgnorePointer(
          ignoring: r.aoTocar == null,
          child: Material(
            color: r.fundo,
            shape: const StadiumBorder(
              side: BorderSide(color: kB24, width: 1.5),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: r.chave == null ? null : Key(r.chave!),
              onTap: r.aoTocar,
              child: Container(
                height: kAlturaBarra,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (r.icone != null) ...[
                      Icon(r.icone, size: 17, color: r.corIcone),
                      const SizedBox(width: 7),
                    ],
                    Flexible(
                      child: _Letreiro(fila: fila, repaint: repaint, recado: r),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// O texto numa linha: se não cabe, a rolagem (que o dedo não mexe) anda com o relógio da fila.
class _Letreiro extends StatefulWidget {
  const _Letreiro({
    required this.fila,
    required this.repaint,
    required this.recado,
  });

  final FilaDeRecados fila;
  final Listenable repaint;
  final Recado recado;

  @override
  State<_Letreiro> createState() => _LetreiroState();
}

class _LetreiroState extends State<_Letreiro> {
  final ScrollController _rolo = ScrollController();

  @override
  void initState() {
    super.initState();
    widget.repaint.addListener(_andar);
  }

  @override
  void dispose() {
    widget.repaint.removeListener(_andar);
    _rolo.dispose();
    super.dispose();
  }

  void _andar() {
    if (!_rolo.hasClients || !_rolo.position.hasContentDimensions) return;
    final sobra = _rolo.position.maxScrollExtent;
    widget.fila.letreiro = tempoDoLetreiro(sobra);
    final x = deslocamentoDoLetreiro(widget.fila.ha, sobra);
    if (x != _rolo.offset) _rolo.jumpTo(x);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: _rolo,
    scrollDirection: Axis.horizontal,
    physics: const NeverScrollableScrollPhysics(),
    child: Text.rich(
      TextSpan(
        text: widget.recado.texto,
        children: [
          if (widget.recado.destaque != null)
            TextSpan(
              text: '  ${widget.recado.destaque}',
              style: const TextStyle(color: kLaranja),
            ),
        ],
      ),
      maxLines: 1,
      softWrap: false,
      style: estiloJogo(13, peso: FontWeight.w800),
    ),
  );
}
