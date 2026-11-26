import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';

import 'screens/shell.dart';
import 'services/tracking_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  TrackingService.init();
  final session = Session();
  await session.load();
  // Plus de session : on coupe le partage de position.
  session.addListener(() {
    if (!session.isLoggedIn) TrackingService.stop();
  });
  final api = WasalliApi(
    baseUrl: AppConfig.apiBaseUrl,
    tokenProvider: () => session.token,
    onUnauthorized: () {
      session.clear();
    },
  );
  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider<Session>.value(value: session),
      Provider<WasalliApi>.value(value: api),
    ],
    child: const DriverApp(),
  ));
}

class DriverApp extends StatelessWidget {
  const DriverApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Wasalli Livreur',
      debugShowCheckedModeBanner: false,
      theme: buildWasalliTheme(),
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Consumer<Session>(
        builder: (context, session, _) {
          if (!session.isLoggedIn || session.role != Role.DRIVER) {
            return const LoginScreen(
              expectedRole: Role.DRIVER,
              subtitle: 'Espace livreur. Connectez-vous avec le compte fourni par Wasalli.',
            );
          }
          return const Shell();
        },
      ),
    );
  }
}
