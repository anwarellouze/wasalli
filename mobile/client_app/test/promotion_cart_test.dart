import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';

import 'package:wasalli_client/cart.dart';
import 'package:wasalli_client/screens/cart_screen.dart';

class _PromotionApi extends WasalliApi {
  _PromotionApi()
      : super(
          baseUrl: 'http://localhost:8080',
          tokenProvider: () => null,
          onUnauthorized: () {},
        );

  String? lastPromotionCode;

  @override
  Future<List<AddressDto>> addresses() async => [];

  @override
  Future<List<RedemptionDto>> redemptions() async => [];

  @override
  Future<QuoteResponse> quote(
    int restaurantId,
    List<OrderItemRequest> items, {
    int? redemptionId,
    String? promotionCode,
  }) async {
    lastPromotionCode = promotionCode;
    return QuoteResponse(
      subtotal: 18,
      deliveryFee: 3,
      discount: promotionCode == null ? 0 : 1.8,
      total: promotionCode == null ? 21 : 19.2,
      promotionCode: promotionCode,
      canOrder: true,
    );
  }
}

void main() {
  testWidgets('applies a promotion code and displays the quoted discount',
      (tester) async {
    final api = _PromotionApi();
    final cart = CartModel()
      ..add(
        1,
        'Fouchy Food',
        CartLine(
          id: 'pizza',
          productId: 7,
          name: 'Margherita',
          unitPrice: 9,
          quantity: 2,
        ),
      );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CartModel>.value(value: cart),
          Provider<WasalliApi>.value(value: api),
        ],
        child: const MaterialApp(home: CartScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Code promotionnel'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(TextField), findsAtLeastNWidgets(1));
    await tester.enterText(find.byType(TextField).first, 'pizza10');
    await tester.tap(find.text('Appliquer'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(api.lastPromotionCode, 'PIZZA10');
    expect(find.text('Code promotionnel : PIZZA10'), findsOneWidget);
  });
}
