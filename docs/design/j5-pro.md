# DarBikhir — Jalon 5 : DarPro (BF10, BF11, BF12, BNF02)

Un semsar (agent immobilier) fait contrôler son identité et son activité, obtient un badge et une page publique, puis suit ses prospects dans un mini-CRM. Le badge dit ce qui a été contrôlé et à quelle date ; il ne garantit **ni** les annonces **ni** la conduite du semsar.

## États d'une demande de vérification

```mermaid
stateDiagram-v2
    [*] --> DRAFT: demande commencée
    DRAFT --> PENDING: envoyée avec les trois documents
    PENDING --> APPROVED: approuvée par un administrateur
    PENDING --> REFUSED: refusée, motif obligatoire
    APPROVED --> REVOKED: vérification retirée, motif obligatoire
    DRAFT --> [*]: supprimée par le membre
    PENDING --> [*]: supprimée par le membre
```

Après un refus ou un retrait, le membre peut faire une nouvelle demande. L'ancienne reste dans l'historique.

## Documents

Choix validé le 27 décembre : carte d'identité (recto et verso) et **un** justificatif professionnel, au choix : registre de commerce, attestation de taxe professionnelle ou carte d'auto-entrepreneur.

| Sujet | Règle |
|---|---|
| Formats | PDF, JPEG ou PNG, 5 Mo au plus ; le contenu est contrôlé, pas seulement le nom |
| Images | Décodées puis réencodées, sans métadonnées, comme les photos d'annonces |
| PDF | En-tête et fin de fichier contrôlés ; refusé s'il contient un script, une action automatique ou de lancement, ou un fichier joint visibles. Ce contrôle simple ne remplace pas un antivirus |
| Stockage | Dossier `verification-documents`, séparé des photos ; aucune URL publique |
| Lecture | Le demandeur et les administrateurs ; chaque lecture par un administrateur est inscrite au journal d'audit |
| Conservation | Supprimés 30 jours après la décision (`DOCUMENT_RETENTION`) ; il ne reste que la décision, sa date, son motif et le type de justificatif |
| Brouillon abandonné | Supprimé avec ses documents après la même durée sans modification |
| Demande annulée | Ses documents sont supprimés tout de suite |

Les fichiers ne sont pas chiffrés sur le disque du serveur : ce serait nécessaire avant d'accepter de vrais documents.

La loi 09-08 s'applique aux données personnelles, y compris aux noms et téléphones des prospects : les obligations exactes, dont une éventuelle déclaration à la CNDP, restent à confirmer avec l'encadrant. D'ici là, n'utiliser que de faux documents.

## Règles

| Sujet | Règle |
|---|---|
| Demande | Une seule en cours par membre ; impossible si le membre est déjà vérifié (`409`) |
| Accès | La demande d'un autre membre répond `404` ; un administrateur ne voit pas les brouillons |
| Décision | Réservée aux administrateurs, jamais sur sa propre demande ; une demande déjà traitée répond `409` |
| Rôle | L'approbation accorde `SEMSAR` dans `user_granted_roles` ; le retrait l'enlève. Un rôle `SEMSAR` donné dans Keycloak ouvre l'espace professionnel, mais ne donne ni badge ni page publique |
| Compte suspendu | Sa demande peut être refusée, mais pas approuvée (`422`) |
| Page publique | Visible seulement si le semsar est vérifié et son compte actif ; ni e-mail ni téléphone |
| Prospects | Chaque semsar ne voit que les siens ; ceux d'un autre répondent `404` |
| Étapes | `NEW`, `CONTACTED`, `VISIT`, `NEGOTIATION`, `WON`, `LOST` ; tout changement est possible, pour corriger une erreur |
| Liens d'un prospect | Une annonce du semsar ou une conversation à laquelle il participe, sinon `404` |
| Après un retrait | L'espace professionnel est fermé (`403`) ; les prospects sont conservés et reviennent avec une nouvelle approbation |
| Fréquence | 20 documents envoyés par membre et par heure, sinon `429` |
| Notifications | Demande approuvée, refusée, vérification retirée |

## API

| Méthode | Route | Accès |
|---|---|---|
| `GET` | `/api/v1/semsar-applications/mine` | Compte actif : sa dernière demande |
| `POST` | `/api/v1/semsar-applications` | Compte actif : commence une demande |
| `POST` | `/api/v1/semsar-applications/{id}/documents?kind=` | Demandeur : ajoute ou remplace un document |
| `GET` | `/api/v1/semsar-applications/{id}/documents/{documentId}` | Demandeur |
| `POST` | `/api/v1/semsar-applications/{id}/submit` | Demandeur |
| `DELETE` | `/api/v1/semsar-applications/{id}` | Demandeur, avant la décision |
| `GET` | `/api/v1/admin/semsar-applications?status=` | Administrateur |
| `GET` | `/api/v1/admin/semsar-applications/{id}/documents/{documentId}` | Administrateur, lecture auditée |
| `POST` | `/api/v1/admin/semsar-applications/{id}/decision`, `/revocation` | Administrateur |
| `GET` | `/api/v1/semsars/{userId}` | Public : page professionnelle |
| `GET` / `PUT` | `/api/v1/semsars/me` | `SEMSAR` : sa page |
| `GET` / `POST` | `/api/v1/crm/prospects` | `SEMSAR` |
| `PUT` / `DELETE` | `/api/v1/crm/prospects/{id}` | `SEMSAR`, ses prospects |
| `PUT` | `/api/v1/crm/prospects/{id}/stage` | `SEMSAR`, ses prospects |
| `GET` | `/api/v1/crm/dashboard` | `SEMSAR` |

## Choix techniques

- **Un document par requête** : chaque fichier reste sous la limite de 5 Mo et un échec ne fait pas recommencer les autres.
- **Verrou sur la demande** : une approbation et un refus simultanés sont traités l'un après l'autre ; le second reçoit `409`.
- **Le badge vient de l'approbation**, donc de `user_granted_roles`, et jamais d'un simple rôle du jeton.
- **Pas de nouvelle dépendance** : dans l'application, un PDF s'envoie et s'ouvre depuis la version Web ; sur mobile, les documents s'envoient en photo.

## Écrans Flutter

| Écran | Route |
|---|---|
| Devenir semsar vérifié : documents, envoi, état de la demande | `/semsar-application`, depuis le profil |
| Vérifications (administrateur) | `/admin/verifications`, depuis le profil |
| Espace pro : tableau de bord et prospects par étape | `/pro`, depuis le profil |
| Ma page professionnelle | `/pro/profile` |
| Page publique d'un semsar, avec badge | `/semsars/:id`, depuis une annonce |
