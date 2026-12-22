import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';

import 'app/ads.dart';
import 'app/analytics.dart';
import 'app/home_screen.dart';
import 'app/store.dart';
import 'app/theme.dart';
import 'app/update_check.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Analytics.init();
  final store = GameStore();
  await store.init();
  runApp(DynastyApp(store: store));
}

class DynastyApp extends StatefulWidget {
  final GameStore store;
  const DynastyApp({super.key, required this.store});

  @override
  State<DynastyApp> createState() => _DynastyAppState();
}

class _DynastyAppState extends State<DynastyApp> {
  final _nav = GlobalKey<NavigatorState>();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // After the first frame: mandatory-update check, then ad consent + SDK.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await UpdateCheck.run(_nav);
      await Ads.init();
    });
    _lifecycle = AppLifecycleListener(onResume: () => UpdateCheck.run(_nav));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild the whole app when the language changes.
    return ValueListenableBuilder<String>(
      valueListenable: widget.store.language,
      builder: (context, lang, _) => _app(lang),
    );
  }

  Widget _app(String lang) {
    return MaterialApp(
      key: ValueKey(lang),
      locale: Locale(lang),
      supportedLocales: const [Locale('en'), Locale('es'), Locale('pt')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      navigatorKey: _nav,
      title: 'Dynasty: Medieval Life Sim', // store name; not translated
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      navigatorObservers: Analytics.observers,
      // The start route goes through onGenerateRoute (MaterialApp requires home,
      // routes or onGenerateRoute) so analytics records it as "home", not "/".
      onGenerateRoute: (settings) => MaterialPageRoute(
        settings: const RouteSettings(name: 'home'),
        builder: (_) => HomeScreen(store: widget.store),
      ),
    );
  }
}
