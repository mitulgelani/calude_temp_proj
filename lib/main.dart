import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/audio.dart';
import 'core/haptics.dart';
import 'core/levels.dart';
import 'core/progress.dart';
import 'game/fx.dart';
import 'game/lumora_game.dart';
import 'ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  await Future.wait([Shaders.load(), LevelBook.load(), Progress.instance.load(), Haptics.init()]);
  GlowSprite.build();
  runApp(const LumoraApp());
  // build the procedural sound bank once the first frame is on screen
  WidgetsBinding.instance.addPostFrameCallback((_) {
    Future.delayed(const Duration(milliseconds: 400), Audio.init);
  });
}

class LumoraApp extends StatelessWidget {
  const LumoraApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lumora',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        fontFamily: 'Outfit',
        scaffoldBackgroundColor: const Color(0xFF160E3F),
        colorScheme: const ColorScheme.dark(primary: Colors.white, secondary: Colors.white, surface: Colors.white),
        splashFactory: NoSplash.splashFactory,
      ),
      home: const HomeScreen(),
    );
  }
}
