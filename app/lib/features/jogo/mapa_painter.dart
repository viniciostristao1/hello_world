import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../game/partida.dart';
import '../../models/mundo.dart';
import '../../theme/cores.dart';
import 'camera.dart';
import 'desenho.dart';
import 'estilo_jogo.dart';

/// Arrasto em andamento: de onde saem os aviões e para onde apontam.
class GestoSeta {
  GestoSeta(int origem) : origens = [origem];

  final List<int> origens;

  /// Posição do dedo em coordenadas de mapa.
  Offset dedo = Offset.zero;

  /// Território alvo sob o dedo (nunca uma das origens).
  int? alvo;

  /// O alvo é seu ou de aliado: os aviões reforçam em vez de atacar.
  bool reforco = false;
}

/// Efeitos só de tela (não entram no jogo salvo): contagem que desce/sobe número a número e
/// contorno que pisca no território que acabou de receber aviões.
class Efeitos {
  final Stopwatch _rel = Stopwatch()..start();
  double _ultimo = 0;
  final Map<int, double> _mostrado = {};
  final Map<int, int> _donoVisto = {};
  final Map<int, ({double ate, bool reforco})> _destaques = {};

  double get agora => _rel.elapsedMicroseconds / 1e6;

  /// Contorno do território [i] por ~1,2 s (depois de mandar aviões para ele).
  void destacar(int i, {required bool reforco}) =>
      _destaques[i] = (ate: agora + 1.2, reforco: reforco);

  Iterable<MapEntry<int, ({double ate, bool reforco})>> get destaques {
    final t = agora;
    _destaques.removeWhere((_, d) => d.ate < t);
    return _destaques.entries;
  }

  /// Número exibido em [i]: segue o valor real em passos de 1, pelo menos 30 por segundo, para que
  /// "10 → 9 → 8 …" apareça enquanto os aviões chegam. Se o dono muda, conta até 0 antes de trocar.
  ///
  /// [defesa] multiplica o número (modo realista, alvos que não são seus nem de aliados): mostra o
  /// que basta superar para conquistar. [guarda]: aviões de guarda somados antes de multiplicar (o
  /// último território de quem não é seu nem aliado, v0.29.0).
  int numero(Partida p, int i, {double defesa = 1, double guarda = 0}) {
    final real = p.estado[i].tropas;
    final m = _mostrado[i];
    if (m == null) {
      _donoVisto[i] = p.estado[i].dono;
      _mostrado[i] = real;
      return ((real + guarda) * defesa).floor();
    }
    return ((m + guarda) * defesa).floor();
  }

  /// Avança as contagens (chamar uma vez por quadro, antes de desenhar).
  void passo(Partida p) {
    final t = agora;
    final dt = (t - _ultimo).clamp(0.0, 0.1);
    _ultimo = t;
    for (final i in p.mundo.jogaveis) {
      final e = p.estado[i];
      final m = _mostrado[i];
      if (m == null) continue;
      var alvo = e.tropas;
      if (_donoVisto[i] != e.dono) {
        if (m > 0.5) {
          alvo = 0;
        } else {
          _donoVisto[i] = e.dono;
          _mostrado[i] = e.tropas;
          continue;
        }
      }
      final d = alvo - m;
      if (d.abs() < 1.0001 && _donoVisto[i] == e.dono) {
        _mostrado[i] = alvo; // produção de 1/s: acompanha direto
        continue;
      }
      final vel = math.max(30.0, d.abs() * 4); // passos por segundo
      final dm = vel * dt;
      _mostrado[i] = d.abs() <= dm ? alvo : m + d.sign * dm;
    }
  }
}

