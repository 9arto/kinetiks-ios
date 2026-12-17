# Kinetiks iOS — essai

Petite coque iPhone (iOS 26) autour de l'appli web Kinetiks : la barre d'onglets, le bouton du profil
et le bandeau de repos sont de vrais composants Apple en « Liquid Glass ». Le contenu reste l'appli web en ligne,
inchangée (https://9arto.github.io/Kinetiks/).

- `App/Shell.swift` : la coque (onglets, bouton, bandeau, page web).
- `App/bridge.js` : le pont, injecté dans la page (cache les éléments web remplacés, signale l'état).
- `UITests/` : parcours automatique avec le profil démo, captures d'écran.
- `.github/workflows/essai.yml` : GitHub fabrique l'appli, la lance dans un iPhone simulé, garde captures et vidéos.

Essai uniquement : pas de signature Apple, pas de publication, aucune donnée personnelle.
