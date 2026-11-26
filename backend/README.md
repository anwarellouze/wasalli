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

Ou avec Docker : `DB_PASSWORD=… DB_ROOT_PASSWORD=… JWT_SECRET=… ADMIN_PASSWORD=… docker compose up --build`

Le profil prod utilise `ddl-auto: validate`. Si la validation échoue au démarrage sur les colonnes d'énumération
(comportement variable selon les versions d'Hibernate), passer temporairement à `none` dans `application-prod.yml`.

## Rôles et préfixes d'API

| Préfixe | Accès | Contenu |
|---|---|---|
| `/api/auth/register`, `/api/auth/login` | public | inscription **client** ; connexion (JWT) |
| `/api/public/**` | public | catalogue, recherche de restaurants, détail, menu, similaires ouverts |
| `/api/client/**` | CLIENT | adresses, devis de panier, commandes, suivi GPS, pourboire, avis, signalement, blocage, fidélité |
| `/api/restaurant/**` | RESTAURANT | profil, horaires, fermetures, menu (catégories/produits/options), commandes, stats, abonnement |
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
- **Paiement** (§21) : carte (passerelle simulée : succès immédiat — point d'intégration marqué dans `OrderService`) ou espèces confirmées à la livraison.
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

Le code de cette version n'a **pas été compilé ni exécuté** dans l'environnement où il a été complété (accès à Maven Central bloqué).
Ont été vérifiés par analyse : cohérence des appels aux repositories, correspondance colonne par colonne entre `docs/schema.mysql.sql` et les entités,
absence d'erreurs de syntaxe (`javac`). Le premier `mvn test` sur votre machine est l'étape de validation :
`PlatformFlowTest` rejoue tout le parcours (commande → livraison → fidélité → pourboire → avis, fermeture, droits par rôle).
