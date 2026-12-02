import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'models.dart';

/// Erreur applicative portant un message déjà prêt à être affiché (français).
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}

/// Transforme n'importe quelle exception en message français lisible.
String errorMessage(Object e) {
  if (e is ApiException) return e.message;
  if (e is TimeoutException) {
    return 'Le serveur met trop de temps à répondre. Réessayez.';
  }
  if (e is SocketException || e is http.ClientException) {
    return 'Connexion impossible. Vérifiez votre réseau et réessayez.';
  }
  return 'Une erreur inattendue est survenue.';
}

/// Client REST du backend Wasalli (contrat : Dtos.java et web/*Controller.java).
class WasalliApi {
  WasalliApi({
    required this.baseUrl,
    required this.tokenProvider,
    required this.onUnauthorized,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String baseUrl;
  final String? Function() tokenProvider;
  final void Function() onUnauthorized;
  final http.Client _client;

  Uri _uri(String path, Map<String, Object?>? query) {
    final base = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final q = <String, String>{};
    query?.forEach((k, v) {
      if (v != null && '$v'.isNotEmpty) q[k] = '$v';
    });
    return Uri.parse('$base/api$path')
        .replace(queryParameters: q.isEmpty ? null : q);
  }

  Future<dynamic> _send(String method, String path,
      {Map<String, Object?>? query, Object? body}) async {
    final token = tokenProvider();
    final request = http.Request(method, _uri(path, query))
      ..headers['Accept'] = 'application/json';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.body = jsonEncode(body);
    }
    final http.Response res;
    try {
      final streamed =
          await _client.send(request).timeout(const Duration(seconds: 25));
      res = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException('Le serveur met trop de temps à répondre. Réessayez.');
    } on SocketException {
      throw ApiException(
          'Connexion impossible. Vérifiez votre réseau et réessayez.');
    } on http.ClientException {
      throw ApiException(
          'Connexion impossible. Vérifiez votre réseau et réessayez.');
    }
    final text = utf8.decode(res.bodyBytes);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (text.isEmpty) return null;
      try {
        return jsonDecode(text);
      } catch (_) {
        return null;
      }
    }
    if (res.statusCode == 401 && token != null && !path.startsWith('/auth/')) {
      onUnauthorized();
    }
    throw ApiException(_httpMessage(res.statusCode, text),
        statusCode: res.statusCode);
  }

  String _httpMessage(int code, String raw) {
    String? message;
    String? details;
    try {
      final obj = jsonDecode(raw);
      if (obj is Map<String, dynamic>) {
        message = (obj['error'] ?? obj['message']) as String?;
        final d = obj['details'];
        if (d is Map && d.isNotEmpty) {
          details = d.values.whereType<String>().join(' · ');
        }
      }
    } catch (_) {
      // corps non JSON : message générique ci-dessous
    }
    final base = message ??
        switch (code) {
          400 => 'Requête invalide.',
          401 => 'Session expirée. Veuillez vous reconnecter.',
          403 => 'Accès refusé.',
          404 => 'Élément introuvable.',
          409 => "Action impossible dans l'état actuel.",
          >= 500 && <= 599 => 'Erreur du serveur. Réessayez dans un instant.',
          _ => 'Erreur réseau ($code).',
        };
    return (details != null && details.isNotEmpty) ? '$base : $details' : base;
  }

  Map<String, dynamic> _map(dynamic v) => v as Map<String, dynamic>;
  List<T> _lst<T>(dynamic v, T Function(Map<String, dynamic>) f) =>
      ((v ?? <dynamic>[]) as List)
          .map((e) => f(e as Map<String, dynamic>))
          .toList();

  // ---- Authentification / profil
  Future<AuthResponse> login(String email, String password) async =>
      AuthResponse.fromJson(_map(await _send('POST', '/auth/login',
          body: {'email': email, 'password': password})));

  Future<AuthResponse> socialLogin({
    required Role role,
    required SocialProvider provider,
    required String credential,
  }) async =>
      AuthResponse.fromJson(_map(await _send('POST', '/auth/social', body: {
        'role': role.name,
        'provider': provider.name,
        'credential': credential,
      })));

