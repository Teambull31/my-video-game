# Terres d’Esprit — La vallée des Veilleurs

## Concept

RPG solo en 2D isométrique (cases en losange 2:1, comme Dofus). Le joueur récolte, fabrique, construit sa
maison et son habitat, invoque des créatures et leur confie les tâches.
L'automatisation grandit au fil du jeu : au début tout est manuel, à la fin
la base tourne seule.

Bac à sable sans fin. La progression est bornée par un niveau maximum
(joueur et invocations) et jalonnée par des succès.

## Mécaniques

- **Carte de la vallée**. M met le monde en pause hors combat et affiche la
  grille isométrique. Les raccourcis comparent les chemins accessibles avec
  la grille A* du joueur. Un clic sur la carte ou une destination lance la
  marche. Pour le marchand et les cristaux, le chemin s’arrête sur une case
  voisine libre. Une direction manuelle, un nouveau clic au sol ou le début
  d’un combat annule le trajet.
- **Récolte** : frapper une ressource (arbre, rocher) plusieurs fois pour
  obtenir des matériaux. Les ressources repoussent.
- **Construction** : poser des bâtiments sur la grille isométrique contre des
  matériaux. Démolir rembourse.
- **Habitat** : des murs et une porte ferment une pièce (80 cases max). À
  l'intérieur, le confort (1 + lit 3 + atelier 1 + coffre 1) accélère la
  régénération des PV. La porte laisse passer le joueur et ses alliés, pas
  les ennemis. Le lit fixe le point de retour. Les murs de la pièce où se
  trouve le joueur deviennent transparents.
- **Craft** : l'atelier améliore l'outil du joueur (plus de coups par
  frappe, 4 niveaux). Recettes d'objets à venir.
- **Invocations** : créatures invoquées, chacune avec un métier (récolte,
  transport, craft, combat). Elles gagnent des niveaux.
- **Transport** : une invocation porte 4 matériaux, puis les livre au dépôt
  le plus proche (coffre ou autel). Poser des coffres près des ressources
  raccourcit les trajets. Un coffre (`scripts/chest.gd`) garde ce qu'on y
  dépose : E dessus le vide dans le sac, le démolir rend son contenu ; un
  autel verse directement dans le sac. L'« Autel de transport » (6 bois,
  4 planches) invoque une transporteuse (`scripts/carrier.gd`, pousse
  orange) : elle prend jusqu'à sa capacité dans le coffre non vide le plus
  proche et la rapporte à l'autel le plus proche.
- **Automatisation** : chaîne complète. Les invocations récoltent et
  livrent ; la scierie change 2 bois en 1 planche, le tailleur 2 pierre en
  1 brique, le champ donne du maïs. Planches et briques servent à la porte,
  au lit et à l'autel du gardien. Le maïs est mangé seul sous la moitié
  des PV (+5 PV).
- **Combat** : le tour par tour est activé pour les nouvelles parties. T change de mode hors combat. Le mode est sauvegardé.
  - Temps réel, dans le monde, les gardiens se battent seuls.
  - Tour par tour : un ennemi proche met le monde en pause. Le héros
    reçoit 3 PM et 6 PA par tour. Une attaque coûte 3 PA et
    touche une case voisine. En tour par tour, les touches de direction
    suivent les axes de la grille.
- **Sauvegarde** : automatique, dans `user://save.json`. Inventaire, outil,
  position et bâtiments. Les ressources sont retirées au hasard à chaque
  lancement.
- **Progression** : XP et niveaux. Joueur (max 20) : XP par récolte,
  amélioration d'outil et victoire ; +1 dégât et +5 PV par niveau.
  Invocation récolteuse (max 10) : XP par matériau livré ; plus rapide et
  porte plus. Gardien (max 10) : XP par victoire. 
- **Aide des touches** : bandeau au-dessus de la barre d’actions, selon la situation
  (exploration, ennemi proche, tour par tour), avec les touches réelles du
  clavier lues dans l'Input Map. Masquable dans les options (Échap), choix
  sauvegardé. En temps réel, cliquer sur un ennemi pour le frapper s'il est à portée, sinon
  s'approcher. Une attaque sans cible à portée affiche un conseil.
