# Terres d’Esprit

RPG solo isométrique sous Godot 4.7.2. Ouvre `project.godot` et lance le jeu avec **F5**. Depuis le terminal, utilise `godot --path .` à la racine du dépôt.

[Accueil](docs/apercus/accueil.webp) · [Village](docs/apercus/village.webp) · [Nuit](docs/apercus/nuit.webp) · [Carte](docs/apercus/carte.webp) · [Construction](docs/apercus/construction.webp) · [Trajet en combat](docs/apercus/combat.webp) · [Brasier](docs/apercus/brasier.webp) · [Renfort de nuit](docs/apercus/renfort.webp) · [Racines](docs/apercus/racines.webp)

## Première partie

Choisis un emplacement libre, puis **Nouvelle partie** et une classe. Un emplacement occupé est remplacé au lancement de la nouvelle aventure. La classe reste modifiable dans les options.

- Clique sur le sol pour marcher. Clique sur un arbre ou un rocher pour t’en approcher et donner un coup. Répète pour récolter.
- Clique sur une villageoise marquée **!** pour prendre une quête, ou sur l’étal pour commercer. La molette règle le zoom.
- Ouvre la **Carte** avec **M**. Survole le terrain ou un raccourci pour voir le trajet. Clique pour partir à pied. Une touche de direction, un nouveau clic au sol ou un combat interrompt la marche.
- Ouvre **Bâtir** et choisis un plan. Oriente ton personnage puis appuie sur **Espace** ou clique sur **Action** pour construire.
- Clique sur une créature rouge dans le pré à gauche du village pour engager son groupe. **T** change le mode de combat hors affrontement.

## Choisir sa classe

![Les quatre classes de la vallée](docs/apercus/classes.webp)

En combat tactique, appuie sur **5** ou clique sur ton portrait dans la barre des sorts. Vise une case dorée. La capacité revient deux tours après son utilisation. Sur AZERTY, les raccourcis 1 à 5 fonctionnent sans Maj.

| Classe | Capacité tactique | Coût | Effet |
| --- | --- | --- | --- |
| Aventurier | Bond agile | 3 PA | Saute jusqu’à 4 cases, même derrière un obstacle, sans consommer de PM. |
| Guerrier | Percée solaire | 3 PA | Fonce en ligne droite jusqu’à un ennemi à 4 cases ou moins et frappe avec 3 dégâts supplémentaires. |
| Mage | Arc stellaire | 3 PA | Vise un ennemi visible à 4 cases ou moins. L’éclair rebondit pour la moitié des dégâts, arrondie au supérieur, sur un autre adversaire visible à 3 cases de la cible. |
| Dompteur | Garde de pierre | 4 PA | Place un golem de 25 PV à 3 cases ou moins. Il combat à tes côtés jusqu’à sa défaite ou la fin du combat. Un seul à la fois. |

## Combat tactique

Chaque tour commence avec **6 PA** pour les actions et **3 PM** pour les déplacements. Survole une case bleue pour prévisualiser le trajet. Clique sur un adversaire pour frapper au contact ou lancer Éclair à distance.

| Touche | Sort | Effet au niveau 1 sans bonus |
| --- | --- | --- |
| 1 | Éclair | 3 PA, 6 dégâts jusqu’à 4 cases en ligne de vue |
| 2 | Soin | 3 PA, rend 8 PV au héros |
| 3 | Renfort | 4 PA, place un allié sur une case libre à 2 pas maximum |
| 4 | Brasier | 3 PA, 4 dégâts en croix à 4 pas maximum, repousse les cibles autour du centre |

Clique sur une icône puis vise une case. Le soin est immédiat. Un clic droit ou **Échap** annule la visée. Une seconde pression sur le raccourci active la visée automatique. **Entrée** termine le tour. **G** permet de se replier hors du corps à corps. **C** capture une créature voisine affaiblie contre 3 pierres et 3 PA.

### Lire le terrain

Survole un ennemi ou une zone de sort pour voir les PV avant et après l’attaque. Une perte indiquée en rose annonce un coup fatal. Le [trajet de l’Arc stellaire](docs/apercus/prevision.webp) indique aussi la seconde cible avant de [déclencher le sort](docs/apercus/arc-stellaire.webp).

Un arbre, un rocher ou un combattant bloque ton Éclair. Déplace-toi pour dégager le tir ou lance Brasier par-dessus l’obstacle. Survole les portraits en haut de l’écran pour connaître les attaques ennemies.

- Les **diablotins** du pré peuvent frapper deux fois au contact.
- Le **rôdeur** apparaît la nuit. Il dispose de 4 PM, frappe une fois et peut reculer de deux cases.
- Le **sylvestre** de la forêt marque une croix orange. Sors de la zone ou élimine-le avant son prochain tour pour éviter les 10 dégâts. Pour le trouver, ouvre la carte et clique sur **Sylvestre**.

## Tests

Sur une copie fraîche du dépôt, commence par importer les ressources.

```sh
godot --headless --path . --import
godot --headless --path . --script res://tests/smoke_test.gd
godot --headless --path . --script res://tests/tactical_test.gd
godot --headless --path . --script res://tests/encounters_test.gd
godot --headless --path . --script res://tests/classes_test.gd
godot --headless --path . --script res://tests/adventure_test.gd
```
