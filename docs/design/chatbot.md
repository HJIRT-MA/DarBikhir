# DarBikhir — DarAI (BF13)

DarAI est le seul assistant de l'application. Il répond en langage courant, cherche des annonces, ouvre la carte et explique l'application. Tous les boutons ouvrent le même écran (`/dar-ai`), la même conversation et le même service (`/api/v1/chat`).

L'ancienne recherche DarAI du jalon 6 (`/api/v1/ai/search`, écran `/ai-search`) a été fusionnée ici. Son lecteur de phrases (`RuleBasedQueryParser`) sert de secours : quand le modèle est arrêté ou trop lent, une phrase qui décrit un logement est quand même cherchée.

## Choix du modèle

| Solution | Coût estimé | Vie privée | Décision |
|---|---|---|---|
| Modèle local avec Ollama (`qwen3.5:4b`) | 0 DH | Rien ne quitte l'ordinateur | **Choisi le 29 décembre 2026** |
| API payante | Quelques centimes pour mille messages, plus un compte et une clé | Les messages partent chez un fournisseur : étude de la loi 09-08 nécessaire | À revoir pour une version publique |

Le modèle demande environ 4 Go de mémoire sur la carte graphique. Une version publique aurait besoin d'un serveur avec une carte graphique, ou d'une API : ce point reste marqué **DECIDE** dans la feuille de route. Seule la classe `OllamaChatModel` connaît Ollama ; un autre fournisseur s'ajoute derrière l'interface `ChatModel`.

## Principe

```
Application  ──question──▶  ChatService  ──messages + outils──▶  Modèle local
     ▲                           │  ▲                                │
     └── événements (SSE) ───────┘  └──── appel d'un outil ──────────┘
                                 │
                                 └──▶ ChatTools ──▶ services existants, avec le jeton du membre
```

- Le modèle ne voit ni la base de données ni les identifiants. Il choisit un outil et ses arguments ; le serveur les vérifie, puis appelle les services habituels avec les droits du membre.
- Les cartes d'annonces, les lieux et les boutons viennent des résultats des outils, jamais du texte du modèle.
- Quand le résultat se suffit (annonces, aucun résultat, détails, carte, favori, message, étapes), le serveur écrit lui-même la phrase dans la langue du membre, avec `chat/answers.json`. C'est deux fois plus rapide, sans faute et sans invention. Le modèle n'écrit que le reste : salutations, comparaisons, questions hors sujet.
- Le serveur vérifie les arguments avec les mots du membre : « au moins », « peu importe le prix », « appartement » ou « برطمة » l'emportent sur ce que le modèle a compris.
- La recherche en cours est gardée par le serveur. « Moins cher » ou « avec 2 chambres » ne change qu'un critère.

## Outils

| Outil | Effet | Service réutilisé |
|---|---|---|
| `search_listings` | Lieu, prix, type, chambres, meublé, équipements, rayon, tri | Recherche des annonces et de la carte |
| `get_listing_details` | Équipements, surface et disponibilité d'une annonce affichée | `ListingService` |
| `show_on_map` | Ouvre la carte avec exactement les annonces affichées | Écran de la carte |
| `find_place` | Ville, quartier, rue, école ou autre lieu | Recherche de lieux (OpenStreetMap) |
| `search_communities` | Communautés par ville, quartier ou thème | `CommunityService` |
| `search_posts`, `my_listings`, `my_favorites`, `my_conversations`, `my_notifications`, `my_prospects` | Affichent ce que le membre peut déjà voir | Services de chaque domaine |
| `open_screen` | Ouvre tout de suite un écran permis par le rôle | `chat/app-guide.json` |
| Actions (tableau suivant) | **Préparent** une carte, le membre confirme | Services de chaque domaine |
| `explain_app` | Étapes réelles en français, anglais et arabe, et bouton vers l'écran, selon le rôle | `chat/app-guide.json` |

Un test compare `app-guide.json` au code de l'application : chaque écran et chaque nom de bouton cité doit exister.

Le modèle ne reçoit que les outils du sujet de la conversation (`ActionTools.Topic`) : moins d'outils, moins d'erreurs et une réponse plus rapide.

## Recherches et suggestions

- « Je cherche un logement près de… » lance la recherche tout de suite, même si le modèle a seulement montré le lieu ou posé une question (`ChatService.forgottenSearch`). « Dar » veut dire n'importe quel logement.
- Quand rien ne correspond, `ListingFinder` essaie un changement à la fois : rayon plus large (5, 10, 20, 50 km), deux quartiers voisins, budget de l'annonce la moins chère, puis les autres critères. Si aucun ne suffit, il propose toutes les annonces autour, puis toutes celles de l'application.
- Chaque suggestion est comptée avant d'être montrée, avec son nombre : « Jusqu'à 10 km (3) ». Sans résultat, elle n'apparaît pas. S'il n'y a aucune annonce en ligne, la réponse le dit.
- La conversation garde les critères exacts de chaque suggestion : un appui donne ce qui a été compté, sans le modèle, même plus tard.
- Supprimer un compte, changer un mot de passe, payer ou créer une alerte : DarAI répond qu'il ne le fait pas (`ActionReader.manual`).

## Actions avec accord

