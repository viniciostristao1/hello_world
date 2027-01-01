import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Os sons e vibrações do jogo.
enum Efeito { conquista, perda, alerta, vitoria, derrota, moeda }

/// Sons sintéticos (ondas geradas em código, sem arquivos) e vibração do aparelho. Um interruptor só
/// liga e desliga os dois (guardado em `shared_preferences`). Nos testes nada toca: `ativo` só vira
/// verdadeiro quando o `main` chama [iniciar]. Toda falha de áudio ou vibração é engolida.
abstract final class Som {
  static const chave = 'som_v1';

  /// O jogador deixa ligado? (padrão: sim)
  static bool ligado = true;

  /// O app de verdade (e não um teste) iniciou o serviço?
  static bool ativo = false;

  /// Efeitos pedidos (para os testes conferirem sem tocar nada).
  static final List<Efeito> historico = [];

  static final Map<Efeito, Uint8List> _ondas = {};

  static Future<void> iniciar() async {
    ativo = true;
    try {
      final sp = await SharedPreferences.getInstance();
      ligado = sp.getBool(chave) ?? true;
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            audioFocus: AndroidAudioFocus.none,
          ),
          iOS: AudioContextIOS(
            options: const {AVAudioSessionOptions.mixWithOthers},
          ),
        ),
      );
    } catch (_) {}
  }

  static Future<void> definir(bool v) async {
    ligado = v;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool(chave, v);
    } catch (_) {}
    if (v) tocar(Efeito.conquista);
  }

  /// Notas (Hz, 0 = pausa) e a duração de cada uma em milissegundos.
  static const _notas = <Efeito, (List<double>, int)>{
    Efeito.conquista: ([523, 659, 784], 70),
    Efeito.perda: ([330, 220], 130),
    Efeito.alerta: ([880, 0, 880], 90),
    Efeito.vitoria: ([523, 659, 784, 1047], 150),
    Efeito.derrota: ([392, 330, 262, 196], 190),
    Efeito.moeda: ([988, 1319, 1319], 55),
  };

  /// WAV de 16 bits, 22050 Hz, mono, com a envoltória caindo em cada nota.
  static Uint8List onda(Efeito e) => _ondas.putIfAbsent(e, () {
    const taxa = 22050;
    final (freqs, ms) = _notas[e]!;
    final porNota = taxa * ms ~/ 1000;
    final n = porNota * freqs.length;
    final dados = ByteData(44 + n * 2);
    void txt(int off, String s) {
      for (var i = 0; i < s.length; i++) {
        dados.setUint8(off + i, s.codeUnitAt(i));
      }
    }

    txt(0, 'RIFF');
    dados.setUint32(4, 36 + n * 2, Endian.little);
    txt(8, 'WAVEfmt ');
    dados.setUint32(16, 16, Endian.little);
    dados.setUint16(20, 1, Endian.little);
    dados.setUint16(22, 1, Endian.little);
    dados.setUint32(24, taxa, Endian.little);
    dados.setUint32(28, taxa * 2, Endian.little);
    dados.setUint16(32, 2, Endian.little);
    dados.setUint16(34, 16, Endian.little);
    txt(36, 'data');
    dados.setUint32(40, n * 2, Endian.little);
    for (var k = 0; k < freqs.length; k++) {
      for (var i = 0; i < porNota; i++) {
        final env = freqs[k] == 0 ? 0.0 : math.pow(1 - i / porNota, 1.5);
        final v = math.sin(2 * math.pi * freqs[k] * i / taxa) * env * 0.5;
        dados.setInt16(
          44 + (k * porNota + i) * 2,
          (v * 32767).round(),
          Endian.little,
        );
      }
    }
    return dados.buffer.asUint8List();
  });

  /// Quando cada efeito tocou pela última vez (ms do relógio do app). No Android cada `AudioPlayer`
  /// prende um recurso do sistema: o mesmo som não abre outro player em menos de [_intervaloMs].
  static final Map<Efeito, int> _tocouEm = {};
  static final Stopwatch _relogio = Stopwatch()..start();
  static const _intervaloMs = 150;

  /// Toca o som e vibra, se estiver ligado.
  static void tocar(Efeito e) {
    if (!ligado) return;
    if (!ativo) {
      historico.add(e); // só nos testes
      return;
    }
    final agora = _relogio.elapsedMilliseconds;
    if (agora - (_tocouEm[e] ?? -_intervaloMs) < _intervaloMs) return;
    _tocouEm[e] = agora;
    try {
      final p = AudioPlayer();
      var fechado = false;
      void fechar() {
        if (fechado) return;
        fechado = true;
        p.dispose().catchError((_) {});
      }

      // `first` falha com "No element" quando o player é descartado antes de terminar (falha ao
      // tocar): esse erro é esperado e não pode escapar como erro não tratado.
      p.onPlayerComplete.first.then((_) => fechar(), onError: (_) {});
      p.play(BytesSource(onda(e)), volume: 0.7).catchError((_) => fechar());
    } catch (_) {}
    try {
      switch (e) {
        case Efeito.conquista:
          HapticFeedback.mediumImpact();
        case Efeito.perda || Efeito.alerta || Efeito.vitoria:
          HapticFeedback.heavyImpact();
        case Efeito.derrota:
          HapticFeedback.vibrate();
        case Efeito.moeda:
          HapticFeedback.selectionClick();
      }
    } catch (_) {}
  }
}
