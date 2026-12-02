// Modèles d'échange de l'API Wasalli. Les noms de champs reproduisent ceux de Dtos.java (backend).
// Les montants sont lus en double (affichage seulement : le serveur recalcule toujours les prix).
// Les dates restent des chaînes ISO (fuseau Africa/Tunis, sans zone).

double _d(dynamic v, [double def = 0]) =>
    v == null ? def : (v as num).toDouble();
double? _dn(dynamic v) => v == null ? null : (v as num).toDouble();
int _i(dynamic v, [int def = 0]) => v == null ? def : (v as num).toInt();
int? _in(dynamic v) => v == null ? null : (v as num).toInt();
List<T> _list<T>(dynamic v, T Function(Map<String, dynamic>) f) => v == null
    ? <T>[]
    : (v as List).map((e) => f(e as Map<String, dynamic>)).toList();
T _enum<T extends Enum>(List<T> values, dynamic v, T def) {
  for (final e in values) {
    if (e.name == v) return e;
  }
  return def;
}

enum Role { CLIENT, RESTAURANT, DRIVER, ADMIN }

enum SocialProvider { GOOGLE, FACEBOOK }

enum AccountStatus { ACTIVE, SUSPENDED, DISABLED }

enum OpeningStatus { OPEN, CLOSED, TEMPORARILY_CLOSED }

enum OrderStatus {
  PENDING,
  ACCEPTED,
  PREPARING,
  READY,
  ASSIGNED,
  PICKED_UP,
  ON_DELIVERY,
  DELIVERED,
  CANCELLED,
  REJECTED
}

extension OrderStatusX on OrderStatus {
  /// Livraison en cours côté livreur / suivi GPS côté client.
  bool get isDeliveryActive =>
      this == OrderStatus.ASSIGNED ||
      this == OrderStatus.PICKED_UP ||
      this == OrderStatus.ON_DELIVERY;

  /// Commande terminée (plus aucune évolution possible).
  bool get isFinal =>
      this == OrderStatus.DELIVERED ||
      this == OrderStatus.CANCELLED ||
      this == OrderStatus.REJECTED;
}

enum PaymentMethod { CARD, CASH_ON_DELIVERY }

enum PaymentStatus { PENDING, PAID, FAILED, REFUNDED }

enum DelayReason {
  TRAFFIC,
  ACCIDENT,
  ROAD_BLOCKED,
  VEHICLE_ISSUE,
  RESTAURANT_WAIT,
  ADDRESS_ISSUE,
  OTHER
}

enum ReportReason {
  INAPPROPRIATE_BEHAVIOR,
  MAJOR_DELAY,
  AGGRESSIVE_BEHAVIOR,
  PAYMENT_ISSUE,
  DAMAGED_ORDER,
  RULES_VIOLATION,
  COMMUNICATION_ISSUE,
  OTHER
}

enum RewardType { FREE_DELIVERY, DISCOUNT, VOUCHER }

// ------------------------------------------------------------------ Authentification

class AuthResponse {
  AuthResponse(
      {required this.token,
      required this.role,
      required this.userId,
      required this.fullName});
  final String token;
  final Role role;
  final int userId;
  final String fullName;
  factory AuthResponse.fromJson(Map<String, dynamic> j) => AuthResponse(
        token: j['token'] as String,
        role: _enum(Role.values, j['role'], Role.CLIENT),
        userId: _i(j['userId']),
        fullName: (j['fullName'] ?? '') as String,
      );
}

