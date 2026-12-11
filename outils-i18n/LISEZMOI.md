# Outils de traduction CareWatch™

Le site est écrit en français dans `carewat.ch/index.html`. Les traductions (de, it, rm, en) sont dans `carewat.ch/i18n/<langue>.json`, lues par `carewat.ch/i18n/i18n.js`.

Quand un texte français change ou qu'un nouveau texte est ajouté :
1. `node extract.js` liste les textes affichables dans `chaines.json` (ne PAS relancer sans comparer : les numéros de lot `trad/src_NN.json` en dépendent).
2. Traduire les textes nouveaux. Le plus simple : les ajouter dans `extras.json` (clé = texte français exact, valeur = [en, de, it, rm]). Les consignes de style sont dans `trad/CONSIGNES.md`.
3. `node assembler.js` regénère les quatre fichiers `carewat.ch/i18n/*.json` (lots + extras).
4. Changer `CW_I18N_VERSION` dans `index.html` (balise script avant `i18n.js`) pour forcer le rechargement des fichiers par les navigateurs.

Les traductions sont automatiques : relecture humaine à prévoir, surtout pour le romanche (rumantsch grischun) et les textes juridiques.
