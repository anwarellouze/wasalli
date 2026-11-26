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

## Ce qui a été vérifié, et ce qui ne l'a pas été

| Partie | État |
|---|---|
| Web (2 apps) | Compile sans erreur ; parcourue dans un navigateur avec une API simulée (captures dans `docs/captures`). **Non testée contre le vrai backend.** |
| Backend | Écrit avec tests unitaires et d'intégration, mais **non compilé ni testé** dans l'environnement de développement (Maven Central inaccessible). Vérifications statiques seulement. |
| Flutter (2 apps) | **Non compilé ni analysé** (SDK Flutter et pub.dev inaccessibles). Vérifications statiques seulement (imports, équilibre des blocs) ; prévoir de petites corrections au premier `flutter analyze`. |

Premier réflexe conseillé : `mvn test` dans `backend/`, puis lancer le backend et les apps web ensemble — c'est là que les éventuels écarts de contrat apparaîtront en premier.
