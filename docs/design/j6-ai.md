# DarBikhir — Jalon 6 : DarAI (BF13)

Recherche en langage naturel (français, darija latine ou arabe, et anglais) transformée en critères structurés puis exécutée par la recherche J2 existante (`ListingService.search`).

## Architecture

```mermaid
flowchart LR
    Member["Membre connecté"] -->|"POST /api/v1/ai/search\n(phrase + page)"| AiService["AiSearchService\n(sans transaction DB)"]
    AiService -->|"Quotas: AI_SEARCH / h"| Limiter["MemberRateLimiter"]
    AiService -->|"Mode llm configuré\n(deadline totale 4s)"| Llm["LlmQueryParser\n(donnée non fiable)"]
    Llm -->|"JSON invalide / timeout /\nabsence de clé"| Rules["RuleBasedQueryParser\n(FR / Darija / AR / EN)"]
    AiService -->|"Mode rule-based (défaut)"| Rules
    Llm -->|"Critères validés"| Search["ListingService.search (J2)"]
    Rules -->|"Critères validés"| Search
    Search -->|"Annonces publiées uniquement"| DB[("PostgreSQL")]
```

## Règles de sécurité et de confidentialité

| Sujet | Règle |
|---|---|
| Fournisseur par défaut | `rule-based` reste activé par défaut ; le mode `llm` envoie les phrases vers un service externe et reste soumis à la validation du coût et de la loi 09-08 |
| Accès | Réservé aux membres `ACTIVE` (`401` visiteur, `403 ACCOUNT_SUSPENDED` compte suspendu) |
| Isolation DB | `AiSearchService.search` n'ouvre aucune transaction pendant l'appel HTTP ; seules la vérification du compte et la recherche J2 touchent la base |
| Visibilité | Seule la recherche J2 (`PUBLISHED`, non masquée, propriétaire `ACTIVE`) est exécutée |
| Négations et dates | Les tournures négatives (`sans parking`, `pas de wifi`, `loin de la gare`) excluent l'équipement correspondant ; les prix séparés (`.`, `,`) et dates (`pour septembre`, `le 1er mars`) sont extraits |
| Mots sans résultat | La recherche J2 exige que chaque mot-clé figure dans le titre, la ville ou le quartier. Si rien ne correspond, seuls les mots qui donnent encore une annonce sont gardés (8 essais au plus) ; les autres sont renvoyés dans `ignoredWords` et affichés. Si la phrase ne contient aucun autre critère, ou si les autres critères ne donnent rien non plus, rien n'est ignoré |
| Injection de prompt | La phrase utilisateur est isolée comme donnée brute (`<user_query>...</user_query>`) ; les instructions ou mots-clés SQL sont ignorés et chaque champ produit passe la Bean Validation de `ListingSearchRequest` |
| Mode secours | `HttpLlmClient` applique une deadline globale (en-têtes + corps) ; en cas d'échec ou de réponse invalide, `RuleBasedQueryParser` prend le relais (`fallbackUsed = true`) et un avertissement sans phrase ni clé est journalisé (`AI_LLM_FALLBACK`) |
| Confidentialité | La phrase saisie par l'utilisateur n'est jamais écrite dans les journaux applicatifs ; seul l'événement `SECURITY_AUDIT event=AI_SEARCH` (moteur utilisé et repli) est journalisé |
| Fréquence | Limité à 30 recherches DarAI par membre et par heure (`429`) |

## API

| Méthode | Route | Accès | Description |
|---|---|---|---|
| `POST` | `/api/v1/ai/search` | Membre `ACTIVE` | Retourne `criteria` (filtres compris), `engine` (`LLM` ou `RULE_BASED`), `fallbackUsed`, `ignoredWords` (mots ignorés) et `results` (page J2) |

## Écran Flutter

| Écran | Route | Accès |
|---|---|---|
| Recherche DarAI (champ libre, suggestions, puces supprimables, feuille « Modifier » incluant Meublé / Non meublé, résultats) | `/ai-search` | Membre connecté (depuis « Explorer ») |
