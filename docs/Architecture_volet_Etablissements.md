# CareWatch · Architecture en trois volets et volet Établissements

Version 0.1, 11 décembre 2026. Prolonge le dossier modulaire de juillet 2026 (socle commun, volets Navigation et Observatory).

## 1. Trois volets sur un socle commun

Chaque volet sert une famille d'utilisateurs et une seule finalité.

| Volet | Pour qui | Finalité | Modules |
|---|---|---|---|
| Navigation | Patient·e·s, proches, professionnel·le·s qui cherchent leur chemin | S'orienter, connaître ses droits, trouver de l'aide | N1 à N8 (inchangés) |
| Observatoire | Patient·e·s, proches et professionnel·le·s témoins, comme répondant·e·s ; recherche | Mesurer l'équité des soins et publier les résultats | O1 Expérience et équité, O3 Inégalités, O5 Données ouvertes |
| Établissements | Établissements de soins, conseils d'administration, autorités cantonales et fédérales | Lire les résultats utiles à son rôle et agir | E1 à E6, ci-dessous |

Le socle commun reste celui du dossier modulaire : authentification, consentement, référentiel des établissements, une base PostgreSQL, code AGPL, hébergement en Suisse.

Les personnes qui signalent ou répondent n'entrent jamais dans le volet Établissements. Le volet Établissements ne voit jamais un témoignage individuel.

## 2. Modules du volet Établissements

| Code | Module | Fonction | Origine |
|---|---|---|---|
| E1 | Tableau de bord par rôle | Indicateurs choisis pour chaque rôle, du service au canton et à la Confédération | ancien O4 |
| E2 | Alertes et plan d'action | Une alerte s'ouvre à trois témoignages vérifiés convergents (même service, même motif, douze mois). L'établissement inscrit décision, fonction responsable, échéance, puis la clôture écrite. Droit de réponse sur chaque témoignage. | nouveau, reprend EF-27 et EF-57 |
| E3 | Ressources humaines | Climat de travail : épuisement, leadership, qualité de vie au travail, sécurité pour parler, renoncement à déclarer, mesures défavorables après un signalement, cadres et équipes séparés | ancien O2, mandat HUG |
| E4 | Maturité en équité | Autoévaluation en six dimensions, stades 0 à 6, plafonnée par la mesure des patient·e·s | grille 0.2 |
| E5 | Référentiel des mesures | Bonnes pratiques et mesures correctives, avec niveau de preuve et sources, proposées automatiquement selon les alertes et les indicateurs. Revu chaque mois par une veille programmée. | nouveau |
| E6 | Rapports de gouvernance | Synthèses datées pour le conseil d'administration, le canton et la Confédération | nouveau |
| E7 | Observation sur place | Grille d'observation des établissements (13 parties, points d'équité étiquetés un par un), remplie lors d'une visite par une personne visiteuse, une patiente, un patient ou un proche. Résultats par lieu et par partie, part de points conformes, note « Équité de l'accueil ». Alerte au comité dès trois observations validées du même lieu répondant « Non » au même point sur douze mois. | nouveau, prototype du 11 décembre 2026 |

## 3. Rôles, intérêts, indicateurs et outils

| Rôle | Intérêts | Indicateurs | Outils | Accès |
|---|---|---|---|---|
| Direction d'établissement | Où sont les problèmes, que faire, où en sont les mesures | Discrimination vécue par service et motif, alertes ouvertes, réponses dans les 14 jours, stade de maturité | Alertes et plan d'action, droit de réponse, autoévaluation, référentiel, export | Compte établissement |
| Direction des soins, qualité et sécurité des patient·e·s | Qualité et sécurité des soins reçus | Discrimination vécue, renoncement aux soins, partenariat de soins, renoncement à déclarer une erreur | Alertes, référentiel (volet patients et climat) | Compte établissement |
| Ressources humaines, diversité et inclusion | Climat de travail et protection du personnel | Épuisement, leadership, qualité de vie au travail, sécurité pour parler, mesures défavorables après un signalement, cadres et équipes | Référentiel (climat, RH, gouvernance), suivi des mesures | Compte établissement, module E3 |
| Cadres de service | Son service | Indicateurs de son service, alertes de son service | Plan d'action du service | Compte établissement, lecture limitée au service (à construire) |
| Représentation du personnel | Protection des collègues, suivi des engagements | Sécurité pour parler, mesures défavorables, alertes sans décision | Lecture des synthèses E6 | Compte en lecture (à construire) |
| Conseil d'administration | Supervision : les décisions sont-elles prises, écrites, tenues ? | Alertes sans décision depuis plus de 90 jours, échéances dépassées, alertes rouvertes, stade de maturité, tendance | Rapport de gouvernance trimestriel, questions à poser à la direction | Synthèse E6, sans compte établissement |
| Autorités cantonales : office de la santé, département de la santé, département de la cohésion sociale, Conseil d'État | Comparer les établissements du canton, suivre les engagements, inégalités | Position de chaque établissement par rapport à la médiane cantonale, alertes sans suite par établissement, stades de maturité, inégalités (O3) | Résumé périodique, export des données ouvertes, référentiel (autorités) | Compte canton (à construire) ; données publiques en attendant |
| Commissions cantonales de surveillance des professions de la santé et des droits des patient·e·s | Repérer tôt les problèmes qui se répètent et vérifier la réponse des établissements | Alertes sans décision après 90 jours, motifs fréquents par établissement, renoncement à déclarer, mesures défavorables après un signalement | Alertes et rapport par établissement, référentiel des mesures | Synthèses publiques et E6, jamais de témoignage individuel |
| Audit et inspection : audit interne et externe, Cour des comptes, inspection cantonale | Préparer une visite avec des données continues, puis vérifier sur place | Note d'équité et motifs sur 12 mois, alertes avec décision et bilan, écart entre maturité déclarée et données | Rapport de gouvernance en PDF, grille de contrôle (Excel), données ouvertes, méthode | Synthèses publiques et E6, jamais de témoignage individuel |
| Autorités et commissions fédérales : CFQ, CFR, OFSP | Mesure systématique et comparable, effet sur la qualité, suivi des discriminations dont le racisme | Indicateurs nationaux comparables, lien avec les indicateurs ANQ et OFSP (O4), couverture de la mesure | Données ouvertes et interface, méthode publiée | Données publiques |