class UserDto {
  UserDto({
    required this.id,
    required this.email,
    required this.fullName,
    this.phone,
    this.bio,
    required this.role,
    required this.accountStatus,
    this.vehicle,
    this.createdAt,
  });
  final int id;
  final String email;
  final String fullName;
  final String? phone;
  final String? bio;
  final Role role;
  final AccountStatus accountStatus;
  final String? vehicle;
  final String? createdAt;
  factory UserDto.fromJson(Map<String, dynamic> j) => UserDto(
        id: _i(j['id']),
        email: (j['email'] ?? '') as String,
        fullName: (j['fullName'] ?? '') as String,
        phone: j['phone'] as String?,
        bio: j['bio'] as String?,
        role: _enum(Role.values, j['role'], Role.CLIENT),
        accountStatus: _enum(
            AccountStatus.values, j['accountStatus'], AccountStatus.ACTIVE),
        vehicle: j['vehicle'] as String?,
        createdAt: j['createdAt'] as String?,
      );
}

class ForgotPasswordResponse {
  ForgotPasswordResponse({required this.message, this.devCode});
  final String message;
  final String? devCode;
  factory ForgotPasswordResponse.fromJson(Map<String, dynamic> j) =>
      ForgotPasswordResponse(
        message: (j['message'] ?? '') as String,
        devCode: j['devCode'] as String?,
      );
}

// ------------------------------------------------------------------ Restaurants

class RestaurantSummary {
  RestaurantSummary({
    required this.id,
    required this.name,
    this.description,
    this.imageUrl,
    this.types = const [],
    this.cuisines = const [],
    this.specialties = const [],
    this.rating,
    this.ratingCount = 0,
    this.deliveryFee = 0,
    this.prepMinutes = 0,
    this.openingStatus = OpeningStatus.CLOSED,
    this.reopensAt,
    this.canOrder = false,
    this.distanceKm,
    this.address,
    this.phone,
    this.latitude,
    this.longitude,
  });
  final int id;
  final String name;
  final String? description;
  final String? imageUrl;
  final List<String> types;
  final List<String> cuisines;
  final List<String> specialties;
  final double? rating;
  final int ratingCount;
  final double deliveryFee;
  final int prepMinutes;
  final OpeningStatus openingStatus;
  final String? reopensAt;
  final bool canOrder;
  final double? distanceKm;
  final String? address;
  final String? phone;
  final double? latitude;
  final double? longitude;

  factory RestaurantSummary.fromJson(Map<String, dynamic> j) =>
      RestaurantSummary(
        id: _i(j['id']),
        name: (j['name'] ?? '') as String,
        description: j['description'] as String?,
        imageUrl: j['imageUrl'] as String?,
        types: ((j['types'] ?? <dynamic>[]) as List).cast<String>(),
        cuisines: ((j['cuisines'] ?? <dynamic>[]) as List).cast<String>(),
        specialties: ((j['specialties'] ?? <dynamic>[]) as List).cast<String>(),
        rating: _dn(j['rating']),
        ratingCount: _i(j['ratingCount']),
        deliveryFee: _d(j['deliveryFee']),
        prepMinutes: _i(j['prepMinutes']),
        openingStatus: _enum(
            OpeningStatus.values, j['openingStatus'], OpeningStatus.CLOSED),
        reopensAt: j['reopensAt'] as String?,
        canOrder: (j['canOrder'] ?? false) as bool,
        distanceKm: _dn(j['distanceKm']),
        address: j['address'] as String?,
        phone: j['phone'] as String?,
        latitude: _dn(j['latitude']),
        longitude: _dn(j['longitude']),
      );
}

class OpeningHour {
  OpeningHour({required this.day, required this.open, required this.close});
  final String day;
  final String open;
  final String close;
  factory OpeningHour.fromJson(Map<String, dynamic> j) => OpeningHour(
      day: j['day'] as String,
      open: j['open'] as String,
      close: j['close'] as String);
}

class RestaurantDetails {
  RestaurantDetails({required this.restaurant, this.hours = const []});
  final RestaurantSummary restaurant;
  final List<OpeningHour> hours;
  factory RestaurantDetails.fromJson(Map<String, dynamic> j) =>
      RestaurantDetails(
        restaurant:
            RestaurantSummary.fromJson(j['restaurant'] as Map<String, dynamic>),
        hours: _list(j['hours'], OpeningHour.fromJson),
      );
}

