import 'package:flutter/material.dart';

import 'theme.dart';

class OnboardingSlideData {
  const OnboardingSlideData({
    required this.icon,
    required this.title,
    required this.description,
    this.accent = Brand.primary,
  });
  final IconData icon;
  final String title;
  final String description;
  final Color accent;
}

/// Parcours d'accueil en 4 étapes fidèle aux écrans Onboarding_01..04 du modèle Figma.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.slides,
    required this.onComplete,
  });
  final List<OnboardingSlideData> slides;
  final VoidCallback onComplete;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _ctrl = PageController();
  int _index = 0;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _next() {
    if (_index >= widget.slides.length - 1) {
      widget.onComplete();
    } else {
      _ctrl.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _index >= widget.slides.length - 1;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          child: Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _ctrl,
                  itemCount: widget.slides.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) {
                    final s = widget.slides[i];
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 240,
                          height: 270,
                          decoration: BoxDecoration(
                            color: Brand.primarySoft,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 150,
                                height: 150,
                                decoration: BoxDecoration(
                                  color: s.accent.withValues(alpha: 0.14),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              Icon(s.icon, size: 96, color: s.accent),
                            ],
                          ),
                        ),
                        const SizedBox(height: 36),
                        Text(
                          s.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Brand.inkSecondary),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          s.description,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 15, height: 1.5, color: Brand.muted),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < widget.slides.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      width: i == _index ? 22 : 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: i == _index ? Brand.primary : Brand.primary.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _next,
                  child: Text(last ? 'COMMENCER' : 'SUIVANT'),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: widget.onComplete,
                child: const Text('Passer', style: TextStyle(color: Brand.muted, fontSize: 15)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
