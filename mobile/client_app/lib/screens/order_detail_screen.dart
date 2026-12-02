import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';

class _OrderState {
  _OrderState(this.order, this.tracking);
  final OrderDto order;
  final TrackingDto? tracking;
}

const _steps = <(OrderStatus, String)>[
  (OrderStatus.PENDING, 'Commande envoyée'),
  (OrderStatus.ACCEPTED, 'Acceptée par le restaurant'),
  (OrderStatus.PREPARING, 'En préparation'),
  (OrderStatus.READY, 'Prête'),
  (OrderStatus.ASSIGNED, 'Livreur affecté'),
  (OrderStatus.PICKED_UP, 'Commande récupérée'),
  (OrderStatus.ON_DELIVERY, 'En route vers vous'),
  (OrderStatus.DELIVERED, 'Livrée'),
];

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key, required this.orderId});
  final int orderId;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  final _ctrl = AsyncController();
  bool _busy = false;
  bool _reviewed = false;
  OrderStatus? _lastStatus;

  Future<_OrderState> _load() async {
    final api = context.read<WasalliApi>();
    final order = await api.order(widget.orderId);
    TrackingDto? tracking;
    if (order.status.isDeliveryActive || order.status == OrderStatus.READY) {
      tracking = await api.tracking(widget.orderId);
    }
    _lastStatus = order.status;
    return _OrderState(order, tracking);
  }

  Future<void> _run(String success, Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      showSnack(context, success);
      await _ctrl.reload();
    } catch (e) {
      if (mounted) showSnack(context, errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = context.read<WasalliApi>();
    return Scaffold(
      appBar: AppBar(title: Text('Commande #${widget.orderId}')),
      body: AsyncView<_OrderState>(
        controller: _ctrl,
        load: _load,
        // Rafraîchissement plus rapide pendant la livraison (position du livreur).
        pollEvery: Duration(seconds: (_lastStatus?.isDeliveryActive ?? false) ? 8 : 15),
        refreshable: true,
        builder: (context, s) {
          final o = s.order;
          final muted = Theme.of(context).colorScheme.onSurfaceVariant;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(o.restaurantName ?? 'Restaurant', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    Text(formatDateTime(o.createdAt), style: TextStyle(color: muted, fontSize: 12)),
                  ]),
                ),
                OrderStatusChip(o.status),
              ]),
              const SizedBox(height: 14),
              if (o.status.isDeliveryActive || o.status == OrderStatus.READY) ...[_tracking(context, o, s.tracking), const SizedBox(height: 12)],
              if (!o.status.isFinal || o.status == OrderStatus.DELIVERED) ...[_timeline(context, o.status), const SizedBox(height: 12)],
              _items(context, o),
              const SizedBox(height: 12),
              if (o.status == OrderStatus.PENDING)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: Brand.danger),
                  onPressed: _busy
                      ? null
                      : () async {
                          final ok = await confirmDialog(context, title: 'Annuler la commande ?', message: 'Cette action est définitive.', confirmLabel: 'Annuler la commande', destructive: true);
                          if (ok) _run('Commande annulée.', () => api.cancelOrder(o.id));
                        },
                  child: const Text('Annuler la commande'),
                ),
              if (o.status == OrderStatus.DELIVERED) ..._deliveredActions(context, api, o),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _deliveredActions(BuildContext context, WasalliApi api, OrderDto o) {
    return [
      FilledButton.icon(
        onPressed: _busy || _reviewed
            ? null
            : () async {
                final r = await showDialog<_ReviewResult>(context: context, builder: (_) => _ReviewDialog(hasDriver: o.driverId != null));
                if (r == null) return;
                await _run('Merci pour votre avis !', () => api.review(o.id, restaurantRating: r.restaurant, driverRating: r.driver, comment: r.comment));
                if (mounted) setState(() => _reviewed = true);
              },
        icon: const Icon(Icons.rate_review_outlined),
        label: const Text('Donner un avis'),
      ),
      if (o.driverId != null) ...[
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _busy
              ? null
              : () async {
                  final amount = await showDialog<double>(context: context, builder: (_) => const _TipDialog());
                  if (amount != null) _run('Merci ! Le pourboire a été envoyé.', () => api.tip(o.id, amount));
                },
          icon: const Icon(Icons.payments_outlined),
          label: const Text('Laisser un pourboire'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _busy
              ? null
              : () async {
                  final r = await showDialog<_ReportResult>(context: context, builder: (_) => const _ReportDialog());
                  if (r != null) _run('Signalement envoyé à l\'équipe Wasalli.', () => api.reportDriver(o.id, r.reason, description: r.description));
                },
          icon: const Icon(Icons.flag_outlined),
          label: const Text('Signaler le livreur'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: Brand.danger),
          onPressed: _busy
              ? null
              : () async {
                  final ok = await confirmDialog(context,
                      title: 'Bloquer ce livreur ?',
                      message: 'Il ne vous sera plus attribué pour vos prochaines commandes. Vous pourrez le débloquer depuis votre profil.',
                      confirmLabel: 'Bloquer',
                      destructive: true);
                  if (ok) _run('Livreur bloqué : il ne vous sera plus attribué.', () => api.blockDriver(o.id));
                },
          icon: const Icon(Icons.block_rounded),
          label: const Text('Bloquer ce livreur'),
        ),
      ],
    ];
  }

  Widget _timeline(BuildContext context, OrderStatus status) {
    final idx = _steps.indexWhere((e) => e.$1 == status);
    final current = idx < 0 ? 0 : idx;
    return SectionCard(
      title: 'Suivi de la commande',
      child: Column(children: [
        for (var i = 0; i < _steps.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              Container(width: 14, height: 14, decoration: BoxDecoration(color: i <= current ? Brand.primary : const Color(0xFFD5DCEA), shape: BoxShape.circle)),
              const SizedBox(width: 12),
              Text(_steps[i].$2,
                  style: TextStyle(fontWeight: i == current ? FontWeight.w800 : FontWeight.w500, color: i <= current ? null : Theme.of(context).colorScheme.onSurfaceVariant)),
            ]),
          ),
      ]),
    );
  }

  Widget _tracking(BuildContext context, OrderDto o, TrackingDto? t) {
    final driver = t?.driverName ?? o.driverName;
    final driverPhone = t?.driverPhone;
    final distance = formatDistanceKm(t?.distanceKm);
    final hasDriverPosition = t?.driverLat != null && t?.driverLng != null;
    final pins = <MapPin>[
      if (hasDriverPosition)
        MapPin(id: 'driver', lat: t!.driverLat!, lng: t.driverLng!, title: 'Livreur', hue: MapHue.azure),
    ];
    return SectionCard(
      title: 'Livraison en direct',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (driver != null) Text('Livreur : $driver'),
        const SizedBox(height: 8),
        StatusChip(
          _gpsStatus(t),
          tone: hasDriverPosition ? Tone.success : Tone.warning,
        ),
        const SizedBox(height: 6),
        Wrap(spacing: 18, children: [
          if (t?.etaMinutes != null) Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.schedule_rounded, size: 18), Text('  ~${t!.etaMinutes} min', style: const TextStyle(fontWeight: FontWeight.w700))]),
          if (distance != null) Text('à $distance', style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        if (hasDriverPosition && t?.lastUpdatedAt != null) ...[
          const SizedBox(height: 6),
          Text(
            'Dernière position reçue : ${formatDateTime(t!.lastUpdatedAt)}',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
          ),
        ],
        if (!hasDriverPosition) ...[
          const SizedBox(height: 8),
          const Banner2('La position du livreur apparaîtra dès que son GPS aura transmis le premier signal.'),
        ],
        if ((t?.delayMinutes ?? 0) > 0) ...[
          const SizedBox(height: 8),
          Banner2('Retard estimé de ${t!.delayMinutes} min${t.delayReason == null ? '' : ' · ${delayReasonLabel(t.delayReason!)}'}'),
        ],
        if (o.status.isDeliveryActive && driver != null) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: driverPhone == null || driverPhone.isEmpty ? null : () => callPhone(context, driverPhone),
                icon: const Icon(Icons.call_outlined),
                label: const Text('Appeler'),
              ),
              FilledButton.tonalIcon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => OrderChatScreen(
                      orderId: o.id,
                      role: ChatRole.client,
                      otherPartyName: driver,
                    ),
                  ),
                ),
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                label: const Text('Écrire au livreur'),
              ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        _DestinationMap(address: o.deliveryAddress, driverPins: pins),
      ]),
    );
  }

  String _gpsStatus(TrackingDto? tracking) {
    if (tracking?.driverLat == null || tracking?.driverLng == null) {
      return 'Position GPS en attente';
    }
    final updatedAt = DateTime.tryParse(tracking?.lastUpdatedAt ?? '');
    if (updatedAt == null) return 'Livreur détecté';
    final age = DateTime.now().difference(updatedAt);
    if (age.isNegative || age.inSeconds < 45) return 'Livreur détecté · GPS en direct';
    if (age.inMinutes < 10) return 'Livreur détecté · signal GPS ancien';
    return 'Dernière position connue';
  }

  Widget _items(BuildContext context, OrderDto o) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return SectionCard(
      title: 'Détail',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final i in o.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${i.quantity}× ${i.name}'),
                  if (i.options != null && i.options!.isNotEmpty) Text(i.options!, style: TextStyle(color: muted, fontSize: 12)),
                ]),
              ),
              Text(formatMoney(i.lineTotal)),
            ]),
          ),
        const Divider(height: 20),
        AmountRow('Sous-total', o.subtotal),
        AmountRow('Livraison', o.deliveryFee),
        if ((o.discount ?? 0) > 0) AmountRow('Réduction', -(o.discount!)),
        if (o.promotionCode != null)
          Text(
            'Code promotionnel : ${o.promotionCode}',
            style: TextStyle(color: muted, fontSize: 12),
          ),
        if ((o.tip ?? 0) > 0) AmountRow('Pourboire', o.tip),
        AmountRow('Total', o.total, strong: true),
        const SizedBox(height: 8),
        Text('Paiement : ${paymentMethodLabel(o.paymentMethod)}', style: TextStyle(color: muted, fontSize: 12)),
        if (o.deliveryAddress != null && o.deliveryAddress!.isNotEmpty) Text('Adresse : ${o.deliveryAddress}', style: TextStyle(color: muted, fontSize: 12)),
        if (o.note != null && o.note!.isNotEmpty) Text('Note : ${o.note}', style: TextStyle(color: muted, fontSize: 12)),
      ]),
    );
  }
}

