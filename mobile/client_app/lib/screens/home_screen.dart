import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';

import '../cart.dart';
import '../widgets/restaurant_card.dart';
import 'cart_screen.dart';
import 'order_detail_screen.dart';
import 'restaurant_screen.dart';
import 'search_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _ctrl = AsyncController();
  Timer? _unreadTimer;
  late final Future<CatalogDto> _catalog;
  String? _type;
  String? _availability;
  ({double lat, double lng})? _near;
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    final api = context.read<WasalliApi>();
    _catalog = api.catalog();
    _refreshUnread();
    _unreadTimer =
        Timer.periodic(const Duration(seconds: 30), (_) => _refreshUnread());
  }

  @override
  void dispose() {
    _unreadTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshUnread() async {
    try {
      final list = await context.read<WasalliApi>().notifications();
      if (mounted) setState(() => _unread = list.where((n) => !n.read).length);
    } catch (_) {}
  }

  void _reload() => _ctrl.reload(showLoading: true);

  Future<void> _toggleNear() async {
    if (_near != null) {
      setState(() => _near = null);
      return _reload();
    }
    try {
      final p = await currentPosition();
      if (!mounted) return;
      setState(() => _near = (lat: p.latitude, lng: p.longitude));
      _reload();
    } catch (e) {
      if (mounted) showSnack(context, locationErrorMessage(e), error: true);
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = context.read<WasalliApi>();
    final cartCount = context.watch<CartModel>().count;
    final fullName = context.watch<Session>().fullName?.trim();
    final firstName = fullName == null || fullName.isEmpty
        ? null
        : fullName.split(RegExp(r'\s+')).first;
    return Scaffold(
      appBar: AppBar(
        title: const WasalliLogo(),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: Badge.count(
                count: _unread,
                isLabelVisible: _unread > 0,
                child: const Icon(Icons.notifications_none_rounded)),
            onPressed: () async {
              await Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                      builder: (_) => const NotificationsScreen()));
              _refreshUnread();
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FigmaCartButton(
              count: cartCount,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const CartScreen()),
              ),
            ),
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                firstName == null ? 'Bonjour 👋' : 'Bonjour, $firstName 👋',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              Text(
                'Qu’est-ce qui vous ferait plaisir aujourd’hui ?',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                readOnly: true,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const SearchScreen()),
                ),
                decoration: const InputDecoration(
                  hintText: 'Un plat, un restaurant, une cuisine…',
                  prefixIcon: Icon(Icons.search_rounded),
                  suffixIcon: Icon(Icons.tune_rounded),
                ),
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(children: [
            Pill(
                label: 'Autour de moi',
                icon: Icons.my_location_rounded,
                selected: _near != null,
                onTap: _toggleNear),
            const SizedBox(width: 8),
            Pill(
              label: 'Ouverts',
              selected: _availability == 'OPEN',
              onTap: () {
                setState(() =>
                    _availability = _availability == 'OPEN' ? null : 'OPEN');
                _reload();
              },
            ),
            const SizedBox(width: 8),
            Pill(
              label: 'Ouvrent plus tard',
              selected: _availability == 'LATER',
              onTap: () {
                setState(() =>
                    _availability = _availability == 'LATER' ? null : 'LATER');
                _reload();
              },
            ),
          ]),
        ),
        FutureBuilder<CatalogDto>(
          future: _catalog,
          builder: (context, snap) {
            final types =
                snap.data?.restaurantTypes.keys.toList() ?? const <String>[];
            if (types.isEmpty) return const SizedBox.shrink();
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                Pill(
                    label: 'Tous',
                    selected: _type == null,
                    onTap: () {
                      setState(() => _type = null);
                      _reload();
                    }),
                for (final t in types) ...[
                  const SizedBox(width: 8),
                  Pill(
                      label: t,
                      selected: _type == t,
                      onTap: () {
                        setState(() => _type = _type == t ? null : t);
                        _reload();
                      }),
                ],
              ]),
            );
          },
        ),
        const SizedBox(height: 6),
        Expanded(
          child: AsyncView<List<RestaurantSummary>>(
            controller: _ctrl,
            pollEvery: const Duration(seconds: 30),
            refreshable: true,
            load: () => api.restaurants(
              type: _type,
              availability: _availability,
              lat: _near?.lat,
              lng: _near?.lng,
            ),
            builder: (context, list) {
              if (list.isEmpty) {
                return LayoutBuilder(
                  builder: (context, c) => ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: c.maxHeight,
                        child: const EmptyState(
                            icon: Icons.search_off_rounded,
                            title: 'Aucun restaurant trouvé',
                            message:
                                'Modifiez votre recherche ou retirez un filtre.'),
                      ),
                    ],
                  ),
                );
              }
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  const _ActiveOrderBanner(),
                  for (var i = 0; i < list.length; i++) ...[
                    if (i > 0) const SizedBox(height: 14),
                    RestaurantCard(
                      restaurant: list[i],
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              RestaurantScreen(restaurantId: list[i].id),
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _ActiveOrderBanner extends StatefulWidget {
  const _ActiveOrderBanner();

  @override
  State<_ActiveOrderBanner> createState() => _ActiveOrderBannerState();
}

class _ActiveOrderBannerState extends State<_ActiveOrderBanner>
    with WidgetsBindingObserver {
  Timer? _timer;
  OrderDto? _order;
  String? _error;
  bool _hasLoaded = false;
  bool _fetching = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load();
      _startTimer();
    } else {
      _timer?.cancel();
    }
  }

  Future<void> _load() async {
    if (_fetching) return;
    _fetching = true;
    try {
      final orders = await context.read<WasalliApi>().orders();
      orders.sort((a, b) => (b.createdAt ?? '').compareTo(a.createdAt ?? ''));
      if (!mounted) return;
      setState(() {
        _order = orders.where((order) => !order.status.isFinal).firstOrNull;
        _error = null;
        _hasLoaded = true;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = errorMessage(error);
          _hasLoaded = true;
        });
      }
    } finally {
      _fetching = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasLoaded) return const SizedBox.shrink();
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Suivi temporairement indisponible : $_error',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
            IconButton(
              onPressed: _load,
              tooltip: 'Réessayer',
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
      );
    }
    final order = _order;
    if (order == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SectionCard(
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => OrderDetailScreen(orderId: order.id),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Brand.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.delivery_dining_rounded, color: Brand.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Votre commande en cours',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      order.restaurantName ?? 'Commande #${order.id}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              OrderStatusChip(order.status),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}
