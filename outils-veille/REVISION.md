# Tenir à jour le référentiel des mesures CareWatch

Procédure reprise de BeeMyBlood. Depuis le 15 décembre 2026, la révision est quotidienne : la tâche programmée « carewatch-referentiel-quotidien » relit chaque jour les fiches d'un thème, à tour de rôle, et publie après contrôles (date `revise_le` du jour, journal `docs/referentiel/veille/journal.md`). Aucune validation humaine : un changement de niveau est appliqué quand une revue systématique, un essai ou une recommandation officielle lue le justifie, avec une note datée qui cite la source.

## Chaque jour (étapes reprises par la tâche programmée)

1. Lancer `python veille_pubmed.py` depuis ce dossier. Il rejoue les requêtes de `docs/referentiel/requetes_veille.json` depuis la dernière revue, écrit `docs/referentiel/veille/nouveautes_pubmed.json` et signale les références publiées devenues introuvables.
   Lancer aussi `python veille_openalex.py`. OpenAlex couvre toutes les disciplines, y compris la gestion et la sociologie des organisations, absentes de PubMed. Le script relève les revues de littérature qui citent une référence du référentiel, et les nouvelles revues Cochrane et Campbell sur ses thèmes. Il écrit `docs/referentiel/veille/nouveautes_openalex.json`. Commencer par les articles liés au plus grand nombre de fiches.
2. Pour chaque article nouveau, lire son résumé (E-utilities, efetch). Décider : sans objet, renforce une fiche, modifie une fiche, justifie une nouvelle fiche. Ne rien citer sans avoir lu le résumé ou le document officiel.
3. Une fois par trimestre, rouvrir les sources qui ne sont dans aucune base d'articles : pages officielles citées (OFSP, ANQ, Obsan, CFR, Sécurité des patients Suisse, NICE, HAS, KCE, AHRQ, OMS, IHI, OCDE, Health Foundation, King's Fund), nouvelle édition, lien cassé. Chercher aussi les synthèses de revues sur Epistemonikos, à la main.
4. Tenir compte des preuves venues de CareWatch. Quand un établissement mesure l'effet d'une mesure avant et après (plan d'action), la fiche concernée peut citer ce résultat comme réalisation, avec l'accord de l'établissement et sans chiffre sous le seuil de cinq. Les propositions des établissements et des associations sont examinées comme un article.
5. Mettre à jour `carewat.ch/referentiel/referentiel.json` :
   - `revise_le` : date du jour pour chaque fiche relue, même sans changement ;
   - `revisions` : ajouter `{ "date": "AAAA-MM-JJ", "note": "…" }` quand le contenu change ;
   - le niveau ne change que si une revue systématique, un essai ou une recommandation officielle le justifie ;
   - `revise_le` du fichier à la date de la revue.
6. Mettre à jour `derniere_revue` dans `requetes_veille.json` et écrire `docs/referentiel/veille/rapport_AAAA-MM.md` : articles examinés, fiches modifiées, fiches à créer, points à trancher.
7. Préparer les changements sur une branche, fusionner après contrôles et vérifier la mise en ligne.

## Règles communes

- Français simple, phrases courtes, sans tiret cadratin, sans deux-points pour structurer, sans « mais », « ce que », « ce qui ».
- Aucun chiffre sans source lue. Aucun établissement nommé comme exemple de faute.
- Les déclencheurs relient une fiche aux alertes et indicateurs : `motif:…`, `indicateur:…`, `alerte:…`, `maturite:gouvernance`.
