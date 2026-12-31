import 'package:flutter/material.dart';

/// Todas as cores do jogo. Cor nova entra aqui, não solta no código.
abstract final class Cores {
  static const Color oceano = Color(0xFF5FA8D6);
  static const Color neutro = Color(0xFFA2A2A2);
  static const Color terraMorta = Color(0xFFDADFE3);
  static const Color borda = Color(0xFFF2F2F2);
  static const Color texto = Color(0xFF1A1A1A);
  static const Color seta = Color(0x996A4CE0);

  /// Seta que reforça um território seu ou de aliado (em vez de atacar).
  static const Color setaAliada = Color(0xAA1FA84F);

  /// Preenchimento do território de cada facção (0 = jogador). São 18 identidades: o jogo vai até 18
  /// jogadores. As 3 últimas (v0.38.0) são as mais diferentes das outras 15, do mar e do cinza neutro.
  static const List<Color> faccoes = [
    Color(0xFFF77B6B), // salmão (jogador)
    Color(0xFF4DB2F6), // azul
    Color(0xFFB4764A), // marrom
    Color(0xFF5DD66A), // verde
    Color(0xFFEDBD5B), // amarelo
    Color(0xFF8A7BE6), // roxo
    Color(0xFFDD83D2), // rosa
    Color(0xFFFF9A3C), // laranja
    Color(0xFF2EC4B6), // turquesa
    Color(0xFFB5436B), // vinho
    Color(0xFFB7D84B), // limão
    Color(0xFF4A5FC1), // índigo
    Color(0xFFE0443E), // vermelho
    Color(0xFF6B7682), // grafite
    Color(0xFF8FE3F0), // ciano
    Color(0xFF7E8B34), // oliva
    Color(0xFF2A9150), // esmeralda
    Color(0xFFB044DD), // violeta
  ];

  /// Emblema e aviões de cada facção (versão escura do preenchimento).
  static const List<Color> emblemas = [
    Color(0xFF7A1A10),
    Color(0xFF1F5F8F),
    Color(0xFF3F2A3F),
    Color(0xFF1B7A2A),
    Color(0xFF7A5A1A),
    Color(0xFF3B2F85),
    Color(0xFF7A2A72),
    Color(0xFF8A4A06),
    Color(0xFF0E5E57),
    Color(0xFF5A1530),
    Color(0xFF55661A),
    Color(0xFF1A2466),
    Color(0xFF6E1210),
    Color(0xFF1F262E),
    Color(0xFF1B6A78),
    Color(0xFF333A10),
    Color(0xFF0A3A1E),
    Color(0xFF430E5C),
  ];

  static const List<String> nomesFaccoes = [
    'Salmões',
    'Azuis',
    'Marrons',
    'Verdes',
    'Amarelos',
    'Roxos',
    'Rosas',
    'Laranjas',
    'Turquesas',
    'Vinhos',
    'Limões',
    'Índigos',
    'Vermelhos',
    'Grafites',
    'Cianos',
    'Olivas',
    'Esmeraldas',
    'Violetas',
  ];

  /// Identidade (cor, emblema e nome) escolhida pelo jogador no menu: a dele troca de lugar com a de
  /// quem teria a identidade escolhida, e as demais seguem na ordem.
  static int _escolhida = 0;

  static void escolher(int identidade) =>
      _escolhida = identidade.clamp(0, faccoes.length - 1);

  /// Identidade que a facção [f] usa na tela.
  static int identidade(int f) =>
      f == _escolhida ? 0 : (f == 0 ? _escolhida : f);

  static Color cor(int f) => faccoes[identidade(f)];
  static Color emblema(int f) => emblemas[identidade(f)];

  /// Forma do emblema (-1 = neutro).
  static int forma(int f) => f < 0 ? -1 : identidade(f);

  static String nome(int f) => f == 0 ? 'Você' : nomesFaccoes[identidade(f)];
}
