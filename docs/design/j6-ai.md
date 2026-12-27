# DarBikhir — Jalon 6 : DarAI (BF13)

Recherche en langage naturel (français, darija transcrite ou anglais) transformée en critères structurés puis exécutée par la recherche J2 existante (`ListingService.search`).

## Architecture

```mermaid
flowchart LR
    Member["Membre connecté"] -->|"POST /api/v1/ai/search\n(phrase + page)"| AiService["AiSearchService"]
    AiService -->|"Quotas: AI_SEARCH / h"| Limiter["MemberRateLimiter"]
    AiService -->|"Mode llm configuré\n(timeout 4s)"| Llm["LlmQueryParser\n(donnée non fiable)"]
    Llm -->|"JSON invalide / timeout /\nabsence de clé"| Rules["RuleBasedQueryParser\n(FR / Darija / EN)"]
    AiService -->|"Mode rule-based"| Rules
    Llm -->|"Critères validés"| Search["ListingService.search (J2)"]
    Rules -->|"Critères validés"| Search
    Search -->|"Annonces publiées uniquement"| DB[("PostgreSQL")]
```

## Règles de sécurité et de confidentialité

| Sujet | Règle |
|---|---|
| Accès | Réservé aux membres `ACTIVE` (`401` visiteur, `403 ACCOUNT_SUSPENDED` compte suspendu) |
| Isolation | Le modèle ne voit jamais la base de données, ne génère aucun SQL et n'écrit aucune annonce |
| Visibilité | Seule la recherche J2 (`PUBLISHED`, non masquée, propriétaire `ACTIVE`) est exécutée |
| Injection de prompt | La phrase utilisateur est isolée comme donnée brute (`<user_query>...</user_query>`) ; les instructions ou mots-clés SQL sont ignorés et chaque champ produit passe la Bean Validation de `ListingSearchRequest` |
| Mode secours | Si le LLM est absent, lent, ou renvoie une réponse incohérente ou hors bornes, `RuleBasedQueryParser` prend le relais (`fallbackUsed = true`) |
| Confidentialité | La phrase saisie par l'utilisateur n'est jamais écrite dans les journaux applicatifs ; seul l'événement `SECURITY_AUDIT event=AI_SEARCH` (moteur utilisé et repli) est journalisé |
| Fréquence | Limité à 30 recherches DarAI par membre et par heure (`429`) |

## API

| Méthode | Route | Accès | Description |
|---|---|---|---|
| `POST` | `/api/v1/ai/search` | Membre `ACTIVE` | Retourne `criteria` (filtres compris), `engine` (`LLM` ou `RULE_BASED`), `fallbackUsed` et `results` (page J2) |

## Écran Flutter

| Écran | Route | Accès |
|---|---|---|
| Recherche DarAI (champ libre, suggestions, puces supprimables, modification des filtres et résultats) | `/ai-search` | Membre connecté (depuis « Explorer ») |