class CatalogDto {
  CatalogDto({this.restaurantTypes = const {}, this.cuisines = const []});
  final Map<String, List<String>> restaurantTypes;
  final List<String> cuisines;
  factory CatalogDto.fromJson(Map<String, dynamic> j) => CatalogDto(
        restaurantTypes: ((j['restaurantTypes'] ?? <String, dynamic>{})
                as Map<String, dynamic>)
            .map((k, v) => MapEntry(k, (v as List).cast<String>())),
        cuisines: ((j['cuisines'] ?? <dynamic>[]) as List).cast<String>(),
      );
}

// ------------------------------------------------------------------ Menu

class CategoryDto {
  CategoryDto(
      {required this.id,
      required this.name,
      this.parentId,
      this.sortOrder = 0});
  final int id;
  final String name;
  final int? parentId;
  final int sortOrder;
  factory CategoryDto.fromJson(Map<String, dynamic> j) => CategoryDto(
      id: _i(j['id']),
      name: j['name'] as String,
      parentId: _in(j['parentId']),
      sortOrder: _i(j['sortOrder']));
}

class OptionValueDto {
  OptionValueDto({required this.id, required this.name, this.extraPrice = 0});
  final int id;
  final String name;
  final double extraPrice;
  factory OptionValueDto.fromJson(Map<String, dynamic> j) => OptionValueDto(
      id: _i(j['id']),
      name: j['name'] as String,
      extraPrice: _d(j['extraPrice']));
}

class OptionGroupDto {
  OptionGroupDto(
      {required this.id,
      required this.name,
      this.multiple = false,
      this.required = false,
      this.values = const []});
  final int id;
  final String name;
  final bool multiple;
  final bool required;
  final List<OptionValueDto> values;
  factory OptionGroupDto.fromJson(Map<String, dynamic> j) => OptionGroupDto(
        id: _i(j['id']),
        name: j['name'] as String,
        multiple: (j['multiple'] ?? false) as bool,
        required: (j['required'] ?? false) as bool,
        values: _list(j['values'], OptionValueDto.fromJson),
      );
}

class ProductDto {
  ProductDto({
    required this.id,
    this.categoryId,
    required this.name,
    this.description,
    required this.price,
    this.imageUrl,
    this.available = true,
    this.options = const [],
  });
  final int id;
  final int? categoryId;
  final String name;
  final String? description;
  final double price;
  final String? imageUrl;
  final bool available;
  final List<OptionGroupDto> options;
  factory ProductDto.fromJson(Map<String, dynamic> j) => ProductDto(
        id: _i(j['id']),
        categoryId: _in(j['categoryId']),
        name: j['name'] as String,
        description: j['description'] as String?,
        price: _d(j['price']),
        imageUrl: j['imageUrl'] as String?,
        available: (j['available'] ?? true) as bool,
        options: _list(j['options'], OptionGroupDto.fromJson),
      );
}

class MenuDto {
  MenuDto({this.categories = const [], this.products = const []});
  final List<CategoryDto> categories;
  final List<ProductDto> products;
  factory MenuDto.fromJson(Map<String, dynamic> j) => MenuDto(
      categories: _list(j['categories'], CategoryDto.fromJson),
      products: _list(j['products'], ProductDto.fromJson));
}

// ------------------------------------------------------------------ Adresses

