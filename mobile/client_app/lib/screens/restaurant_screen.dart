import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';

import '../cart.dart';
import '../widgets/restaurant_card.dart';
import 'cart_screen.dart';
import 'product_sheet.dart';

class _Content {
  _Content(this.details, this.menu, this.similar);
  final RestaurantDetails details;
  final MenuDto menu;
  final List<RestaurantSummary> similar;
  RestaurantSummary get restaurant => details.restaurant;
}

class RestaurantScreen extends StatefulWidget {
  const RestaurantScreen({super.key, required this.restaurantId});
  final int restaurantId;

  @override
  State<RestaurantScreen> createState() => _RestaurantScreenState();
}

class _RestaurantScreenState extends State<RestaurantScreen> {
  final _categoryKeys = <int, GlobalKey>{};

  Future<_Content> _load() async {
    final api = context.read<WasalliApi>();
    final results = await Future.wait([api.restaurant(widget.restaurantId), api.menu(widget.restaurantId)]);
    final details = results[0] as RestaurantDetails;
    final menu = results[1] as MenuDto;
    var similar = <RestaurantSummary>[];
    if (!details.restaurant.canOrder) {
      try {
        similar = await api.similarOpen(widget.restaurantId);
      } catch (_) {}
    }
    return _Content(details, menu, similar);
  }

