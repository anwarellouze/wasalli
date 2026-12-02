import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';

import '../services/tracking_service.dart';

const _steps = <(OrderStatus, String)>[
  (OrderStatus.ASSIGNED, 'Aller au restaurant'),
  (OrderStatus.PICKED_UP, 'Commande récupérée'),
  (OrderStatus.ON_DELIVERY, 'En route vers le client'),
  (OrderStatus.DELIVERED, 'Livrée'),
];

(OrderStatus, String)? _nextStep(OrderStatus s) => switch (s) {
      OrderStatus.ASSIGNED => (
          OrderStatus.PICKED_UP,
          "J'ai récupéré la commande"
        ),
      OrderStatus.PICKED_UP => (
          OrderStatus.ON_DELIVERY,
          'Je pars chez le client'
        ),
      OrderStatus.ON_DELIVERY => (OrderStatus.DELIVERED, 'Livraison effectuée'),
      _ => null,
    };

class ActiveScreen extends StatefulWidget {
  const ActiveScreen({super.key, required this.onFindDeliveries});
  final VoidCallback onFindDeliveries;

  @override
  State<ActiveScreen> createState() => _ActiveScreenState();
}

class _ActiveScreenState extends State<ActiveScreen> {
  final _ctrl = AsyncController();
  bool _busy = false;
  bool _trackingDenied = false;

  /// La livraison active du livreur (null s'il n'en a aucune). Le partage de position suit son état.
  Future<DeliveryDto?> _load() async {
    final api = context.read<WasalliApi>();
    final token = context.read<Session>().token;
    final all = await api.deliveryHistory();
    final active = all.where((d) => d.status.isDeliveryActive).firstOrNull;
    if (active != null && token != null) {
      final ok =
          await TrackingService.start(orderId: active.orderId, token: token);
      if (mounted && _trackingDenied == ok) {
        setState(() => _trackingDenied = !ok);
      }
    } else {
      await TrackingService.stop();
    }
    return active;
  }

