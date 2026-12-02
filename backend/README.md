# Wasalli — Backend (API REST)

Backend centralisé de la plateforme de livraison de repas (cahier des charges « Plateforme intelligente de livraison de repas »).
Java 21 · Spring Boot 3.3 · Spring Security + JWT · Spring Data JPA · MySQL (prod) / H2 (dev).

## Démarrage rapide (dev, sans prérequis)

```bash
mvn spring-boot:run          # profil dev : H2 en mémoire + données de démonstration
mvn test                     # tests unitaires + parcours complet de bout en bout
```

Comptes de démonstration (profil dev uniquement) :

| Rôle | Email | Mot de passe |
|---|---|---|
| ADMIN | admin@wasalli.tn | Admin123! |
| RESTAURANT | resto@wasalli.tn | Demo12345! |
| CLIENT | client@wasalli.tn | Demo12345! |
| DRIVER | driver@wasalli.tn | Demo12345! |

Le restaurant de démo (« Fouchy Food ») est ouvert 11:00–23:00 et possède un abonnement actif.

## Production (MySQL)

1. Créer la base et charger le schéma : `mysql -u root -p wasalli < docs/schema.mysql.sql`
2. Variables obligatoires : `DB_URL`, `DB_USER`, `DB_PASSWORD`, `JWT_SECRET` (≥ 32 caractères), `ADMIN_PASSWORD`
3. `SPRING_PROFILES_ACTIVE=prod java -jar target/wasalli-backend-1.0.0.jar`

Pour une base existante, appliquez `docs/migration-promotions.mysql.sql` une fois avant le redémarrage de l'API.

## Démarrage de toute la plateforme avec Docker

Depuis la racine du dépôt, copiez le fichier d'exemple puis remplacez ses valeurs par des secrets propres à votre environnement :

```powershell
Copy-Item backend\.env.example backend\.env
# Modifiez backend\.env : mots de passe et JWT_SECRET aléatoires (32 caractères minimum)
docker compose --env-file backend/.env -f backend/docker-compose.yml up --build
```

Le Compose démarre MySQL, l'API, l'espace entreprise et l'espace restaurant. `.\run-project.ps1 up` choisit des ports web libres si 4200/4201 sont occupés et affiche les URLs retenues. Si vous lancez `docker compose` directement, définissez `ADMIN_WEB_PORT` et `RESTAURANT_WEB_PORT` dans `backend/.env` lorsqu'un port par défaut est occupé. Par défaut :

- Espace entreprise : http://localhost:4200
- Espace restaurant : http://localhost:4201
- API : http://localhost:8080

Les clients web passent par le proxy Nginx vers l'API Docker. Les applications mobiles ne sont pas exécutées dans Docker : elles peuvent joindre l'API publiée sur le port 8080 (sur un appareil physique, utilisez l'adresse IP de l'ordinateur).
Le schéma MySQL est chargé uniquement lors de l'initialisation d'un volume vierge. Pour une base déjà créée, appliquez les migrations documentées séparément avant le démarrage.
La localisation d'adresse est demandée uniquement après action de l'utilisateur. L'API envoie les coordonnées à Nominatim/OpenStreetMap, met en cache les résultats et limite les requêtes à une par seconde. Le fournisseur compatible peut être remplacé via `NOMINATIM_BASE_URL`.

Pour activer les comptes de démonstration dans Docker local, ajoutez `SEED_DEMO_DATA=true` à `backend/.env`, puis démarrez ou redémarrez l'API. Les comptes créés sont :

| Rôle | E-mail | Mot de passe |
|---|---|---|
| Admin | `admin@wasalli.tn` | Valeur de `ADMIN_PASSWORD` dans `backend/.env` |
| Restaurant | `resto@wasalli.tn` | `Demo12345!` |
| Client | `client@wasalli.tn` | `Demo12345!` |
| Livreur | `driver@wasalli.tn` | `Demo12345!` |

Le seed ajoute aussi le restaurant fictif Fouchy Food. N'activez pas cette option sur une instance publique.

Le profil prod utilise `ddl-auto: validate`. `SEED_DEMO_DATA` est désactivé par défaut; l'admin est créé uniquement si son compte n'existe pas déjà, donc changer `ADMIN_PASSWORD` ne réinitialise pas un compte existant.

