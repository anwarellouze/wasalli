import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';
import 'package:wasalli_driver/main.dart';

void main() {
  testWidgets('driver app displays login without client registration', (tester) async {
    final session = Session();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<Session>.value(value: session),
          Provider<WasalliApi>(
            create: (_) => WasalliApi(
              baseUrl: 'http://localhost:8080',
              tokenProvider: () => session.token,
              onUnauthorized: () {},
            ),
          ),
        ],
        child: const DriverApp(),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Connexion'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
    expect(find.text('Google'), findsOneWidget);
    expect(find.text('Facebook'), findsOneWidget);
    expect(find.text('Pas encore de compte ? Créer un compte'), findsNothing);
  });
}