## 4. Règles communes

1. Aucun témoignage individuel dans le volet. Seulement des agrégats et des alertes.
2. Seuils : une alerte s'ouvre dès 3 témoignages vérifiés sur le même service et le même motif, en 12 mois. Le comité d'éthique et de vigilance la voit dès 3. L'établissement la reçoit, et le compteur public la compte, dès 5. Aucun indicateur n'est montré sous 5 témoignages ou réponses, partout (décision du 11 décembre 2026, script `sql/carewatch_v2_supabase_seuil_5.sql`).
3. Cascade : chaque échelon voit les agrégats des échelons inférieurs, jamais le détail.
4. Publicité : le public voit, par établissement, le nombre d'alertes ouvertes, d'alertes restées sans décision écrite plus de 90 jours et d'alertes clôturées.
5. Référentiel : chaque fiche porte un niveau de preuve, des sources vérifiées et une date de révision. Une fiche n'est jamais présentée comme une obligation.

## 5. Une démarche par étapes, inspirée des labels de santé publique

Le Label Commune en santé (Promotion santé Valais, Unisanté et cantons romands) accompagne les communes en cinq étapes, attribue une à trois étoiles selon les mesures en place et renouvelle le label tous les cinq ans. Le répertoire Environnements favorables à la santé (Unisanté) décrit chaque mesure avec son public, l'échelon compétent, ses ressources, ses mesures liées et des réalisations concrètes. Le volet Établissements reprend ces deux idées.

| Étape | Ce que fait l'établissement | Outil du volet |
|---|---|---|
| 1. S'engager | La direction signe une charte d'équité et désigne une fonction responsable | Charte type (E4, stade 1 et 2) |
| 2. Faire l'état des lieux | Autoévaluation sur la grille de maturité, lecture des indicateurs | E4, E1 |
| 3. Choisir ses mesures | Mesures tirées du référentiel selon les alertes et indicateurs | E5 |
| 4. Agir et suivre | Décision, responsable, échéance pour chaque alerte ; plan d'action | E2 |
| 5. Rendre compte | Rapport au conseil d'administration et au canton, publication du stade | E6 |
| 6. Renouveler | Nouvelle autoévaluation chaque année, stade plafonné par la mesure | E4 |

Les établissements engagés figurent sur une liste publique, avec leur stade de maturité et la date de leur dernière autoévaluation. Le stade ne dépasse jamais ce que mesurent les patient·e·s.

Une fiche du référentiel compte ces champs : titre, thème, problème visé, mise en pratique, rôles concernés, déclencheurs, niveau de preuve, raison du niveau, limites, références vérifiées, mesures liées, réalisations, date de révision.

## 6. Une application autonome

Le volet Établissements est une application autonome, réalisée par une étudiante distincte du groupe du Volet 1. Elle a son dépôt, ses comptes, sa base et son déploiement. Elle échange avec l'Observatoire par deux interfaces écrites avant le code (OpenAPI).

| Sens | Contenu | Accès |
|---|---|---|
| Observatoire vers Établissements | Agrégats par établissement et service (seuils appliqués), alertes de convergence (établissement, service, motif, nombre, date d'ouverture), stade plafond observé, indicateurs du personnel du module E3 | Lecture, compte machine authentifié |
| Établissements vers Observatoire | Suite donnée à chaque alerte (décision, fonction responsable, échéance, clôture), réponses aux témoignages, stade déclaré | Écriture limitée, compte machine authentifié |

Une alerte de convergence passe d'abord par le comité d'éthique et de vigilance de l'Observatoire. Elle ne parvient à l'établissement qu'après sa décision, pour qu'aucun établissement ne soit mis en cause sur un témoignage isolé ou faux. Dans le prototype, la vérification par l'équipe de modération tient lieu de ce passage.

L'Observatoire reste seul à détenir les témoignages. Il montre aux personnes qui ont témoigné la suite donnée, reçue du volet Établissements. Le public lit les comptes d'alertes par l'interface ouverte de l'Observatoire.

Le prototype carewat.ch montre le volet dans une seule application, pour servir de maquette fonctionnelle.

## 7. Lien avec les cahiers des charges étudiants

Le Volet 1 (Observatoire de l'équité) couvre O1 et O5, détecte les alertes, publie les deux interfaces et montre aux personnes la suite donnée. Le volet Établissements couvre E1, E2, E4, E5, E6 et E7. E3 reste réalisé par l'équipe du mandant sur mandat des HUG ; le volet Établissements en affiche les résultats.
