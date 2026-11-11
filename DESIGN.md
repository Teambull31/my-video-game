# DESIGN — RPG bac à sable (titre provisoire)

## Concept

RPG solo en 2D isométrique (cases en losange 2:1, comme Dofus). Le joueur récolte, fabrique, construit sa
maison et son habitat, invoque des créatures et leur confie les tâches.
L'automatisation grandit au fil du jeu : au début tout est manuel, à la fin
la base tourne seule.

Bac à sable sans fin. La progression est bornée par un niveau maximum
(joueur et invocations) et jalonnée par des succès.

## Mécaniques

- **Récolte** : frapper une ressource (tas de bois, ruine de pierre) plusieurs fois pour
  obtenir des matériaux. Les ressources repoussent.
- **Construction** : poser des bâtiments sur la grille isométrique contre des
  matériaux. Démolir rembourse.
- **Craft** : l'atelier améliore l'outil du joueur (plus de coups par
  frappe, 4 niveaux). Recettes d'objets à venir.
- **Invocations** : créatures invoquées, chacune avec un métier (récolte,
  transport, craft, combat). Elles gagnent des niveaux.
- **Transport** : une invocation porte 4 matériaux, puis les livre au dépôt
  le plus proche (coffre ou autel). Poser des coffres près des ressources
  raccourcit les trajets. L'inventaire reste global.
- **Automatisation** : assigner une invocation à une tâche ou un bâtiment ;
  puis chaînes complètes récolte → stockage → craft.
- **Combat** : deux modes, au choix du joueur à chaque rencontre.
  - Temps réel, dans le monde, les invocations se battent seules.
  - Tour par tour sur grille, avec points d'action et de mouvement.
- **Sauvegarde** : automatique, dans `user://save.json`. Inventaire, outil,
  position et bâtiments. Les ressources sont retirées au hasard à chaque
  lancement.
- **Progression** : XP, niveaux jusqu'à un maximum, succès.
- **Défaite** : PV à zéro = retour à la maison. Pas de game over définitif.

## Contrôles

| Action | Clavier | Manette |
|---|---|---|
| Se déplacer | ZQSD / flèches | Stick gauche / croix |
| Récolter / utiliser l'atelier | E | A |
| Démolir | X | B |
| Attaquer | F | Y |
| Construire | Espace | X |
| Bâtiment suivant | R | RB |
| Nouvelle partie (efface la sauvegarde) | F9 | — |

## Scènes

| Scène | Rôle |
|---|---|
| `scenes/main.tscn` | Monde : grille, apparition des ressources, construction |
| `scenes/player.tscn` | Joueur |
| `scenes/wood_pile.tscn`, `scenes/stone_ruin.tscn` | Ressources récoltables |
| `scenes/wall.tscn`, `scenes/workbench.tscn` | Bâtiments |
| `scenes/altar.tscn` | Autel d'invocation : crée une invocation, sert de dépôt |
| `scenes/chest.tscn` | Coffre : dépôt pour les invocations |
| `scenes/summon.tscn` | Invocation récolteuse |
| `scenes/guard_altar.tscn` | Autel du gardien : crée une invocation combattante |
| `scenes/guardian.tscn`, `scenes/enemy.tscn` | Combattants autonomes |
| `ui/hud.tscn` | Inventaire et bâtiment sélectionné |

À venir : arène de combat au tour par tour, coffre.

## Graphismes

Vue isométrique : `scripts/iso.gd` convertit grille et monde. Le monde est
en pixels natifs des assets (case de 256 × 128), la caméra zoome à 0,5.

Assets : packs Kenney CC0, voir `assets/kenney/LICENSE.md`. Les
`SpriteFrames` des personnages sont générés par
`tools/make_sprite_frames.py`.

Visuels provisoires, à remplacer :

- Tas de bois et colonne de pierre à la place d'arbres et de rochers
  (absents de ces packs).
- Mur rond teinté en violet pour l'autel d'invocation.
- Mannequin teinté pour l'invocation (cyan), le gardien (doré) et les
  ennemis (rouge). Pas d'animation d'attaque : geste de ramassage.
- Sol uniforme en terre.
- HUD en texte brut.
