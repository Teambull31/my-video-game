# DESIGN — RPG bac à sable (titre provisoire)

## Concept

RPG solo en 2D vue de dessus. Le joueur récolte, fabrique, construit sa
maison et son habitat, invoque des créatures et leur confie les tâches.
L'automatisation grandit au fil du jeu : au début tout est manuel, à la fin
la base tourne seule.

Bac à sable sans fin. La progression est bornée par un niveau maximum
(joueur et invocations) et jalonnée par des succès.

## Mécaniques

- **Récolte** : frapper une ressource (arbre, rocher) plusieurs fois pour
  obtenir des matériaux. Les ressources repoussent.
- **Construction** : poser des bâtiments sur une grille de 32 px contre des
  matériaux. Démolir rembourse.
- **Craft** : l'atelier transforme les matériaux en outils et pièces.
- **Invocations** : créatures invoquées, chacune avec un métier (récolte,
  transport, craft, combat). Elles gagnent des niveaux.
- **Automatisation** : assigner une invocation à une tâche ou un bâtiment ;
  puis chaînes complètes récolte → stockage → craft.
- **Combat** : deux modes, au choix du joueur à chaque rencontre.
  - Temps réel, dans le monde, les invocations se battent seules.
  - Tour par tour sur grille, avec points d'action et de mouvement.
- **Progression** : XP, niveaux jusqu'à un maximum, succès.
- **Défaite** : PV à zéro = retour à la maison. Pas de game over définitif.

## Contrôles

| Action | Clavier | Manette |
|---|---|---|
| Se déplacer | ZQSD / flèches | Stick gauche / croix |
| Récolter / démolir | E | A |
| Construire | Espace | X |
| Bâtiment suivant | R | RB |

## Scènes

| Scène | Rôle |
|---|---|
| `scenes/main.tscn` | Monde : grille, apparition des ressources, construction |
| `scenes/player.tscn` | Joueur |
| `scenes/tree.tscn`, `scenes/rock.tscn` | Ressources récoltables |
| `scenes/wall.tscn`, `scenes/workbench.tscn` | Bâtiments |
| `scenes/altar.tscn` | Autel d'invocation : bâtiment qui porte une invocation |
| `scenes/summon.tscn` | Invocation récolteuse |
| `ui/hud.tscn` | Inventaire et bâtiment sélectionné |

À venir : ennemi, arène de combat au tour par tour, coffre.

## Placeholders

Tous les visuels sont des `Polygon2D` de couleur unie nommés `Placeholder`,
à remplacer par des sprites.