class AddressDto {
  AddressDto({
    required this.id,
    this.label,
    required this.line,
    this.street,
    this.postalCode,
    this.apartment,
    this.city,
    this.latitude,
    this.longitude,
  });
  final int id;
  final String? label;
  final String line;
  final String? street;
  final String? postalCode;
  final String? apartment;
  final String? city;
  final double? latitude;
  final double? longitude;
  String get display => [
        line,
        if (street != null && street!.isNotEmpty) street,
        if (apartment != null && apartment!.isNotEmpty) 'Appt $apartment',
        if (postalCode != null && postalCode!.isNotEmpty) postalCode,
        city,
      ].where((e) => e != null && e.isNotEmpty).join(', ');
  factory AddressDto.fromJson(Map<String, dynamic> j) => AddressDto(
        id: _i(j['id']),
        label: j['label'] as String?,
        line: (j['line'] ?? '') as String,
        street: j['street'] as String?,
        postalCode: j['postalCode'] as String?,
        apartment: j['apartment'] as String?,
        city: j['city'] as String?,
        latitude: _dn(j['latitude']),
        longitude: _dn(j['longitude']),
      );
}

class ReverseGeocodeDto {
  ReverseGeocodeDto({required this.address, this.city});
  final String address;
  final String? city;

  factory ReverseGeocodeDto.fromJson(Map<String, dynamic> j) =>
      ReverseGeocodeDto(
        address: (j['address'] ?? '') as String,
        city: j['city'] as String?,
      );
}

// ------------------------------------------------------------------ Commandes

class OrderItemRequest {
  OrderItemRequest(
      {required this.productId,
      required this.quantity,
      this.optionValueIds = const []});
  final int productId;
  final int quantity;
  final List<int> optionValueIds;
  Map<String, dynamic> toJson() => {
        'productId': productId,
        'quantity': quantity,
        if (optionValueIds.isNotEmpty) 'optionValueIds': optionValueIds,
      };
}

class OrderItemDto {
  OrderItemDto(
      {this.productId,
      required this.name,
      required this.quantity,
      this.unitPrice = 0,
      this.options,
      this.lineTotal = 0});
  final int? productId;
  final String name;
  final int quantity;
  final double unitPrice;
  final String? options;
  final double lineTotal;
  factory OrderItemDto.fromJson(Map<String, dynamic> j) => OrderItemDto(
        productId: _in(j['productId']),
        name: (j['name'] ?? '') as String,
        quantity: _i(j['quantity']),
        unitPrice: _d(j['unitPrice']),
        options: j['options'] as String?,
        lineTotal: _d(j['lineTotal']),
      );
}

class OrderDto {
  OrderDto({
    required this.id,
    this.clientName,
    this.restaurantId,
    this.restaurantName,
    this.status = OrderStatus.PENDING,
    this.paymentMethod = PaymentMethod.CASH_ON_DELIVERY,
    this.paymentStatus,
    this.deliveryAddress,
    this.subtotal = 0,
    this.deliveryFee = 0,
    this.discount,
    this.tip,
    this.total = 0,
    this.note,
    this.promotionCode,
    this.items = const [],
    this.driverId,
    this.driverName,
    this.createdAt,
  });
  final int id;
  final String? clientName;
  final int? restaurantId;
  final String? restaurantName;
  final OrderStatus status;
  final PaymentMethod paymentMethod;
  final PaymentStatus? paymentStatus;
  final String? deliveryAddress;
  final double subtotal;
  final double deliveryFee;
  final double? discount;
  final double? tip;
  final double total;
  final String? note;
  final String? promotionCode;
  final List<OrderItemDto> items;
  final int? driverId;
  final String? driverName;
  final String? createdAt;
  factory OrderDto.fromJson(Map<String, dynamic> j) => OrderDto(
        id: _i(j['id']),
        clientName: j['clientName'] as String?,
        restaurantId: _in(j['restaurantId']),
        restaurantName: j['restaurantName'] as String?,
        status: _enum(OrderStatus.values, j['status'], OrderStatus.PENDING),
        paymentMethod: _enum(PaymentMethod.values, j['paymentMethod'],
            PaymentMethod.CASH_ON_DELIVERY),
        paymentStatus: j['paymentStatus'] == null
            ? null
            : _enum(PaymentStatus.values, j['paymentStatus'],
                PaymentStatus.PENDING),
        deliveryAddress: j['deliveryAddress'] as String?,
        subtotal: _d(j['subtotal']),
        deliveryFee: _d(j['deliveryFee']),
        discount: _dn(j['discount']),
        tip: _dn(j['tip']),
        total: _d(j['total']),
        note: j['note'] as String?,
        promotionCode: j['promotionCode'] as String?,
        items: _list(j['items'], OrderItemDto.fromJson),
        driverId: _in(j['driverId']),
        driverName: j['driverName'] as String?,
        createdAt: j['createdAt'] as String?,
      );
}

