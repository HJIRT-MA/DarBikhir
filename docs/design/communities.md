# DarBikhir — Communautés (branche `feat/communities`)

Ce document complète [`j3-community.md`](j3-community.md) et le remplace sur trois points : la liste des communautés n'est plus fixe, les réponses ont plusieurs niveaux et chaque communauté peut avoir ses propres modérateurs.

## Données

| Migration | Contenu |
|---|---|
| `V15__community_members.sql` | Quartiers, règles, membres, exclusions, blocages entre membres ; huit nouvelles communautés |
| `V16__post_details.sql` | Étiquette, lien, annonce jointe, photos, épinglage, fermeture, tendance, texte de recherche, enregistrements |
| `V17__nested_comments.sql` | Profondeur et racine de chaque commentaire |

Aucune donnée n'est supprimée : les communautés, publications, commentaires et votes existants sont gardés, et l'auteur d'une publication devient membre de sa communauté.

## Rôles

| Rôle | Peut |
|---|---|
| Visiteur | Lire, chercher, voir les profils |
| Membre | Rejoindre, publier, commenter, voter, enregistrer, signaler, bloquer, créer une communauté |
| Modérateur d'une communauté | Dans sa communauté seulement : retirer et rétablir, épingler, fermer les commentaires, exclure, traiter les signalements, modifier la description et les règles, nommer un modérateur |
| Créateur | Est le premier modérateur ; seul à pouvoir retirer le rôle à un autre modérateur |
| Administrateur | Tout cela dans toutes les communautés, et la file de signalements de la plateforme |

Le serveur vérifie le rôle à chaque requête. Cacher un bouton dans l'application n'est qu'un confort.

## Règles

| Sujet | Règle |
|---|---|
| Création | Ville, quartier ou thème ; nom de 3 à 60 caractères, unique sans tenir compte des majuscules, des accents ni de la ponctuation (`409`). L'application montre d'abord les communautés proches |
| Participation | Il n'est pas nécessaire de rejoindre une communauté pour y publier. La rejoindre remplit le fil d'accueil |
| Publication | Titre, texte, 6 photos au maximum, un lien `http` ou `https`, une étiquette, une annonce en ligne |
| Lien | L'adresse complète est montrée avec un avertissement, et l'application la copie sans l'ouvrir |
| Réponses | Dix niveaux sous le premier commentaire ; chaque branche se replie. Un commentaire supprimé laisse ses réponses visibles |
| Votes | Un seul par membre et par contenu, garanti par la clé primaire ; modifiable et annulable |
| Tri | Tendances (score et fraîcheur), Récents, Mieux notés (jour, semaine, mois, toujours) |
| Épinglage | Trois publications au maximum, en tête de leur communauté |
| Exclusion | Le membre lit toujours mais ne publie, ne commente et ne vote plus dans la communauté |
| Blocage | On ne voit plus les contenus du membre bloqué, et il ne peut plus répondre à nos contenus |
| Signalements | Un modérateur ne juge pas son propre contenu, ne voit pas qui a signalé et ne peut pas classer une fraude : seul un administrateur le peut |
| Karma | Somme des votes reçus par les publications et les commentaires visibles |
| Notifications | L'auteur est prévenu d'un commentaire sur sa publication ou d'une réponse à son commentaire |
| Fréquence | Par membre et par heure : 5 publications, 30 commentaires, 10 signalements, 40 photos, 300 votes, 3 communautés (`429`) |

## Choix techniques

- **Tendances** : la valeur est calculée à l'écriture (logarithme du score plus l'âge) et enregistrée avec la publication. Le tri est donc un simple index, sans calcul périodique.
- **Fil de commentaires** : la pagination se fait sur les premiers commentaires ; toutes les réponses d'une page sont lues en une requête grâce à la racine enregistrée.
- **Textes** : ils sont nettoyés à l'écriture (caractères invisibles et de contrôle) et toujours affichés comme du texte, jamais comme du HTML.
- **Lien partagé** : l'application retient la page demandée pendant la lecture de la session, puis l'ouvre. L'adresse vient de `WEB_APP_URL`.

## Écrans Flutter

| Écran | Route | Accès |
|---|---|---|
| Accueil, Populaire, Communautés (onglets) | `/community` | Public, sauf le fil d'accueil |
| Recherche | `/community-search` | Public |
| Communauté | `/community/:slug` | Public |
| Création et modification d'une communauté | `/new-community`, `/community/:slug/edit` | Connecté, modérateur |
| Modération d'une communauté | `/community/:slug/moderation` | Modérateur |
| Rédaction | `/new-post`, `/community/:slug/new`, `/posts/:id/edit` | Connecté |
| Profil d'un membre | `/members/:id` | Public |
| Publications enregistrées, membres bloqués | `/saved-posts`, `/blocked-members` | Connecté |