## Rôles et préfixes d'API

| Préfixe | Accès | Contenu |
|---|---|---|
| `/api/auth/register`, `/api/auth/login` | public | inscription **client** ; connexion (JWT) |
| `/api/public/**` | public | catalogue, recherche de restaurants, détail, menu, similaires ouverts |
| `/api/client/**` | CLIENT | adresses, devis de panier, codes promotionnels, commandes, suivi GPS, pourboire, avis, signalement, blocage, fidélité |
| `/api/restaurant/**` | RESTAURANT | profil, horaires, fermetures, menu (catégories/produits/options), promotions, commandes, stats, abonnement |
| `/api/driver/**` | DRIVER | livraisons disponibles, acceptation, statuts, position GPS, incidents, historique, revenus |
| `/api/admin/**` | ADMIN | clients, livreurs, restaurants, commandes, paiements, incidents, signalements, récompenses, abonnements, stats |
| `/api/notifications`, `/api/me` | connecté | notifications, profil |

Recherche : `GET /api/public/restaurants?q=burger&type=Pizzeria&cuisine=Tunisienne&specialty=Makloub&availability=OPEN|LATER|CLOSED&lat=..&lng=..`
(par nom, type, cuisine, spécialité ou plat ; les restaurants ouverts sont renvoyés en premier).

## Règles métier implémentées

- **Ouverture** (§8–11) : calculée à la volée = compte actif + fermeture exceptionnelle + horaires hebdomadaires (plages passant minuit).
  États `OPEN` / `CLOSED` / `TEMPORARILY_CLOSED`, avec heure de réouverture. Commander n'est possible que si `OPEN` **et** abonnement actif.
- **Fermeture** (§9, §12) : immédiate ou programmée. Refusée tant que des commandes `PENDING` existent ; les commandes déjà acceptées continuent ;
  l'admin est notifié.
- **Commande** (§16) : `PENDING → ACCEPTED → PREPARING → READY → ASSIGNED → PICKED_UP → ON_DELIVERY → DELIVERED`, plus `REJECTED` / `CANCELLED`.
  Transitions validées côté serveur et verrou en base (pas de double acceptation d'une livraison).
- **Prix** : recalculés côté serveur (options obligatoires/uniques vérifiées), jamais pris du client.
- **Promotions** : chaque restaurant crée des codes uniques, en pourcentage ou montant fixe, avec expiration. Le serveur vérifie le code pour le devis et à la commande; une promotion active est annoncée dans les notifications intégrées à tous les clients actifs.
- **Paiement** (§21) : espèces confirmées à la livraison ; le paiement par carte reste indisponible tant qu'une passerelle sécurisée n'est pas intégrée.
  Remboursement automatique si refus/annulation d'une commande payée.
- **GPS** (§19) : position enregistrée par le livreur ; le client ne la voit que pendant la livraison active ; distance restante (haversine) et ETA à 25 km/h.
- **Retards** (§20) : incident livreur → notification client + notification admin.
- **Fidélité** (§23–24) : 1 DT de sous-total (après réduction) = 1 point à la livraison ; échange de points contre récompense, utilisable sur une commande.
- **Signalement / blocage** (§26–27) : un client bloqué ne voit plus la livraison pour ce livreur ; aucune sanction automatique.
- **Sécurité** (§41) : BCrypt, JWT, rôles, compte relu en base à chaque requête (un livreur suspendu perd l'accès immédiatement), validation des entrées.

## Limites connues (volontaires ou à venir)

- Redis (présent dans l'architecture du cahier des charges) n'est pas utilisé : la recherche filtre en mémoire, suffisant pour quelques centaines de restaurants.
- Notifications enregistrées en base uniquement ; le push (FCM) se branche dans `NotificationService`.
- Suivi GPS par interrogation périodique (pas de WebSocket).
- Pas de limitation de débit sur la connexion.
- Restaurants et livreurs sont créés par l'entreprise (§34, §32) ; seule l'inscription client est publique.

## État de vérification

`mvn -q test` réussit avec H2, y compris le parcours des promotions (création restaurant, code expiré/désactivé, réduction calculée au serveur, commande et notification client). Le schéma complet et la migration promotion doivent encore être appliqués à une base MySQL réelle avant le déploiement.
