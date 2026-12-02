import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'format.dart';
import 'models.dart';
import 'theme.dart';

// ------------------------------------------------------------------ Logo

class WasalliLogo extends StatelessWidget {
  const WasalliLogo({super.key, this.large = false, this.light = false});
  final bool large;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final size = large ? 64.0 : 36.0;
    final color = light ? Colors.white : Brand.ink;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: Brand.primary, borderRadius: BorderRadius.circular(size * 0.3)),
          child: Icon(Icons.delivery_dining_rounded, color: Colors.white, size: size * 0.62),
        ),
        SizedBox(width: large ? 14 : 10),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text('Wasalli', style: TextStyle(fontSize: large ? 32 : 20, fontWeight: FontWeight.w800, color: color, letterSpacing: -0.5)),
              const SizedBox(width: 6),
              Text('وصّلي', style: TextStyle(fontSize: large ? 26 : 17, fontWeight: FontWeight.w700, color: color)),
            ]),
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ Puces de statut

enum Tone { neutral, info, success, warning, danger }

class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key, this.tone = Tone.neutral});
  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      Tone.neutral => (Brand.surfaceVariant, const Color(0xFF55514D)),
      Tone.info => (Brand.primarySoft, Brand.primaryDark),
      Tone.success => (const Color(0xFFD8F1E8), Brand.success),
      Tone.warning => (const Color(0xFFFBEBC9), Brand.warningText),
      Tone.danger => (const Color(0xFFF9DDD8), Brand.danger),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 6, height: 6, decoration: BoxDecoration(color: fg, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class OrderStatusChip extends StatelessWidget {
  const OrderStatusChip(this.status, {super.key});
  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final tone = switch (status) {
      OrderStatus.PENDING => Tone.warning,
      OrderStatus.ACCEPTED || OrderStatus.PREPARING || OrderStatus.ASSIGNED || OrderStatus.PICKED_UP || OrderStatus.ON_DELIVERY => Tone.info,
      OrderStatus.READY || OrderStatus.DELIVERED => Tone.success,
      OrderStatus.CANCELLED || OrderStatus.REJECTED => Tone.danger,
    };
    return StatusChip(orderStatusLabel(status), tone: tone);
  }
}

class OpeningChip extends StatelessWidget {
  const OpeningChip(this.status, {super.key});
  final OpeningStatus status;

  @override
  Widget build(BuildContext context) => switch (status) {
        OpeningStatus.OPEN => const StatusChip('Ouvert', tone: Tone.success),
        OpeningStatus.TEMPORARILY_CLOSED => const StatusChip('Fermé temporairement', tone: Tone.warning),
        OpeningStatus.CLOSED => const StatusChip('Fermé', tone: Tone.danger),
      };
}

// ------------------------------------------------------------------ États

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.actionLabel, this.onAction});
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(color: Brand.primarySoft, shape: BoxShape.circle),
              child: Icon(icon, size: 34, color: Brand.primary),
            ),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(message!, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ]),
        ),
      );
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Une erreur est survenue',
        message: message,
        actionLabel: onRetry == null ? null : 'Réessayer',
        onAction: onRetry,
      );
}

// ------------------------------------------------------------------ Chargement asynchrone

class AsyncController {
  Future<void> Function({bool showLoading})? _reload;

  /// Recharge les données ; par défaut sans écran de chargement (les anciennes données restent visibles).
  Future<void> reload({bool showLoading = false}) async => _reload?.call(showLoading: showLoading);
}

/// Charge des données, affiche chargement / erreur / contenu, avec rafraîchissement périodique optionnel
/// (suspendu lorsque l'application est en arrière-plan) et tirer-pour-rafraîchir.
class AsyncView<T> extends StatefulWidget {
  const AsyncView({
    super.key,
    required this.load,
    required this.builder,
    this.controller,
    this.pollEvery,
    this.refreshable = false,
  });
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data) builder;
  final AsyncController? controller;
  final Duration? pollEvery;
  final bool refreshable;

  @override
  State<AsyncView<T>> createState() => _AsyncViewState<T>();
}

