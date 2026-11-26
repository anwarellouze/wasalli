import 'package:flutter/material.dart';

import 'home_screen.dart';
import 'loyalty_screen.dart';
import 'orders_screen.dart';
import 'profile_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = 0;
  final _visited = <int>{0};

  static const _destinations = [
    NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Accueil'),
    NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long_rounded), label: 'Commandes'),
    NavigationDestination(icon: Icon(Icons.card_giftcard_outlined), selectedIcon: Icon(Icons.card_giftcard_rounded), label: 'Fidélité'),
    NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Profil'),
  ];

  Widget _page(int i) => switch (i) {
        0 => const HomeScreen(),
        1 => const OrdersScreen(),
        2 => const LoyaltyScreen(),
        _ => const ProfileScreen(),
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Les onglets sont créés à la première visite puis conservés (filtres, défilement).
      body: IndexedStack(index: _index, children: [for (var i = 0; i < 4; i++) _visited.contains(i) ? _page(i) : const SizedBox.shrink()]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        destinations: _destinations,
        onDestinationSelected: (i) => setState(() {
          _index = i;
          _visited.add(i);
        }),
      ),
    );
  }
}
