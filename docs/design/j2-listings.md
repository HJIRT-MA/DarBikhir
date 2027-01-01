# DarBikhir — Jalon 2 : annonces, recherche et favoris (BF02, BF03, BF04)

## Cycle de vie d'une annonce

```mermaid
stateDiagram-v2
    [*] --> DRAFT: création
    DRAFT --> PUBLISHED: publier (au moins une photo)
    PUBLISHED --> ARCHIVED: archiver
    DRAFT --> ARCHIVED: archiver
    ARCHIVED --> PUBLISHED: publier de nouveau
```

## Règles

| Sujet | Règle |
|---|---|
| Publication | Réservée aux rôles `OWNER` et `SEMSAR` |
| Visibilité | Un brouillon ou une archive répond `404` à tout autre utilisateur, photos comprises |
| Propriété | Agir sur l'annonce d'un autre répond aussi `404`, pour ne pas révéler son existence |
| Adresse exacte | Renvoyée uniquement au propriétaire ; le public voit la ville et le quartier |
| Lieu sur la carte | Obligatoire, choisi sur une carte et gardé à environ 100 m près (voir `explore-map.md`) |
| Compte suspendu | Ses annonces disparaissent de la recherche et des favoris, puis reviennent à la réactivation |
| Photos | JPEG ou PNG, 5 Mo et 8 photos au maximum ; une annonce publiée en garde au moins une |
| Prix | En dirhams, par mois, ou par nuit pour la courte durée |
| Disponibilité | Sans date, le logement est disponible immédiatement |

## Choix techniques

- **Recherche sans accents** : `city_key` et `search_text` contiennent le texte normalisé, donc « fes » trouve « Fès ». Tous les mots saisis doivent être présents.
- **Équipements** : une seule liste (`ListingFeature`) couvre les équipements, l'accessibilité, la proximité des transports et les préférences de cohabitation. Une annonce doit posséder tous les critères cochés.
- **Photos réencodées** : chaque image est décodée puis réécrite en JPEG de 1600 px au maximum. Un faux fichier image est refusé et les métadonnées, dont la position GPS, sont supprimées.
- **Fichiers et base cohérents** : un fichier est effacé si la transaction échoue ; une photo retirée n'est effacée du disque qu'après validation de la transaction.

## Écrans Flutter

| Écran | Route | Accès |
|---|---|---|
| Explorer (recherche, filtres, tri) | `/explore` | Public |
| Détail de l'annonce | `/listings/:id` | Public |
| Favoris | `/favorites` | Public, contenu après connexion |
| Mes annonces | `/my-listings` | `OWNER`, `SEMSAR` |
| Formulaire et photos | `/my-listings/new`, `/my-listings/:id/edit` | `OWNER`, `SEMSAR` |

La barre de navigation est commune aux visiteurs et aux membres : voir [`navigation.md`](navigation.md). Les favoris et « Mes annonces » s'ouvrent depuis « Compte » et depuis le menu de la carte.
