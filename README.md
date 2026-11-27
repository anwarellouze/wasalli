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

1. **Backend** — `cd backend && mvn spring-boot:run` (profil `dev`, base H2, comptes de démonstration créés automatiquement), ou `docker compose up` avec MySQL. Détails dans `backend/README.md`.
2. **Web** — `cd frontend && npm install --legacy-peer-deps && npm start -- admin` (voir `frontend/README.md`).
3. **Mobile** — voir `mobile/README.md` (Flutter : `flutter create`, script de configuration, `flutter run`).

| Rôle | Compte (profil `dev`) |
|---|---|
| Entreprise (admin) | `admin@wasalli.tn` / `Admin123!` |
| Restaurant | `resto@wasalli.tn` / `Demo12345!` |
| Client | `client@wasalli.tn` / `Demo12345!` |
| Livreur | `driver@wasalli.tn` / `Demo12345!` |

## Vérifications actuelles

| Partie | État |
|---|---|
| Web (admin et restaurant) | Les deux builds de production réussissent. L'intégration en direct avec le backend n'a pas été vérifiée. |
| Backend | `mvn -q test` réussit avec la base H2 de test. Le déploiement sur une base MySQL de production reste à vérifier. |
| Flutter (client et livreur) | `flutter analyze` et `flutter test` réussissent pour les deux applications ; les deux APK Android debug se compilent. Les applications n'ont pas été testées sur des appareils physiques. |

La compilation Android du livreur signale un avertissement non bloquant concernant la compatibilité future du plugin `flutter_foreground_task` avec Kotlin intégré.
