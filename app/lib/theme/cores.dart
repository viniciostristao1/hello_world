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

  /// Preenchimento do território de cada facção (0 = jogador). São 12: o jogo vai até 12 jogadores.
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
  ];

  static const List<String> nomesFaccoes = [
    'Você',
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
  ];
}
