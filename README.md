# Wasalli — وصّلي

Plateforme de livraison de repas, réalisée à partir du cahier des charges.

```
wasalli/
├── backend/    API Spring Boot 3 (Java 21), JWT, MySQL (H2 en développement)
├── frontend/   2 applications web Angular 21 : Espace entreprise (admin) + Espace restaurant
├── mobile/     2 applications Flutter : Client + Livreur
└── docs/captures/   Captures des applications web (données fictives)
```

## Ordre de démarrage

1. **Plateforme complète avec Docker** — exécutez `.\run-project.ps1`. Au premier lancement, le script crée `backend/.env` depuis le modèle, l'ouvre pour configuration, puis démarre MySQL, l'API et les deux applications web.
2. **Backend local (H2 et comptes de démonstration)** — dans un terminal, exécutez `.\run-project.ps1 backend`.
3. **Web local** — dans deux terminaux, exécutez `.\run-project.ps1 web-admin` et `.\run-project.ps1 web-restaurant`. Chaque application choisit un port libre à partir de 4200/4201. Les dépendances npm sont installées automatiquement si nécessaire. L'API doit déjà tourner.
4. **Applications mobiles** — démarrez d'abord l'API, puis exécutez `.\run-project.ps1 mobile-devices` pour lister les appareils. Sans `-DeviceId`, `mobile-client` et `mobile-driver` lancent Chrome et Flutter choisit un port libre. Pour une autre cible, utilisez `.\run-project.ps1 mobile-client -DeviceId <id>` ou `.\run-project.ps1 mobile-driver -DeviceId <id>`. Pour un téléphone physique, indiquez l'IP de votre ordinateur avec `-ApiBaseUrl http://192.168.1.20:8080` (remplacez l'adresse par la vôtre).
5. **Commandes Docker utiles** — `.\run-project.ps1 logs`, `.\run-project.ps1 status`, `.\run-project.ps1 down`; reconstruction des images : `.\run-project.ps1 build`.

Les modes backend Docker et local utilisent tous deux le port 8080 par défaut : ne les démarrez pas en même temps. Pour passer de Docker au mode local, exécutez `.\run-project.ps1 down`, puis `.\run-project.ps1 backend`. Pour revenir à Docker, arrêtez le backend local avec `Ctrl+C`, puis exécutez `.\run-project.ps1 up`. Le script signale les ports occupés sans arrêter de processus automatiquement.

Les étapes natives Android/iOS (première création des projets, permissions et cartes) sont détaillées dans [mobile/README.md](./mobile/README.md). Commandes manuelles web dans [frontend/README.md](./frontend/README.md).

Avec Docker, l'espace entreprise et restaurant utilisent 4200/4201 par défaut; si ces ports sont occupés, le script choisit des ports libres et affiche les URLs retenues. L'API reste sur `http://localhost:8080` par défaut. Les applications mobiles restent natives et communiquent avec le port API publié.

Pour créer les comptes de démonstration dans Docker local, définissez `SEED_DEMO_DATA=true` dans `backend/.env`, puis démarrez ou redémarrez l'API. L'option reste désactivée par défaut; ne l'activez pas sur une instance publique.

| Rôle | Profil `dev` | Docker local avec `SEED_DEMO_DATA=true` |
|---|---|---|
| Entreprise (admin) | `admin@wasalli.tn` / `Admin123!` | `admin@wasalli.tn` / mot de passe `ADMIN_PASSWORD` de `backend/.env` |
| Restaurant | `resto@wasalli.tn` / `Demo12345!` | `resto@wasalli.tn` / `Demo12345!` |
| Client | `client@wasalli.tn` / `Demo12345!` | `client@wasalli.tn` / `Demo12345!` |
| Livreur | `driver@wasalli.tn` / `Demo12345!` | `driver@wasalli.tn` / `Demo12345!` |

## Vérifications actuelles

| Partie | État |
|---|---|
| Web (admin et restaurant) | Les deux builds de production réussissent. L'intégration en direct avec le backend n'a pas été vérifiée. |
| Backend | `mvn -q test` réussit avec la base H2 de test. Le déploiement sur une base MySQL de production reste à vérifier. |
| Flutter (client et livreur) | `flutter analyze` et `flutter test` réussissent pour les deux applications ; les deux APK Android debug se compilent. Les applications n'ont pas été testées sur des appareils physiques. |

La compilation Android du livreur signale un avertissement non bloquant concernant la compatibilité future du plugin `flutter_foreground_task` avec Kotlin intégré.
