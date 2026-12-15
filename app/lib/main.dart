import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'features/menu/menu_screen.dart';
import 'services/som.dart';
import 'services/tempo_sessao.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // o cronômetro do canto do mapa conta desde agora, quando o app abre
  TempoSessao.iniciar();
  // O mundo é largo: o jogo é deitado, e a barra do sistema some para caber mais mapa.
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  await Som.iniciar();
  runApp(const HelloWorldApp());
}

class HelloWorldApp extends StatelessWidget {
  const HelloWorldApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Hello World',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorSchemeSeed: const Color(0xFF3F7FD6),
      useMaterial3: true,
    ),
    home: const MenuScreen(),
  );
}
