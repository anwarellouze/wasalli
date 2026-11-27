// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';

import 'package:wasalli_client/main.dart';

void main() {
  test('API defaults to the local backend on desktop and Android emulator', () {
    if (kIsWeb) {
      expect(AppConfig.apiBaseUrl, 'http://localhost:8080');
      return;
    }

    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(AppConfig.apiBaseUrl, 'http://localhost:8080');

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(AppConfig.apiBaseUrl, 'http://10.0.2.2:8080');
  });

  testWidgets('client app shows login and can open registration', (tester) async {
    tester.view.physicalSize = const Size(291, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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
        child: const ClientApp(),
      ),
    );
    expect(tester.takeException(), isNull);

    expect(find.text('Connexion'), findsOneWidget);
    expect(find.text('Adresse email'), findsOneWidget);
    expect(find.text('Google'), findsOneWidget);
    expect(find.text('Facebook'), findsOneWidget);

    await tester.tap(find.text('Pas encore de compte ? Créer un compte'));
    await tester.pumpAndSettle();

    expect(find.text('Nom complet'), findsOneWidget);
    expect(find.text('Créer mon compte'), findsOneWidget);
  });
}