  Future<AuthResponse> register(
          {required String email,
          required String password,
          required String fullName,
          String? phone}) async =>
      AuthResponse.fromJson(_map(await _send('POST', '/auth/register', body: {
        'email': email,
        'password': password,
        'fullName': fullName,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
      })));

  Future<ForgotPasswordResponse> forgotPassword(String email) async =>
      ForgotPasswordResponse.fromJson(_map(await _send(
          'POST', '/auth/forgot-password',
          body: {'email': email})));

  Future<void> verifyResetCode(String email, String code) =>
      _send('POST', '/auth/verify-reset-code',
          body: {'email': email, 'code': code});

  Future<void> resetPassword(String email, String code, String newPassword) =>
      _send('POST', '/auth/reset-password',
          body: {'email': email, 'code': code, 'newPassword': newPassword});

  Future<UserDto> me() async =>
      UserDto.fromJson(_map(await _send('GET', '/me')));

  Future<UserDto> updateProfile(
          {required String fullName,
          String? phone,
          String? bio,
          String? vehicle}) async =>
      UserDto.fromJson(_map(await _send('PUT', '/me', body: {
        'fullName': fullName,
        if (phone != null) 'phone': phone,
        if (bio != null) 'bio': bio,
        if (vehicle != null) 'vehicle': vehicle,
      })));

  // ---- Public
  Future<CatalogDto> catalog() async =>
      CatalogDto.fromJson(_map(await _send('GET', '/public/catalog')));

  Future<List<RestaurantSummary>> restaurants({
    String? q,
    String? type,
    String? availability,
    double? lat,
    double? lng,
  }) async =>
      _lst(
        await _send('GET', '/public/restaurants', query: {
          'q': q,
          'type': type,
          'availability': availability,
          'lat': lat,
          'lng': lng
        }),
        RestaurantSummary.fromJson,
      );

  Future<RestaurantDetails> restaurant(int id) async =>
      RestaurantDetails.fromJson(
          _map(await _send('GET', '/public/restaurants/$id')));

  Future<MenuDto> menu(int id) async => MenuDto.fromJson(
      _map(await _send('GET', '/public/restaurants/$id/menu')));

  Future<List<RestaurantSummary>> similarOpen(int id) async => _lst(
      await _send('GET', '/public/restaurants/$id/similar-open'),
      RestaurantSummary.fromJson);

  Future<List<PublicReviewDto>> restaurantReviews(int id) async => _lst(
      await _send('GET', '/public/restaurants/$id/reviews'),
      PublicReviewDto.fromJson);

  Future<List<PublicDishDto>> dishes(
          {String? q, String? category, int? restaurantId}) async =>
      _lst(
        await _send('GET', '/public/dishes', query: {
          'q': q,
          'category': category,
          'restaurantId': restaurantId
        }),
        PublicDishDto.fromJson,
      );

  // ---- Client : adresses
  Future<List<AddressDto>> addresses() async =>
      _lst(await _send('GET', '/client/addresses'), AddressDto.fromJson);

  Future<ReverseGeocodeDto> reverseGeocodePosition(
          double latitude, double longitude) async =>
      ReverseGeocodeDto.fromJson(
          _map(await _send('POST', '/client/addresses/reverse-geocode', body: {
        'latitude': latitude,
        'longitude': longitude,
      })));

  Future<AddressDto> addAddress({
    String? label,
    required String line,
    String? street,
    String? postalCode,
    String? apartment,
    String? city,
    double? lat,
    double? lng,
  }) async =>
      AddressDto.fromJson(_map(await _send('POST', '/client/addresses', body: {
        if (label != null && label.isNotEmpty) 'label': label,
        'line': line,
        if (street != null && street.isNotEmpty) 'street': street,
        if (postalCode != null && postalCode.isNotEmpty)
          'postalCode': postalCode,
        if (apartment != null && apartment.isNotEmpty) 'apartment': apartment,
        if (city != null && city.isNotEmpty) 'city': city,
        if (lat != null) 'latitude': lat,
        if (lng != null) 'longitude': lng,
      })));

