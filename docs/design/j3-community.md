# DarBikhir — Jalon 3 : DarCommunity et modération (BF05, BF06, BNF12)

## Communautés

La liste est fixe et créée par la migration `V4__communities.sql` : six villes (Casablanca, Rabat, Marrakech, Tanger, Fès, Agadir) et cinq thèmes (colocation, étudiants, droits et contrats, arnaques, déménagement et travaux). Une communauté s'ajoute par une nouvelle migration.

## États d'un contenu

```mermaid
stateDiagram-v2
    [*] --> Visible: publication
    Visible --> Masqué: décision d'un administrateur
    Visible --> Supprimé: suppression par l'auteur
    Masqué --> Supprimé: suppression par l'auteur
```

```mermaid
stateDiagram-v2
    [*] --> OPEN: signalement
    OPEN --> DISMISSED: classé sans suite, avec motif
    OPEN --> UPHELD: contenu masqué, avec motif
```

## Règles

| Sujet | Règle |
|---|---|
| Lecture | Communautés, publications et commentaires sont lisibles sans compte |
| Écriture | Compte actif obligatoire ; modifier ou supprimer le contenu d'un autre répond `404` |
| Réponses | Un seul niveau : on ne répond pas à une réponse |
| Votes | Un vote par membre et par contenu (clé primaire), pour ou contre, modifiable et annulable ; pas de vote sur son propre contenu |
| Signalement | Publication, commentaire ou annonce visible, avec un motif ; précision obligatoire pour « Autre » |
| Unicité | Un seul signalement ouvert par membre et par contenu, sinon `409` ; pas de signalement de son propre contenu |
| Décision | Réservée à `ADMIN`, avec un motif écrit ; elle règle tous les signalements ouverts du même contenu |
| Contenu masqué | Répond `404` à tous sauf à son auteur, qui voit le motif ; il peut le supprimer mais plus le modifier |
| Annonce masquée | Quitte la recherche et les favoris ; son propriétaire ne peut plus la publier (`422`) |
| Compte suspendu | Ses publications et commentaires disparaissent, puis reviennent à la réactivation |
| Commentaire retiré avec réponses | Remplacé par une mention neutre, pour ne pas perdre les réponses des autres membres |
| Fréquence | Par membre et par heure : 5 publications, 30 commentaires, 10 signalements, sinon `429` |

Un contenu masqué ne peut pas être rétabli dans cette version.

## API

| Méthode | Route | Accès |
|---|---|---|
| `GET` | `/api/v1/communities`, `/api/v1/communities/{slug}` | Public |
| `GET` | `/api/v1/communities/{slug}/posts?sort=NEWEST\|TOP` | Public |
| `POST` | `/api/v1/communities/{slug}/posts` | Compte actif |
| `GET` | `/api/v1/posts/{id}` | Public |
| `PUT` / `DELETE` | `/api/v1/posts/{id}` | Auteur |
| `PUT` / `DELETE` | `/api/v1/posts/{id}/vote` | Compte actif |
| `GET` | `/api/v1/posts/{id}/comments?sort=NEWEST\|TOP` | Public |
| `POST` | `/api/v1/posts/{id}/comments` | Compte actif |
| `PUT` / `DELETE` | `/api/v1/comments/{id}` | Auteur |
| `PUT` / `DELETE` | `/api/v1/comments/{id}/vote` | Compte actif |
| `POST` | `/api/v1/reports` | Compte actif |
| `GET` | `/api/v1/admin/reports` | `ADMIN` |
| `POST` | `/api/v1/admin/reports/{id}/decision` | `ADMIN` |

## Choix techniques

- **Votes simultanés** : le contenu voté est verrouillé pendant l'opération et son score est recalculé à partir des votes. Deux appareils qui votent en même temps ne peuvent ni créer deux votes ni fausser le score.
- **Un seul signalement ouvert** : la colonne `open_key` (contenu et membre) est unique et vidée à la décision. PostgreSQL et H2 acceptent plusieurs valeurs nulles, ce qui évite un index partiel que H2 ne connaît pas.
- **Deux administrateurs en même temps** : la décision ne modifie que les signalements encore ouverts. Le second reçoit `409`.
- **Modifications concurrentes** : seules les colonnes modifiées sont enregistrées (`@DynamicUpdate`). Une modification de l'auteur n'annule donc pas un masquage simultané.
- **Limite de fréquence** : compteur en mémoire sur une heure glissante, suffisant pour une seule instance. Il est remis à zéro au redémarrage. Avec plusieurs instances, il faudrait un stockage partagé.
- **Audit** : chaque signalement et chaque décision produit une ligne `SECURITY_AUDIT` avec les identifiants, sans le texte du contenu ni du motif.

## Écrans Flutter

| Écran | Route | Accès |
|---|---|---|
| Communautés (onglet) | `/community` | Public |
| Publications d'une communauté | `/community/:slug` | Public |
| Publication, commentaires et votes | `/posts/:id` | Public |
| Rédaction et modification | `/community/:slug/new`, `/posts/:id/edit` | Connecté |
| Signalement (boîte de dialogue) | depuis une publication, un commentaire ou une annonce | Connecté |
| Modération | `/moderation`, depuis le profil | `ADMIN` |

La barre de navigation compte cinq onglets au maximum : Explorer, Communauté, Favoris, Annonces, Profil.