class TrackingDto {
  TrackingDto({
    this.status = OrderStatus.PENDING,
    this.driverLat,
    this.driverLng,
    this.distanceKm,
    this.etaMinutes,
    this.delayMinutes,
    this.delayReason,
    this.driverName,
    this.driverPhone,
    this.lastUpdatedAt,
  });
  final OrderStatus status;
  final double? driverLat;
  final double? driverLng;
  final double? distanceKm;
  final int? etaMinutes;
  final int? delayMinutes;
  final DelayReason? delayReason;
  final String? driverName;
  final String? driverPhone;
  final String? lastUpdatedAt;
  factory TrackingDto.fromJson(Map<String, dynamic> j) => TrackingDto(
        status: _enum(OrderStatus.values, j['status'], OrderStatus.PENDING),
        driverLat: _dn(j['driverLat']),
        driverLng: _dn(j['driverLng']),
        distanceKm: _dn(j['distanceKm']),
        etaMinutes: _in(j['etaMinutes']),
        delayMinutes: _in(j['delayMinutes']),
        delayReason: j['delayReason'] == null
            ? null
            : _enum(DelayReason.values, j['delayReason'], DelayReason.OTHER),
        driverName: j['driverName'] as String?,
        driverPhone: j['driverPhone'] as String?,
        lastUpdatedAt: j['lastUpdatedAt'] as String?,
      );
}

class OrderMessageDto {
  OrderMessageDto({
    required this.id,
    required this.orderId,
    required this.senderId,
    required this.senderName,
    required this.body,
    required this.sentAt,
  });
  final int id;
  final int orderId;
  final int senderId;
  final String senderName;
  final String body;
  final String sentAt;

  factory OrderMessageDto.fromJson(Map<String, dynamic> j) => OrderMessageDto(
        id: _i(j['id']),
        orderId: _i(j['orderId']),
        senderId: _i(j['senderId']),
        senderName: (j['senderName'] ?? '') as String,
        body: (j['body'] ?? '') as String,
        sentAt: (j['sentAt'] ?? '') as String,
      );
}

class QuoteResponse {
  QuoteResponse({
    this.subtotal = 0,
    this.deliveryFee = 0,
    this.discount,
    this.total = 0,
    this.promotionCode,
    this.canOrder = false,
    this.message,
  });
  final double subtotal;
  final double deliveryFee;
  final double? discount;
  final double total;
  final String? promotionCode;
  final bool canOrder;
  final String? message;
  factory QuoteResponse.fromJson(Map<String, dynamic> j) => QuoteResponse(
        subtotal: _d(j['subtotal']),
        deliveryFee: _d(j['deliveryFee']),
        discount: _dn(j['discount']),
        total: _d(j['total']),
        promotionCode: j['promotionCode'] as String?,
        canOrder: (j['canOrder'] ?? false) as bool,
        message: j['message'] as String?,
      );
}

// ------------------------------------------------------------------ Livraisons (livreur)

