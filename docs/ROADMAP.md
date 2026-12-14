# Feuille de route

Ce qui reste à corriger, à vérifier et à construire. Le code, lui, est décrit dans [ARCHITECTURE.md](ARCHITECTURE.md).

Le chantier d'architecture est terminé. Au 13/12/2026, il est dans la branche `beta` de l'ordinateur ; il reste à l'envoyer en ligne. Son récit : [CHANTIER_ARCHITECTURE.md](archives/CHANTIER_ARCHITECTURE.md).

L'utilisateur n'est pas développeur : lui expliquer en français simple, avec des exemples.

## Défauts connus

Défauts trouvés pendant l'audit du 12/12/2026 et le chantier d'architecture, tous plus anciens que lui. À corriger dans des commits séparés, avec accord et test. Classés par importance pour les personnes qui utilisent l'app : d'abord la santé, puis les données perdues, puis les messages et les gestes, enfin ce qui ne se voit presque pas.

| Priorité | Défaut |
|---|---|
| Haute | Allergie au gluten : « pâte » au singulier, nouilles, spaghetti, couscous, boulgour et seigle ne sont pas reconnus dans les ingrédients (`_allergenWords`, `recipe_filtering.dart`) quand l'étiquette manque. Vu dans l'app : avec « Sans gluten », elle propose « Nouilles chinoises aux légumes et aux épices » |
| Haute, à décider | L'allergie et le régime du profil n'agissent que sur « Juste pour toi » et « Mes goûts ». La liste complète de l'accueil montre toutes les recettes, sans avertissement, et le filtre « Sans ces allergènes » n'est pas coché d'avance. Vu avec une allergie au gluten : « Spaetzle », « Burger maison ». Existait avant le chantier ; choix ou oubli, à trancher avec l'utilisateur |
| Moyenne | Session expirée en cours d'usage : un favori peut sembler enregistré (`_pushServerState` répond vrai). Déduit du code, non reproduit |
| Moyenne | Changement de compte pendant un envoi refusé (`_commitNow`) : favoris du premier compte sous la clé du second. Déduit du code, non reproduit |
| Moyenne | Coup de cœur perdu : quand le serveur l'a refusé, il attend dans le profil de goûts ; refaire une série de cartes avant le prochain passage à l'accueil l'efface (`saveSwipeResult`, `taste_session.dart`, ne garde que les refus de la nouvelle série). Existait avant le chantier, trouvé par la relecture de l'étape 2 |
| Moyenne | Catalogue injoignable affiché comme du vide (« Ton fil est vide ») : `catalog_api.dart` renvoie une liste vide |
| Moyenne | Score carbone : fraise, cerise, melon, pêche, abricot, framboise, panais, blettes, topinambour et d'autres n'ont aucune règle (`carbone_mapping.py`). Au-delà d'un quart de lignes inconnues, la recette n'a ni score carbone ni score santé |
| Basse | Erreur technique affichée : `session_api.dart` (4 messages), écran d'erreur de `main.dart` |
| Basse | Profil d'un membre : « S'abonner » reste actif pendant la vérification du pseudo. Un double appui envoie deux demandes ; si la page s'est rechargée entre les deux, la seconde désabonne. Deux envois reproduits, le désabonnement déduit du code |
| Basse | `social_service.dart` : déjà abonné depuis un autre appareil, « S'abonner » ne fait rien et le bouton ne change pas. Déduit du code, non reproduit |
| Basse | Profil d'un membre : page fermée pendant la vérification ou la saisie du pseudo, l'abonnement n'est pas envoyé et rien n'est dit. Existait avant le chantier ; fixé par `user_profile_controller_test` |
| Basse | Profil d'un membre : un rechargement raté ne dit rien, l'ancien profil reste affiché. De même, si le compte change pendant la lecture de son propre profil, une erreur est enregistrée sans être montrée |
| Basse | Fenêtre « Mon profil public » : touchée à côté pendant l'enregistrement, elle se ferme ; le profil est enregistré mais l'abonnement, l'avis ou la publication qui l'avait demandée ne continue pas, sans message. Si la réponse arrive pendant la fermeture, la page du dessous pourrait se fermer aussi (`public_profile_editor.dart`). Déduit du code |
| Basse | Fenêtre « Mon profil public » : sur un petit écran ou avec un texte agrandi, une erreur d'enregistrement s'affiche sous la partie visible ; il faut faire défiler pour la voir |
| Basse | Profil d'un membre, deux chargements en même temps : la dernière réponse reçue l'emporte, même dépassée, et le bouton ou les compteurs peuvent revenir en arrière. Existait avant le chantier ; fixé par `user_profile_controller_test` |
| Basse | Fil, deux chargements en même temps (s'abonner puis se désabonner vite) : la dernière réponse reçue l'emporte, même si elle est dépassée ; et un refus reste affiché par-dessus des recettes bien lues. Existait avant le chantier ; `feed_controller_test` fixe ce comportement, à changer avec la correction |
| Basse | Se connecter depuis le fil : l'ancien fil reste ouvert derrière l'accueil (`login_page.dart` ne remplace que la page de connexion). En revenant en arrière, il affiche encore « Connecte-toi… » |
| Basse | Fil : une erreur imprévue au premier chargement (autre que `SocialException`) laisse l'attente sans fin. Peu probable, les services attrapent déjà les leurs ; fixé par `feed_controller_test` |
| Basse | Déconnexion par la barre verte, réseau lent : avec deux appuis, la fin du premier rouvre la page de connexion et efface ce qu'on y tape, ou y ramène quelqu'un déjà reconnecté (`app_navigation.dart`). Le bouton du profil n'a pas ce défaut, fixé par `profile_controller_test`. Déduit du code |
| Basse | « Mes recettes », dans le profil : sans photo, ou si elle ne se charge pas, la carte reste blanche au lieu de montrer la feuille (`my_recipes_section.dart` n'utilise pas `RecipePhoto`) |
| Basse | Publication, téléphone couché ou texte très agrandi : clavier ouvert, avec des champs manquants et une erreur affichés ensemble, la barre du bas déborde de quelques pixels (`publish_footer.dart`). Existait avant le style « Doux » |
| Basse | Goûts, au clavier : Tab jusqu'à « Pas pour moi » ou « Annuler », puis Entrée, ouvre la fiche de la recette au lieu d'agir ; la pile de cartes prend Entrée et Espace avant les boutons (`taste_swipe_deck.dart`). Les flèches et Retour arrière marchent |
| Basse | Quiz : score refusé par le serveur, rien n'est dit (`quiz_controller.dart`). Fixé par `quiz_controller_test` |
| Basse | Quiz : deux appuis sur « Question suivante » avant que l'écran change sautent une question ; sur « Voir les résultats », le score part deux fois. Demande un double appui très rapide ou un appareil lent. Existait avant le chantier ; fixé par `quiz_controller_test` |
| Basse | Quiz : si la ligne du quiz est illisible mais pas ses questions, on joue et le score n'est jamais envoyé (`quiz_controller.dart`). Fixé par `quiz_controller_test` |
| Basse | Score carbone : « 1 petite boîte de maïs » compte 400 g au lieu de 140 g : « petite » est retiré avant la lecture de l'unité (`carbone_mapping.py` et `carbon_calculator.dart`) |
| Basse | Score carbone : « 2 rougets », « 2 merlans », « 2 boudins noirs » ne sont pas reconnus, alors que le singulier l'est (`carbone_mapping.py`) |
| Basse | Score carbone : « 1 citron vert » est compté comme un citron jaune ; la règle du citron vert ne sert que pour « lime » (`carbone_mapping.py`) |
| Basse | Textes trop peu contrastés et logos de l'inscription inaccessibles au clavier : liste dans [ACCESSIBILITE.md](ACCESSIBILITE.md) |
| Basse | `fixMojibake` (`recipe_text.dart`) abîme un texte juste : « CAFÉ… » devient « CAFɅ », « CAFÉ» » devient « CAFɻ » (É majuscule collé à un signe) |
| Basse | Inscription : « Verification du pseudo... » s'affiche sans accent (`account_step.dart`) |
| Basse | Profil d'un membre : la liste des abonnés ou des abonnements est relue à chaque fois que son panneau se redessine (souris sur la poignée, fenêtre redimensionnée), car la lecture est lancée dans le `builder` (`user_profile_page.dart`). Existait avant le chantier ; fixé par `user_profile_controller_test` |
| Basse | `ingredientFilterLabel` (`filter_labels.dart`) recrée ses motifs à chaque appel (vitesse non mesurée) |
| Basse | `login_page.dart` : `setState` avant le contrôle de `mounted` |
| Basse | `web/manifest.json` : `start_url: "/"` ne convient pas au site public, servi sous `/ecodiet_web/` |
| Basse | Base neuve : la migration du compte officiel s'arrête sur une erreur tant que le compte « ecodiet » n'existe pas. Rejouer toutes les migrations d'un coup, en local par exemple, échoue donc à cette étape. Déduit du code, non essayé |
| À confirmer | `web/index.html`, `robots.txt` et `sitemap.xml` désignent `ecodiet.app` : ce domaine est-il le nôtre ? |

## À vérifier avant la mise en ligne

Ces points ne se voient qu'en ligne, dans les tableaux de bord :

- **Logos des e-mails.** Leur adresse sur le site change avec le chantier d'architecture : `https://<site>/assets/lib/assets/logo/EcoDiet-Logo.png` devient `https://<site>/assets/assets/logo/EcoDiet-Logo.png` (même chose pour `EcoDiet-Logo-beige.png`). Si un modèle d'e-mail Supabase affiche le logo depuis le site, corriger son adresse au moment de la publication.
- **Migrations du site public** : celle du compte officiel y est-elle appliquée ? Voir [supabase/README.md](../supabase/README.md).
- **« Mot de passe oublié »** : le lien de l'e-mail ouvre-t-il bien `/reset_password` ? Voir les réglages des e-mails dans [BETA.md](BETA.md).

Et ce que le contrôle final du chantier n'a pas pu essayer à l'écran, couvert par les tests seulement (liste complète à l'étape 8 de [CHANTIER_ARCHITECTURE.md](archives/CHANTIER_ARCHITECTURE.md#étapes)) : s'abonner à un membre et lire son fil ; publier, noter, commenter, signaler, supprimer un compte ; les étapes 2 à 6 de l'inscription. Rien n'a été essayé sur un vrai téléphone, ni dans Safari ou Firefox.

## Décisions

Celles qui expliquent le code sont dans [ARCHITECTURE.md](ARCHITECTURE.md), « Décisions à garder en tête ». Les autres, encore valables :

| Date | Décision | Raison |
|---|---|---|
| 13/12/2026 | Ne pas intégrer la branche `dev-esteban` pour l'instant | Choix de l'utilisateur. Elle part de `main` et modifie 11 fichiers de `lib/` (calculs carbone et nutrition, inscription, connexion, fiche recette). Pour l'intégrer plus tard : reporter ses changements aux nouveaux emplacements |
| 13/12/2026 | Ne pas ranger `scripts/` | Mêlé, mais cohérent |

## Fonctions

Le but : un réseau social de la cuisine, où chaque recette reçoit automatiquement des scores (carbone, saison, santé, et adéquation à l'objectif de chacun).

| # | Étape | Contenu | État |
|---|---|---|---|
| 1 | Publier une recette | Photo, ingrédients avec quantités, étapes ; scores carbone et saison calculés à la création | **fait** |
| 2 | Profils et abonnements | Pseudo et bio, page publique de chaque utilisateur avec ses recettes, bouton « S'abonner », « par @pseudo » sur les recettes | **fait** |
| 3 | Score santé et portions | Note A à E, vitamines et minéraux, nombre de portions : voir « Score santé » | **fait** |
| 4 | Notes et commentaires | Note de 1 à 5 étoiles (privée ; moyenne publique sur la fiche et les cartes ; pas sur sa propre recette), commentaires signés du pseudo. On supprime ses commentaires et ceux de ses recettes ; un commentaire signalé trois fois est masqué (voir « Modérer les commentaires » dans [BETA.md](BETA.md)) | **fait** |
| 5 | Score « adapté à mon objectif » | Calculé à l'affichage, pour la personne qui regarde (`lib/rules/goal_fit.dart`), à partir de son objectif (choisi à l'inscription ou dans Profil > Mon objectif) : calories et protéines pour 100 g et par portion, fibres, score santé, ou impact carbone et saison pour l'objectif carbone. Verdict « très / moyennement / peu adaptée » avec ses raisons sur la fiche, pastille « Pour toi » sur les cartes. Une indication, pas un conseil médical | **fait** |
| 6 | Fil et recherche | Onglet « Fil » : les recettes des comptes suivis, de la plus récente à la plus ancienne ; tant qu'il est vide, les dernières recettes des autres membres pour trouver qui suivre. Recherche : filtres « Scores » (impact carbone, score santé, très adaptées à mon objectif) et « Communauté » (note minimale, recettes des membres uniquement), tris par score santé, note, objectif et date | **fait** |
| 7 | Reels | Vidéos courtes du résultat, avec un lien vers la recette et le profil. Demande d'abord de choisir un hébergement vidéo : le plan gratuit de Supabase (1 Go de stockage, 5 Go de trafic par mois) ne tient que quelques dizaines de vidéos | à faire |

### Score santé

- **Source** : table **Ciqual 2025** de l'ANSES (licence Etalab 2.0). Extrait de 258 aliments dans `scripts/ciqual2025_extrait.json` ; `scripts/nutrition_mapping.py` en tire les données de l'app, `assets/data/nutrition.json`. Pourquoi pas Open Food Facts : il décrit surtout des produits emballés (code-barres), alors que les recettes utilisent des ingrédients de base (tomate, farine, poulet).
- **Note** : méthode du **Nutri-Score** 2023, sous le nom « Score santé » (le logo officiel est une marque de Santé publique France). Pastille sur les cartes, détail pour 100 g et par portion sur la fiche, score en direct dans le formulaire ; nombre de portions demandé à la publication.
- **Vitamines et minéraux** (19, `lib/rules/micronutrients.dart`) : comparés aux valeurs nutritionnelles de référence européennes (VNR) ; repères « riche en » (30 % de la VNR pour 100 g) et « source de » (15 %) sur la fiche, détail par portion en dépliant. Ils ne changent pas le score santé.
- **Valeur absente de Ciqual** : prise chez un aliment proche (liste `COMPLEMENTS` de `scripts/nutrition_mapping.py`, par exemple tomme de Savoie pour une tomme de vache) ; les vitamines B12 et D comptent 0 pour les végétaux. Sinon elle compte 0, et l'apport n'est affiché que si 90 % de la masse des ingrédients est connue.
- **Catalogue, au 10 décembre 2026** : les 301 recettes ont une note ; 260 ont les 19 vitamines et minéraux, toutes en ont au moins 11.
