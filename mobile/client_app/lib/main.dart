import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';

import 'cart.dart';
import 'screens/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final session = Session();
  await session.load();
  final cart = CartModel();
  // Panier vidé dès que la session disparaît (déconnexion ou jeton expiré).
  session.addListener(() {
    if (!session.isLoggedIn) cart.clear();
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
      ChangeNotifierProvider<CartModel>.value(value: cart),
      Provider<WasalliApi>.value(value: api),
    ],
    child: const ClientApp(),
  ));
}

class ClientApp extends StatelessWidget {
  const ClientApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Wasalli',
      debugShowCheckedModeBanner: false,
      theme: buildWasalliTheme(),
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Consumer<Session>(
        builder: (context, session, _) {
          if (!session.isLoggedIn || session.role != Role.CLIENT) {
            return const LoginScreen(
              expectedRole: Role.CLIENT,
              subtitle: 'Vos restaurants préférés, livrés chez vous.',
              allowRegister: true,
            );
          }
          return const Shell();
        },
      ),
    );
  }
}
