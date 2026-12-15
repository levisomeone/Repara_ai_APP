import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/account_store.dart';
import 'data/modo_tema.dart';
import 'routes.dart';
import 'theme.dart';
import 'widgets/tema_escuro.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AccountStore.instance.init();
  await ModoTema.instance.init();
  AccountStore.instance.registrarEvento('ABERTURA_APP');
  await AppAssets.init();
  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
  );
  runApp(const ReparaAiApp());
}

class ReparaAiApp extends StatelessWidget {
  const ReparaAiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Repara aí!',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      builder: aplicarTema,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const <Locale>[Locale('pt', 'BR')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      initialRoute: AppRoutes.inicio,
      onGenerateRoute: onGenerateRoute,
    );
  }
}
