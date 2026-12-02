import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';

class _EarningsContent {
  _EarningsContent(this.earnings, this.history);
  final EarningsDto earnings;
  final List<DeliveryDto> history;
}

class EarningsScreen extends StatelessWidget {
  const EarningsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final api = context.read<WasalliApi>();
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Scaffold(
      appBar: AppBar(title: const Text('Gains et historique')),
      body: AsyncView<_EarningsContent>(
        refreshable: true,
        load: () async {
          final r = await Future.wait([api.earnings(), api.deliveryHistory()]);
          final history = (r[1] as List<DeliveryDto>).where((d) => d.status.isFinal).toList()
            ..sort((a, b) => (b.deliveredAt ?? b.assignedAt ?? '').compareTo(a.deliveredAt ?? a.assignedAt ?? ''));
          return _EarningsContent(r[0] as EarningsDto, history);
        },
        builder: (context, c) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(colors: [Brand.primary, Brand.primaryDark], begin: Alignment.topLeft, end: Alignment.bottomRight),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Total gagné', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
                Text(formatMoney(c.earnings.total), style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800)),
                Text('${c.earnings.deliveries} livraison${c.earnings.deliveries > 1 ? 's' : ''}', style: const TextStyle(color: Colors.white70)),
              ]),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _Stat('Frais de livraison', formatMoney(c.earnings.deliveryFees))),
              const SizedBox(width: 12),
              Expanded(child: _Stat('Pourboires', formatMoney(c.earnings.tips))),
            ]),
            const SizedBox(height: 18),
            const Text('Historique', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            if (c.history.isEmpty) Text('Vos livraisons terminées apparaîtront ici.', style: TextStyle(color: muted)),
            for (final d in c.history)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(d.restaurantName ?? 'Commande #${d.orderId}', style: const TextStyle(fontWeight: FontWeight.w700))),
                        OrderStatusChip(d.status),
                      ]),
                      if (d.deliveryAddress != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(d.deliveryAddress!, style: TextStyle(color: muted, fontSize: 12))),
                      const SizedBox(height: 6),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Text(formatDateTime(d.deliveredAt ?? d.assignedAt), style: TextStyle(color: muted, fontSize: 12)),
                        Text(formatMoney(d.deliveryFee), style: const TextStyle(fontWeight: FontWeight.w800, color: Brand.primary)),
                      ]),
                    ]),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ]),
        ),
      );
}
