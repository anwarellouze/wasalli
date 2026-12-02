import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';

class _LoyaltyContent {
  _LoyaltyContent(this.loyalty, this.rewards, this.redemptions);
  final LoyaltyDto loyalty;
  final List<RewardDto> rewards;
  final List<RedemptionDto> redemptions;
}

class LoyaltyScreen extends StatefulWidget {
  const LoyaltyScreen({super.key});

  @override
  State<LoyaltyScreen> createState() => _LoyaltyScreenState();
}

class _LoyaltyScreenState extends State<LoyaltyScreen> {
  final _ctrl = AsyncController();
  int? _busyReward;

  Future<_LoyaltyContent> _load() async {
    final api = context.read<WasalliApi>();
    final r = await Future.wait([api.loyalty(), api.rewards(), api.redemptions()]);
    return _LoyaltyContent(r[0] as LoyaltyDto, (r[1] as List<RewardDto>).where((e) => e.active).toList(), r[2] as List<RedemptionDto>);
  }

  Future<void> _redeem(RewardDto reward) async {
    setState(() => _busyReward = reward.id);
    try {
      await context.read<WasalliApi>().redeem(reward.id);
      if (!mounted) return;
      showSnack(context, '« ${reward.name} » est disponible : utilisez-le à la validation de votre prochaine commande.');
      await _ctrl.reload();
    } catch (e) {
      if (mounted) showSnack(context, errorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _busyReward = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Scaffold(
      appBar: AppBar(title: const Text('Fidélité')),
      body: AsyncView<_LoyaltyContent>(
        controller: _ctrl,
        load: _load,
        refreshable: true,
        builder: (context, c) {
          final available = c.redemptions.where((d) => !d.used).toList();
          return ListView(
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
                  const Text('Vos points', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
                  Text('${c.loyalty.points}', style: const TextStyle(color: Colors.white, fontSize: 48, fontWeight: FontWeight.w800)),
                  const Text('Gagnez des points à chaque commande livrée.', style: TextStyle(color: Colors.white70)),
                ]),
              ),
              const SizedBox(height: 18),
              const Text('Récompenses', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              if (c.rewards.isEmpty) Text('Aucune récompense disponible pour le moment.', style: TextStyle(color: muted)),
              for (final r in c.rewards)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(children: [
                        const Icon(Icons.card_giftcard_rounded, color: Brand.primary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(r.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text(rewardTypeLabel(r.type) + (r.type != RewardType.FREE_DELIVERY && r.value != null ? ' · ${formatMoney(r.value)}' : ''), style: TextStyle(color: muted, fontSize: 12)),
                            Text('${r.pointsCost} points', style: const TextStyle(color: Brand.primary, fontWeight: FontWeight.w700)),
                          ]),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(minimumSize: const Size(96, 40)),
                          onPressed: c.loyalty.points >= r.pointsCost && _busyReward == null ? () => _redeem(r) : null,
                          child: _busyReward == r.id ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Échanger'),
                        ),
                      ]),
                    ),
                  ),
                ),
              if (available.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text('Mes récompenses à utiliser', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                for (final d in available)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.stars_rounded, color: Brand.success),
                    title: Text(d.reward.name),
                    subtitle: Text('Obtenue le ${formatDateTime(d.createdAt)}'),
                  ),
              ],
              const SizedBox(height: 12),
              const Text('Historique', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              if (c.loyalty.history.isEmpty) Text('Vos gains et échanges de points apparaîtront ici.', style: TextStyle(color: muted)),
              for (final tx in c.loyalty.history)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tx.reason ?? 'Mouvement de points'),
                        Text(formatDateTime(tx.createdAt), style: TextStyle(color: muted, fontSize: 12)),
                      ]),
                    ),
                    Text('${tx.points > 0 ? '+' : ''}${tx.points}', style: TextStyle(fontWeight: FontWeight.w800, color: tx.points >= 0 ? Brand.success : Brand.danger)),
                  ]),
                ),
            ],
          );
        },
      ),
    );
  }
}
