import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'config.dart';
import 'core/app_scope.dart';
import 'core/app_state.dart';
import 'core/audio_service.dart';
import 'core/theme.dart';
import 'screens/splash_screen.dart';
import 'widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  final app = await AppState.load();
  runApp(NeonApp(app: app));
}

class NeonApp extends StatefulWidget {
  final AppState app;
  const NeonApp({super.key, required this.app});

  @override
  State<NeonApp> createState() => _NeonAppState();
}

class _NeonAppState extends State<NeonApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.app.addListener(_syncAudio);
    _syncAudio();
  }

  void _syncAudio() {
    final a = widget.app;
    AudioService.I.apply(sfx: a.sfx, music: a.music, haptics: a.haptics);
  }

  @override
  void dispose() {
    widget.app.removeListener(_syncAudio);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      AudioService.I.suspend();
      widget.app.flush();
    } else if (state == AppLifecycleState.resumed) {
      AudioService.I.resume();
      widget.app.refreshDay();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      app: widget.app,
      child: MaterialApp(
        title: Config.appName,
        debugShowCheckedModeBanner: false,
        theme: buildMaterialTheme(),
        builder: (context, child) {
          final app = AppScope.of(context);
          return AppBackground(
            theme: app.theme,
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: const SplashScreen(),
      ),
    );
  }
}