- **Équipement** (`scripts/equipment.gd`) : trois emplacements (arme,
  armure, bijou). Épée : attaque +3. Plastron : PV max +10. Amulette :
  attaque +1, PV max +5. Dans le sac (I), cliquer une pièce l'équipe,
  cliquer un emplacement la retire. Sauvegardé.
- **Tour par tour**. Un clic sur une créature à proximité engage son groupe.
  Les portraits indiquent l’ordre des tours. Le survol des cases bleues
  montre le trajet et le coût en PM. Un clic sur l’ennemi déclenche une
  frappe au contact ou un Éclair à distance. Les adversaires contournent les
  obstacles en quatre directions. On peut fuir hors du corps à corps. La
  fuite ou la défaite suspend l’engagement automatique pendant quatre secondes.
  Le bilan de victoire indique le nombre de tours, les XP, les captures et le butin.
  - Le diablotin peut frapper deux fois au contact. Le rôdeur a 4 PM,
    frappe une fois et utilise au plus deux des PM restants pour s’éloigner.
  - Le sylvestre dispose de 2 PM. À quatre cases ou moins de sa cible, il
    annonce une attaque en croix. Les racines jaillissent à son prochain tour
    et retirent 10 PV aux adversaires présents dans la zone. La marque reste
    au sol quand le lanceur est repoussé. Sa défaite ou sa capture l’annule.
  - Le décor proche des combattants devient translucide. Les personnages
    extérieurs au combat s’effacent et la grille reste éclairée de nuit.
- **Butin** : un ennemi vaincu lâche, selon `Combat.enemy_loot`, pierre
  (60 %), maïs (40 %), épée (12 %), plastron (12 %), amulette (8 %). Le
  butin va droit dans le sac. Une créature capturée ne lâche rien.
- **Sorts**. Les icônes affichent le coût en PA ou le délai de recharge.
  Éclair inflige 6 dégâts à 4 cases (2 s ou 3 PA). En mode tactique, les
  obstacles pleins et les combattants interceptent la ligne de vue. L’eau
  laisse passer le tir. Brasier peut passer au-dessus des obstacles. Soin rend 8 PV (6 s ou
  3 PA). Renfort place un allié pour 25 s de temps d’exploration (30 s ou
  4 PA). Brasier inflige 4 dégâts en croix à 4 cases (5 s ou 3 PA).
  En combat tactique, il repousse les ennemis des branches d’une case si
  elle est libre. Les dégâts et soins gagnent un point par niveau.
- **Capture** : un ennemi dont les PV sont à la moitié ou moins se capture
  (C, 3 pierre ; 3 PA au tour par tour). Il donne un « esprit ». L'« Autel
  de l'esprit » (1 esprit, 4 pierre) invoque la créature, qui combat pour
  le joueur. Expliqué par deux objectifs du tutoriel et par l'aide des
  touches en combat.
- **Rues** : le « Chemin » (1 pierre) se pose comme un bâtiment, se traverse
  (alliés et ennemis) et multiplie par 1,5 la vitesse du joueur et des
  invocations.
- **Terrains** : herbe, terre et eau tirés d'un bruit (`scripts/ground.gd`).
  L'eau bloque la marche, la construction et les chemins ; départ et bords
  restent au sec. Les arbres poussent sur l'herbe, les rochers sur la terre
  (80 % des cas).
- **Forêt de l'est** : colonnes x ≥ 23 (`Ground.forest_from_x`), sol plus
  sombre. Jusqu'à 70 ressources en plus du reste du monde : sapins (bois,
  modèle `pine`) et, une fois sur 8, un cristal turquoise (`crystal`, 6 coups,
  1 « cristal », ressource rare) que le marchand paie 12 pièces. Rien
  d'autre n'y pousse ; la forêt repousse au rythme des autres ressources.
- **Volet de construction** : une case par bâtiment, avec sa vignette
  (bas du sprite, `Hud.thumbnail_region`), son nom et son coût ; la case
  choisie est dorée, celles qu'on ne peut pas payer sont atténuées.
- **Sac** : fenêtre de 20 cases (I), une case par sorte d'objet, fiche au
  survol. Catalogue dans `scripts/items.gd`. Icônes 128 × 128 rendues avec
  Blender (`ICONS` dans `tools/render_assets.py`, `assets/generated/icons/`).