  Future<AddressDto> updateAddress(
    int id, {
    String? label,
    required String line,
    String? street,
    String? postalCode,
    String? apartment,
    String? city,
    double? lat,
    double? lng,
  }) async =>
      AddressDto.fromJson(
          _map(await _send('PUT', '/client/addresses/$id', body: {
        if (label != null && label.isNotEmpty) 'label': label,
        'line': line,
        if (street != null && street.isNotEmpty) 'street': street,
        if (postalCode != null && postalCode.isNotEmpty)
          'postalCode': postalCode,
        if (apartment != null && apartment.isNotEmpty) 'apartment': apartment,
        if (city != null && city.isNotEmpty) 'city': city,
        if (lat != null) 'latitude': lat,
        if (lng != null) 'longitude': lng,
      })));

  Future<void> deleteAddress(int id) =>
      _send('DELETE', '/client/addresses/$id');

  // ---- Client : panier et commandes
  Future<QuoteResponse> quote(
    int restaurantId,
    List<OrderItemRequest> items, {
    int? redemptionId,
    String? promotionCode,
  }) async =>
      QuoteResponse.fromJson(
          _map(await _send('POST', '/client/cart/quote', body: {
        'restaurantId': restaurantId,
        'items': items.map((e) => e.toJson()).toList(),
        if (redemptionId != null) 'redemptionId': redemptionId,
        if (promotionCode != null && promotionCode.isNotEmpty)
          'promotionCode': promotionCode,
      })));

  Future<OrderDto> createOrder({
    required int restaurantId,
    required int addressId,
    required PaymentMethod paymentMethod,
    required List<OrderItemRequest> items,
    int? redemptionId,
    String? promotionCode,
    String? note,
  }) async =>
      OrderDto.fromJson(_map(await _send('POST', '/client/orders', body: {
        'restaurantId': restaurantId,
        'addressId': addressId,
        'paymentMethod': paymentMethod.name,
        'items': items.map((e) => e.toJson()).toList(),
        if (redemptionId != null) 'redemptionId': redemptionId,
        if (promotionCode != null && promotionCode.isNotEmpty)
          'promotionCode': promotionCode,
        if (note != null && note.isNotEmpty) 'note': note,
      })));

  Future<List<OrderDto>> orders() async =>
      _lst(await _send('GET', '/client/orders'), OrderDto.fromJson);
  Future<OrderDto> order(int id) async =>
      OrderDto.fromJson(_map(await _send('GET', '/client/orders/$id')));
  Future<OrderDto> cancelOrder(int id) async =>
      OrderDto.fromJson(_map(await _send('POST', '/client/orders/$id/cancel')));
  Future<TrackingDto> tracking(int id) async => TrackingDto.fromJson(
      _map(await _send('GET', '/client/orders/$id/tracking')));
  Future<List<OrderMessageDto>> clientMessages(int id) async => _lst(
      await _send('GET', '/client/orders/$id/messages'),
      OrderMessageDto.fromJson);
  Future<OrderMessageDto> sendClientMessage(int id, String body) async =>
      OrderMessageDto.fromJson(_map(await _send(
          'POST', '/client/orders/$id/messages',
          body: {'body': body})));
  Future<void> tip(int id, double amount) =>
      _send('POST', '/client/orders/$id/tip', body: {'amount': amount});

  Future<void> review(int id,
          {required int restaurantRating,
          int? driverRating,
          String? comment}) =>
      _send('POST', '/client/orders/$id/review', body: {
        'restaurantRating': restaurantRating,
        if (driverRating != null) 'driverRating': driverRating,
        if (comment != null && comment.isNotEmpty) 'comment': comment,
      });

  Future<List<ClientReviewItemDto>> clientReviews() async =>
      _lst(await _send('GET', '/client/reviews'), ClientReviewItemDto.fromJson);

