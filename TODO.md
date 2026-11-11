# TODO

Chaque étape est jouable seule.

- [x] 1. Prototype : déplacement, récolte (bois, pierre), construction
      (mur, atelier), démolition, repousse des ressources, HUD.
- [x] 2. Craft à l'atelier : outil à niveaux qui accélère la récolte. Touche
      de démolition séparée.
- [x] 2b. Recettes : assurées par les bâtiments de production (étape 12).
- [x] 3. Vue isométrique : carte de 30 × 30 cases, caméra qui suit, sprites
      Kenney CC0, personnages animés dans 8 directions.
- [ ] 3b. Plusieurs zones, sol varié (herbe, eau, chemins).
- [x] 4. Première invocation : l'autel d'invocation crée une créature qui
      récolte seule (faite avant 2 et 3 pour voir l'automatisation tôt).
- [x] 5. Transport : l'invocation porte son butin et le livre au dépôt le
      plus proche (coffre ou autel).
- [ ] 5b. Coffres à contenu propre, invocations transporteuses dédiées.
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
