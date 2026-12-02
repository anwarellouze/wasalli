import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'api.dart';
import 'format.dart';
import 'models.dart';
import 'theme.dart';
import 'widgets.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _ctrl = AsyncController();

  @override
  Widget build(BuildContext context) {
    final api = context.read<WasalliApi>();
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: AsyncView<List<NotificationDto>>(
        controller: _ctrl,
        pollEvery: const Duration(seconds: 20),
        refreshable: true,
        load: () async {
          final list = await api.notifications();
          list.sort((a, b) => (b.createdAt ?? '').compareTo(a.createdAt ?? ''));
          return list;
        },
        builder: (context, list) {
          if (list.isEmpty) {
            return const EmptyState(
              icon: Icons.notifications_none_rounded,
              title: 'Aucune notification',
              message: 'Vos alertes de commande et de livraison apparaîtront ici.',
            );
          }
          return ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: list.length,
            separatorBuilder: (_, __) => const Divider(),
            itemBuilder: (context, i) {
              final n = list[i];
              return ListTile(
                tileColor: Colors.white,
                leading: Icon(n.read ? Icons.notifications_none_rounded : Icons.notifications_active_rounded, color: n.read ? null : Brand.primary),
                title: Text(n.title, style: TextStyle(fontWeight: n.read ? FontWeight.w500 : FontWeight.w800)),
                subtitle: Text('${n.message}\n${formatDateTime(n.createdAt)}'),
                isThreeLine: true,
                onTap: n.read
                    ? null
                    : () async {
                        try {
                          await api.markNotificationRead(n.id);
                          await _ctrl.reload();
                        } catch (_) {}
                      },
              );
            },
          );
        },
      ),
    );
  }
}
