import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';

import '../widgets/address_dialog.dart';

class _ProfileContent {
  _ProfileContent(this.user, this.addresses, this.blocked);
  final UserDto user;
  final List<AddressDto> addresses;
  final List<BlockedDriverDto> blocked;
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _ctrl = AsyncController();

  Future<_ProfileContent> _load() async {
    final api = context.read<WasalliApi>();
    final r = await Future.wait([api.me(), api.addresses(), api.blockedDrivers()]);
    return _ProfileContent(r[0] as UserDto, r[1] as List<AddressDto>, r[2] as List<BlockedDriverDto>);
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      await _ctrl.reload();
    } catch (e) {
      if (mounted) showSnack(context, errorMessage(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = context.read<WasalliApi>();
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: AsyncView<_ProfileContent>(
        controller: _ctrl,
        load: _load,
        refreshable: true,
        builder: (context, c) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Row(children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: Brand.primarySoft,
                child: Text(c.user.fullName.isEmpty ? '?' : c.user.fullName.substring(0, 1).toUpperCase(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Brand.primaryDark)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c.user.fullName, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  Text(c.user.email, style: TextStyle(color: muted)),
                  Text(c.user.phone ?? 'Téléphone non renseigné', style: TextStyle(color: muted, fontSize: 12)),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            Card(
              child: ListTile(
                leading: const Icon(Icons.notifications_none_rounded),
                title: const Text('Notifications'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const NotificationsScreen())),
              ),
            ),
            const SizedBox(height: 18),
            const Text('Mes adresses', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            if (c.addresses.isEmpty) Text('Aucune adresse enregistrée.', style: TextStyle(color: muted)),
            for (final a in c.addresses)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.place_outlined),
                title: Text(a.label?.isNotEmpty == true ? a.label! : 'Adresse'),
                subtitle: Text(a.display),
                trailing: IconButton(
                  tooltip: "Supprimer l'adresse",
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => _run(() => api.deleteAddress(a.id)),
                ),
              ),
            TextButton.icon(
              onPressed: () async {
                final input = await askAddress(context);
                if (input == null) return;
                _run(() => api.addAddress(label: input.label, line: input.line, city: input.city, lat: input.lat, lng: input.lng));
              },
              icon: const Icon(Icons.add_location_alt_outlined),
              label: const Text('Ajouter une adresse'),
            ),
            if (c.blocked.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Livreurs bloqués', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              for (final b in c.blocked)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(b.driverName ?? 'Livreur #${b.driverId}'),
                  subtitle: b.since == null ? null : Text('Bloqué le ${formatDay(b.since)}'),
                  trailing: TextButton(onPressed: () => _run(() => api.unblockDriver(b.driverId)), child: const Text('Débloquer')),
                ),
            ],
            const SizedBox(height: 20),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: Brand.danger),
              onPressed: () async {
                final ok = await confirmDialog(context, title: 'Se déconnecter ?', message: 'Vous devrez vous reconnecter pour commander.', confirmLabel: 'Se déconnecter', destructive: true);
                if (ok && context.mounted) await context.read<Session>().clear();
              },
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Se déconnecter'),
            ),
          ],
        ),
      ),
    );
  }
}