class DeliveryDto {
  DeliveryDto({
    required this.id,
    required this.orderId,
    this.restaurantName,
    this.restaurantAddress,
    this.deliveryAddress,
    this.clientName,
    this.clientPhone,
    this.status = OrderStatus.ASSIGNED,
    this.total = 0,
    this.paymentMethod = PaymentMethod.CASH_ON_DELIVERY,
    this.deliveryFee = 0,
    this.assignedAt,
    this.deliveredAt,
  });
  final int id;
  final int orderId;
  final String? restaurantName;
  final String? restaurantAddress;
  final String? deliveryAddress;
  final String? clientName;
  final String? clientPhone;
  final OrderStatus status;
  final double total;
  final PaymentMethod paymentMethod;
  final double deliveryFee;
  final String? assignedAt;
  final String? deliveredAt;
  factory DeliveryDto.fromJson(Map<String, dynamic> j) => DeliveryDto(
        id: _i(j['id']),
        orderId: _i(j['orderId']),
        restaurantName: j['restaurantName'] as String?,
        restaurantAddress: j['restaurantAddress'] as String?,
        deliveryAddress: j['deliveryAddress'] as String?,
        clientName: j['clientName'] as String?,
        clientPhone: j['clientPhone'] as String?,
        status: _enum(OrderStatus.values, j['status'], OrderStatus.ASSIGNED),
        total: _d(j['total']),
        paymentMethod: _enum(PaymentMethod.values, j['paymentMethod'],
            PaymentMethod.CASH_ON_DELIVERY),
        deliveryFee: _d(j['deliveryFee']),
        assignedAt: j['assignedAt'] as String?,
        deliveredAt: j['deliveredAt'] as String?,
      );
}

class AvailableDeliveryDto {
  AvailableDeliveryDto({
    required this.orderId,
    this.restaurantName,
    this.restaurantAddress,
    this.deliveryAddress,
    this.deliveryFee = 0,
    this.total = 0,
    this.paymentMethod = PaymentMethod.CASH_ON_DELIVERY,
    this.distanceToRestaurantKm,
  });
  final int orderId;
  final String? restaurantName;
  final String? restaurantAddress;
  final String? deliveryAddress;
  final double deliveryFee;
  final double total;
  final PaymentMethod paymentMethod;
  final double? distanceToRestaurantKm;
  factory AvailableDeliveryDto.fromJson(Map<String, dynamic> j) =>
      AvailableDeliveryDto(
        orderId: _i(j['orderId']),
        restaurantName: j['restaurantName'] as String?,
        restaurantAddress: j['restaurantAddress'] as String?,
        deliveryAddress: j['deliveryAddress'] as String?,
        deliveryFee: _d(j['deliveryFee']),
        total: _d(j['total']),
        paymentMethod: _enum(PaymentMethod.values, j['paymentMethod'],
            PaymentMethod.CASH_ON_DELIVERY),
        distanceToRestaurantKm: _dn(j['distanceToRestaurantKm']),
      );
}

class EarningsDto {
  EarningsDto({
    this.deliveries = 0,
    this.deliveryFees = 0,
    this.tips = 0,
    this.total = 0,
    this.withdrawn = 0,
    double? availableBalance,
  }) : availableBalance =
            availableBalance ?? (total - withdrawn).clamp(0, double.infinity);
  final int deliveries;
  final double deliveryFees;
  final double tips;
  final double total;
  final double withdrawn;
  final double availableBalance;
  factory EarningsDto.fromJson(Map<String, dynamic> j) => EarningsDto(
        deliveries: _i(j['deliveries']),
        deliveryFees: _d(j['deliveryFees']),
        tips: _d(j['tips']),
        total: _d(j['total']),
        withdrawn: _d(j['withdrawn']),
        availableBalance: _dn(j['availableBalance']),
      );
}

class WithdrawalDto {
  WithdrawalDto(
      {required this.id,
      required this.amount,
      required this.destination,
      this.createdAt});
  final int id;
  final double amount;
  final String destination;
  final String? createdAt;
  factory WithdrawalDto.fromJson(Map<String, dynamic> j) => WithdrawalDto(
        id: _i(j['id']),
        amount: _d(j['amount']),
        destination: (j['destination'] ?? '') as String,
        createdAt: j['createdAt'] as String?,
      );
}