  Future<void> _advance(DeliveryDto d, OrderStatus next) async {
    setState(() => _busy = true);
    try {
      await context.read<WasalliApi>().deliveryStatus(d.orderId, next);
      if (next == OrderStatus.DELIVERED) {
        await TrackingService.stop();
        if (mounted) showSnack(context, 'Livraison terminée. Bravo !');
      }
      await _ctrl.reload();
    } catch (e) {
      if (mounted) showSnack(context, errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _incident(DeliveryDto d) async {
    final r = await showDialog<_IncidentResult>(
        context: context, builder: (_) => const _IncidentDialog());
    if (r == null || !mounted) return;
    try {
      await context.read<WasalliApi>().reportIncident(d.orderId, r.reason,
          description: r.description, delayMinutes: r.minutes);
      if (mounted) {
        showSnack(
            context, 'Incident signalé. Le client est prévenu du retard.');
      }
    } catch (e) {
      if (mounted) showSnack(context, errorMessage(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Livraison en cours')),
      body: AsyncView<DeliveryDto?>(
        controller: _ctrl,
        load: _load,
        pollEvery: const Duration(seconds: 10),
        refreshable: true,
        builder: (context, d) {
          if (d == null) {
            return LayoutBuilder(
              builder: (context, c) => ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: c.maxHeight,
                      child: EmptyState(
                        icon: Icons.delivery_dining_rounded,
                        title: 'Aucune livraison en cours',
                        message:
                            'Acceptez une livraison disponible pour la voir ici.',
                        actionLabel: 'Voir les livraisons',
                        onAction: widget.onFindDeliveries,
                      ),
                    ),
                  ]),
            );
          }
          final next = _nextStep(d.status);
          final cash = d.paymentMethod == PaymentMethod.CASH_ON_DELIVERY;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Row(children: [
                Expanded(
                    child: Text('Commande #${d.orderId}',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800))),
                OrderStatusChip(d.status),
              ]),
              if (_trackingDenied) ...[
                const SizedBox(height: 10),
                Banner2(TrackingService.isSupported
                    ? "Le partage de position est désactivé : le client ne peut pas vous suivre. Autorisez la localisation dans les réglages du téléphone."
                    : "Le partage GPS continu nécessite l'application mobile livreur."),
              ],
              const SizedBox(height: 16),
              _DeliveryMap(delivery: d),
              const SizedBox(height: 16),
              _stepper(context, d.status),
              const SizedBox(height: 12),
              SectionCard(
                title: 'Contacter le client',
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: d.clientPhone == null || d.clientPhone!.isEmpty
                          ? null
                          : () => callPhone(context, d.clientPhone),
                      icon: const Icon(Icons.call_outlined),
                      label: const Text('Appeler'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => OrderChatScreen(
                            orderId: d.orderId,
                            role: ChatRole.driver,
                            otherPartyName: d.clientName ?? 'Client',
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.chat_bubble_outline_rounded),
                      label: const Text('Envoyer un message'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SectionCard(
                child: Column(children: [
                  _AddressRow(
                      icon: Icons.storefront_rounded,
                      caption: 'Restaurant',
                      name: d.restaurantName,
                      address: d.restaurantAddress),
                  const Divider(height: 24),
                  _AddressRow(
                      icon: Icons.place_rounded,
                      caption: 'Client',
                      address: d.deliveryAddress),
                ]),
              ),
              const SizedBox(height: 12),
              SectionCard(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AmountRow('Frais de livraison', d.deliveryFee),
                      const SizedBox(height: 6),
                      if (cash)
                        Banner2(
                            'À encaisser auprès du client : ${formatMoney(d.total)}')
                      else
                        Text(
                            'Commande déjà réglée en ligne (${paymentMethodLabel(d.paymentMethod)}).',
                            style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                                fontSize: 12)),
                    ]),
              ),
              const SizedBox(height: 16),
              if (next != null)
                LoadingButton(
                  label: next.$2,
                  icon: next.$1 == OrderStatus.DELIVERED
                      ? Icons.check_circle_outline_rounded
                      : null,
                  loading: _busy,
                  onPressed: () async {
                    if (next.$1 == OrderStatus.DELIVERED) {
                      final ok = await confirmDialog(
                        context,
                        title: 'Confirmer la livraison ?',
                        message: cash
                            ? 'Vérifiez que vous avez bien encaissé ${formatMoney(d.total)} auprès du client.'
                            : 'Confirmez que la commande a été remise au client.',
                        confirmLabel: 'Livrée',
                      );
                      if (!ok) return;
                    }
                    _advance(d, next.$1);
                  },
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                  onPressed: () => _incident(d),
                  icon: const Icon(Icons.report_problem_outlined),
                  label: const Text('Signaler un incident / un retard')),
            ],
          );
        },
      ),
    );
  }

  Widget _stepper(BuildContext context, OrderStatus status) {
    final idx = _steps.indexWhere((e) => e.$1 == status);
    final current = idx < 0 ? 0 : idx;
    return SectionCard(
      child: Column(children: [
        for (var i = 0; i < _steps.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                      color:
                          i <= current ? Brand.primary : const Color(0xFFD5DCEA),
                      shape: BoxShape.circle)),
              const SizedBox(width: 12),
              Text(_steps[i].$2,
                  style: TextStyle(
                      fontWeight:
                          i == current ? FontWeight.w800 : FontWeight.w500,
                      color: i <= current
                          ? null
                          : Theme.of(context).colorScheme.onSurfaceVariant)),
            ]),
          ),
      ]),
    );
  }
}

class _AddressRow extends StatelessWidget {
  const _AddressRow(
      {required this.icon, required this.caption, this.name, this.address});
  final IconData icon;
  final String caption;
  final String? name;
  final String? address;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(children: [
      Icon(icon, color: Brand.primary),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(caption, style: TextStyle(color: muted, fontSize: 12)),
          if (name != null && name!.isNotEmpty)
            Text(name!, style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(address == null || address!.isEmpty
              ? 'Adresse non renseignée'
              : address!),
        ]),
      ),
      IconButton(
        tooltip: "Ouvrir l'itinéraire",
        onPressed: address == null || address!.isEmpty
            ? null
            : () => openInMaps(context, address),
        icon: const Icon(Icons.navigation_rounded, color: Brand.primary),
      ),
    ]);
  }
}

class _DeliveryMap extends StatefulWidget {
  const _DeliveryMap({required this.delivery});
  final DeliveryDto delivery;

  @override
  State<_DeliveryMap> createState() => _DeliveryMapState();
}

class _DeliveryMapState extends State<_DeliveryMap> {
  ({double lat, double lng})? _restaurant;
  ({double lat, double lng})? _client;
  Position? _position;
  StreamSubscription<Position>? _positionSubscription;
  String? _gpsError;

  @override
  void initState() {
    super.initState();
    _loadAddresses();
    _startGps();
  }

