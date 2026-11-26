import 'models.dart';

String _two(int n) => n.toString().padLeft(2, '0');

/// Dinar tunisien : 3 décimales ("18,000 DT").
String formatMoney(double? v) => v == null ? '—' : '${v.toStringAsFixed(3).replaceAll('.', ',')} DT';

String formatRating(double? v) => v == null ? '—' : v.toStringAsFixed(1).replaceAll('.', ',');

String? formatDistanceKm(double? km) {
  if (km == null) return null;
  if (km < 1) return '${(km * 1000).round()} m';
  return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
}

DateTime? _parse(String? iso) => iso == null ? null : DateTime.tryParse(iso);

String formatDateTime(String? iso) {
  final d = _parse(iso);
  if (d == null) return '';
  return '${_two(d.day)}/${_two(d.month)}/${d.year} ${_two(d.hour)}:${_two(d.minute)}';
}

String formatDay(String? iso) {
  final d = _parse(iso);
  if (d == null) return '';
  return '${_two(d.day)}/${_two(d.month)}/${d.year}';
}

/// Heure de réouverture : "HH:mm" si c'est aujourd'hui, sinon "dd/MM HH:mm".
String? formatReopening(String? iso) {
  final d = _parse(iso);
  if (d == null) return null;
  final now = DateTime.now();
  final hm = '${_two(d.hour)}:${_two(d.minute)}';
  final sameDay = d.year == now.year && d.month == now.month && d.day == now.day;
  return sameDay ? hm : '${_two(d.day)}/${_two(d.month)} $hm';
}

/// "11:30:00" -> "11:30".
String formatLocalTime(String t) => t.length >= 5 ? t.substring(0, 5) : t;

const dayLabels = {
  'MONDAY': 'Lundi',
  'TUESDAY': 'Mardi',
  'WEDNESDAY': 'Mercredi',
  'THURSDAY': 'Jeudi',
  'FRIDAY': 'Vendredi',
  'SATURDAY': 'Samedi',
  'SUNDAY': 'Dimanche',
};

String orderStatusLabel(OrderStatus s) => switch (s) {
      OrderStatus.PENDING => 'En attente',
      OrderStatus.ACCEPTED => 'Acceptée',
      OrderStatus.PREPARING => 'En préparation',
      OrderStatus.READY => 'Prête',
      OrderStatus.ASSIGNED => 'Livreur affecté',
      OrderStatus.PICKED_UP => 'Récupérée',
      OrderStatus.ON_DELIVERY => 'En livraison',
      OrderStatus.DELIVERED => 'Livrée',
      OrderStatus.CANCELLED => 'Annulée',
      OrderStatus.REJECTED => 'Refusée',
    };

String paymentMethodLabel(PaymentMethod m) =>
    m == PaymentMethod.CARD ? 'Carte bancaire' : 'Paiement à la livraison';

String delayReasonLabel(DelayReason r) => switch (r) {
      DelayReason.TRAFFIC => 'Embouteillage',
      DelayReason.ACCIDENT => 'Accident',
      DelayReason.ROAD_BLOCKED => 'Route bloquée',
      DelayReason.VEHICLE_ISSUE => 'Problème de véhicule',
      DelayReason.RESTAURANT_WAIT => 'Attente au restaurant',
      DelayReason.ADDRESS_ISSUE => "Problème d'adresse",
      DelayReason.OTHER => 'Autre',
    };

String reportReasonLabel(ReportReason r) => switch (r) {
      ReportReason.INAPPROPRIATE_BEHAVIOR => 'Comportement inapproprié',
      ReportReason.MAJOR_DELAY => 'Retard important',
      ReportReason.AGGRESSIVE_BEHAVIOR => 'Comportement agressif',
      ReportReason.PAYMENT_ISSUE => 'Problème de paiement',
      ReportReason.DAMAGED_ORDER => 'Commande abîmée',
      ReportReason.RULES_VIOLATION => 'Non-respect des règles',
      ReportReason.COMMUNICATION_ISSUE => 'Problème de communication',
      ReportReason.OTHER => 'Autre',
    };

String rewardTypeLabel(RewardType t) => switch (t) {
      RewardType.FREE_DELIVERY => 'Livraison offerte',
      RewardType.DISCOUNT => 'Réduction',
      RewardType.VOUCHER => 'Bon de réduction',
    };

String roleLabel(Role r) => switch (r) {
      Role.CLIENT => 'Client',
      Role.RESTAURANT => 'Restaurant',
      Role.DRIVER => 'Livreur',
      Role.ADMIN => 'Entreprise',
    };

String accountStatusLabel(AccountStatus s) => switch (s) {
      AccountStatus.ACTIVE => 'Actif',
      AccountStatus.SUSPENDED => 'Suspendu',
      AccountStatus.DISABLED => 'Désactivé',
    };
