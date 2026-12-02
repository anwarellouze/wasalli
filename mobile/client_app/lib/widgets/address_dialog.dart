import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wasalli_core/wasalli_core.dart';

class AddressInput {
  AddressInput({this.label, required this.line, this.city, this.lat, this.lng});
  final String? label;
  final String line;
  final String? city;
  final double? lat;
  final double? lng;
}

/// Boîte de dialogue de saisie d'une adresse (avec position GPS facultative).
Future<AddressInput?> askAddress(BuildContext context) {
  return showDialog<AddressInput>(
      context: context, builder: (_) => const _AddressDialog());
}

class _AddressDialog extends StatefulWidget {
  const _AddressDialog();

  @override
  State<_AddressDialog> createState() => _AddressDialogState();
}

class _AddressDialogState extends State<_AddressDialog> {
  final _label = TextEditingController();
  final _line = TextEditingController();
  final _city = TextEditingController();
  double? _lat;
  double? _lng;
  bool _locating = false;
  bool _addressResolved = false;

  @override
  void dispose() {
    _label.dispose();
    _line.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    try {
      final p = await currentPosition();
      if (!mounted) return;
      setState(() {
        _lat = p.latitude;
        _lng = p.longitude;
        _addressResolved = false;
      });
      try {
        final result = await context
            .read<WasalliApi>()
            .reverseGeocodePosition(p.latitude, p.longitude);
        if (!mounted) return;
        setState(() {
          _line.text = result.address;
          if (result.city?.isNotEmpty == true) _city.text = result.city!;
          _addressResolved = true;
        });
        showSnack(context, 'Adresse trouvée automatiquement.');
      } catch (error) {
        if (mounted) showSnack(context, errorMessage(error), error: true);
      }
    } catch (e) {
      if (mounted) showSnack(context, locationErrorMessage(e), error: true);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nouvelle adresse'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: _label,
              decoration:
                  const InputDecoration(labelText: 'Nom (Maison, Bureau…)')),
          const SizedBox(height: 10),
          TextField(
              controller: _line,
              minLines: 2,
              maxLines: 3,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Adresse')),
          const SizedBox(height: 10),
          TextField(
              controller: _city,
              decoration: const InputDecoration(labelText: 'Ville')),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: ActionChip(
              avatar: _locating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(
                      _lat != null
                          ? Icons.check_circle_rounded
                          : Icons.my_location_rounded,
                      size: 18),
              label: Text(_addressResolved
                  ? 'Adresse localisée'
                  : _lat != null
                      ? 'Position enregistrée'
                      : 'Utiliser ma position'),
              onPressed: _locating ? null : _locate,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Votre position est envoyée à OpenStreetMap pour rechercher l’adresse.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const Align(
            alignment: Alignment.centerLeft,
            child: OpenStreetMapAttribution(),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler')),
        TextButton(
          onPressed: _line.text.trim().isEmpty
              ? null
              : () => Navigator.pop(
                  context,
                  AddressInput(
                      label: _label.text.trim(),
                      line: _line.text.trim(),
                      city: _city.text.trim(),
                      lat: _lat,
                      lng: _lng)),
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