  @override
  void didUpdateWidget(covariant _DeliveryMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.delivery.restaurantAddress !=
            widget.delivery.restaurantAddress ||
        oldWidget.delivery.deliveryAddress != widget.delivery.deliveryAddress) {
      _loadAddresses();
    }
  }

  Future<void> _loadAddresses() async {
    if (!AppConfig.mapsEnabled) return;
    final delivery = widget.delivery;
    final results = await Future.wait([
      geocodeAddress(delivery.restaurantAddress),
      geocodeAddress(delivery.deliveryAddress),
    ]);
    if (!mounted || delivery != widget.delivery) return;
    setState(() {
      _restaurant = results[0];
      _client = results[1];
    });
  }

  Future<void> _startGps() async {
    try {
      final position = await currentPosition(askPermission: false);
      if (!mounted) return;
      setState(() {
        _position = position;
        _gpsError = null;
      });
      _positionSubscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 10,
        ),
      ).listen(
        _onPosition,
        onError: (Object error) {
          if (mounted) {
            setState(() => _gpsError = locationErrorMessage(error));
          }
        },
      );
    } catch (error) {
      if (mounted) setState(() => _gpsError = locationErrorMessage(error));
    }
  }

  void _onPosition(Position position) {
    if (!mounted) return;
    setState(() {
      _position = position;
      _gpsError = null;
    });
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final destinationId =
        widget.delivery.status == OrderStatus.ASSIGNED ? 'resto' : 'client';
    final pins = [
      if (_restaurant != null)
        MapPin(
            id: 'resto',
            lat: _restaurant!.lat,
            lng: _restaurant!.lng,
            title: widget.delivery.restaurantName ?? 'Restaurant',
            hue: MapHue.orange),
      if (_client != null)
        MapPin(
            id: 'client',
            lat: _client!.lat,
            lng: _client!.lng,
            title: 'Client',
            hue: MapHue.green),
      if (_position != null)
        MapPin(
          id: 'driver',
          lat: _position!.latitude,
          lng: _position!.longitude,
          title: 'Votre position',
          hue: MapHue.azure,
        ),
    ];
    final accuracy = _position?.accuracy;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.radar_rounded, color: Brand.primary, size: 21),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Carte de livraison',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ),
              _GpsStatus(active: _position != null, error: _gpsError),
            ],
          ),
          const SizedBox(height: 12),
          WasalliMap(
            pins: pins,
            focusId: _position == null ? destinationId : 'driver',
            height: 280,
            showMyLocation: _position != null,
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                _gpsError == null
                    ? Icons.my_location_rounded
                    : Icons.info_outline,
                size: 16,
                color: _gpsError == null ? Brand.success : Brand.danger,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  _gpsError ??
                      (accuracy == null
                          ? 'Recherche de votre position GPS…'
                          : 'Position GPS précise à environ ${accuracy.round()} m. Mise à jour automatique.'),
                  style: TextStyle(
                    color: _gpsError == null ? Brand.success : Brand.danger,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GpsStatus extends StatelessWidget {
  const _GpsStatus({required this.active, this.error});

  final bool active;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final color = error != null
        ? Brand.danger
        : active
            ? Brand.success
            : Brand.warningText;
    final label = error != null
        ? 'GPS indisponible'
        : active
            ? 'GPS actif'
            : 'GPS…';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 7, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }
}

class _IncidentResult {
  _IncidentResult(this.reason, this.description, this.minutes);
  final DelayReason reason;
  final String description;
  final int? minutes;
}

class _IncidentDialog extends StatefulWidget {
  const _IncidentDialog();

  @override
  State<_IncidentDialog> createState() => _IncidentDialogState();
}

class _IncidentDialogState extends State<_IncidentDialog> {
  DelayReason _reason = DelayReason.TRAFFIC;
  final _minutes = TextEditingController(text: '10');
  final _description = TextEditingController();

  @override
  void dispose() {
    _minutes.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Signaler un incident'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final r in DelayReason.values)
            ChoiceRow(
                title: delayReasonLabel(r),
                selected: _reason == r,
                onTap: () => setState(() => _reason = r)),
          const SizedBox(height: 8),
          TextField(
              controller: _minutes,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Retard estimé (minutes)')),
          const SizedBox(height: 8),
          TextField(
              controller: _description,
              minLines: 2,
              maxLines: 4,
              decoration:
                  const InputDecoration(labelText: 'Précisions (facultatif)')),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler')),
        TextButton(
            onPressed: () => Navigator.pop(
                context,
                _IncidentResult(_reason, _description.text.trim(),
                    int.tryParse(_minutes.text.trim()))),
            child: const Text('Envoyer')),
      ],
    );
  }
}
