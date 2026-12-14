import 'dart:io';

import 'package:conquista_mundo/util/versao.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('kVersao é igual à versão do pubspec.yaml', () {
    final linha = File(
      'pubspec.yaml',
    ).readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    final v = linha.split(':')[1].trim().split('+')[0];
    expect(kVersao, v);
  });
}