  Future<void> _openProduct(_Content c, ProductDto p) async {
    final cart = context.read<CartModel>();
    final line = await showModalBottomSheet<CartLine>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => ProductSheet(product: p, canOrder: c.restaurant.canOrder),
    );
    if (line == null || !mounted) return;
    if (cart.conflictsWith(c.restaurant.id)) {
      final ok = await confirmDialog(
        context,
        title: 'Changer de restaurant ?',
        message: 'Votre panier contient des articles d\'un autre restaurant. Le vider pour commander chez ${c.restaurant.name} ?',
        confirmLabel: 'Vider et ajouter',
        destructive: true,
      );
      if (!ok) return;
      cart.clear();
    }
    cart.add(c.restaurant.id, c.restaurant.name, line);
  }

  void _showInfo(_Content c) {
    final r = c.restaurant;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(r.name),
        content: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (r.address != null && r.address!.isNotEmpty)
              Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(Icons.place_outlined, size: 18), const SizedBox(width: 8), Expanded(child: Text(r.address!))])),
            if (r.phone != null && r.phone!.isNotEmpty)
              Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [const Icon(Icons.call_outlined, size: 18), const SizedBox(width: 8), Text(r.phone!)])),
            const SizedBox(height: 4),
            const Text('Horaires', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            if (c.details.hours.isEmpty) const Text('Horaires non communiqués.'),
            for (final day in dayLabels.keys)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 92, child: Text(dayLabels[day]!)),
                  Expanded(
                    child: Builder(builder: (_) {
                      final slots = c.details.hours.where((h) => h.day == day).toList();
                      return Text(slots.isEmpty ? 'Fermé' : slots.map((h) => '${formatLocalTime(h.open)} – ${formatLocalTime(h.close)}').join('   ·   '),
                          style: TextStyle(color: slots.isEmpty ? Theme.of(ctx).colorScheme.onSurfaceVariant : null));
                    }),
                  ),
                ]),
              ),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fermer'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartModel>();
    return Scaffold(
      appBar: AppBar(),
      bottomNavigationBar: cart.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const CartScreen())),
                  child: Text('Voir le panier · ${cart.count} article${cart.count > 1 ? 's' : ''} · ${formatMoney(cart.subtotal)}'),
                ),
              ),
            ),
      body: AsyncView<_Content>(
        load: _load,
        refreshable: true,
        builder: (context, c) => _body(context, c),
      ),
    );
  }

  Widget _body(BuildContext context, _Content c) {
    final r = c.restaurant;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final categories = [...c.menu.categories]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final grouped = [
      for (final cat in categories)
        (cat, c.menu.products.where((p) => p.categoryId == cat.id).toList()),
    ].where((e) => e.$2.isNotEmpty).toList();
    final orphans = c.menu.products.where((p) => !categories.any((cat) => cat.id == p.categoryId)).toList();
    final reopen = formatReopening(r.reopensAt);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        RemoteImage(url: r.imageUrl, height: 170, width: double.infinity),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(r.name, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800))),
              OpeningChip(r.openingStatus),
            ]),
            if (r.description != null && r.description!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(r.description!, style: TextStyle(color: muted)),
            ],
            const SizedBox(height: 12),
            Wrap(spacing: 18, runSpacing: 6, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.star_rounded, size: 18, color: Brand.star),
                const SizedBox(width: 4),
                Text(r.ratingCount > 0 ? '${formatRating(r.rating)} (${r.ratingCount})' : 'Nouveau', style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.schedule_rounded, size: 18),
                const SizedBox(width: 4),
                Text('${r.prepMinutes} min', style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.delivery_dining_rounded, size: 18),
                const SizedBox(width: 4),
                Text(r.deliveryFee <= 0 ? 'Livraison offerte' : formatMoney(r.deliveryFee), style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ]),
            TextButton.icon(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () => _showInfo(c),
              icon: const Icon(Icons.info_outline_rounded, size: 18),
              label: const Text('Horaires et informations'),
            ),
          ]),
        ),
        if (!r.canOrder)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Banner2(reopen != null
                ? 'Ce restaurant est fermé pour le moment. Réouverture à $reopen. Vous pouvez consulter le menu mais pas commander.'
                : 'Ce restaurant est fermé pour le moment. Vous pouvez consulter le menu mais pas commander.'),
          ),
        if (!r.canOrder && c.similar.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 18, 16, 8),
            child: Text('Restaurants similaires ouverts', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ),
          SizedBox(
            height: 290,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: c.similar.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, i) => SizedBox(
                width: 290,
                child: RestaurantCard(
                  restaurant: c.similar[i],
                  onTap: () => Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => RestaurantScreen(restaurantId: c.similar[i].id))),
                ),
              ),
            ),
          ),
        ],
        if (grouped.isNotEmpty)
          SizedBox(
            height: 56,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              itemCount: grouped.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final cat = grouped[i].$1;
                return ActionChip(
                  label: Text(cat.name),
                  onPressed: () {
                    final ctx = _categoryKeys[cat.id]?.currentContext;
                    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
                  },
                );
              },
            ),
          ),
        for (final (cat, products) in grouped) ...[
          Padding(
            key: _categoryKeys.putIfAbsent(cat.id, () => GlobalKey()),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(cat.name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          ),
          for (final p in products) _ProductRow(product: p, canOrder: r.canOrder, onTap: () => _openProduct(c, p)),
        ],
        if (orphans.isNotEmpty) ...[
          Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text('Autres', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
          for (final p in orphans) _ProductRow(product: p, canOrder: r.canOrder, onTap: () => _openProduct(c, p)),
        ],
        if (c.menu.products.isEmpty)
          Padding(padding: const EdgeInsets.all(16), child: Text("Le menu n'est pas encore disponible.", style: TextStyle(color: muted))),
      ],
    );
  }
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({required this.product, required this.canOrder, required this.onTap});
  final ProductDto product;
  final bool canOrder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: p.available ? onTap : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: p.available ? null : muted)),
              if (p.description != null && p.description!.isNotEmpty)
                Padding(padding: const EdgeInsets.only(top: 3), child: Text(p.description!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted, fontSize: 13))),
              const SizedBox(height: 4),
              Text(p.available ? formatMoney(p.price) : 'Indisponible',
                  style: TextStyle(fontWeight: FontWeight.w700, color: p.available ? Brand.primary : Brand.danger)),
            ]),
          ),
          const SizedBox(width: 12),
          Stack(alignment: Alignment.bottomRight, children: [
            RemoteImage(url: p.imageUrl, width: 84, height: 84, radius: 12),
            if (p.available && canOrder)
              Container(
                margin: const EdgeInsets.all(4),
                width: 28,
                height: 28,
                decoration: const BoxDecoration(color: Brand.primary, shape: BoxShape.circle),
                child: const Icon(Icons.add_rounded, color: Colors.white, size: 20),
              ),
          ]),
        ]),
      ),
    );
  }
}
