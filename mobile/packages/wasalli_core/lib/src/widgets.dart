import 'dart:async';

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
    final color = light ? Colors.white : Brand.navy;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: Brand.blue, borderRadius: BorderRadius.circular(size * 0.3)),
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
      Tone.neutral => (const Color(0xFFE6ECF5), const Color(0xFF3A4766)),
      Tone.info => (const Color(0xFFDCE5FB), Brand.blueDark),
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
              decoration: const BoxDecoration(color: Color(0xFFDCE5FB), shape: BoxShape.circle),
              child: Icon(icon, size: 34, color: Brand.blue),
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
      color: const Color(0xFFDCE5FB),
      child: Icon(icon, color: Brand.blue.withValues(alpha: 0.6), size: 32),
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
        decoration: BoxDecoration(border: Border.all(color: const Color(0xFFC3CDDD)), borderRadius: BorderRadius.circular(12)),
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
      Tone.info => (const Color(0xFFDCE5FB), Brand.blueDark),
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
        selectedColor: const Color(0xFFDCE5FB),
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
            Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded, color: selected ? Brand.blue : const Color(0xFF8A96B0)),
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