class _AsyncViewState<T> extends State<AsyncView<T>> with WidgetsBindingObserver {
  T? _data;
  bool _hasData = false;
  String? _error;
  bool _loading = true;
  bool _fetching = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller?._reload = _fetch;
    _fetch(showLoading: true);
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant AsyncView<T> old) {
    super.didUpdateWidget(old);
    widget.controller?._reload = _fetch;
    if (old.pollEvery != widget.pollEvery) _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    final every = widget.pollEvery;
    if (every != null) _timer = Timer.periodic(every, (_) => _fetch());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _fetch();
      _startTimer();
    } else {
      _timer?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _fetch({bool showLoading = false}) async {
    if (_fetching) return;
    _fetching = true;
    if (showLoading && mounted) setState(() => _loading = true);
    try {
      final d = await widget.load();
      if (!mounted) return;
      setState(() {
        _data = d;
        _hasData = true;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errorMessage(e);
        _loading = false;
      });
    } finally {
      _fetching = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && !_hasData) return const Center(child: CircularProgressIndicator());
    if (_error != null && !_hasData) return ErrorView(message: _error!, onRetry: () => _fetch(showLoading: true));
    final content = widget.builder(context, _data as T);
    if (!widget.refreshable) return content;
    return RefreshIndicator(onRefresh: () => _fetch(), child: content);
  }
}

// ------------------------------------------------------------------ Divers

class RemoteImage extends StatelessWidget {
  const RemoteImage({super.key, this.url, this.width, this.height, this.radius = 0, this.icon = Icons.restaurant_rounded});
  final String? url;
  final double? width;
  final double? height;
  final double radius;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: width,
      height: height,
      color: Brand.primarySoft,
      child: Icon(icon, color: Brand.primary.withValues(alpha: 0.6), size: 32),
    );
    final u = url;
    final child = (u == null || u.isEmpty)
        ? placeholder
        : Image.network(u, width: width, height: height, fit: BoxFit.cover, errorBuilder: (_, __, ___) => placeholder);
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: child);
  }
}

class QuantityStepper extends StatelessWidget {
  const QuantityStepper({super.key, required this.value, required this.onChanged, this.min = 1, this.max = 99});
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(border: Border.all(color: Brand.outline), borderRadius: BorderRadius.circular(14)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
            tooltip: 'Diminuer la quantité',
            onPressed: value > min ? () => onChanged(value - 1) : null,
            icon: Icon(value <= 1 && min == 0 ? Icons.delete_outline_rounded : Icons.remove_rounded),
          ),
          SizedBox(width: 28, child: Text('$value', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
          IconButton(
            tooltip: 'Augmenter la quantité',
            onPressed: value < max ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add_rounded),
          ),
        ]),
      );
}

class RatingPicker extends StatelessWidget {
  const RatingPicker({super.key, required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (var i = 1; i <= 5; i++)
            IconButton(
              tooltip: '$i sur 5',
              onPressed: () => onChanged(i),
              icon: Icon(i <= value ? Icons.star_rounded : Icons.star_border_rounded, color: Brand.star, size: 32),
            ),
        ],
      );
}

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, required this.child, this.padding = const EdgeInsets.all(16)});
  final String? title;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: padding,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (title != null) ...[
              Text(title!, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
            ],
            child,
          ]),
        ),
      );
}

class AmountRow extends StatelessWidget {
  const AmountRow(this.label, this.value, {super.key, this.strong = false});
  final String label;
  final double? value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final style = strong
        ? Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)
        : Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(label, style: style), Text(formatMoney(value), style: style)]),
    );
  }
}

/// Bouton principal avec indicateur de chargement.
class LoadingButton extends StatelessWidget {
  const LoadingButton({super.key, required this.label, required this.onPressed, this.loading = false, this.icon, this.danger = false});
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final style = danger ? FilledButton.styleFrom(backgroundColor: Brand.danger) : null;
    return FilledButton(
      style: style,
      onPressed: loading ? null : onPressed,
      child: loading
          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
          : Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
              Flexible(child: Text(label, textAlign: TextAlign.center)),
            ]),
    );
  }
}

class Banner2 extends StatelessWidget {
  const Banner2(this.message, {super.key, this.tone = Tone.warning});
  final String message;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      Tone.danger => (const Color(0xFFF9DDD8), Brand.danger),
      Tone.success => (const Color(0xFFD8F1E8), Brand.success),
      Tone.info => (Brand.primarySoft, Brand.primaryDark),
      _ => (const Color(0xFFFBEBC9), Brand.warningText),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Text(message, style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
    );
  }
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirmer',
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: destructive ? TextButton.styleFrom(foregroundColor: Brand.danger) : null,
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok ?? false;
}

void showSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      backgroundColor: error ? Brand.danger : Brand.ink,
    ));
}

