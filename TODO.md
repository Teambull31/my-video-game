# TODO

Chaque étape est jouable seule.

- [x] 1. Prototype : déplacement, récolte (bois, pierre), construction
      (mur, atelier), démolition, repousse des ressources, HUD.
- [x] 2. Craft à l'atelier : outil à niveaux qui accélère la récolte. Touche
      de démolition séparée.
- [x] 2b. Recettes : assurées par les bâtiments de production (étape 12).
- [x] 3. Vue isométrique : carte de 30 × 30 cases, caméra qui suit, sprites
      Kenney CC0, personnages animés dans 8 directions.
- [x] 3b. Plusieurs zones, sol varié (herbe, eau, chemins) : voir G, H, Q15.
- [x] 4. Première invocation : l'autel d'invocation crée une créature qui
      récolte seule (faite avant 2 et 3 pour voir l'automatisation tôt).
- [x] 5. Transport : l'invocation porte son butin et le livre au dépôt le
      plus proche (coffre ou autel).
- [x] 5b. Coffres à contenu propre, invocations transporteuses dédiées (M).
- [x] 6. Sauvegarde automatique (toutes les 20 s et à la fermeture) et
      chargement au lancement. F9 : nouvelle partie.
- [x] 7. Combat en temps réel : PV, ennemis au bord de la carte, attaque,
      autel du gardien, retour à la maison quand on est vaincu.
- [x] 8. Combat au tour par tour sur la grille (PM, PA, tours des alliés et
      des adversaires). T bascule entre temps réel et tour par tour.
- [x] 9. XP et niveaux : joueur (max 20), invocations et gardiens (max 10),
      sauvegardés.
- [x] 10. Habitat : murs et porte ferment une pièce ; lit, atelier et coffre
      donnent du confort, qui accélère la régénération. Le lit fixe le
      point de retour.
- [x] 11. Succès : 12 objectifs, notification à l'écran, liste avec Tab,
      sauvegardés.
- [x] 13. Récolte au clic gauche sur une ressource à portée (2,5 cases).
- [x] 12. Automatisation avancée : scierie (bois → planche), tailleur de
      pierre (pierre → brique), champ de maïs, nourriture mangée seule.
      Porte, lit et autel du gardien demandent des matériaux transformés.

## Feuille de route de la boucle d'amélioration

Une amélioration par tour, dans cet ordre sauf demande contraire.

- [x] A. Interface : panneau d'état avec barres, barre de construction,
      aide (F1).
- [x] B. Déplacements intelligents : invocations, gardiens et ennemis
      contournent les obstacles (AStarGrid2D). Les ennemis évitent les portes.
- [x] C. Lisibilité de la maison : murs transparents quand le joueur est
      à l'intérieur.
- [x] D. Déplacement à la souris : clic sur le sol pour marcher, clic sur
      une ressource lointaine pour s'en approcher.

Suite réordonnée à la demande (structure de RPG tactique : inventaire,
équipement, terrains, rues, tutoriel, capture). Inspiration de genre
uniquement : aucun nom, personnage, carte ou visuel d'un jeu existant.

- [x] E. Tutoriel : suite d'objectifs guidés pour les nouveaux joueurs
      (récolter, construire, invoquer, se défendre), avec récompenses.
- [x] F. Fenêtre d'inventaire à cases (touche I), objets avec icône et
      description.
- [x] G. Terrains : herbe, terre, eau, zones avec ressources propres (3b).
- [x] G2. Combat lisible : aide des touches à l'écran (exploration, combat,
      tour par tour), masquable dans les options (Échap) ; clic sur un ennemi
      pour l'attaquer ; message quand l'attaque ne peut pas porter.
- [x] H. Rues : chemins constructibles qui accélèrent la marche.
- [x] I. Créatures sauvages à capturer puis invoquer, avec explication
      en jeu.
- [x] J1. Butin : les ennemis vaincus lâchent pierre, maïs et pièces
      d'équipement (épée, plastron, amulette) selon une table de chances.
- [x] J2. Équipement : trois emplacements (arme, armure, bijou), bonus
      d'attaque et de PV.
- [x] K1. Trois sorts (1, 2, 3) : Éclair à distance, Soin, Renfort. Temps
      de recharge en temps réel, coût en PA au tour par tour.
