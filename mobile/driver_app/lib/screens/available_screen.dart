import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';

class AvailableScreen extends StatefulWidget {
  const AvailableScreen({super.key, required this.onAccepted});
  final VoidCallback onAccepted;

  @override
  State<AvailableScreen> createState() => _AvailableScreenState();
}

class _AvailableScreenState extends State<AvailableScreen> {
  final _ctrl = AsyncController();
  ({double lat, double lng})? _pos;
  int? _accepting;

  @override
  void initState() {
    super.initState();
    _loadPosition();
  }

  Future<void> _loadPosition() async {
    try {
      final p = await currentPosition();
      if (!mounted) return;
      _pos = (lat: p.latitude, lng: p.longitude);
      _ctrl.reload();
    } catch (e) {
      if (mounted) showSnack(context, locationErrorMessage(e), error: true);
    }
  }

  Future<void> _accept(AvailableDeliveryDto d) async {
    setState(() => _accepting = d.orderId);
    try {
      await context.read<WasalliApi>().acceptDelivery(d.orderId);
      if (mounted) widget.onAccepted();
    } catch (e) {
      if (mounted) {
        showSnack(context, errorMessage(e), error: true);
        _ctrl.reload();
      }
    } finally {
      if (mounted) setState(() => _accepting = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = context.read<WasalliApi>();
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Livraisons disponibles'),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_none_rounded),
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                    builder: (_) => const NotificationsScreen())),
          ),
        ],
      ),
      body: AsyncView<List<AvailableDeliveryDto>>(
        controller: _ctrl,
        pollEvery: const Duration(seconds: 10),
        refreshable: true,
        load: () => api.availableDeliveries(lat: _pos?.lat, lng: _pos?.lng),
        builder: (context, list) {
          if (list.isEmpty) {
            return LayoutBuilder(
              builder: (context, c) => ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(
                      height: c.maxHeight,
                      child: const EmptyState(
                          icon: Icons.inventory_2_outlined,
                          title: 'Aucune livraison disponible',
                          message:
                              'Les commandes prêtes à partir apparaîtront ici automatiquement.'),
                    ),
                  ]),
            );
          }
          return ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final d = list[i];
              final distance = formatDistanceKm(d.distanceToRestaurantKm);
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                              child: Text('Commande #${d.orderId}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16))),
                          Text(formatMoney(d.deliveryFee),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: Brand.primary)),
                        ]),
                        const SizedBox(height: 10),
                        Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.storefront_rounded,
                                  size: 20, color: Brand.primary),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(d.restaurantName ?? 'Restaurant',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700)),
                                      Text(d.restaurantAddress ?? '',
                                          style: TextStyle(
                                              color: muted, fontSize: 12)),
                                    ]),
                              ),
                            ]),
                        const SizedBox(height: 8),
                        Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.place_rounded,
                                  size: 20, color: Brand.success),
                              const SizedBox(width: 10),
                              Expanded(child: Text(d.deliveryAddress ?? '')),
                            ]),
                        const SizedBox(height: 10),
                        Wrap(spacing: 8, children: [
                          if (distance != null)
                            StatusChip('$distance du restaurant'),
                          StatusChip(paymentMethodLabel(d.paymentMethod),
                              tone: d.paymentMethod ==
                                      PaymentMethod.CASH_ON_DELIVERY
                                  ? Tone.warning
                                  : Tone.success),
                        ]),
                        const SizedBox(height: 12),
                        LoadingButton(
                            label: 'Accepter la livraison',
                            loading: _accepting == d.orderId,
                            onPressed:
                                _accepting == null ? () => _accept(d) : null),
                      ]),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