| Domaine | Depuis le chat, avec une carte | Reste manuel |
|---|---|---|
| Annonces | Créer et publier (photo obligatoire, choisie sur la carte), modifier, publier un brouillon, archiver, ajouter et retirer un favori, signaler | Supprimer une photo |
| Contact | Écrire au propriétaire, répondre, offre, contre-offre, accepter, refuser ou annuler une offre, proposer, confirmer ou annuler une visite, bloquer | Débloquer |
| Communautés | Créer, modifier (modérateur), rejoindre, quitter | Modération |
| Publications | Écrire, modifier, supprimer, commenter, voter, enregistrer, signaler | Photos d'une publication |
| Compte | Modifier le profil, devenir propriétaire | Mot de passe, déconnexion |
| Semsar | Ajouter, modifier, déplacer un prospect | Documents de la demande |
| Administration | Rien | Tout |

Déroulement :

1. `ActionReader` reconnaît sans modèle les ordres les plus importants (créer une communauté, écrire une publication, publier une annonce) ; le modèle choisit l'outil pour les autres.
2. `ActionDesk` demande ce qui manque, une question à la fois, et propose une valeur pour ce qui est facultatif.
3. La carte montre tous les détails, avec Confirmer, Modifier et Annuler. Modifier crée une nouvelle carte et annule l'ancienne.
4. Confirmer retire la carte de la mémoire **avant** d'agir : un second appui reçoit `404`. Le serveur exécute les détails qu'il a gardés, pas ceux que l'application enverrait. Une communauté s'ouvre dès qu'elle est créée ; le bouton retour ramène à la conversation.
5. `ActionRunner` appelle le service habituel, avec sa validation, ses droits et ses limites. En cas d'échec, la carte revient avec la raison et « Réessayer ».
6. Seul le serveur annonce une réussite : `AnswerGuard` retire les phrases où le modèle prétend avoir agi.

Les textes des cartes sont dans `chat/actions.json`, en cinq langues ; un test vérifie qu'aucun ne manque. Le journal `SECURITY_AUDIT event=CHAT_ACTION_DONE` note le membre et l'action, jamais le contenu.

## Règles

| Sujet | Règle |
|---|---|
| Accès | Membres actifs seulement ; un visiteur peut écrire sa question, elle est gardée le temps de la connexion puis posée ; la conversation d'un autre membre répond `404` |
| Limites | 500 caractères par message, 40 messages par heure et par membre, une réponse à la fois, 2 réponses simultanées sur le serveur |
| Mémoire | 6 derniers échanges et 9 000 caractères au plus envoyés au modèle ; la recherche et les annonces affichées sont gardées à part |
| Conservation | En mémoire une heure au plus, ni base de données ni journal ; « Nouvelle conversation » efface tout de suite |
| Langue | Détectée par le serveur : français, anglais, arabe, darija en lettres arabes ou latines. Un bouton de suggestion ne change pas la langue. L'événement `started` la donne à l'application, qui écrit les titres et les boutons des cartes dans cette langue (`dar_ai_words.dart`) |
| Sens de lecture | Un texte arabe se lit de droite à gauche même s'il commence par un nom français, et ce nom reste en un seul morceau (`text_side.dart`) |
| Actions | Rien n'est fait sans le bouton de confirmation. Chaque détail peut être corrigé avant. Une confirmation ne sert qu'une fois |
| Chiffres | Une phrase qui contient un nombre de trois chiffres ou plus, absent de la question et des résultats, n'est pas envoyée |
| Texte des membres | La description n'est jamais envoyée au modèle : pendant les essais, il répétait un faux prix qui y était caché. Le titre est une donnée. Une instruction cachée dans une annonce ne peut au pire que proposer une confirmation, que le membre refuse |
| Aucun résultat | Le serveur essaie un critère à la fois (budget, rayon, chambres, type…) et ne propose que les changements qui donnent au moins une annonce |
| Panne | Une phrase qui décrit un logement est cherchée sans le modèle ; sinon, le message explique que DarAI est indisponible, avec « Réessayer » et « Recherche habituelle » |

## Sur la carte

« Voir sur la carte » affiche seulement les annonces de DarAI, sans les offres voisines. Un bandeau le dit et propose « Toutes les offres ». Une nouvelle recherche, un autre lieu ou un appui long quitte ce mode.

## Scénarios de validation

1. « I'm looking for an apartment in Hay Hassani between 2500 and 4000 DH » affiche les annonces correspondantes.
2. « Show them on the map » ouvre la carte avec exactement ces annonces.
3. « Only with 2 bedrooms » précise la même recherche.
4. « bghit chi studio 9rib l EMSI Orangers » trouve l'école et les annonces proches.
5. « How do I publish a listing? » donne les étapes réelles et un bouton vers l'écran.
6. Une recherche sans résultat le dit et propose d'autres possibilités.

## Mesures

Le 30 décembre 2026, sur un ordinateur portable avec une carte RTX 3060 (6 Go) :

| Mesure | Résultat |
|---|---|
| Bon outil et bons arguments au premier appel, sur 29 phrases en français, anglais, arabe et darija | 24 |
| Les 5 autres | Trois cherchent d'abord le lieu, puis donnent le bon résultat ; le serveur corrige les deux autres avec les mots du membre |
| Réponse à une question | 1 à 3 secondes sur secteur, 3 à 12 secondes sur batterie |
| Chargement du modèle depuis un disque dur | 2 à 4 minutes, en arrière-plan au démarrage du serveur |

## Limites connues

- Le modèle est petit : il comprend bien la darija, mais il l'écrit mal. Les réponses importantes sont donc écrites par le serveur ; en darija, le message proposé au propriétaire est en français ou en arabe.
- Les conversations et les limites sont dans la mémoire d'une seule instance du serveur.
- Au plus 8 annonces par réponse ; le total est indiqué.
