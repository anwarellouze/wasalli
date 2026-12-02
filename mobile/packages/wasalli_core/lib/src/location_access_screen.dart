import 'package:flutter/material.dart';

import 'location.dart';
import 'theme.dart';
import 'widgets.dart';

/// Écran d'autorisation GPS fidèle au modèle Location Access (192:382).
class LocationAccessScreen extends StatefulWidget {
  const LocationAccessScreen({
    super.key,
    required this.description,
    required this.onCompleted,
  });
  final String description;
  final Future<void> Function() onCompleted;

  @override
  State<LocationAccessScreen> createState() => _LocationAccessScreenState();
}

class _LocationAccessScreenState extends State<LocationAccessScreen> {
  bool _loading = false;

  Future<void> _allow() async {
    setState(() => _loading = true);
    try {
      await currentPosition();
      if (mounted) await widget.onCompleted();
    } catch (e) {
      if (mounted) showSnack(context, locationErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 210,
                height: 245,
                decoration: BoxDecoration(
                  color: Brand.primarySoft,
                  borderRadius: BorderRadius.circular(90),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        color: Brand.primary.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const Icon(Icons.location_on_rounded, size: 86, color: Brand.primary),
                  ],
                ),
              ),
              const SizedBox(height: 36),
              const Text(
                'Autoriser la localisation',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Brand.ink),
              ),
              const SizedBox(height: 12),
              Text(
                widget.description,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Brand.muted, fontSize: 15, height: 1.5),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _loading ? null : _allow,
                  child: _loading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('AUTORISER LA LOCALISATION'),
                            const SizedBox(width: 10),
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.22),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.location_on_outlined, size: 18, color: Colors.white),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: _loading ? null : () => widget.onCompleted(),
                child: const Text('Continuer sans GPS', style: TextStyle(color: Brand.muted, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
