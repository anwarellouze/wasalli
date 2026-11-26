import 'package:flutter/material.dart';
import 'package:wasalli_core/wasalli_core.dart';

import '../cart.dart';

/// Personnalisation d'un produit (options obligatoires / multiples, quantité). Renvoie la [CartLine] choisie.
class ProductSheet extends StatefulWidget {
  const ProductSheet({super.key, required this.product, required this.canOrder});
  final ProductDto product;
  final bool canOrder;

  @override
  State<ProductSheet> createState() => _ProductSheetState();
}

class _ProductSheetState extends State<ProductSheet> {
  int _quantity = 1;
  final Map<int, Set<int>> _picked = {};

  bool _valid(OptionGroupDto g) => !g.required || (_picked[g.id]?.isNotEmpty ?? false);

  double get _extras => widget.product.options.fold(0.0, (sum, g) {
        final chosen = _picked[g.id] ?? const <int>{};
        return sum + g.values.where((v) => chosen.contains(v.id)).fold(0.0, (s, v) => s + v.extraPrice);
      });

  void _toggle(OptionGroupDto g, OptionValueDto v) {
    setState(() {
      final current = {...(_picked[g.id] ?? <int>{})};
      if (g.multiple) {
        current.contains(v.id) ? current.remove(v.id) : current.add(v.id);
        _picked[g.id] = current;
      } else if (current.contains(v.id) && !g.required) {
        _picked[g.id] = <int>{};
      } else {
        _picked[g.id] = {v.id};
      }
    });
  }

  void _submit() {
    final p = widget.product;
    final ids = <int>[];
    final names = <String>[];
    for (final g in p.options) {
      for (final v in g.values) {
        if (_picked[g.id]?.contains(v.id) ?? false) {
          ids.add(v.id);
          names.add(v.name);
        }
      }
    }
    Navigator.pop(
      context,
      CartLine(
        id: CartModel.lineId(p.id, ids),
        productId: p.id,
        name: p.name,
        unitPrice: p.price + _extras,
        quantity: _quantity,
        optionValueIds: ids,
        optionsLabel: names.join(', '),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final allValid = p.options.every(_valid);
    final unit = p.price + _extras;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              RemoteImage(url: p.imageUrl, height: 160, width: double.infinity, radius: 16),
              const SizedBox(height: 12),
              Text(p.name, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              if (p.description != null && p.description!.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(p.description!, style: TextStyle(color: muted))),
              for (final g in p.options) ...[
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(child: Text(g.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                  Text(g.required ? 'Obligatoire' : 'Facultatif',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: g.required && !_valid(g) ? Brand.danger : muted)),
                ]),
                Text(g.multiple ? 'Plusieurs choix possibles' : 'Un seul choix', style: TextStyle(color: muted, fontSize: 12)),
                for (final v in g.values)
                  g.multiple
                      ? InkWell(
                          onTap: () => _toggle(g, v),
                          child: Row(children: [
                            IgnorePointer(child: Checkbox(value: _picked[g.id]?.contains(v.id) ?? false, onChanged: (_) {})),
                            Expanded(child: Text(v.name)),
                            if (v.extraPrice > 0) Text('+${formatMoney(v.extraPrice)}', style: TextStyle(color: muted)),
                          ]),
                        )
                      : ChoiceRow(
                          title: v.name,
                          selected: _picked[g.id]?.contains(v.id) ?? false,
                          onTap: () => _toggle(g, v),
                          trailing: v.extraPrice > 0 ? Text('+${formatMoney(v.extraPrice)}', style: TextStyle(color: muted)) : null,
                        ),
              ],
            ]),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(children: [
              QuantityStepper(value: _quantity, onChanged: (q) => setState(() => _quantity = q)),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: widget.canOrder && allValid ? _submit : null,
                  child: Text(widget.canOrder ? 'Ajouter · ${formatMoney(unit * _quantity)}' : 'Restaurant fermé'),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
