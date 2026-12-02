import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';

import 'package:wasalli_client/screens/search_screen.dart';

class _SearchApi extends WasalliApi {
  _SearchApi()
      : super(
          baseUrl: 'http://localhost:8080',
          tokenProvider: () => null,
          onUnauthorized: () {},
        );

  String? restaurantQuery;
  String? dishQuery;

  @override
  Future<List<RestaurantSummary>> restaurants({
    String? q,
    String? type,
    String? availability,
    double? lat,
    double? lng,
  }) async {
    restaurantQuery = q;
    return [RestaurantSummary(id: 1, name: 'Pizzeria Wasalli', canOrder: true)];
  }

  @override
  Future<List<PublicDishDto>> dishes(
      {String? q, String? category, int? restaurantId}) async {
    dishQuery = q;
    return [
      PublicDishDto(
        id: 2,
        restaurantId: 1,
        restaurantName: 'Pizzeria Wasalli',
        name: 'Margherita',
        price: 18,
      ),
    ];
  }
}

void main() {
  testWidgets('search returns matching restaurants and dishes', (tester) async {
    final api = _SearchApi();
    await tester.pumpWidget(
      Provider<WasalliApi>.value(
        value: api,
        child: const MaterialApp(home: SearchScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Pizza');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(api.restaurantQuery, 'Pizza');
    expect(api.dishQuery, 'Pizza');
    expect(find.text('Pizzeria Wasalli'), findsNWidgets(2));
    expect(find.text('Margherita'), findsOneWidget);
  });
}
