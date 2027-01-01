# DarBikhir — Jalon 4 : DarDeal (BF07, BF08, BF09, BF14, BNF02)

Un membre contacte l'auteur d'une annonce, négocie un loyer et fixe une visite dans une même conversation. Accepter une offre n'est **pas** signer un bail : l'application l'indique avant chaque acceptation et sur chaque offre acceptée.

## États d'une offre

```mermaid
stateDiagram-v2
    [*] --> PENDING: proposition
    PENDING --> ACCEPTED: acceptée par le destinataire
    PENDING --> REFUSED: refusée par le destinataire
    PENDING --> COUNTERED: contre-offre du destinataire
    PENDING --> CANCELLED: retirée par son auteur
    PENDING --> EXPIRED: 3 jours sans réponse
    COUNTERED --> [*]: une nouvelle offre PENDING est liée à celle-ci
```

## États d'une visite

```mermaid
stateDiagram-v2
    [*] --> PROPOSED: date proposée
    PROPOSED --> CONFIRMED: confirmée par l'autre participant
    PROPOSED --> CANCELLED: annulée ou refusée
    CONFIRMED --> CANCELLED: annulée par l'un des deux
```

## Règles

| Sujet | Règle |
|---|---|
| Conversation | Une par annonce et par demandeur, créée avec le premier message ; l'annonce doit être publiée |
| Accès | Les deux participants seulement ; `404` pour tout autre compte, administrateurs compris |
| Soi-même | Personne ne se contacte pour sa propre annonce (`422`) |
| Annonce archivée | Conversation lisible, messages encore possibles ; plus de nouvelle offre, d'acceptation, de nouvelle visite ni de confirmation de visite ; refuser ou annuler reste possible |
| Annonce masquée par la modération | Conversation lisible mais fermée ; le demandeur ne voit plus le titre de l'annonce |
| Blocage | Porte sur le membre, dans toutes les conversations communes ; plus aucun message, offre ni visite dans les deux sens ; l'historique reste lisible ; refuser ou annuler reste possible |
| Compte suspendu | Son nom et ses messages sont masqués pour l'autre participant ; la conversation est fermée |
| Offre | Montant et date d'entrée facultative ; proposée par l'un ou l'autre ; une seule offre en attente par conversation |
| Réponse | Seul le destinataire accepte, refuse ou fait une contre-offre ; seul l'auteur retire ; une offre déjà réglée répond `409` |
| Contre-offre | Crée une offre liée à la précédente ; rien n'est écrasé |
| Expiration | 3 jours (`OFFER_VALIDITY`) ; une offre expirée ne peut plus être acceptée, même si la tâche planifiée n'est pas encore passée |
| Après une acceptation | Une nouvelle offre reste possible : rien n'est signé |
| Visite | Date future, à un an au plus ; confirmée par l'autre participant ; annulable par les deux |
| Fréquence | Par membre et par heure : 10 nouvelles conversations, 200 messages, 20 offres ou visites, sinon `429` |
| Notifications | Nouveau message, offre, réponse, visite, contenu masqué ou rétabli ; jamais le texte d'un message |

## API

Toutes les routes demandent un compte actif.

| Méthode | Route | Rôle |
|---|---|---|
| `GET` | `/api/v1/conversations?listingId=` | Ses conversations, la plus récente d'abord |
| `POST` | `/api/v1/conversations` | Contacte l'auteur d'une annonce, ou écrit dans la conversation existante |
| `GET` | `/api/v1/conversations/{id}/thread?after=` | Conversation, messages, offres et visites ; `after` ne renvoie que les nouveaux messages |
| `GET` | `/api/v1/conversations/{id}/messages?before=` | Messages plus anciens |
| `POST` | `/api/v1/conversations/{id}/messages` | Envoie un message |
| `PUT` | `/api/v1/conversations/{id}/read` | Marque comme lu jusqu'à un numéro |
| `PUT` / `DELETE` | `/api/v1/conversations/{id}/block` | Bloque ou débloque l'autre participant |
| `POST` | `/api/v1/conversations/{id}/offers` | Propose une offre |
| `POST` | `/api/v1/conversations/{id}/offers/{offerId}/accept`, `/refuse`, `/cancel` | Répond à une offre ou la retire |
| `POST` | `/api/v1/conversations/{id}/offers/{offerId}/counter` | Contre-offre |
| `POST` | `/api/v1/conversations/{id}/visits` | Propose une visite |
| `POST` | `/api/v1/conversations/{id}/visits/{visitId}/confirm`, `/cancel` | Confirme ou annule |
| `GET` | `/api/v1/notifications`, `/api/v1/notifications/unread-count` | Liste et nombre de non lues |
| `PUT` | `/api/v1/notifications/{id}/read`, `/api/v1/notifications/read-all` | Marque comme lu |

## Choix techniques

- **Actualisation périodique** : l'application interroge le serveur toutes les 4 secondes dans une conversation ouverte et toutes les 30 secondes pour le badge. C'est plus simple qu'une connexion WebSocket et suffisant pour le MVP.
- **Numéro d'ordre** : messages, offres et visites partagent une numérotation propre à la conversation. L'ordre ne dépend donc pas de l'horloge, et `after` ne peut ni oublier ni répéter un message.
- **Écritures ordonnées** : chaque écriture verrouille la ligne de la conversation. Deux réponses simultanées à une offre sont traitées l'une après l'autre : la première gagne, la seconde reçoit `409`.
- **Deuxième protection** : chaque offre et chaque visite porte un numéro de version (`@Version`), et une colonne unique (`pending_key`) interdit deux offres en attente même en cas d'erreur dans le code.
- **Expiration calculée** : l'état affiché dépend de la date limite. La tâche planifiée ne fait que ranger la base.
- **Notifications** : elles contiennent un type et des identifiants, et l'application écrit la phrase. Les messages d'une même conversation ne produisent qu'une notification non lue. Ouvrir la conversation la marque comme lue, sauf si quelque chose vient d'arriver que le membre n'a pas encore reçu.
- **Audit** : blocages et réponses aux offres produisent une ligne `SECURITY_AUDIT`, sans montant ni texte.

## Écrans Flutter

| Écran | Route |
|---|---|
| Contacter (depuis le détail d'une annonce) | boîte de dialogue, puis conversation |
| Messages | `/messages`, onglet de la barre de navigation |
| Conversation, offres et visites | `/messages/:id` |
| Notifications, avec badge | `/notifications`, mêmes accès |

La barre de navigation a changé depuis : « Messages » est un onglet, voir [`navigation.md`](navigation.md).
