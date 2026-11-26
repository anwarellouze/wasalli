import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';

import 'order_detail_screen.dart';

class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final api = context.read<WasalliApi>();
    return Scaffold(
      appBar: AppBar(title: const Text('Mes commandes')),
      body: AsyncView<List<OrderDto>>(
        pollEvery: const Duration(seconds: 15),
        refreshable: true,
        load: () async {
          final list = await api.orders();
          list.sort((a, b) => (b.createdAt ?? '').compareTo(a.createdAt ?? ''));
          return list;
        },
        builder: (context, orders) {
          if (orders.isEmpty) {
            return LayoutBuilder(
              builder: (context, c) => ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
                SizedBox(height: c.maxHeight, child: const EmptyState(icon: Icons.receipt_long_rounded, title: 'Aucune commande', message: 'Vos commandes et leur suivi apparaîtront ici.')),
              ]),
            );
          }
          return ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final o = orders[i];
              return Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => OrderDetailScreen(orderId: o.id))),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(o.restaurantName ?? 'Commande #${o.id}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                        OrderStatusChip(o.status),
                      ]),
                      const SizedBox(height: 6),
                      Text(o.items.map((e) => '${e.quantity}× ${e.name}').join(', '), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 8),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Text('#${o.id} · ${formatDateTime(o.createdAt)}', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                        Text(formatMoney(o.total), style: const TextStyle(fontWeight: FontWeight.w800)),
                      ]),
                    ]),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
