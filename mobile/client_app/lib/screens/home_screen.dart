import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';

import '../cart.dart';
import '../widgets/restaurant_card.dart';
import 'cart_screen.dart';
import 'restaurant_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _search = TextEditingController();
  final _ctrl = AsyncController();
  Timer? _debounce;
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
    _debounce?.cancel();
    _unreadTimer?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _refreshUnread() async {
    try {
      final list = await context.read<WasalliApi>().notifications();
      if (mounted) setState(() => _unread = list.where((n) => !n.read).length);
    } catch (_) {}
  }

  void _reload() => _ctrl.reload(showLoading: true);

  void _onQuery(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _reload);
  }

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
          IconButton(
            tooltip: 'Panier',
            icon: Badge.count(
                count: cartCount,
                isLabelVisible: cartCount > 0,
                child: const Icon(Icons.shopping_cart_outlined)),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute<void>(builder: (_) => const CartScreen())),
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            controller: _search,
            onChanged: _onQuery,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Restaurant, plat, cuisine…',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Effacer',
                      onPressed: () {
                        _search.clear();
                        setState(() {});
                        _reload();
                      },
                    ),
            ),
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
              q: _search.text.trim(),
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
              return ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 14),
                itemBuilder: (context, i) => RestaurantCard(
                  restaurant: list[i],
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                          builder: (_) =>
                              RestaurantScreen(restaurantId: list[i].id))),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}
