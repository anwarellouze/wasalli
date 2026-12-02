import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';

import '../widgets/restaurant_card.dart';
import 'restaurant_screen.dart';

enum _SearchScope { all, restaurants, dishes }

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const _suggestions = [
    'Pizza',
    'Burger',
    'Sushi',
    'Cuisine tunisienne',
    'Pâtes',
    'Salades'
  ];

  final _query = TextEditingController();
  Timer? _debounce;
  _SearchScope _scope = _SearchScope.all;
  List<RestaurantSummary> _restaurants = [];
  List<PublicDishDto> _dishes = [];
  String? _error;
  bool _loading = false;
  bool _searched = false;
  int _requestId = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    if (value.trim().length < 2) {
      _requestId++;
      setState(() {
        _restaurants = [];
        _dishes = [];
        _error = null;
        _loading = false;
        _searched = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(value));
  }

  Future<void> _search([String? value]) async {
    _debounce?.cancel();
    final query = (value ?? _query.text).trim();
    if (query.length < 2) return;
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _searched = true;
      _error = null;
    });

    try {
      final api = context.read<WasalliApi>();
      final restaurantRequest = _scope == _SearchScope.dishes
          ? Future.value(<RestaurantSummary>[])
          : api.restaurants(q: query);
      final dishRequest = _scope == _SearchScope.restaurants
          ? Future.value(<PublicDishDto>[])
          : api.dishes(q: query);
      final restaurants = await restaurantRequest;
      final dishes = await dishRequest;
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _restaurants = restaurants;
        _dishes = dishes;
      });
    } catch (error) {
      if (mounted && requestId == _requestId) {
        setState(() {
          _error = errorMessage(error);
          _restaurants = [];
          _dishes = [];
        });
      }
    } finally {
      if (mounted && requestId == _requestId) setState(() => _loading = false);
    }
  }

  void _setScope(_SearchScope scope) {
    setState(() => _scope = scope);
    if (_query.text.trim().length >= 2) _search();
  }

  void _selectSuggestion(String value) {
    FocusScope.of(context).unfocus();
    _query
      ..text = value
      ..selection = TextSelection.collapsed(offset: value.length);
    _search(value);
  }

  void _openRestaurant(int id) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (_) => RestaurantScreen(restaurantId: id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recherche')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: TextField(
              controller: _query,
              autofocus: true,
              onChanged: _onQueryChanged,
              onSubmitted: (value) => _search(value),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Un plat, un restaurant, une cuisine…',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Effacer',
                        onPressed: () {
                          _query.clear();
                          _onQueryChanged('');
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _scopeChip('Tout', _SearchScope.all),
                const SizedBox(width: 8),
                _scopeChip('Restaurants', _SearchScope.restaurants),
                const SizedBox(width: 8),
                _scopeChip('Plats', _SearchScope.dishes),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(child: _content()),
        ],
      ),
    );
  }

  Widget _scopeChip(String label, _SearchScope scope) => ChoiceChip(
        label: Text(label),
        selected: _scope == scope,
        onSelected: (_) => _setScope(scope),
        selectedColor: Brand.primarySoft,
        showCheckmark: false,
      );

  Widget _content() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off_rounded, size: 40, color: Brand.muted),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _search,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      );
    }
    if (!_searched) return _suggestionList();
    if (_restaurants.isEmpty && _dishes.isEmpty) {
      return const EmptyState(
        icon: Icons.search_off_rounded,
        title: 'Aucun résultat',
        message: 'Essayez un autre nom de plat, de restaurant ou de cuisine.',
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (_restaurants.isNotEmpty) ...[
          _sectionTitle('Restaurants', _restaurants.length),
          for (final restaurant in _restaurants) ...[
            RestaurantCard(
              restaurant: restaurant,
              onTap: () => _openRestaurant(restaurant.id),
            ),
            const SizedBox(height: 12),
          ],
        ],
        if (_dishes.isNotEmpty) ...[
          _sectionTitle('Plats', _dishes.length),
          for (final dish in _dishes) ...[
            _DishResultCard(
                dish: dish, onTap: () => _openRestaurant(dish.restaurantId)),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }

  Widget _sectionTitle(String title, int count) => Padding(
        padding: const EdgeInsets.only(bottom: 10, top: 4),
        child: Row(
          children: [
            Text(title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(width: 8),
            Text('$count',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ],
        ),
      );

  Widget _suggestionList() => ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
        children: [
          Text('Que souhaitez-vous manger ?',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('Explorez les plats et restaurants près de vous.',
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 20),
          const Text('Suggestions',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final suggestion in _suggestions)
                ActionChip(
                  avatar: const Icon(Icons.search_rounded, size: 17),
                  label: Text(suggestion),
                  onPressed: () => _selectSuggestion(suggestion),
                ),
            ],
          ),
        ],
      );
}

class _DishResultCard extends StatelessWidget {
  const _DishResultCard({required this.dish, required this.onTap});
  final PublicDishDto dish;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: RemoteImage(url: dish.imageUrl, width: 76, height: 76),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(dish.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      Text(dish.restaurantName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              fontSize: 13)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(formatMoney(dish.price),
                              style: const TextStyle(
                                  color: Brand.primaryDark,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(width: 10),
                          if (dish.restaurantRating != null) ...[
                            const Icon(Icons.star_rounded,
                                color: Brand.star, size: 16),
                            const SizedBox(width: 3),
                            Text(formatRating(dish.restaurantRating)),
                          ],
                          if (!dish.canOrder) ...[
                            const SizedBox(width: 8),
                            const Text('Fermé',
                                style: TextStyle(
                                    color: Brand.warningText, fontSize: 12)),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Brand.muted),
              ],
            ),
          ),
        ),
      );
}