/// Carte : position du livreur + destination géocodée.
class _DestinationMap extends StatefulWidget {
  const _DestinationMap({required this.address, required this.driverPins});
  final String? address;
  final List<MapPin> driverPins;

  @override
  State<_DestinationMap> createState() => _DestinationMapState();
}

class _DestinationMapState extends State<_DestinationMap> {
  ({double lat, double lng})? _dest;

  @override
  void initState() {
    super.initState();
    if (AppConfig.mapsEnabled) {
      geocodeAddress(widget.address).then((p) {
        if (mounted && p != null) setState(() => _dest = p);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pins = [
      ...widget.driverPins,
      if (_dest != null) MapPin(id: 'dest', lat: _dest!.lat, lng: _dest!.lng, title: 'Destination', hue: MapHue.green),
    ];
    return WasalliMap(pins: pins, focusId: widget.driverPins.isNotEmpty ? 'driver' : 'dest');
  }
}

class _TipDialog extends StatefulWidget {
  const _TipDialog();

  @override
  State<_TipDialog> createState() => _TipDialogState();
}

class _TipDialogState extends State<_TipDialog> {
  final _custom = TextEditingController();
  double? _amount;

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final valid = (_amount ?? 0) > 0 && (_amount ?? 0) <= 200;
    return AlertDialog(
      title: const Text('Pourboire pour le livreur'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, children: [
          for (final v in [1.0, 2.0, 5.0])
            Pill(
              label: formatMoney(v),
              selected: _amount == v,
              onTap: () => setState(() {
                _amount = v;
                _custom.clear();
              }),
            ),
        ]),
        const SizedBox(height: 12),
        TextField(
          controller: _custom,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Autre montant (DT)'),
          onChanged: (t) => setState(() => _amount = double.tryParse(t.replaceAll(',', '.'))),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        TextButton(onPressed: valid ? () => Navigator.pop(context, _amount) : null, child: const Text('Envoyer')),
      ],
    );
  }
}

class _ReviewResult {
  _ReviewResult(this.restaurant, this.driver, this.comment);
  final int restaurant;
  final int? driver;
  final String comment;
}

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog({required this.hasDriver});
  final bool hasDriver;

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  int _restaurant = 0;
  int _driver = 0;
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Votre avis'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Restaurant', style: TextStyle(fontWeight: FontWeight.w700)),
          RatingPicker(value: _restaurant, onChanged: (v) => setState(() => _restaurant = v)),
          if (widget.hasDriver) ...[
            const Text('Livreur', style: TextStyle(fontWeight: FontWeight.w700)),
            RatingPicker(value: _driver, onChanged: (v) => setState(() => _driver = v)),
          ],
          TextField(controller: _comment, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Commentaire (facultatif)')),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        TextButton(
          onPressed: _restaurant == 0 ? null : () => Navigator.pop(context, _ReviewResult(_restaurant, widget.hasDriver && _driver > 0 ? _driver : null, _comment.text.trim())),
          child: const Text('Envoyer'),
        ),
      ],
    );
  }
}

class _ReportResult {
  _ReportResult(this.reason, this.description);
  final ReportReason reason;
  final String description;
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog();

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  ReportReason _reason = ReportReason.OTHER;
  final _description = TextEditingController();

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Signaler le livreur'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final r in ReportReason.values) ChoiceRow(title: reportReasonLabel(r), selected: _reason == r, onTap: () => setState(() => _reason = r)),
          const SizedBox(height: 8),
          TextField(controller: _description, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Précisions (facultatif)')),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        TextButton(onPressed: () => Navigator.pop(context, _ReportResult(_reason, _description.text.trim())), child: const Text('Signaler')),
      ],
    );
  }
}
