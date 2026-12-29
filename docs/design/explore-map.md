# DarBikhir — Carte « Explorer »

Premier écran après la connexion : les annonces sur une carte sombre, avec un panneau pour chercher, comparer et agir. Il réutilise les annonces (J2), les offres, visites et messages (J4), les pages des semsars (J5) et DarAI (J6). La liste reste disponible sur `/listings`.

Branche `feat/explore-map`, empilée sur `feat/j6-ai-staging` : elle se fusionne après J5 et J6.

## Écran

```text
[Menu !]                         [Liste]
            ┌ Maârif · 12 offres > ┐
   (4 500 DH)        📍      (3 200 DH)
                   450 m
© Contributeurs OpenStreetMap      [GPS]
┌ Essayez DarAI            [Lancer]  x ┐
├──────────── ▬▬ ──────────────────────┤
│ Où et pour combien ?                 │
│ quartiers récents et suggérés        │
│ [ Longue durée ] [ Courte durée    ] │
│ [              ] [ Coloc ][ Studio ] │
│ offres de la zone, puis aux alentours│
└──────────────────────────────────────┘
```

| Élément | Comportement |
|---|---|
| Panneau | Trois hauteurs : 22 %, 48 % (au départ) et 90 %. Se tire au doigt ou à la souris ; un appui sur la poignée change la hauteur |
| Repère | Fixé au centre de la zone. Il suit la carte quand on la déplace ; la molette zoome sans le bouger. La pastille donne la distance depuis le membre, sinon le rayon |
| Recherche automatique | 400 ms après l'arrêt de la carte. Une nouvelle recherche annule la précédente (`CancelToken`) et une réponse tardive est ignorée |
| Zoom arrière | Quand la carte montre plus de 1,5 fois le rayon, toute la partie visible est cherchée (« Zone visible ») |
| Prix | Plein : dans la zone. Contour discret : aux alentours. Clair : sélectionné. Coche : semsar vérifié. Les prix trop proches sont regroupés |
| Aperçu | Photo, prix, distance, caractéristiques, favori, « Voir l'offre », « Proposer un prix », visite, message et « Itinéraire ». L'offre, la visite et le message sont absents sur sa propre annonce |
| Itinéraire | Bouton sur l'aperçu d'une offre, et sur la carte dès qu'un lieu est choisi. Trace la route depuis le membre, en voiture ou à pied, avec la durée (sans le trafic) et la distance. Se ferme avec sa croix, en choisissant une autre offre ou un autre lieu, et à la déconnexion |
| Choix du lieu | Formulaire d'annonce : la carte bouge sous un repère fixe. On peut chercher un quartier ou utiliser sa position. « Choisir ce lieu » reste inactif tant que rien n'a été choisi |
| Barre d'état | Heure et icônes claires sur la carte, foncées sur les écrans clairs |
| Menu | Mêmes droits que les écrans : Modération pour un administrateur, Espace pro pour un semsar, Mes annonces pour un propriétaire ou un semsar |
| Panne | Les prix déjà affichés restent, avec « Réessayer » |

Couleurs dans `explore_theme.dart` ; un test vérifie que chaque texte a un contraste d'au moins 4,5 (WCAG AA).

## Règles

| Sujet | Règle |
|---|---|
| Position d'une annonce | Choisie sur la carte par le propriétaire, obligatoire à la création et à la modification. Arrondie à trois décimales (environ 100 m) par l'application puis par le serveur : le lieu exact n'est ni enregistré ni publié. L'adresse privée n'est jamais utilisée |
| Annonces plus anciennes | Gardent leur position estimée : centre du quartier, décalé d'au plus 250 m (1,5 km si seule la ville est connue). Le formulaire demande le lieu à la prochaine modification |
| Lieu inconnu | Une annonce dont la ville n'est pas dans `geo/places.txt` est sur la carte si son propriétaire a choisi le lieu. Sinon, elle reste seulement dans la liste |
| Visibilité | Identique à la recherche J2 : publiée, non masquée, propriétaire actif |
| Aux alentours | Mêmes critères, budget compris, jusqu'au double du rayon (5 km de plus au minimum), 20 annonces au plus |
| Position du membre | Demandée à l'ouverture, puis quand le membre touche un bouton qui en a besoin. Facultative, jamais enregistrée. Arrondie à environ 100 m avant l'envoi à l'API ou au serveur d'itinéraires |
| Sans position | Centre de Casablanca et bouton « Choisir un quartier » |
| Déconnexion | Efface filtres, sélection, position et lieux récents |
| Compte suspendu | Arrive sur son profil, qui explique son état |
| DarAI | La phrase passe par `/api/v1/ai/search`. Le quartier compris déplace la carte ; les autres critères filtrent. « b 3500 » est compris comme un prix, même sans « dh ». Si le lieu est inconnu et que rien d'autre n'est compris, un message le dit et la carte ne bouge pas. Réservé aux membres |

## API

| Méthode | Route | Accès | Description |
|---|---|---|---|
| `GET` | `/api/v1/listings/explore` | Public | Cercle (`lat`, `lng`, `radiusKm` de 0,2 à 50) ou rectangle (`minLat`, `maxLat`, `minLng`, `maxLng`, avec `anchorLat` et `anchorLng` pour les distances), plus les critères de J2. Retourne `primaryOffers`, `nearbyOffers`, `totalInZone` et `suggestedZoneName` |
| `GET` | `/api/v1/listings/explore/zones` | Public | Lieux connus, avec le nombre d'annonces et le loyer mensuel le plus bas |

PostGIS n'est pas dans l'image `postgres:16-alpine` et H2 ne le connaît pas. La recherche utilise donc un rectangle indexé, puis la formule de Haversine : c'est suffisant à l'échelle d'une ville.

## Fournisseurs

| Donnée | Source | À savoir |
|---|---|---|
| Fond de carte | `tile.openstreetmap.org`, sans clé, assombri par l'application | Serveur bénévole réservé à un usage léger. Il voit l'adresse IP et la zone regardée. Modifiable avec `MAP_TILE_URL`, `MAP_TILE_DARKEN` et `MAP_ATTRIBUTION`. CARTO Dark Matter a été écarté : ses images portent maintenant la mention « API key required » |
| Itinéraires | `routing.openstreetmap.de` (OSRM, géré par FOSSGIS), sans clé | Serveur bénévole réservé à un usage léger. Il reçoit le départ arrondi, l'arrivée et l'adresse IP, jamais le compte ni le jeton, et seulement quand le membre touche « Itinéraire ». Modifiable avec `ROUTE_URL` et `ROUTE_ATTRIBUTION` |
| Lieux (`geo/places.txt`) | OpenStreetMap, licence ODbL | La mention d'OpenStreetMap reste visible sur la carte |

Avant la mise en ligne, il faut choisir un serveur de cartes et un serveur d'itinéraires adaptés au trafic et mentionner la géolocalisation dans la politique de confidentialité (loi 09-08).
