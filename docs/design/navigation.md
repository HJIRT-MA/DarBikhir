# Navigation

Une seule barre, flottante et arrondie, sur toutes les pages. Code : `lib/app/app_navigation_bar.dart` (la barre) et `lib/app/app_shell.dart` (où et quand elle s'affiche).

## Onglets

| Onglet | Première page | Ce qu'on y trouve |
|---|---|---|
| Explorer | `/explore` | La carte, la liste des annonces, le détail d'une annonce. Le menu reste en haut à gauche de la carte |
| Communautés | `/community` | Accueil, Populaire, Découvrir |
| DarAI | `/dar-ai` | La conversation avec l'assistant |
| Messages | `/messages` | Les conversations. Un visiteur est invité à se connecter, puis y arrive |
| Compte | `/profile` | Profil, favoris, mes annonces, notifications, espace pro, modération. Un visiteur est invité à se connecter |

## Règles

| Sujet | Règle |
|---|---|
| Où | Toutes les pages, y compris les pages intérieures et l'Explorer |
| Absente | Clavier ouvert, connexion et inscription, photo en plein écran |
| Rien dessous | La page reçoit la hauteur de la barre comme un bord de l'écran : listes, champ de la conversation, boutons de la carte et panneau de l'Explorer finissent au-dessus. La barre du téléphone (navigation par gestes) est comptée. Les messages courts s'affichent au-dessus |
| État | Chaque onglet garde sa page et sa position. Un deuxième appui revient à la première page de l'onglet |
| Données à jour | Une liste est relue au retour sur son onglet, mais seulement si quelque chose a changé ailleurs |
| Page ouverte depuis un onglet | Reste dans cet onglet : une annonce ouverte depuis « Compte » garde « Compte » actif |
| Retour Android | Page précédente, puis première page de l'onglet, puis Explorer, puis sortie |
| Couleurs | Celles du thème : claires partout, sombres sur la carte. Un thème sombre complet suffirait à la changer partout |
| Accessibilité | Icône et nom sur chaque onglet, onglet actif annoncé, zones d'au moins 48 points, contraste vérifié par un test |

## Créer une communauté

Le bouton « Créer une communauté » est dans le menu de la carte, dans le menu à trois points de « Communautés » et en haut de l'onglet « Découvrir ». Tous ouvrent le même écran (`/new-community`), que le bouton « Modifier » d'une carte de DarAI ouvre aussi, déjà rempli. Un visiteur est invité à se connecter, puis arrive sur cet écran. Un compte suspendu ne voit pas le bouton.

Les tests sont dans `test/navigation_test.dart` : chaque page sur un petit téléphone (320 × 568, grands textes) et sur un grand avec navigation par gestes.
