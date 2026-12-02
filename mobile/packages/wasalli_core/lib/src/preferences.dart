import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SavedCard {
  SavedCard({
    required this.id,
    required this.brand,
    required this.holderName,
    required this.last4,
    required this.expiry,
  });
  final String id;
  final String brand;
  final String holderName;
  final String last4;
  final String expiry;

  Map<String, dynamic> toJson() => {
        'id': id,
        'brand': brand,
        'holderName': holderName,
        'last4': last4,
        'expiry': expiry,
      };

  factory SavedCard.fromJson(Map<String, dynamic> j) => SavedCard(
        id: (j['id'] ?? '') as String,
        brand: (j['brand'] ?? 'Visa') as String,
        holderName: (j['holderName'] ?? '') as String,
        last4: (j['last4'] ?? '0000') as String,
        expiry: (j['expiry'] ?? '') as String,
      );
}

/// Préférences locales persistantes par application (onboarding, favoris, cartes enregistrées, mots-clés récents).
class AppPreferences extends ChangeNotifier {
  AppPreferences({required this.namespace});
  final String namespace;
  static const _storage = FlutterSecureStorage();

  bool _loaded = false;
  bool onboardingDone = false;
  bool locationPromptDone = false;
  bool pushNotifications = true;
  bool promoAlerts = true;
  String? rememberedEmail;
  List<String> recentKeywords = ['Burger', 'Pizza', 'Sandwich', 'Tacos'];
  Set<int> favoriteRestaurantIds = {};
  Set<int> favoriteDishIds = {};
  List<SavedCard> savedCards = [];

  bool get isLoaded => _loaded;
  String get _key => 'wasalli.prefs.$namespace';

  Future<void> load() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw != null && raw.isNotEmpty) {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        onboardingDone = (j['onboardingDone'] ?? false) as bool;
        locationPromptDone = (j['locationPromptDone'] ?? false) as bool;
        pushNotifications = (j['pushNotifications'] ?? true) as bool;
        promoAlerts = (j['promoAlerts'] ?? true) as bool;
        rememberedEmail = j['rememberedEmail'] as String?;
        if (j['recentKeywords'] is List) {
          recentKeywords = (j['recentKeywords'] as List).cast<String>();
        }
        if (j['favoriteRestaurantIds'] is List) {
          favoriteRestaurantIds = (j['favoriteRestaurantIds'] as List).map((e) => (e as num).toInt()).toSet();
        }
        if (j['favoriteDishIds'] is List) {
          favoriteDishIds = (j['favoriteDishIds'] as List).map((e) => (e as num).toInt()).toSet();
        }
        if (j['savedCards'] is List) {
          savedCards = (j['savedCards'] as List).map((e) => SavedCard.fromJson(e as Map<String, dynamic>)).toList();
        }
      }
    } catch (_) {}
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      await _storage.write(
        key: _key,
        value: jsonEncode({
          'onboardingDone': onboardingDone,
          'locationPromptDone': locationPromptDone,
          'pushNotifications': pushNotifications,
          'promoAlerts': promoAlerts,
          'rememberedEmail': rememberedEmail,
          'recentKeywords': recentKeywords,
          'favoriteRestaurantIds': favoriteRestaurantIds.toList(),
          'favoriteDishIds': favoriteDishIds.toList(),
          'savedCards': savedCards.map((c) => c.toJson()).toList(),
        }),
      );
    } catch (_) {}
  }

  Future<void> markOnboardingDone() async {
    onboardingDone = true;
    notifyListeners();
    await _save();
  }

  Future<void> markLocationPromptDone() async {
    locationPromptDone = true;
    notifyListeners();
    await _save();
  }

  Future<void> setRememberedEmail(String? email) async {
    rememberedEmail = email;
    notifyListeners();
    await _save();
  }

  Future<void> setNotificationPrefs({bool? push, bool? promo}) async {
    if (push != null) pushNotifications = push;
    if (promo != null) promoAlerts = promo;
    notifyListeners();
    await _save();
  }

  Future<void> addRecentKeyword(String word) async {
    final w = word.trim();
    if (w.isEmpty) return;
    recentKeywords = [w, ...recentKeywords.where((e) => e.toLowerCase() != w.toLowerCase())].take(8).toList();
    notifyListeners();
    await _save();
  }

  Future<void> removeRecentKeyword(String word) async {
    recentKeywords = recentKeywords.where((e) => e != word).toList();
    notifyListeners();
    await _save();
  }

  bool isFavoriteRestaurant(int id) => favoriteRestaurantIds.contains(id);
  bool isFavoriteDish(int id) => favoriteDishIds.contains(id);

  Future<void> toggleFavoriteRestaurant(int id) async {
    if (favoriteRestaurantIds.contains(id)) {
      favoriteRestaurantIds = {...favoriteRestaurantIds}..remove(id);
    } else {
      favoriteRestaurantIds = {...favoriteRestaurantIds, id};
    }
    notifyListeners();
    await _save();
  }

  Future<void> toggleFavoriteDish(int id) async {
    if (favoriteDishIds.contains(id)) {
      favoriteDishIds = {...favoriteDishIds}..remove(id);
    } else {
      favoriteDishIds = {...favoriteDishIds, id};
    }
    notifyListeners();
    await _save();
  }

  Future<void> addCard(SavedCard card) async {
    savedCards = [card, ...savedCards];
    notifyListeners();
    await _save();
  }

  Future<void> removeCard(String id) async {
    savedCards = savedCards.where((c) => c.id != id).toList();
    notifyListeners();
    await _save();
  }
}
