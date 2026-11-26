import 'package:flutter/material.dart';

import 'active_screen.dart';
import 'available_screen.dart';
import 'earnings_screen.dart';
import 'profile_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = 0;

  static const _destinations = [
    NavigationDestination(icon: Icon(Icons.inventory_2_outlined), selectedIcon: Icon(Icons.inventory_2_rounded), label: 'Disponibles'),
    NavigationDestination(icon: Icon(Icons.delivery_dining_outlined), selectedIcon: Icon(Icons.delivery_dining_rounded), label: 'En cours'),
    NavigationDestination(icon: Icon(Icons.payments_outlined), selectedIcon: Icon(Icons.payments_rounded), label: 'Gains'),
    NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Profil'),
  ];

  void _go(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    // Un seul onglet est construit à la fois : chaque visite recharge des données fraîches.
    final page = switch (_index) {
      0 => AvailableScreen(onAccepted: () => _go(1)),
      1 => ActiveScreen(onFindDeliveries: () => _go(0)),
      2 => const EarningsScreen(),
      _ => const ProfileScreen(),
    };
    return Scaffold(
      body: KeyedSubtree(key: ValueKey(_index), child: page),
      bottomNavigationBar: NavigationBar(selectedIndex: _index, destinations: _destinations, onDestinationSelected: _go),
    );
  }
}
