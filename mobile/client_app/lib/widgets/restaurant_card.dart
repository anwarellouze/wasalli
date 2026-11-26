import 'package:flutter/material.dart';
import 'package:wasalli_core/wasalli_core.dart';

class RestaurantCard extends StatelessWidget {
  const RestaurantCard({super.key, required this.restaurant, required this.onTap});
  final RestaurantSummary restaurant;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final r = restaurant;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final distance = formatDistanceKm(r.distanceKm);
    final reopen = formatReopening(r.reopensAt);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          RemoteImage(url: r.imageUrl, height: 140, width: double.infinity),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                const SizedBox(width: 8),
                OpeningChip(r.openingStatus),
              ]),
              if (r.cuisines.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(r.cuisines.take(3).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted)),
              ],
              const SizedBox(height: 10),
              Wrap(spacing: 16, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                _Meta(Icons.star_rounded, r.ratingCount > 0 ? formatRating(r.rating) : 'Nouveau', color: Brand.star),
                _Meta(Icons.schedule_rounded, '${r.prepMinutes} min'),
                _Meta(Icons.delivery_dining_rounded, r.deliveryFee <= 0 ? 'Offerte' : formatMoney(r.deliveryFee)),
                if (distance != null) _Meta(Icons.near_me_rounded, distance),
              ]),
              if (r.openingStatus != OpeningStatus.OPEN) ...[
                const SizedBox(height: 8),
                Text(reopen != null ? 'Réouverture à $reopen' : 'Fermé actuellement',
                    style: const TextStyle(color: Brand.warningText, fontWeight: FontWeight.w600, fontSize: 13)),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta(this.icon, this.text, {this.color});
  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 17, color: color ?? Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
      ]);
}
