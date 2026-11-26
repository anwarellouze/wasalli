# Wasalli — applications mobiles (Flutter)

```
mobile/
├── packages/wasalli_core/   code partagé : API, modèles, session JWT, thème, écran de connexion, notifications, carte
├── client_app/              application Client
├── driver_app/              application Livreur (GPS toutes les 8 s en service de premier plan)
└── tool/setup_android.py    configure AndroidManifest (permissions, service GPS, clé Maps, minSdk 23)
```

Les applications sont analysées avec Flutter/Dart. Le backend doit être démarré avant les parcours qui appellent l'API.

## Prérequis
Flutter ≥ 3.27 (Dart ≥ 3.6), Android Studio + un émulateur ou un téléphone, backend démarré (`cd backend && mvn spring-boot:run`).

## Installation (PowerShell)
```powershell
cd mobile\client_app
flutter create --platforms=android --org tn.wasalli .
python ..\tool\setup_android.py client_app --maps-key VOTRE_CLE_GOOGLE_MAPS
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080 --dart-define=MAPS_ENABLED=true

cd ..\driver_app
flutter create --platforms=android --org tn.wasalli .
python ..\tool\setup_android.py driver_app --maps-key VOTRE_CLE_GOOGLE_MAPS
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080 --dart-define=MAPS_ENABLED=true
```
- `flutter create .` ne remplace pas `lib/` ni `pubspec.yaml` existants ; si `lib/main.dart` est écrasé par l'exemple, récupérez celui du ZIP.
- Sans clé Google Maps, laissez `MAPS_ENABLED=false` (défaut) : un message remplace la carte, le reste fonctionne.
- Émulateur Android : `10.0.2.2` = votre PC. **Téléphone réel** : mettez l'IP du PC (ex. `http://192.168.1.20:8080`), même Wi-Fi.
- Le trafic HTTP en clair est autorisé (développement uniquement) : à retirer en production, avec HTTPS.

### Exécuter le client dans Chrome

Depuis `mobile\client_app`, lancez `flutter run -d chrome --web-port=4202`. Le navigateur utilise `http://localhost:8080` par défaut, et le backend autorise l'origine de développement `http://localhost:4202` pour les requêtes CORS.

Pour Chrome ou Windows, `localhost` est sélectionné automatiquement. L'émulateur Android utilise `10.0.2.2`. Sur un téléphone Android réel, fournissez l'adresse locale du PC avec `--dart-define=API_BASE_URL=http://<IP_DU_PC>:8080`.

### Localisation
- Android : autorisez la localisation lorsque l’application le demande et activez le GPS de l’appareil.
- iOS client : l’autorisation « Lorsque l’app est active » est déclarée dans `Info.plist`.
- Navigateur : Chrome exige un contexte sécurisé (`https://` ou `localhost`) et l’autorisation de localisation du site. Une adresse LAN servie en HTTP (par exemple `http://192.168.x.x:4202`) ne peut pas accéder au GPS; utilisez l’application Android sur le téléphone ou configurez HTTPS.

## Comptes de démonstration
| Rôle | Compte |
|---|---|
| Client | `client@wasalli.tn` / `Demo12345!` |
| Livreur | `driver@wasalli.tn` / `Demo12345!` |

## Fonctionnalités
**Client** : catalogue et restaurants, menu et options, panier avec devis, adresses, paiement (espèces), points de fidélité et récompenses, suivi de commande sur carte, annulation, avis, pourboire, signalement/blocage d'un livreur, notifications.
**Livreur** : livraisons disponibles, acceptation, étapes de statut, envoi de position GPS en arrière-plan, incidents, navigation, encaissement espèces, gains, notifications.

## Limites connues
Textes en français écrits en dur ; pas de notifications push (actualisation périodique) ; pas de paiement par carte en ligne ; l’application livreur iOS n’est pas encore configurée.