class PublicDishDto {
  PublicDishDto({
    required this.id,
    required this.restaurantId,
    required this.restaurantName,
    this.restaurantRating,
    this.deliveryFee = 0,
    this.prepMinutes = 20,
    this.canOrder = true,
    this.categoryId,
    this.categoryName,
    required this.name,
    this.description,
    required this.price,
    this.imageUrl,
    this.available = true,
    this.options = const [],
  });
  final int id;
  final int restaurantId;
  final String restaurantName;
  final double? restaurantRating;
  final double deliveryFee;
  final int prepMinutes;
  final bool canOrder;
  final int? categoryId;
  final String? categoryName;
  final String name;
  final String? description;
  final double price;
  final String? imageUrl;
  final bool available;
  final List<OptionGroupDto> options;

  ProductDto toProduct() => ProductDto(
        id: id,
        categoryId: categoryId,
        name: name,
        description: description,
        price: price,
        imageUrl: imageUrl,
        available: available,
        options: options,
      );

  factory PublicDishDto.fromJson(Map<String, dynamic> j) => PublicDishDto(
        id: _i(j['id']),
        restaurantId: _i(j['restaurantId']),
        restaurantName: (j['restaurantName'] ?? '') as String,
        restaurantRating: _dn(j['restaurantRating']),
        deliveryFee: _d(j['deliveryFee']),
        prepMinutes: _i(j['prepMinutes'], 20),
        canOrder: (j['canOrder'] ?? true) as bool,
        categoryId: _in(j['categoryId']),
        categoryName: j['categoryName'] as String?,
        name: (j['name'] ?? '') as String,
        description: j['description'] as String?,
        price: _d(j['price']),
        imageUrl: j['imageUrl'] as String?,
        available: (j['available'] ?? true) as bool,
        options: _list(j['options'], OptionGroupDto.fromJson),
      );
}

class PublicReviewDto {
  PublicReviewDto(
      {required this.id,
      required this.clientName,
      required this.restaurantRating,
      this.comment,
      this.createdAt});
  final int id;
  final String clientName;
  final int restaurantRating;
  final String? comment;
  final String? createdAt;
  factory PublicReviewDto.fromJson(Map<String, dynamic> j) => PublicReviewDto(
        id: _i(j['id']),
        clientName: (j['clientName'] ?? '') as String,
        restaurantRating: _i(j['restaurantRating']),
        comment: j['comment'] as String?,
        createdAt: j['createdAt'] as String?,
      );
}

class ClientReviewItemDto {
  ClientReviewItemDto({
    required this.id,
    required this.orderId,
    required this.restaurantId,
    required this.restaurantName,
    required this.restaurantRating,
    this.driverRating,
    this.comment,
    this.createdAt,
  });
  final int id;
  final int orderId;
  final int restaurantId;
  final String restaurantName;
  final int restaurantRating;
  final int? driverRating;
  final String? comment;
  final String? createdAt;
  factory ClientReviewItemDto.fromJson(Map<String, dynamic> j) =>
      ClientReviewItemDto(
        id: _i(j['id']),
        orderId: _i(j['orderId']),
        restaurantId: _i(j['restaurantId']),
        restaurantName: (j['restaurantName'] ?? '') as String,
        restaurantRating: _i(j['restaurantRating']),
        driverRating: _in(j['driverRating']),
        comment: j['comment'] as String?,
        createdAt: j['createdAt'] as String?,
      );
}

class DriverReviewItemDto {
  DriverReviewItemDto({
    required this.id,
    required this.orderId,
    required this.clientName,
    required this.restaurantName,
    required this.rating,
    this.comment,
    this.createdAt,
  });
  final int id;
  final int orderId;
  final String clientName;
  final String restaurantName;
  final int rating;
  final String? comment;
  final String? createdAt;
  factory DriverReviewItemDto.fromJson(Map<String, dynamic> j) =>
      DriverReviewItemDto(
        id: _i(j['id']),
        orderId: _i(j['orderId']),
        clientName: (j['clientName'] ?? '') as String,
        restaurantName: (j['restaurantName'] ?? '') as String,
        rating: _i(j['rating']),
        comment: j['comment'] as String?,
        createdAt: j['createdAt'] as String?,
      );
}

