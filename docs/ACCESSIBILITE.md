# Accessibilité

But : que l'app s'utilise au clavier, avec un lecteur d'écran et avec une vue faible. Niveau visé : **WCAG 2.1 AA** (équivalent européen : EN 301 549 ; français : RGAA). Pas encore atteint partout : voir « Reste à faire ».

État relevé dans le code le 13/12/2026. Pas d'essai avec un vrai lecteur d'écran à cette date.

## Règles à suivre

| Sujet | Règle | Exemple dans le code |
|---|---|---|
| Clavier (2.1.1) | Un élément cliquable est un bouton ou un `InkWell`, pas un `GestureDetector` : Tab, Entrée et Espace marchent alors d'office | `lib/widgets/app_card.dart` |
| Lecteur d'écran (1.1.1, 4.1.2) | Une carte ou un bouton sans texte a un nom : `Semantics(label: …)` ou `tooltip` | « Recette : Salade de quinoa, Entrée, 15 min… », `lib/widgets/recipe/recipe_card.dart` |
| Choix sélectionné | L'état est annoncé (`selected`, ou « , sélectionné ») et se voit autrement que par la couleur (1.4.1) | Coche et nom des couleurs de dossier, `lib/widgets/account/folder_dialogs.dart` |
| Image décorative, bouton en double | Cachés au lecteur d'écran : `ExcludeSemantics` | `lib/pages/home/quiz_card.dart` |
| Champ (3.3.2) | Un nom qui reste quand on écrit : `labelText`, ou `AppTextField` | `lib/widgets/app_text_field.dart` |
| Message qui apparaît (4.1.3) | `showAppMessage`, annoncé d'office ; ailleurs, `liveRegion` | `lib/widgets/app_message.dart` |
| Attente (4.1.3) | `Semantics(label: 'Chargement en cours')` | `lib/pages/home/home_page.dart` |
| Contraste (1.4.3) | 4,5:1 pour un texte, 3:1 pour un grand texte ou une icône | Tableau ci-dessous |
| Taille des cibles | 44 px au moins : `AppSizes.touchTarget` | `lib/widgets/app_button.dart` |
| Grand texte (1.4.4) | La taille choisie par la personne est suivie d'office ; vérifier que la page ne déborde pas | `test/pages/profile_page_test.dart` |

Les pièces communes `App…` respectent déjà ces règles : les utiliser suffit presque toujours ([ARCHITECTURE.md](ARCHITECTURE.md)).

### Contraste des textes

| Couleur | Sur blanc | Sur beige | Pour un texte |
|---|---|---|---|
| `AppColors.text` | 14,3 | 12,2 | oui |
| `AppColors.muted` (texte secondaire) | 5,7 | 4,8 | oui |
| `AppColors.green` | 6,4 | 5,4 | oui |
| `Colors.grey[700]` (pages pas encore refaites) | 6,2 | 5,3 | oui |
| `Colors.grey[600]` | 4,6 | 3,9 | seulement sur blanc |
| `Colors.grey`, `grey[500]` | 2,7 | 2,3 | non |
| `AppColors.orangeDark` | 2,7 | 2,3 | non |

## Où en sont les écrans

- **Navigation** (`lib/app/app_navigation.dart`) : barre de gauche et barre du bas au clavier, onglets nommés et annoncés « sélectionné ».
- **Connexion** : champs nommés, bouton « Afficher » ou « Masquer » le mot de passe expliqué.
- **Quiz** : progression annoncée (« question 2 sur 5 »), réponses annoncées bonnes ou mauvaises.
- **Goûts** : flèches du clavier pour voter, Retour arrière pour annuler, Entrée pour la fiche, et des boutons nommés ; la nouvelle carte est annoncée.

## Reste à faire

| Priorité | Problème | Critère |
|---|---|---|
| Moyenne | Textes en `Colors.grey` trop clairs : « Bienvenue sur EcoDiet » (connexion), détails de la fiche des goûts ; nom de l'onglet choisi, en orange, dans la barre du téléphone | 1.4.3 |
| Moyenne | `Colors.grey[600]` sur fond beige : à vérifier écran par écran (inscription, fil, dossiers, publication) | 1.4.3 |
| Moyenne | Durée sur la photo des cartes : texte blanc sur un voile à 35 %, illisible sur une photo claire | 1.4.3 |
| Moyenne | Inscription : le nom du champ est écrit au-dessus, mais pas relié au champ ; le lecteur d'écran n'annonce que l'exemple | 3.3.2 |
| Moyenne | Inscription : les logos cliquables (retour à la connexion) ne marchent pas au clavier (`lib/pages/create_account/onboarding_layout.dart`) | 2.1.1 |
| Faible | La plupart des ronds d'attente n'ont pas de nom (seuls l'accueil et les goûts en ont un) | 4.1.3 |
| Faible | Message d'erreur de la connexion : affiché, mais pas annoncé | 4.1.3 |
| Faible | Ordre du clavier jamais vérifié sur les formulaires en plusieurs étapes | 2.4.3 |

Les corriger change l'affichage : avec l'accord de l'utilisateur, au plus simple en passant ces pages au style « Doux ».

## Vérifier

- **Au clavier** : parcourir une page avec Tab, Entrée et Espace, sans souris.
- **Avec un lecteur d'écran** : VoiceOver (Mac, iPhone), NVDA (Windows), TalkBack (Android). Sur le web, Flutter attend d'abord qu'on active son bouton caché « Enable accessibility », le premier élément de la page.
- **Contraste** : Colour Contrast Analyser.
- **Dans les tests** : `find.bySemanticsLabel` retrouve un élément par son nom lu. Exemples dans `test/widgets/common_widgets_test.dart`.

Références : [WCAG 2.1](https://www.w3.org/TR/WCAG21/), [RGAA](https://accessibilite.numerique.gouv.fr/), [accessibilité dans Flutter](https://docs.flutter.dev/ui/accessibility).