- **Tutoriel** : 10 objectifs guidés (récolter, construire, améliorer l'outil,
  invoquer, livrer, produire, s'abriter, combattre, capturer, invoquer la
  créature capturée), affichés dans le panneau
  d'état, chacun avec une récompense en matériaux.
- **Succès** : 15 objectifs (récolte, construction, invocation, livraison,
  combat, outil, confort, niveau), liste dans `scripts/achievements.gd`.
- **Retours de coup** : chaque blessure affiche un chiffre qui monte et
  s'efface, et le sprite rougit brièvement ; le joueur blessé secoue la
  caméra. Réglages en `@export` dans `fighter.gd` et `player.gd` ; les
  tweens tournent aussi pendant la pause du tour par tour. Chaque coup de
  récolte projette des éclats (`chip_color` de la ressource).
- **Classes**. Le choix du héros détermine son apparence et sa capacité
  tactique. Les options permettent d’en changer hors combat. Les identifiants
  de sauvegarde sont conservés. Le guerrier gagne 15 PV et 2 points d’attaque,
  le mage 3 points de puissance et une recharge accélérée en temps réel.
  Le dompteur capture dès 70 % des PV et double la durée de Renfort.
  Ces bonus s’ajoutent à l’équipement.
- **Capacité de classe**. La touche 5 donne accès au bond de l’aventurier,
  à la percée du guerrier, à l’éclair à rebond du mage ou au golem du
  dompteur. La relance et le golem sont propres au combat en cours.
  La prévision et la résolution de ces capacités partagent les mêmes
  fonctions de ciblage et de dégâts dans `scripts/class_skill.gd`.
  L’aperçu des PV couvre aussi la frappe, Éclair et Brasier.
- **Marchand** (`scripts/merchant.gd`, `scenes/merchant.tscn`) : étal posé
  au lancement sur la case `World.merchant_cell` (18, 13), indestructible.
  E dessus ouvre la boutique (E ou Échap la ferme). Il achète bois 1,
  pierre 1, planche 3, brique 3, maïs 2 pièces, et vend épée 25, plastron
  25, amulette 30 pièces. La « pièce » est un objet du sac.
- **Village** (`World._build_village`, désactivable par `build_village`) :
  le marchand, deux chaumières (`scenes/house.tscn`, cases 19,13 et 17,11)
  et un villageois par maison (`scripts/villager.gd`) qui flâne à 3 cases
  autour, s'arrête 1,5 à 4 s, contourne les obstacles. Maisons
  indestructibles, non sauvegardées (recréées au lancement).