class DriverReviewsSummaryDto {
  DriverReviewsSummaryDto(
      {this.averageRating, this.totalReviews = 0, this.reviews = const []});
  final double? averageRating;
  final int totalReviews;
  final List<DriverReviewItemDto> reviews;
  factory DriverReviewsSummaryDto.fromJson(Map<String, dynamic> j) =>
      DriverReviewsSummaryDto(
        averageRating: _dn(j['averageRating']),
        totalReviews: _i(j['totalReviews']),
        reviews: _list(j['reviews'], DriverReviewItemDto.fromJson),
      );
}

// ------------------------------------------------------------------ Fidélité

class LoyaltyTxDto {
  LoyaltyTxDto({required this.points, this.reason, this.createdAt});
  final int points;
  final String? reason;
  final String? createdAt;
  factory LoyaltyTxDto.fromJson(Map<String, dynamic> j) => LoyaltyTxDto(
      points: _i(j['points']),
      reason: j['reason'] as String?,
      createdAt: j['createdAt'] as String?);
}

class LoyaltyDto {
  LoyaltyDto({this.points = 0, this.history = const []});
  final int points;
  final List<LoyaltyTxDto> history;
  factory LoyaltyDto.fromJson(Map<String, dynamic> j) => LoyaltyDto(
      points: _i(j['points']),
      history: _list(j['history'], LoyaltyTxDto.fromJson));
}

class RewardDto {
  RewardDto(
      {required this.id,
      required this.name,
      required this.pointsCost,
      this.type = RewardType.VOUCHER,
      this.value,
      this.active = true});
  final int id;
  final String name;
  final int pointsCost;
  final RewardType type;
  final double? value;
  final bool active;
  factory RewardDto.fromJson(Map<String, dynamic> j) => RewardDto(
        id: _i(j['id']),
        name: (j['name'] ?? '') as String,
        pointsCost: _i(j['pointsCost']),
        type: _enum(RewardType.values, j['type'], RewardType.VOUCHER),
        value: _dn(j['value']),
        active: (j['active'] ?? true) as bool,
      );
}

class RedemptionDto {
  RedemptionDto(
      {required this.id,
      required this.reward,
      this.used = false,
      this.createdAt});
  final int id;
  final RewardDto reward;
  final bool used;
  final String? createdAt;
  factory RedemptionDto.fromJson(Map<String, dynamic> j) => RedemptionDto(
        id: _i(j['id']),
        reward: RewardDto.fromJson(j['reward'] as Map<String, dynamic>),
        used: (j['used'] ?? false) as bool,
        createdAt: j['createdAt'] as String?,
      );
}

class BlockedDriverDto {
  BlockedDriverDto({required this.driverId, this.driverName, this.since});
  final int driverId;
  final String? driverName;
  final String? since;
  factory BlockedDriverDto.fromJson(Map<String, dynamic> j) => BlockedDriverDto(
      driverId: _i(j['driverId']),
      driverName: j['driverName'] as String?,
      since: j['since'] as String?);
}

// ------------------------------------------------------------------ Notifications

class NotificationDto {
  NotificationDto(
      {required this.id,
      required this.title,
      required this.message,
      this.read = false,
      this.createdAt});
  final int id;
  final String title;
  final String message;
  final bool read;
  final String? createdAt;
  factory NotificationDto.fromJson(Map<String, dynamic> j) => NotificationDto(
        id: _i(j['id']),
        title: (j['title'] ?? '') as String,
        message: (j['message'] ?? '') as String,
        read: (j['read'] ?? false) as bool,
        createdAt: j['createdAt'] as String?,
      );
}