class MapaPainter extends CustomPainter {
  MapaPainter({
    required this.partida,
    required this.camera,
    required this.gesto,
    required this.selecao,
    required this.efeitos,
    required this.convidante,
    this.ameacados = _nenhum,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final Partida partida;
  final Camera camera;
  final GestoSeta? Function() gesto;

  /// Territórios seus marcados por toque (primeiro passo do ataque por toque).
  final Set<int> Function() selecao;

  final Efeitos efeitos;

  /// Facção que está convidando o jogador para uma aliança (seus territórios pulsam).
  final int? Function() convidante;

  /// Países do jogador com ataque a caminho (o contorno pisca em vermelho).
  final Set<int> Function() ameacados;

  static Set<int> _nenhum() => const {};

  Mundo get mundo => partida.mundo;

  static final Map<int, TextPainter> _numeros = {};

  /// Número de tropas em [fonte] px (cache por número e tamanho: o painter repinta todo quadro).
  static TextPainter _numero(int n, double fonte) =>
      _numeros.putIfAbsent(n * 100 + fonte.round(), () {
        return TextPainter(
          text: TextSpan(
            text: '$n',
            style: TextStyle(
              color: Cores.texto,
              fontSize: fonte.roundToDouble(),
              fontWeight: FontWeight.w900,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
      });

  /// Raio do emblema em pixels para a escala atual da câmera: pequeno no mundo inteiro (169 países
  /// disputam espaço), cheio de perto.
  double raioEmblema() => (camera.escala * 11).clamp(4.5, 15.0);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Cores.oceano);
    final s = camera.escala;

    canvas.save();
    canvas.translate(camera.desloc.dx, camera.desloc.dy);
    canvas.scale(s);
    final fill = Paint();
    final borda = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1 / s
      ..strokeJoin = StrokeJoin.round
      ..color = Cores.borda;
    for (final i in mundo.ordemDesenho) {
      // missão de uma região: o resto do mundo nem aparece
      if (!partida.aparece(i)) continue;
      final t = mundo.territorios[i];
      Color c;
      if (!t.jogavel) {
        c = Cores.terraMorta;
      } else {
        final e = partida.estado[i];
        c = e.dono == kNeutro ? Cores.neutro : Cores.cor(e.dono);
        final dt = partida.tempo - e.mudouEm;
        if (dt >= 0 && dt < 0.5) c = Color.lerp(Colors.white, c, dt / 0.5)!;
      }
      fill.color = c;
      canvas.drawPath(t.caminho, fill);
      canvas.drawPath(t.caminho, borda);
    }
    canvas.restore();

    efeitos.passo(partida);
    _emblemasETropas(canvas, size);
    _fatosDaBolsa(canvas);
    _selecionados(canvas);
    _avioes(canvas, size);
    _seta(canvas);
  }

  void _emblemasETropas(Canvas canvas, Size size) {
    final r = raioEmblema();
    final tela = Offset.zero & size;
    for (final i in mundo.jogaveis) {
      if (!partida.aparece(i)) continue;
      final t = mundo.territorios[i];
      final e = partida.estado[i];
      final pos = camera.paraTela(t.ancora);
      if (!tela.inflate(30).contains(pos)) continue;
      final lado = math.sqrt(t.area) * camera.escala;
      if (lado < 5) {
        if (e.dono != kNeutro) {
          canvas.drawCircle(pos, 2.2, Paint()..color = Cores.emblema(e.dono));
        }
        continue;
      }
      final fonte = (r * 1.3).clamp(8.0, 18.0);
      final eco = partida.economia, neutro = e.dono == kNeutro;
      // no Economia o centro do país é o que ele produz; o emblema do dono vai ao lado do número
      final centro = eco ? raioRecurso(partida.grandeProdutor(i)) : r;
      if (eco) {
        _recurso(
          canvas,
          pos,
          centro,
          partida.recursoDe(i),
          partida.grandeProdutor(i),
        );
      } else {
        desenharEmblema(
          canvas,
          pos,
          r,
          Cores.forma(e.dono),
          neutro ? Colors.white : Cores.emblema(e.dono),
        );
      }
      if (!neutro && e.dono != kJogador && partida.aliados(kJogador, e.dono)) {
        _sinalAliado(canvas, pos, centro);
      }
      final re = eco && !neutro
          ? fonte * 0.42
          : 0.0; // emblema ao lado do número
      final visivel = partida.numeroVisivel(i);
      if (re > 0 && !visivel) {
        desenharEmblema(
          canvas,
          pos + Offset(0, centro + 1 + re),
          re,
          Cores.forma(e.dono),
          Cores.emblema(e.dono),
        );
      }
      if (visivel) {
        final meu = e.dono != kNeutro && partida.aliados(kJogador, e.dono);
        final g = partida.guardaEm(i);
        final tp = _numero(
          efeitos.numero(
            partida,
            i,
            defesa: _defesaVista(i),
            guarda: meu ? 0 : g,
          ),
          fonte,
        );
        final x = (re > 0 ? re * 2 + 2 : 0) / 2 - tp.width / 2;
        if (re > 0) {
          desenharEmblema(
            canvas,
            pos + Offset(x - 2 - re, centro + tp.height / 2),
            re,
            Cores.forma(e.dono),
            Cores.emblema(e.dono),
          );
        }
        tp.paint(canvas, pos + Offset(x, centro));
        if (g >= 0.5) {
          _escudo(
            canvas,
            pos + Offset(x + tp.width + 2, centro),
            fonte,
            meu ? g.floor() : null,
          );
        }
      }
    }
  }

  /// Contorno do país inteiro (todas as ilhas), com leve preenchimento e brilho por fora.
  void _contorno(Canvas canvas, int i, Color cor, {double forca = 1}) {
    final t = mundo.territorios[i];
    final s = camera.escala;
    canvas.save();
    canvas.translate(camera.desloc.dx, camera.desloc.dy);
    canvas.scale(s);
    canvas.drawPath(
      t.caminho,
      Paint()..color = cor.withValues(alpha: 0.28 * forca),
    );
    canvas.drawPath(
      t.caminho,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 7 / s
        ..color = cor.withValues(alpha: 0.30 * forca),
    );
    canvas.drawPath(
      t.caminho,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 3 / s
        ..color = cor.withValues(alpha: forca),
    );
    canvas.restore();
  }

  /// Contorno branco com borda escura por fora: visível sobre qualquer cor de país.
  void _contornoDuplo(Canvas canvas, int i, double forca) {
    final t = mundo.territorios[i];
    final s = camera.escala;
    canvas.save();
    canvas.translate(camera.desloc.dx, camera.desloc.dy);
    canvas.scale(s);
    canvas.drawPath(
      t.caminho,
      Paint()..color = Colors.white.withValues(alpha: 0.3 * forca),
    );
    canvas.drawPath(
      t.caminho,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 8 / s
        ..color = Colors.black.withValues(alpha: 0.75 * forca),
    );
    canvas.drawPath(
      t.caminho,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 4 / s
        ..color = Colors.white.withValues(alpha: forca),
    );
    canvas.restore();
  }

  /// Defesa que multiplica o número mostrado: só em território que o jogador atacaria (neutro ou de
  /// quem não é aliado). No seu e nos de aliados aparece a tropa real. No Simples, 1 (a guarda do
  /// último território entra somada, v0.29.0); no Realista e no Economia, o tipo e a Fortaleza.
  double _defesaVista(int i) {
    final d = partida.estado[i].dono;
    if (d != kNeutro && partida.aliados(kJogador, d)) return 1;
    if (!partida.realista && !partida.economia) return 1;
    return partida.defesaDe(i);
  }

  /// Escudo da guarda (v0.29.0) ao lado do número, no último território de cada um. No seu e nos de
  /// aliados, com quantos aviões de guarda há ([n]); nos outros, só o escudo (o número já a soma).
  void _escudo(Canvas canvas, Offset canto, double fonte, int? n) {
    final h = fonte * 0.95;
    final w = h * 0.8;
    final y = canto.dy + fonte * 0.18;
    final x = canto.dx;
    final escudo = Path()
      ..moveTo(x, y)
      ..lineTo(x + w, y)
      ..lineTo(x + w, y + h * 0.5)
      ..quadraticBezierTo(x + w, y + h * 0.85, x + w / 2, y + h)
      ..quadraticBezierTo(x, y + h * 0.85, x, y + h * 0.5)
      ..close();
    canvas.drawPath(escudo, Paint()..color = const Color(0xFFFFD54F));
    canvas.drawPath(
      escudo,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFF3E2723),
    );
    if (n == null) return;
    final tp = TextPainter(
      text: TextSpan(
        text: '$n',
        style: TextStyle(
          color: const Color(0xFFFFE082),
          fontSize: fonte * 0.75,
          fontWeight: FontWeight.w800,
          shadows: const [Shadow(blurRadius: 2, color: Colors.black)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(x + w + 2, y + (h - tp.height) / 2));
  }

  static final Map<int, TextPainter> _icones = {};

  /// Raio do círculo do recurso (Economia), no centro do país; o de um grande produtor é maior.
  double raioRecurso(bool grande) =>
      math.max(6.0, raioEmblema() * 0.9) * (grande ? 1.25 : 1);

  /// O que o país produz (Economia): círculo escuro com o ícone do recurso, no centro do país (v0.38.0,
  /// pedido do dono: era um selo no canto da bola branca, e "não faz sentido os dois"). O [grande]
  /// produtor é maior, com anel dourado (v0.35.0).
  void _recurso(Canvas canvas, Offset c, double rs, Recurso rec, bool grande) {
    canvas.drawCircle(c, rs, Paint()..color = kNoite);
    if (grande) {
      canvas.drawCircle(
        c,
        rs,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.4, rs * 0.16)
          ..color = kLaranja,
      );
    }
    final fonte = (rs * 1.45).roundToDouble();
    final icone = iconeRecurso[rec]!;
    final tp = _icones.putIfAbsent(
      fonte.round() * 10 + rec.index,
      () => TextPainter(
        text: TextSpan(
          text: String.fromCharCode(icone.codePoint),
          style: TextStyle(
            fontFamily: icone.fontFamily,
            fontSize: fonte,
            height: 1,
            color: corRecurso[rec],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  /// A guerra mexe na Bolsa à vista de todos (Economia): sobre o país que fez o preço andar, o recurso e
  /// quanto ele subiu ou caiu sobem e somem (v0.39.0); numa descoberta, um anel dourado abre em volta dele.
  void _fatosDaBolsa(Canvas canvas) {
    if (!partida.economia) return;
    for (final n in partida.bolsa.noticias.reversed) {
      final t = partida.tempo - n.em;
      if (t > 4) return;
      final achou = n.tipo == TipoNoticia.descoberta;
      if (!achou && n.tipo != TipoNoticia.conquista ||
          !partida.aparece(n.territorio!)) {
        continue;
      }
      final onde = camera.paraTela(mundo.territorios[n.territorio!].ancora);
      if (achou) {
        final f = (t / 1.34) % 1;
        canvas.drawCircle(
          onde,
          raioRecurso(true) + 24 * f,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4 - 2 * f
            ..color = kLaranja.withValues(alpha: 1 - f),
        );
      }
      if (t < _duraEtiqueta) _etiqueta(canvas, n, onde, t / _duraEtiqueta);
    }
  }

  static const double _duraEtiqueta = 3;
  static final Map<(Recurso, int), TextPainter> _etiquetas = {};

  /// "(ícone) +22%", na cor da alta ou da queda.
  void _etiqueta(Canvas canvas, Noticia n, Offset onde, double f) {
    final v = (n.valor * 100).round(), r = n.recurso!, icone = iconeRecurso[r]!;
    final texto = _etiquetas[(r, v)] ??= TextPainter(
      text: TextSpan(
        children: [
          TextSpan(
            text: String.fromCharCode(icone.codePoint),
            style: TextStyle(
              fontFamily: icone.fontFamily,
              package: icone.fontPackage,
              fontSize: 15,
              height: 1,
              color: corRecurso[r],
            ),
          ),
          TextSpan(
            text: v < 0 ? ' −${-v}%' : ' +$v%',
            style: estiloJogo(
              14,
              cor: v < 0 ? const Color(0xFFFF7B72) : kVerdeClaro,
            ),
          ),
        ],
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // some no último terço
    final some = ((1 - f) * 3).clamp(0.0, 1.0);
    final centro = onde.translate(0, -30 - 16 * Curves.easeOut.transform(f));
    final caixa = Rect.fromCenter(
      center: centro,
      width: texto.width + 14,
      height: 24,
    );
    canvas.saveLayer(
      caixa.inflate(2),
      Paint()..color = Colors.white.withValues(alpha: some),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(caixa, const Radius.circular(12)),
      Paint()..color = kHudFundo,
    );
    texto.paint(canvas, centro - Offset(texto.width / 2, texto.height / 2));
    canvas.restore();
  }

  /// Sinal de aliado: bolinha azul com um visto, no canto do emblema (só nos países de aliados).
  void _sinalAliado(Canvas canvas, Offset pos, double r) {
    final c = pos + Offset(r * 0.95, -r * 0.95);
    final rs = r * 0.6;
    canvas.drawCircle(c, rs, Paint()..color = const Color(0xFF1E88E5));
    canvas.drawCircle(
      c,
      rs,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white,
    );
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - rs * 0.45, c.dy + rs * 0.02)
        ..lineTo(c.dx - rs * 0.08, c.dy + rs * 0.4)
        ..lineTo(c.dx + rs * 0.5, c.dy - rs * 0.35),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = math.max(1.4, rs * 0.28)
        ..color = Colors.white,
    );
  }

  void _selecionados(Canvas canvas) {
    for (final i in selecao()) {
      _contorno(canvas, i, Colors.white);
    }
    if (partida.missao != null) {
      // os países da missão que ainda não são seus ficam com contorno amarelo suave
      for (final i in partida.alvos) {
        if (partida.estado[i].dono != kJogador) {
          _contorno(canvas, i, const Color(0xFFFFD84D), forca: 0.4);
        }
      }
    }
    final ameaca = ameacados();
    if (ameaca.isNotEmpty) {
      final pulso = 0.45 + 0.55 * math.sin(efeitos.agora * 7).abs();
      for (final i in ameaca) {
        _contorno(canvas, i, const Color(0xFFE53935), forca: pulso);
      }
    }
    final conv = convidante();
    if (conv != null) {
      final pulso = 0.5 + 0.5 * math.sin(efeitos.agora * 6).abs();
      // quem convida (e o aliado dele, se a dupla convida o terceiro): contorno branco com borda
      // escura, que aparece em qualquer cor de país (o amarelo sumia sobre o amarelo)
      final grupo = partida.membrosAlianca(conv);
      for (final i in mundo.jogaveis) {
        if (grupo.contains(partida.estado[i].dono)) {
          _contornoDuplo(canvas, i, pulso);
        }
      }
    }
    final t = efeitos.agora;
    for (final d in efeitos.destaques) {
      final falta = (d.value.ate - t).clamp(0.0, 1.2) / 1.2;
      final pulso = 0.65 + 0.35 * math.sin(t * 14).abs();
      _contorno(
        canvas,
        d.key,
        d.value.reforco ? Cores.setaAliada : Cores.seta,
        forca: (falta * 1.4).clamp(0.0, 1.0) * pulso,
      );
    }
  }

  /// Um avião desenhado para cada avião em voo (v0.33.0), em fileiras em V; some ao tocar o emblema,
  /// que é quando o número do país muda. Cada grupo é um caminho só: 1 desenho por grupo, não por avião.
  void _avioes(Canvas canvas, Size size) {
    final tela = (Offset.zero & size).inflate(12);
    for (final s in partida.esquadroes) {
      final de = camera.paraTela(s.de), para = camera.paraTela(s.para);
      final v = para - de;
      final len = v.distance;
      if (len < 1) continue;
      final u = v / len;
      final n = Offset(-u.dy, u.dx);
      // com o mapa longe os aviões andam poucos pixels entre um pouso e outro: ficam um pouco menores,
      // para se ver cada um em vez de um borrão
      final porAviao = s.passo * len / s.duracao;
      final tam = (porAviao * kColunasAviao / 1.7).clamp(3.8, 5.5);
      final largura = tam * 1.5;
      final funil = math.max(18.0, largura * kColunasAviao / 2);
      final path = Path();
      for (var k = s.fora; k < s.total; k++) {
        final t = s.progressoDe(k);
        if (t < 0) break; // os de trás ainda não decolaram
        if (t >= 1) continue;
        // a fileira abre ao sair e fecha ao chegar: todos partem do emblema e tocam o emblema
        final abre = math.min(1.0, math.min(t, 1 - t) * len / funil);
        final c = de + v * t + n * (colunaDoAviao(k) * largura * abre);
        if (!tela.contains(c)) continue;
        somarAviao(path, c, u, tam);
      }
      canvas.drawPath(path, _contornoAviao);
      canvas.drawPath(path, Paint()..color = Cores.emblema(s.dono));
    }
  }

  static final Paint _contornoAviao = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = 1
    ..color = const Color(0xB3FFFFFF);

  void _seta(Canvas canvas) {
    final g = gesto();
    if (g == null) return;
    final alvoPos = g.alvo != null ? mundo.territorios[g.alvo!].ancora : g.dedo;
    final para = camera.paraTela(alvoPos);
    for (final o in g.origens) {
      desenharSeta(
        canvas,
        camera.paraTela(mundo.territorios[o].ancora),
        para,
        13,
        g.reforco ? Cores.setaAliada : Cores.seta,
      );
    }
    if (g.alvo != null) {
      _contorno(canvas, g.alvo!, g.reforco ? Cores.setaAliada : Cores.seta);
    }
  }

  @override
  bool shouldRepaint(MapaPainter old) => true;
}
