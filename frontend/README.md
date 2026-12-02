# Wasalli — Applications web (Angular 21)

Deux applications partageant une bibliothèque commune (`shared/` : design system, icônes, client API, authentification).

| Application | Dossier | Utilisateur | Compte de démonstration (backend, profil `dev`) |
|---|---|---|---|
| **Espace entreprise** (admin) | `projects/admin` | Équipe Wasalli | `admin@wasalli.tn` / `Admin123!` |
| **Espace restaurant** | `projects/restaurant` | Restaurateur | `resto@wasalli.tn` / `Demo12345!` |

## Démarrage

```bash
npm install --legacy-peer-deps      # --legacy-peer-deps évite un bug connu d'arborist avec ce workspace
npm start -- admin                  # http://localhost:4200  (proxy /api -> http://localhost:8080)
npm start -- restaurant --port 4201
```

Depuis la racine du dépôt, `.\run-project.ps1 web-admin` et `.\run-project.ps1 web-restaurant` choisissent automatiquement un port libre. Le backend (`../wasalli-backend`) doit tourner sur le port 8080 (voir son README). Le proxy de développement est dans `proxy.conf.json`.

## Production

```bash
npx ng build admin        # -> dist/admin/browser
npx ng build restaurant   # -> dist/restaurant/browser
```

L'URL de l'API est lue **à l'exécution** dans `/config.json` (fichier `projects/<app>/public/config.json`) :
`{ "apiUrl": "/api" }`. Modifiez-le sur le serveur sans recompiler (ex. `https://api.wasalli.tn/api`).
Servez les fichiers avec une réécriture de toutes les routes vers `index.html` (application monopage).

## Contenu

- **Entreprise** : tableau de bord (indicateurs, 7 derniers jours), restaurants (création, fiche, menu, horaires, statut), fermetures, livreurs (création, performance, suspension), clients, commandes (suivi détaillé), paiements, incidents, signalements, récompenses de fidélité, abonnements.
- **Restaurant** : tableau de bord et statut d'ouverture, tableau de commandes en temps réel (acceptation, refus avec motif, préparation, prête ; alerte sonore), menu (catégories, produits, options, disponibilité), codes promotionnels (pourcentage ou montant fixe, date d'expiration et notification intégrée aux clients), horaires hebdomadaires (plusieurs créneaux), fermetures exceptionnelles, statistiques, profil, abonnement.

## Choix techniques

Composants autonomes, signaux, `OnPush`, nouveau contrôle de flux, gabarits stricts, routes chargées à la demande, icônes via `lucide-angular` (paquet marqué obsolète par son auteur mais fonctionnel avec Angular 21 ; à remplacer par `@lucide/angular` lors d'une prochaine montée de version).

Les deux applications compilent sans erreur (`ng build admin`, `ng build restaurant`) et ont été parcourues dans un navigateur avec une API simulée. Elles n'ont **pas** encore été testées contre le vrai backend (le backend n'a pas pu être compilé dans l'environnement de développement : Maven Central y est inaccessible).