  Future<void> reportDriver(int id, ReportReason reason,
          {String? description}) =>
      _send('POST', '/client/orders/$id/report-driver', body: {
        'reason': reason.name,
        if (description != null && description.isNotEmpty)
          'description': description,
      });

  Future<void> blockDriver(int orderId) =>
      _send('POST', '/client/orders/$orderId/block-driver');
  Future<List<BlockedDriverDto>> blockedDrivers() async => _lst(
      await _send('GET', '/client/blocked-drivers'), BlockedDriverDto.fromJson);
  Future<void> unblockDriver(int driverId) =>
      _send('DELETE', '/client/blocked-drivers/$driverId');

  // ---- Client : fidélité
  Future<LoyaltyDto> loyalty() async =>
      LoyaltyDto.fromJson(_map(await _send('GET', '/client/loyalty')));
  Future<List<RewardDto>> rewards() async =>
      _lst(await _send('GET', '/client/rewards'), RewardDto.fromJson);
  Future<void> redeem(int rewardId) =>
      _send('POST', '/client/rewards/$rewardId/redeem');
  Future<List<RedemptionDto>> redemptions() async =>
      _lst(await _send('GET', '/client/redemptions'), RedemptionDto.fromJson);

  // ---- Livreur
  Future<List<AvailableDeliveryDto>> availableDeliveries(
          {double? lat, double? lng}) async =>
      _lst(
          await _send('GET', '/driver/deliveries/available',
              query: {'lat': lat, 'lng': lng}),
          AvailableDeliveryDto.fromJson);

  Future<DeliveryDto> acceptDelivery(int orderId) async => DeliveryDto.fromJson(
      _map(await _send('POST', '/driver/deliveries/$orderId/accept')));

  Future<DeliveryDto> deliveryStatus(int orderId, OrderStatus status) async =>
      DeliveryDto.fromJson(_map(await _send(
          'POST', '/driver/deliveries/$orderId/status',
          body: {'status': status.name})));

  Future<void> postLocation(int orderId, double lat, double lng) =>
      _send('POST', '/driver/deliveries/$orderId/location',
          body: {'latitude': lat, 'longitude': lng});

  Future<void> reportIncident(int orderId, DelayReason reason,
          {String? description, int? delayMinutes}) =>
      _send('POST', '/driver/deliveries/$orderId/incident', body: {
        'reason': reason.name,
        if (description != null && description.isNotEmpty)
          'description': description,
        if (delayMinutes != null) 'delayMinutes': delayMinutes,
      });

  Future<List<DeliveryDto>> deliveryHistory() async =>
      _lst(await _send('GET', '/driver/deliveries'), DeliveryDto.fromJson);
  Future<List<OrderMessageDto>> driverMessages(int orderId) async => _lst(
      await _send('GET', '/driver/deliveries/$orderId/messages'),
      OrderMessageDto.fromJson);
  Future<OrderMessageDto> sendDriverMessage(int orderId, String body) async =>
      OrderMessageDto.fromJson(_map(await _send(
          'POST', '/driver/deliveries/$orderId/messages',
          body: {'body': body})));
  Future<EarningsDto> earnings() async =>
      EarningsDto.fromJson(_map(await _send('GET', '/driver/earnings')));
  Future<List<WithdrawalDto>> withdrawals() async =>
      _lst(await _send('GET', '/driver/withdrawals'), WithdrawalDto.fromJson);
  Future<WithdrawalDto> requestWithdrawal(double amount,
          {String? destination}) async =>
      WithdrawalDto.fromJson(
          _map(await _send('POST', '/driver/withdrawals', body: {
        'amount': amount,
        if (destination != null && destination.isNotEmpty)
          'destination': destination,
      })));
  Future<DriverReviewsSummaryDto> driverReviews() async =>
      DriverReviewsSummaryDto.fromJson(
          _map(await _send('GET', '/driver/reviews')));

  // ---- Notifications
  Future<List<NotificationDto>> notifications() async =>
      _lst(await _send('GET', '/notifications'), NotificationDto.fromJson);
  Future<void> markNotificationRead(int id) =>
      _send('POST', '/notifications/$id/read');
}