- [x] K2. Tour par tour : cases de déplacement (bleu) et portée de l'Éclair
      (rouge) affichées ; clic sur une case pour s'y rendre, clic sur un
      ennemi pour le viser.
- [x] K. Classes de personnage : Aventurier, Guerrier, Mage, Dompteur,
      choisies dans les options (Échap), sauvegardées.
- [x] L1. Marchand (étal Blender près du départ) et monnaie : vendre des
      matériaux, acheter de l'équipement (E, fenêtre de boutique).
- [x] L2. Village : deux chaumières Blender près du marchand, un villageois
      (aventurier en bleu, sans hachette) qui flâne autour de chacune.
- [x] L3. Quêtes des villageois (E près d'eux) : livraisons et combats,
      payées en pièces, six quêtes en boucle.
- [x] M1. Coffres à contenu propre : les invocations y déposent, E les vide
      dans le sac, démolir rend le contenu, contenu sauvegardé.
- [x] M2. Autel de transport (6 bois, 4 planches, cristal orange) : sa
      pousse orange vide les coffres et rapporte à l'autel, donc au sac.
- [x] N. Jauge de restauration : 5 paliers nourris par production,
      livraisons, constructions, captures ; sol ravivé, +15 ressources max.
- [x] O1. Retours visuels : chiffres de dégâts, éclair rouge, secousse de caméra.
- [x] O2. Éclats de récolte (verts pour l'arbre, gris pour le rocher).
- [x] O3. Bruitages synthétisés (`tools/make_sounds.py`, CC0) : coups,
      récolte bois/pierre, pièces, sorts, construction, blessure.
- [x] O5. Cycle jour/nuit (6 min) : teinte du monde, aube et crépuscule
      orangés, fenêtres et lanternes allumées la nuit, horloge, sauvegardé.
- [x] Q15. Décors Blender dispersés sur 15 % des cases : fougère,
      champignons, souche, fleurs sur l'herbe ; cailloux, souche sur la terre.
- [x] O4. Musique d'ambiance composée et synthétisée (`tools/make_music.py`,
      CC0), en boucle au menu et en jeu, volume réglable dans les options.
- [x] P1. Menu principal « Terres d'Esprit » : continuer, nouvelle partie,
      quitter, sur une image composée des rendus Blender.
- [x] P2. Trois emplacements de sauvegarde, résumés et choisis dans le menu.
- [x] P3. Options : volume des bruitages et plein écran, dans
      `user://settings.cfg`, communs à toutes les sauvegardes.
- [x] Q1. Graphismes : arbre, rocher et sol en herbe modélisés et rendus
      avec Blender (`tools/render_assets.py`).
- [x] Q2. Graphismes : les trois autels modélisés avec Blender.
- [x] Q3. Graphismes : créature originale animée en 8 directions (ennemis
      et créatures capturées), à la place du mannequin teinté.
- [x] Q4. Graphismes : invocation récolteuse en « pousse » Blender animée.
- [x] Q5. Graphismes : gardien en golem de pierre Blender animé.
- [x] Q6. Graphismes : scierie et tailleur modélisés avec Blender.
- [x] Q7. Graphismes : coffre et atelier modélisés avec Blender.
- [x] Q8. Graphismes : lit et champ de maïs modélisés avec Blender ; rendu
      plus réaliste (bois veiné, tissu, arêtes biseautées, lumière
      d'appoint, débruitage), bâtiments de bois rendus à nouveau.
- [x] Q9. Graphismes : mur de rondins (chalet) et porche à lanterne
      modélisés avec Blender, un seul sprite par case.
- [x] Q10. Graphismes : terre Blender (2 variantes), herbe plus fournie
      avec fleurs, eau brillante ondulée ; décors rendus à nouveau.
- [x] Q11. Graphismes : arbre (écorce, racines, branches, touffes de
      feuilles) et rochers (relief de nuages, lichen) plus réalistes.
- [x] Q12. Graphismes : joueur en aventurier original Blender (tunique,
      sac à dos, hachette), marche et coup de hachette en 8 directions.
- [x] Q13. Graphismes : icônes du sac rendues avec Blender (9 objets).
- [x] Q14. Graphismes : créature, pousse et golem rendus à nouveau (peau
      duveteuse mouchetée, yeux brillants, cornes et pierre grenues).
- [x] Q. Graphismes : plus aucun visuel Kenney dans le jeu.

## Suite (après la première feuille de route)

- [x] R1. Rôdeur épineux (Blender) : ennemi de nuit plus vif et plus
      fragile, 60 % des apparitions nocturnes.
- [x] R2. Vignettes des bâtiments (rendus Blender) dans la barre de construction.
- [x] R3. Marche plus fluide : 8 images par pas pour le joueur et les PNJ.
- [x] R4. Effets de sorts rendus avec Blender (éclair, soin, renfort).
- [x] R5. Deuxième zone : forêt dense à l'est, ressources rares.

## Suite : vie de la forêt et finitions visuelles

- [x] S1. Sylvestre (Blender) : gardien moussu de la forêt de l'est,
      robuste et lent, apparaît sur les bords de la forêt.
- [x] S2. Ombres douces sous les personnages et les créatures.
- [x] S3. Eau animée : reflets qui ondulent (plusieurs images Blender).
- [x] S4. Lanternes et feux de camp décoratifs dans le village, allumés la nuit.
- [x] S5. Taille du cristal : un atelier qui change les cristaux en
      amulette de cristal (bijou rendu avec Blender).

## Suite : un village plus vivant

- [x] T1. Puits de pierre au toit de bardeaux au cœur du village (Blender).
- [x] T2. Pont de bois constructible pour franchir l'eau (Blender).
- [x] T3. Lucioles la nuit, papillons le jour (petits sprites Blender).
- [x] T4. Rives de sable au bord de l'eau (transitions rendues avec Blender).
- [x] T5. Champignons lumineux dans la forêt de l'est, qui brillent la nuit.

## Suite : la nature s'anime

- [x] U1. Papillons qui battent des ailes (2 images Blender en bande).
- [x] U2. Pont dans les deux sens : variante tournée, choisie selon l'eau voisine.
- [x] U3. Lapins sauvages (Blender) qui gambadent dans les prés et fuient le joueur.
- [x] U4. Clôture de bois constructible, bloquante, rendue avec Blender.
- [x] U5. Fumée qui monte des cheminées des maisons (particules, sprite Blender).

## Suite : un monde plus habité

- [x] V1. Angles de clôture : piquet central et demi-lisses vers chaque voisine (Blender).
- [x] V2. Canards (Blender) qui nagent sur l'eau et s'envolent à l'approche du joueur.
- [ ] V3. Moulin à vent décoratif au village, ailes qui tournent (Blender, plusieurs angles).
- [ ] V4. Pluie de temps en temps : gouttes Blender, ciel assombri, flaques sur le sol.
- [ ] V5. Épouvantail (Blender) près des champs, qui éloigne les corbeaux… et les lapins.
- [ ] V6. Musique d'ambiance originale générée en local avec ACE-Step 1.5 (CLAUDE.md), à la place de la boucle de make_music.py.

## Vallée des Veilleurs

- [x] W1. Accueil illustré, choix de classe et avertissement avant de remplacer une sauvegarde.
- [x] W2. Héros, villageoises, créatures du pré, végétation, marché et maisons redessinés. Rives, lisières et lumière du sol.
- [x] W3. Interaction à distance, zoom, marqueurs de quête et volet de construction cliquable.
- [x] W4. Tour par tour par défaut, ordre des tours, aperçus des trajets et des sorts, Brasier, placement du renfort, fuite et bilan de combat.
- [x] W5. Tests de l’aventure et des commandes tactiques à la souris.
- [x] W6. Bestiaire animé, constructions et éclairages du village illustrés.
- [x] W7. Rôdeur mobile, racines annoncées du sylvestre, ligne de vue pour Éclair et décors atténués en combat.
- [x] W8. Carte interactive de la vallée, itinéraires et raccourcis vers les destinations accessibles.
- [x] W9. Tests des nouvelles rencontres, de la carte au clavier et à la souris et du trajet après reprise de partie.
- [x] W10. Sélection illustrée des quatre classes, portraits et animations distinctes.
- [x] W11. Capacités de classe, relance par tour et prévisualisation des PV de toutes les cibles.
- [x] W12. Tests des classes à la souris et au clavier, raccourcis lisibles sur AZERTY.
