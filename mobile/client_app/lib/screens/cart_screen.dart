import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';

import '../cart.dart';
import '../widgets/address_dialog.dart';
import 'order_detail_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final _note = TextEditingController();
  final _promotionCodeInput = TextEditingController();
  List<AddressDto> _addresses = [];
  List<RedemptionDto> _redemptions = [];
  int? _addressId;
  int? _redemptionId;
  String? _promotionCode;
  PaymentMethod _payment = PaymentMethod.CASH_ON_DELIVERY;
  QuoteResponse? _quote;
  String? _quoteError;
  String? _error;
  bool _placing = false;
  Timer? _quoteTimer;
  String _lastCartSignature = '';
  late final CartModel _cart;

  @override
  void initState() {
    super.initState();
    _cart = context.read<CartModel>();
    _cart.addListener(_onCartChanged);
    _loadLists();
    _requote();
  }

  @override
  void dispose() {
    _cart.removeListener(_onCartChanged);
    _quoteTimer?.cancel();
    _note.dispose();
    _promotionCodeInput.dispose();
    super.dispose();
  }

  void _onCartChanged() {
    final sig = _cart.lines.map((l) => '${l.id}x${l.quantity}').join('|');
    if (sig != _lastCartSignature) _requote();
  }

  Future<void> _loadLists() async {
    final api = context.read<WasalliApi>();
    try {
      final a = await api.addresses();
      if (mounted) {
        setState(() {
          _addresses = a;
          _addressId ??= a.isEmpty ? null : a.first.id;
        });
      }
    } catch (_) {}
    try {
      final r = await api.redemptions();
      if (mounted) {
        setState(() => _redemptions = r.where((e) => !e.used).toList());
      }
    } catch (_) {}
  }

  void _requote() {
    _lastCartSignature =
        _cart.lines.map((l) => '${l.id}x${l.quantity}').join('|');
    _quoteTimer?.cancel();
    final restaurantId = _cart.restaurantId;
    if (restaurantId == null || _cart.isEmpty) return;
    _quoteTimer = Timer(const Duration(milliseconds: 250), () async {
      try {
        final q = await context.read<WasalliApi>().quote(
              restaurantId,
              _cart.toOrderItems(),
              redemptionId: _redemptionId,
              promotionCode: _promotionCode,
            );
        if (mounted) {
          setState(() {
            _quote = q;
            _quoteError = null;
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _quote = null;
            _quoteError = errorMessage(e);
          });
        }
      }
    });
  }

  void _applyPromotion() {
    final code = _promotionCodeInput.text.trim().toUpperCase();
    if (code.isEmpty) {
      showSnack(context, 'Saisissez un code promotionnel.', error: true);
      return;
    }
    _promotionCodeInput
      ..text = code
      ..selection = TextSelection.collapsed(offset: code.length);
    setState(() {
      _promotionCode = code;
      _quote = null;
      _quoteError = null;
    });
    _requote();
  }

  void _clearPromotion() {
    _promotionCodeInput.clear();
    setState(() {
      _promotionCode = null;
      _quote = null;
      _quoteError = null;
    });
    _requote();
  }

  Future<void> _addAddress() async {
    final input = await askAddress(context);
    if (input == null || !mounted) return;
    try {
      final created = await context.read<WasalliApi>().addAddress(
          label: input.label,
          line: input.line,
          city: input.city,
          lat: input.lat,
          lng: input.lng);
      if (!mounted) return;
      setState(() {
        _addresses = [..._addresses, created];
        _addressId = created.id;
      });
    } catch (e) {
      if (mounted) showSnack(context, errorMessage(e), error: true);
    }
  }

  Future<void> _place() async {
    final restaurantId = _cart.restaurantId;
    final address = _addressId;
    if (restaurantId == null) return;
    if (address == null) {
      setState(
          () => _error = 'Choisissez ou ajoutez une adresse de livraison.');
      return;
    }
    setState(() {
      _placing = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    try {
      final order = await context.read<WasalliApi>().createOrder(
            restaurantId: restaurantId,
            addressId: address,
            paymentMethod: _payment,
            items: _cart.toOrderItems(),
            redemptionId: _redemptionId,
            promotionCode: _promotionCode,
            note: _note.text.trim(),
          );
      _cart.clear();
      // On remplace le panier par le suivi de la commande.
      navigator.pushReplacement(MaterialPageRoute<void>(
          builder: (_) => OrderDetailScreen(orderId: order.id)));
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartModel>();
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    if (cart.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Panier')),
        body: EmptyState(
          icon: Icons.shopping_cart_outlined,
          title: 'Votre panier est vide',
          message: "Ajoutez des plats depuis la page d'un restaurant.",
          actionLabel: 'Parcourir les restaurants',
          onAction: () => Navigator.pop(context),
        ),
      );
    }
    final q = _quote;
    final canPlace = q?.canOrder == true && _addressId != null && !_placing;
    return Scaffold(
      appBar: AppBar(title: const Text('Panier')),
      body: Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Text(cart.restaurantName ?? '',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            for (final line in cart.lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(line.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                              if (line.optionsLabel.isNotEmpty)
                                Text(line.optionsLabel,
                                    style:
                                        TextStyle(color: muted, fontSize: 12)),
                              const SizedBox(height: 2),
                              Text(formatMoney(line.lineTotal),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Brand.primary)),
                            ]),
                      ),
                      QuantityStepper(
                          value: line.quantity,
                          min: 0,
                          onChanged: (v) => cart.setQuantity(line.id, v)),
                    ]),
                  ),
                ),
              ),
            const SizedBox(height: 6),
            SectionCard(
              title: 'Adresse de livraison',
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final a in _addresses)
                      ChoiceRow(
                          title: a.label?.isNotEmpty == true
                              ? a.label!
                              : 'Adresse',
                          subtitle: a.display,
                          selected: _addressId == a.id,
                          onTap: () => setState(() => _addressId = a.id)),
                    TextButton.icon(
                        onPressed: _addAddress,
                        icon: const Icon(Icons.add_location_alt_outlined),
                        label: const Text('Ajouter une adresse')),
                  ]),
            ),
            const SizedBox(height: 10),
            SectionCard(
              title: 'Paiement',
              child: Column(children: [
                ChoiceRow(
                  title: 'Paiement à la livraison',
                  subtitle: 'Espèces remises au livreur',
                  leading:
                      const Icon(Icons.payments_outlined, color: Brand.primary),
                  selected: _payment == PaymentMethod.CASH_ON_DELIVERY,
                  onTap: () =>
                      setState(() => _payment = PaymentMethod.CASH_ON_DELIVERY),
                ),
                const ListTile(
                  enabled: false,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.credit_card_rounded),
                  title: Text('Carte bancaire'),
                  subtitle: Text('Paiement en ligne bientôt disponible'),
                ),
                const SizedBox(height: 4),
                const Banner2(
                    'La commande est actuellement disponible uniquement avec paiement en espèces à la livraison.'),
              ]),
            ),
            if (_redemptions.isNotEmpty) ...[
              const SizedBox(height: 10),
              SectionCard(
                title: 'Récompense fidélité',
                child: Column(children: [
                  ChoiceRow(
                      title: 'Aucune',
                      selected: _redemptionId == null,
                      onTap: () {
                        setState(() => _redemptionId = null);
                        _requote();
                      }),
                  for (final r in _redemptions)
                    ChoiceRow(
                        title: r.reward.name,
                        subtitle: rewardTypeLabel(r.reward.type),
                        selected: _redemptionId == r.id,
                        onTap: () {
                          setState(() => _redemptionId = r.id);
                          _requote();
                        }),
                ]),
              ),
            ],
            const SizedBox(height: 10),
            SectionCard(
              title: 'Code promotionnel',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _promotionCodeInput,
                          textCapitalization: TextCapitalization.characters,
                          autocorrect: false,
                          textInputAction: TextInputAction.done,
                          onChanged: (value) {
                            if (_promotionCode != null &&
                                value.trim().toUpperCase() != _promotionCode) {
                              setState(() {
                                _promotionCode = null;
                                _quote = null;
                                _quoteError = null;
                              });
                              _requote();
                            }
                          },
                          decoration: const InputDecoration(
                            hintText: 'Ex. BIENVENUE10',
                            prefixIcon: Icon(Icons.local_offer_outlined),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: _promotionCode == null
                            ? _applyPromotion
                            : _clearPromotion,
                        child: Text(
                            _promotionCode == null ? 'Appliquer' : 'Retirer'),
                      ),
                    ],
                  ),
                  if (_promotionCode != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Code $_promotionCode appliqué',
                      style: const TextStyle(
                        color: Brand.success,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (_quoteError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        _quoteError!,
                        style:
                            const TextStyle(color: Brand.danger, fontSize: 13),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            TextField(
                controller: _note,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                    labelText:
                        'Instructions pour le restaurant ou le livreur')),
          ]),
        ),
        Material(
          elevation: 8,
          color: Colors.white,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (q != null &&
                        !q.canOrder &&
                        (q.message ?? '').isNotEmpty)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(q.message!,
                              style: const TextStyle(
                                  color: Brand.warningText, fontSize: 13))),
                    if (_error != null)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(_error!,
                              style: const TextStyle(
                                  color: Brand.danger, fontSize: 13))),
                    AmountRow('Sous-total', q?.subtotal ?? cart.subtotal),
                    AmountRow('Livraison', q?.deliveryFee),
                    if ((q?.discount ?? 0) > 0)
                      AmountRow('Réduction', -(q!.discount!)),
                    if (q?.promotionCode != null)
                      Text(
                        'Code promotionnel : ${q!.promotionCode}',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                    AmountRow('Total', q?.total, strong: true),
                    const SizedBox(height: 10),
                    LoadingButton(
                        label: 'Commander',
                        loading: _placing,
                        onPressed: canPlace ? _place : null),
                  ]),
            ),
          ),
        ),
      ]),
    );
  }
}
