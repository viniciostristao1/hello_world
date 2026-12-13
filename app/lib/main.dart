import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'features/menu/menu_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // O mundo é largo: o jogo é deitado, e a barra do sistema some para caber mais mapa.
  await SystemChrome.setPreferredOrientations(
      [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const ConquistaMundoApp());
}

class ConquistaMundoApp extends StatelessWidget {
  const ConquistaMundoApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Conquista Mundo',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: const Color(0xFF3F7FD6), useMaterial3: true),
        home: const MenuScreen(),
      );
}