/// Ouvre l'application de cartes sur une adresse (itinéraire).
Future<void> openInMaps(BuildContext context, String? address) async {
  if (address == null || address.trim().isEmpty) return;
  final uri = Uri.parse('geo:0,0?q=${Uri.encodeComponent(address)}');
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!ok && context.mounted) showSnack(context, 'Aucune application de cartes disponible.', error: true);
}

Future<void> callPhone(BuildContext context, String? phone) async {
  final number = phone?.trim();
  if (number == null || number.isEmpty) {
    showSnack(context, 'Numéro de téléphone indisponible.', error: true);
    return;
  }
  final uri = Uri(scheme: 'tel', path: number);
  final opened = await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!opened && context.mounted) showSnack(context, 'Impossible d’ouvrir l’application téléphone.', error: true);
}

class OpenStreetMapAttribution extends StatelessWidget {
  const OpenStreetMapAttribution({super.key});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () async {
          final opened = await launchUrl(
            Uri.https('www.openstreetmap.org', '/copyright'),
            mode: LaunchMode.externalApplication,
          ).catchError((_) => false);
          if (!opened && context.mounted) {
            showSnack(context, 'Impossible d’ouvrir la page OpenStreetMap.', error: true);
          }
        },
        child: const Text('© OpenStreetMap contributors'),
      );
}

/// Puce de sélection (filtre).
class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, required this.selected, required this.onTap, this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => FilterChip(
        label: Text(label),
        avatar: icon == null ? null : Icon(icon, size: 18),
        selected: selected,
        onSelected: (_) => onTap(),
        showCheckmark: false,
        selectedColor: Brand.primarySoft,
        backgroundColor: Colors.white,
      );
}

/// Ligne de choix unique (équivalent d'un bouton radio, sans dépendre de l'API Radio).
class ChoiceRow extends StatelessWidget {
  const ChoiceRow({super.key, required this.title, this.subtitle, required this.selected, required this.onTap, this.trailing, this.leading});
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;
  final Widget? trailing;
  final Widget? leading;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded, color: selected ? Brand.primary : const Color(0xFF8A96B0)),
            const SizedBox(width: 12),
            if (leading != null) ...[leading!, const SizedBox(width: 10)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                if (subtitle != null) Text(subtitle!, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ]),
            ),
            if (trailing != null) trailing!,
          ]),
        ),
      );
}

// ------------------------------------------------------------------ Composants Figma Food Delivery

/// Bouton circulaire (45x45) fidèle au modèle Figma (retour, menu, plus, panier).
class FigmaCircleButton extends StatelessWidget {
  const FigmaCircleButton({
    super.key,
    required this.icon,
    this.onTap,
    this.tooltip,
    this.backgroundColor = Brand.circleButton,
    this.iconColor = Brand.ink,
    this.size = 45,
  });
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final Color backgroundColor;
  final Color iconColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    final child = Material(
      color: backgroundColor,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, color: iconColor, size: size * 0.46),
        ),
      ),
    );
    return tooltip == null ? child : Tooltip(message: tooltip!, child: child);
  }
}

/// Bouton panier sombre avec pastille orange du nombre d'articles (Home / Search Figma).
class FigmaCartButton extends StatelessWidget {
  const FigmaCartButton({super.key, required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        FigmaCircleButton(
          icon: Icons.shopping_bag_outlined,
          backgroundColor: Brand.ink,
          iconColor: Colors.white,
          tooltip: 'Panier',
          onTap: onTap,
        ),
        if (count > 0)
          Positioned(
            right: -2,
            top: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
              decoration: const BoxDecoration(color: Brand.primary, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Text(
                count > 99 ? '99+' : '$count',
                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
              ),
            ),
          ),
      ],
    );
  }
}

