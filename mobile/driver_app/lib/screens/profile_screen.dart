import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final api = context.read<WasalliApi>();
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: AsyncView<UserDto>(
        refreshable: true,
        load: api.me,
        builder: (context, u) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Row(children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: Brand.primarySoft,
                child: Text(u.fullName.isEmpty ? '?' : u.fullName.substring(0, 1).toUpperCase(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Brand.primaryDark)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(u.fullName, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  Text(roleLabel(u.role), style: TextStyle(color: muted)),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            SectionCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _Field('Email', u.email),
                _Field('Téléphone', u.phone ?? 'Non renseigné'),
                _Field('Véhicule', u.vehicle ?? 'Non renseigné'),
                _Field('Statut du compte', accountStatusLabel(u.accountStatus)),
                if (u.createdAt != null) _Field('Membre depuis', formatDay(u.createdAt)),
              ]),
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: const Icon(Icons.notifications_none_rounded),
                title: const Text('Notifications'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const NotificationsScreen())),
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: Brand.danger),
              onPressed: () async {
                final ok = await confirmDialog(context, title: 'Se déconnecter ?', message: 'Le partage de votre position sera interrompu.', confirmLabel: 'Se déconnecter', destructive: true);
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

class _Field extends StatelessWidget {
  const _Field(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          Text(value, style: const TextStyle(fontSize: 15)),
        ]),
      );
}
