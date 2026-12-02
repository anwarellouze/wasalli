import 'package:flutter/material.dart';

import 'theme.dart';
import 'widgets.dart';

/// Écran de démarrage inspiré de Splash Page_01 / Splash Page_02.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onFinished, this.subtitle = 'Livraison rapide à votre porte'});
  final VoidCallback onFinished;
  final String subtitle;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) widget.onFinished();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const WasalliLogo(large: true),
            const SizedBox(height: 12),
            Text(
              widget.subtitle,
              style: const TextStyle(color: Brand.muted, fontSize: 15, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 28),
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: Brand.primary),
            ),
          ],
        ),
      ),
    );
  }
}