/// En-tête sombre avec rayons radiaux subtils (Login / SignUp / Forgot Password / Verification Figma).
class FigmaDarkAuthScaffold extends StatelessWidget {
  const FigmaDarkAuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.onBack,
    this.headerHighlight,
  });
  final String title;
  final String subtitle;
  final Widget child;
  final VoidCallback? onBack;
  final String? headerHighlight;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Brand.darkHeader,
      body: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _AuthSunburstPainter())),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
                  child: Column(
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: onBack != null
                            ? FigmaCircleButton(
                                icon: Icons.chevron_left_rounded,
                                backgroundColor: Colors.white,
                                iconColor: Brand.ink,
                                tooltip: 'Retour',
                                onTap: onBack,
                              )
                            : const SizedBox(height: 45),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.82), fontSize: 15),
                      ),
                      if (headerHighlight != null && headerHighlight!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          headerHighlight!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthSunburstPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rayPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..strokeWidth = 3;
    const origin = Offset(24, 24);
    for (var i = 0; i < 28; i++) {
      final angle = (i / 28) * math.pi * 0.65;
      canvas.drawLine(origin, Offset(origin.dx + math.cos(angle) * 180, origin.dy + math.sin(angle) * 180), rayPaint);
    }
    final arcPaint = Paint()
      ..color = Brand.primary.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(Offset(size.width - 10, 40), 75, arcPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class FigmaFieldLabel extends StatelessWidget {
  const FigmaFieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text.toUpperCase(),
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Brand.inkSecondary, letterSpacing: 0.5),
        ),
      );
}

class FigmaSectionHeader extends StatelessWidget {
  const FigmaSectionHeader({super.key, required this.title, this.actionLabel = 'Voir tout', this.onAction});
  final String title;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Brand.inkSecondary)),
        if (onAction != null)
          InkWell(
            onTap: onAction,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(actionLabel, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Brand.inkSecondary)),
                const Icon(Icons.chevron_right_rounded, size: 18, color: Brand.muted),
              ]),
            ),
          ),
      ],
    );
  }
}

/// Graphique spline orange avec aire dégradée (fidèle à la carte Revenu du dashboard Figma).
class FigmaAreaChart extends StatelessWidget {
  const FigmaAreaChart({
    super.key,
    required this.values,
    required this.labels,
    this.height = 120,
    this.highlightIndex,
    this.highlightLabel,
  });
  final List<double> values;
  final List<String> labels;
  final double height;
  final int? highlightIndex;
  final String? highlightLabel;

  @override
  Widget build(BuildContext context) {
    final safeValues = values.isEmpty ? [0.0, 0.0] : (values.length == 1 ? [0.0, values.first] : values);
    final idx = (highlightIndex ?? safeValues.length - 1).clamp(0, safeValues.length - 1);
    return Column(
      children: [
        SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _AreaChartPainter(values: safeValues, highlightIndex: idx),
            child: highlightLabel == null
                ? null
                : Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: Brand.ink, borderRadius: BorderRadius.circular(8)),
                      child: Text(highlightLabel!, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                  ),
          ),
        ),
        if (labels.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final l in labels)
                Text(l, style: const TextStyle(fontSize: 11, color: Brand.hint, fontWeight: FontWeight.w600)),
            ],
          ),
        ],
      ],
    );
  }
}

class _AreaChartPainter extends CustomPainter {
  _AreaChartPainter({required this.values, required this.highlightIndex});
  final List<double> values;
  final int highlightIndex;

  @override
  void paint(Canvas canvas, Size size) {
    final maxVal = values.fold<double>(0, math.max);
    final normMax = maxVal <= 0 ? 1.0 : maxVal * 1.15;
    const topPad = 24.0;
    const botPad = 8.0;
    final usableH = math.max(10.0, size.height - topPad - botPad);

    final pts = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = values.length == 1 ? size.width / 2 : (i / (values.length - 1)) * size.width;
      final y = topPad + usableH * (1 - (values[i] / normMax));
      pts.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final cx = (p0.dx + p1.dx) / 2;
      linePath.cubicTo(cx, p0.dy, cx, p1.dy, p1.dx, p1.dy);
    }

    final areaPath = Path.from(linePath)
      ..lineTo(pts.last.dx, size.height)
      ..lineTo(pts.first.dx, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Brand.primary.withValues(alpha: 0.25), Brand.primary.withValues(alpha: 0.0)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(areaPath, fillPaint);

    final strokePaint = Paint()
      ..color = Brand.primary
      ..strokeWidth = 2.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(linePath, strokePaint);

    final hp = pts[highlightIndex];
    canvas.drawLine(
      Offset(hp.dx, hp.dy),
      Offset(hp.dx, size.height),
      Paint()
        ..color = Brand.primary.withValues(alpha: 0.35)
        ..strokeWidth = 2,
    );
    canvas.drawCircle(hp, 6.5, Paint()..color = Colors.white);
    canvas.drawCircle(
      hp,
      6.5,
      Paint()
        ..color = Brand.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(covariant _AreaChartPainter old) => old.values != values || old.highlightIndex != highlightIndex;
}