- **Quêtes** (`scripts/quests.gd`) : E près d'un villageois accepte la
  quête en cours, lui reparler une fois l'objectif rempli la paie en
  pièces. Six quêtes en boucle : livrer bois, planches, maïs, briques, ou
  vaincre 2 ennemis, capturer une créature (comptés depuis l'acceptation).
  Affichée sous l'objectif du tutoriel, sauvegardée.
- **Restauration du monde** (`scripts/restoration.gd`) : points = 2 par
  objet produit, 1 par livraison, 3 par construction, 10 par capture.
  Paliers 40 / 150 / 400 / 1000 : Désolé, Renaissant, Verdoyant,
  Florissant, Luxuriant. Chaque palier ravive la teinte du sol (de
  `barren_tint` au blanc) et ajoute 15 ressources au maximum du monde.
  Calculée sur les compteurs des succès : rien à sauvegarder.
- **Bruitages** (`scripts/sfx.gd`, classe statique `Sfx.play(&"nom")`) :
  sept sons synthétisés par `tools/make_sounds.py` (domaine public) dans
  `assets/sounds/` : hit, hurt, chop, stone, coin, spell, build. Six voix,
  hauteur légèrement variée, jouent aussi pendant la pause du tour par
  tour.
- **Jour et nuit** (`scripts/day_night.gd`, CanvasModulate) : une journée
  dure 6 min ; la teinte suit un dégradé (nuit bleue, aube et crépuscule
  orangés). De 19 h à 5 h, les lumières du groupe `night_lights`
  (fenêtre des chaumières, lanterne du porche) s'allument. Horloge dans le
  panneau d'état ; heure et jour sauvegardés. Le temps s'arrête pendant le
  tour par tour. En dehors de la forêt, la nuit, les apparitions ont
  60 % de chances de donner un rôdeur épineux (11 PV, 4 dégâts). Lorsqu’il
  n’y en a aucun, la dernière place lui est réservée. Les sylvestres
  (22 PV, 5 dégâts de base, 12 XP) apparaissent en forêt. Une première
  rencontre est prévue sur une case accessible près de sa lisière.
- **Défaite** : PV à zéro = retour à la maison. Pas de game over définitif.

## Menu principal

`ui/main_menu.tscn` propose de continuer, commencer une partie ou quitter.
La création affiche les bonus de chaque classe et signale tout emplacement occupé avant le lancement.
Le menu utilise l’illustration `assets/illustrations/vallee.png`. Trois
emplacements de sauvegarde (liste avec niveau et nombre de bâtiments) :
l'emplacement 1 reste `user://save.json`, les autres `save_2.json`,
`save_3.json`. Les tests utilisent `user://test_save*`.

## Réglages

`scripts/settings.gd` : volume des bruitages (0 à 1, échelle en dB) et
plein écran, dans les options (Échap), gardés dans `user://settings.cfg`
pour toutes les parties, appliqués dès le menu principal.

## Musique

`tools/make_music.py` compose une boucle de 25 s (domaine public) :
nappe d'accords do, la mineur, fa, sol, basse, mélodie pentatonique tirée
d'une graine fixe, écho. `scenes/music.tscn` la joue en boucle au menu et
en jeu ; son volume se règle dans les options (`Settings.music_volume`).

Prévu (V6) : remplacer cette boucle par une musique originale générée en
local avec ACE-Step 1.5 (modèle MIT, installé hors du dépôt, voir
CLAUDE.md), convertie en WAV 16 bits mono pour `scripts/music.gd`.

## Contrôles

| Action | Clavier | Manette |
|---|---|---|
| Se déplacer | ZQSD / flèches | Stick gauche / croix |
| Récolter / utiliser l'atelier | E | A |
| Marcher, récolter, parler ou ouvrir la boutique | Clic gauche | — |
| Zoom | Molette | — |
| Éclair, Soin, Renfort, Brasier | 1 à 4 | Stick droit |
| Annuler la visée | Clic droit ou Échap | B |
| Fuir hors du corps à corps | G | RB |
| Capture | C | RT |
| Sac | I | LB |
| Démolir | X | B |
| Attaquer | F | Y |
| Changer de mode de combat | T | Back |
| Fin du tour (tour par tour) | Entrée | Start |
| Construire | Espace | X |
| Bâtiment suivant | R | RB |
| Liste des succès | Tab | LB |
| Aide | F1 | — |
| Nouvelle partie (efface la sauvegarde) | F9 | — |

## Scènes

| Scène | Rôle |
|---|---|
| `scenes/main.tscn` | Monde : grille, apparition des ressources, construction |
| `scenes/player.tscn` | Joueur |
| `scenes/wood_pile.tscn`, `scenes/stone_ruin.tscn` | Ressources récoltables |
| `scenes/wall.tscn`, `scenes/door.tscn`, `scenes/bed.tscn`, `scenes/workbench.tscn` | Bâtiments |
| `scenes/altar.tscn` | Autel d'invocation : crée une invocation, sert de dépôt |
| `scenes/chest.tscn` | Coffre : dépôt pour les invocations |
| `scenes/merchant.tscn` | Étal du marchand : boutique en pièces |
| `scenes/summon.tscn` | Invocation récolteuse |
| `scenes/guard_altar.tscn` | Autel du gardien : crée une invocation combattante |
| `scenes/guardian.tscn`, `scenes/enemy.tscn` | Combattants autonomes |
| `scenes/sawmill.tscn`, `scenes/stonecutter.tscn`, `scenes/field.tscn` | Bâtiments de production |
| `ui/hud.tscn` | Inventaire et bâtiment sélectionné |



## Décors du sol

`Ground.decor_at` place un petit décor sur environ 15 % des cases d'herbe
(fougère, champignons, souche, fleurs) ou de terre (cailloux, souche),
choisi par la position : toujours le même d'une partie à l'autre. Dessinés
par le sol, sous tout le reste : ils ne gênent ni la marche ni la
construction.

## Graphismes

Vue isométrique : `scripts/iso.gd` convertit grille et monde. Le monde est
en pixels natifs des assets (case de 256 × 128), la caméra zoome à 0,5.

Rives de sable : toute case de terre ferme qui touche l'eau (haut, bas,
gauche ou droite) est dessinée en sable (Ground.is_shore, sand_textures),
sans décor. Deux tuiles Blender : sable fin à rides, galets, coquillages,
roseaux secs. Purement visuel : la rive se joue comme l'herbe ou la terre.

