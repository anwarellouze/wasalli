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

Si l'API tourne avec Docker, démarrez la pile depuis la racine avec `docker compose --env-file backend/.env -f backend/docker-compose.yml up --build`. Sur l'émulateur Android, configurez l'URL de l'API sur `http://10.0.2.2:8080`; sur un téléphone, utilisez l'adresse IP locale de l'ordinateur.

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

### Icônes Android

Pour générer les icônes Wasalli des deux applications, depuis la racine du dépôt :

```powershell
cd mobile\client_app
flutter test test\generate_wasalli_icons_test.dart
```

### Connexion Google et Facebook

Les deux applications utilisent le même écran de connexion et le même endpoint sécurisé. Google et Meta doivent être configurés dans leurs consoles développeur ; sans identifiants valides, les boutons affichent une erreur de configuration. Ne placez jamais le secret Facebook dans une application mobile : seul le backend le reçoit.

- Google : configurez un client OAuth Web (ID serveur) et un client Android associé au package et au certificat SHA-1. Configurez aussi un client iOS pour chaque bundle ID si vous publiez sur iOS.
- Facebook : activez la permission `email`, puis configurez l'App ID, le Client Token et le secret dans Meta for Developers.
- Le backend reçoit `GOOGLE_OAUTH_CLIENT_ID`, `FACEBOOK_APP_ID` et `FACEBOOK_APP_SECRET` dans son environnement.

Depuis `mobile`, configurez Android pour chaque application :

```powershell
python tool\setup_android.py client_app --facebook-app-id VOTRE_APP_ID --facebook-client-token VOTRE_CLIENT_TOKEN
python tool\setup_android.py driver_app --facebook-app-id VOTRE_APP_ID --facebook-client-token VOTRE_CLIENT_TOKEN
```

Puis fournissez les identifiants publics lors du lancement Flutter :

```powershell
Set-Location client_app
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080 --dart-define=GOOGLE_WEB_CLIENT_ID=VOTRE_CLIENT_ID_WEB --dart-define=FACEBOOK_APP_ID=VOTRE_APP_ID
Set-Location ..\driver_app
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080 --dart-define=GOOGLE_WEB_CLIENT_ID=VOTRE_CLIENT_ID_WEB --dart-define=FACEBOOK_APP_ID=VOTRE_APP_ID
```

Avant de démarrer le backend, définissez dans son environnement `GOOGLE_OAUTH_CLIENT_ID` (le même ID Web), `FACEBOOK_APP_ID` et `FACEBOOK_APP_SECRET`. Sur une base MySQL Wasalli déjà créée, exécutez une fois `backend/docs/migration-social-identities.mysql.sql`, `backend/docs/migration-order-messages.mysql.sql` et `backend/docs/migration-promotions.mysql.sql`. Pour iOS, renseignez dans les réglages de build Xcode `FACEBOOK_APP_ID`, `FACEBOOK_CLIENT_TOKEN`, `GOOGLE_IOS_CLIENT_ID` et `GOOGLE_REVERSED_CLIENT_ID` pour chaque application. Le backend crée automatiquement les nouveaux comptes clients ; la connexion livreur reste réservée aux comptes créés par Wasalli.

### Exécuter le client dans Chrome

Depuis `mobile\client_app`, lancez `flutter run -d chrome`. Flutter choisit automatiquement un port web libre. Le navigateur utilise `http://localhost:8080` par défaut; en développement, le backend autorise les origines locales `localhost` et `127.0.0.1` sur tous les ports.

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
**Client** : catalogue et restaurants, menu et options, panier avec devis et codes promotionnels, adresses, paiement (espèces), points de fidélité et récompenses, suivi de commande sur carte, appel et messagerie avec le livreur pendant la livraison, annulation, avis, pourboire, signalement/blocage d'un livreur, notifications intégrées.
**Livreur** : livraisons disponibles, acceptation, étapes de statut, envoi de position GPS en arrière-plan, incidents, navigation, appel et messagerie avec le client pendant la livraison, encaissement espèces, gains, notifications.

## Limites connues
Textes en français écrits en dur ; pas de notifications push (le chat actualise les messages périodiquement) ; le paiement par carte en ligne reste indisponible jusqu'à l'intégration d'une passerelle sécurisée ; l’application livreur iOS n’est pas encore configurée.