Eau animée : 4 images Blender (`water(frame)`) où les rides et les
teintes glissent sur un petit cercle, avec des reflets clairs sur les
crêtes ; le sol les joue en boucle à 3 images/s (`Ground.water_fps`).

Taille du cristal : atelier constructible (4 planches, 4 briques), dernier
de la barre. Toutes les 10 s, il change 2 cristaux en une amulette de
cristal, bijou plus fort que l'amulette du marchand (attaque +2, PV max +12).
Établi de pierre, meule à manivelle et coupe de cristaux, et icône d'amulette
au serti d'argent, tous rendus avec Blender.

Champignons lumineux : 14 touffes de champignons bleu-violet (Main.
glow_mushroom_count) posées au début de partie sur des cases libres de la
forêt de l'est, toujours aux mêmes endroits (tirage fixé par terrain_seed).
Aucun arbre ne repousse sur leur case. La nuit, l'image allumée (lamelles et
points turquoise) et une lueur bleutée s'affichent. Rendus avec Blender.

Fumée de cheminée : chaque maison du village (house.tscn) laisse monter
du haut de sa cheminée (nœud Smoke, 218 px au-dessus du pied) 8 bouffées
de fumée qui grossissent, tournent, dérivent au vent vers la droite et
s'effacent en 4 s. La bouffée est une icône Blender (fx/smoke) : boules
grises douces agglutinées.

Canards : 5 canards (Main.duck_count) apparaissent sur des cases d'eau
libre tirées au hasard. Ils alternent pauses et nages lentes, et font
demi-tour à la rive ou devant un pont. Quand le joueur passe à moins de
230 px (Duck.flee_radius), ils s'envolent à l'opposé en battant des ailes,
montent, s'effacent, puis reviennent se poser au même endroit 6 à 12 s
plus tard, une fois le joueur éloigné. Sprite Blender en bande de trois
images (nage dans un anneau de rides, ailes levées, ailes étendues),
retourné selon la direction. Non sauvegardés.

Lapins : 6 lapins (Main.rabbit_count) apparaissent sur des cases d'herbe
libres hors de la forêt. Ils alternent pauses et petits bonds au hasard,
contournent arbres, eau et bâtiments, et détalent à l'opposé du joueur
quand il passe à moins de 260 px (Rabbit.flee_radius). Sprite Blender en
bande de deux images (assis, en plein bond cabré, ombre portée incluse),
retourné selon la direction. Non sauvegardés : de nouveaux lapins à chaque
partie.

Papillons et lucioles : la scène ambient.tscn, enfant du joueur, sème autour
de lui des particules (CPUParticles2D en coordonnées du monde) : 8 papillons
orangés le jour (groupe day_life) qui battent des ailes (bande de 2 images,
ailes à plat et relevées, collée par tools/make_strip.py ; 30 à 45 battements
par vie de 9 s), 28 lucioles qui clignotent en lumière
additive la nuit (groupe night_lights). Les deux insectes sont rendus avec
Blender (fx/butterfly, fx/firefly).

Pont : bâtiment constructible (6 planches), dernier de la barre, qui ne se
pose que sur une case d'eau (Building.on_water) : il remplace l'eau et se
traverse comme un chemin, ennemis compris. Le démolir rend les planches et
remet l'eau. Tablier de planches inégales, poutres et garde-corps de rondins
rendus avec Blender. Le tablier enjambe l'axe de la grille le moins
mouillé : avec de l'eau des deux côtés en x, il se pose en travers selon y
(sprite bridge_y, même pont tourné d'un quart de tour dans Blender, soleil
fixe). L'orientation est sauvegardée avec le pont (AxisBuilding).

Clôture : bâtiment constructible (1 bois), dernier de la barre, qui bloque
le passage sans fermer de pièce. Un piquet central taillé en pointe et une
demi-lisse de rondins vers chaque clôture voisine (sprites fence_post et
fence_arm_0 à 3, rendus avec Blender, empilés bras arrière, piquet, bras
avant) : lignes droites, angles, T et croix se raccordent seuls. Main
relie la clôture et ses voisines à la pose et à la démolition. Seule, elle
reste droite selon x.

Le puits de pierre du village, en [20, 15], reste un décor bloquant.
Les deux lanternes et le feu de camp ont des illustrations en couleur.
La nuit, une passe additive et des lumières orangées renforcent leur éclat.

Ombres : chaque personnage (joueur, ennemis, invocations, villageois)
instancie `scenes/shadow.tscn` sous son sprite. L'ombre douce est rendue
avec Blender (`shadow()` : boule invisible à la caméra, soleil zénithal
large, disque « attrape-ombre ») et reste au sol pendant les bonds.

Les illustrations originales d’ImageGen sont dans `assets/illustrations/`.
Les [feuilles des classes](docs/illustrations-classes.md) fournissent les poses
de l’écran de création, le portrait du HUD et les animations en jeu.
Le héros, les villageoises, les ennemis et les invocations utilisent
les poses de `scripts/illustrated_sprite.gd`. Les quatre lignes de
`bestiaire.png` représentent le rôdeur, le sylvestre, le golem et la pousse.
Les ateliers, autels, meubles, ressources, murs et portes partagent leurs
illustrations entre les scènes et les vignettes de construction. Le shader
`sol.gdshader` et les bordures de `scripts/terrain_details.gd` complètent
le terrain. Les anciens rendus Blender de ces éléments restent disponibles.

### Ressources Blender et historique des modèles

Décors originaux : modèles 3D rendus en sprites isométriques par
`tools/render_assets.py` (Blender), dans `assets/generated/` : herbe (4
variantes, touffes de trois teintes, fleurs), terre (2 variantes,
cailloux, brins secs), arbre (écorce en relief, racines, branches,
houppier de touffes), rocher (déformé par un relief de nuages, lichen), eau (brillante, ondulée), chemin, et les trois autels (socle de
pierre et cristal lumineux : violet, doré, vert), la scierie (établi,
rondin, lame circulaire, planches) et le tailleur (billot, bloc, maillet,
pile de briques), le coffre (bois cerclé de fer, serrure dorée) et
l'atelier (établi, scie, marteau, étau), le lit (tête de lit arrondie,
couverture rabattue, oreiller) et le champ de maïs (sillons, tiges,
épis). Matériaux procéduraux : bois veiné (`wood`), tissu (`fabric`),
arêtes biseautées (`bevel`, appliqué par `box`) ; lumière d'appoint
froide et débruitage Cycles. Mur : rondins croisés aux angles, bouts à
cernes, torchis, mousse au pied. Porte : porche ouvert (poteaux,
linteaux, seuil de planches, lanterne). Créature à cornes en 8
directions (repos, bonds, attaque : 72 images dans
`assets/generated/creature/`), assemblée par
`tools/make_creature_frames.py` ; elle servait aux créatures capturées (teinte verte). Peau mouchetée au reflet
velouté, yeux brillants, cornes grenues ; golem en pierre grenue. L’ancien modèle du
joueur est un aventurier (tunique verte, ceinture, bottes, sac à dos, hachette), articulé
aux hanches et aux épaules (`hero()`, `HERO_FRAMES`) : repos, marche en
8 images par pas (jambes et bras en cosinus, rebond à chaque appui, 0,4 s
par cycle ; aussi pour les villageois), coup
de hachette par-dessus la tête, dans `assets/generated/hero/`. Variante « pousse » (corps bleu
pâle, tige et deux feuilles, sans cornes ni queue) pour l'invocation
récolteuse, dans `assets/generated/sprout/` (`make_creature_frames.py
sprout`). Variante « golem » (bloc de pierre biseauté, yeux dorés
lumineux, deux poings) pour le gardien, dans `assets/generated/golem/`.

Plus aucun visuel provisoire en jeu. Les packs Kenney restent dans
`assets/kenney/` sans être utilisés par les scènes.
