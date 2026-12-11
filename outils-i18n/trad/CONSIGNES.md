# Consignes de traduction CareWatch™ (fr → en, de, it, rm)

CareWatch™ est un observatoire participatif de l'équité des soins en Suisse romande : des patient·e·s, proches et professionnel·le·s de santé signalent comment ils et elles sont traité·e·s dans les établissements de santé. Le site est utilisé par des personnes parfois fragilisées : langage simple, phrases courtes, ton respectueux et chaleureux, sans jargon.

## Format
- Entrée : un fichier `src_NN.json` = liste de `{"id": 12, "fr": "texte français"}`.
- Sortie : un fichier `out_NN.json` (même NN), un objet JSON `{"12": ["en", "de", "it", "rm"], ...}`.
  Un tableau de 4 chaînes dans cet ordre : anglais, allemand, italien, romanche. Toutes les id du fichier d'entrée doivent y figurer.
- Si le texte n'est pas un texte affiché à une personne (code, SQL, nom technique, identifiant, valeur interne, séparateur seul), mets `null` à la place du tableau.
- JSON valide (guillemets échappés), encodage UTF-8, caractères accentués écrits tels quels.

## Règles
- Les `{0}`, `{1}`… sont des emplacements remplacés par du texte ou des chiffres : conserve-les tels quels, à une place grammaticalement correcte dans la traduction.
- Conserve la ponctuation de bord (deux-points final, point final, « · », « — », « ? », « ! »), les majuscules de début, les chiffres, les pourcentages, les emojis, ™, ®.
- Beaucoup de textes sont des fragments d'une phrase plus longue découpée par l'interface (par ex. « Pour détailler : » puis un bouton « Signaler » puis « . »). Traduis chaque fragment pour qu'il se recolle naturellement avec les voisins, sans ajouter de ponctuation absente du texte français.
- Ne traduis pas : CareWatch, noms propres d'organisations et de lieux (HUG, CHUV, Unisanté, Infomaniak, Convivens Lab, HES-SO, noms d'hôpitaux), adresses e-mail, URL, numéros de téléphone, noms de fichiers, codes.
- Les noms de cantons : forme usuelle de la langue (Genf, Waadt, Wallis, Freiburg, Neuenburg, Jura, Bern ; Ginevra, Vaud, Vallese, Friburgo, Neuchâtel, Giura, Berna ; Geneva, Vaud, Valais, Fribourg, Neuchâtel, Jura, Bern ; rm : Genevra, Vad, Vallais, Friburg, Neuchâtel, Jura, Berna).
- Formes inclusives françaises (patient·e, professionnel·le, soigné·e) : en allemand, utiliser le deux-points genré (Patient:in, Patient:innen, Fachperson ; préférer les mots neutres comme Person, Fachperson, Team quand ils existent) ; en italien, formes neutres ou doublets courts (la persona, i/le pazienti) ; en anglais, forme neutre (patient, health professional) ; en romanche, doublets (il pazient / la pazienta, pazients e pazientas) ou formes neutres (la persuna).
- Registre : vouvoiement (allemand « Sie », italien « Lei » ou tournures impersonnelles, romanche « Vus »). En anglais, « you ».
- Orthographe suisse : en allemand, « ss » à la place de « ß ». En anglais, orthographe britannique. Romanche : Rumantsch Grischun (RG), langue standard.
- Longueur : reste proche de la longueur du français quand c'est possible (boutons, onglets, étiquettes courtes) ; pour un bouton ou un onglet, une à trois mots.
- Termes cohérents dans tous les lots (voir glossaire ci-dessous).
- Textes juridiques et médicaux : traduction fidèle, pas de reformulation, aucun conseil ajouté.

## Glossaire (fr → en / de / it / rm)
- équité des soins → equity in care / Chancengerechtigkeit in der Gesundheitsversorgung (court : Chancengerechtigkeit) / equità delle cure / equitad en la tgira
- équité → equity / Gerechtigkeit (Chancengerechtigkeit) / equità / equitad
- inégalité → inequality / Ungleichheit / disuguaglianza / inegualitad
- inéquité (iniquité) → inequity / vermeidbare, ungerechte Ungleichheit, Ungerechtigkeit / iniquità / inequitad
- signalement (en tant que dépôt d'une situation) → report / Meldung / segnalazione / annunzia
- témoignage → account (of an experience) / Erfahrungsbericht / testimonianza / perditga
- retour positif → positive feedback / positive Rückmeldung / riscontro positivo / resposta positiva
- établissement (de santé) → healthcare institution (court : institution) / Einrichtung (Gesundheitseinrichtung) / struttura (sanitaria) / instituziun
- service (d'un hôpital) → department / Abteilung / reparto / partiziun
- discrimination perçue → perceived discrimination / wahrgenommene Diskriminierung / discriminazione percepita / discriminaziun percepida
- modération, modérateur·trice → moderation, moderator / Moderation, Moderator:in / moderazione, moderatore/moderatrice / moderaziun, moderatur/moderatura
- indice d'équité → equity index / Gerechtigkeitsindex / indice di equità / index d'equitad
- maturité en équité → equity maturity / Reifegrad bei der Chancengerechtigkeit / maturità in materia di equità / maturitad en l'equitad
- stade → stage / Stufe / stadio / stadi
- autoévaluation → self-assessment / Selbstbewertung / autovalutazione / autovalitaziun
- questionnaire rapide → quick questionnaire / Kurzfragebogen / questionario rapido / questiunari curt
- espace patient·e / professionnel·le → patient area / professional area / Bereich für Patient:innen / Bereich für Fachpersonen / area per i pazienti / area per i professionisti / spazi per pazients / spazi per persunal spezialisà
- droit de réponse → right of reply / Recht auf Gegendarstellung / diritto di replica / dretg da replica
- données ouvertes → open data / offene Daten (Open Data) / dati aperti (open data) / datas averts
- alpha fermée → closed alpha / geschlossene Alpha-Phase / alfa chiusa / alfa serrada
- code d'invitation → invitation code / Einladungscode / codice d'invito / code d'invit
- code personnel → personal code / persönlicher Code / codice personale / code persunal
- sens de cohérence → sense of coherence / Kohärenzgefühl / senso di coerenza / senn da coerenza
- qualité de vie au travail → quality of working life / Lebensqualität bei der Arbeit / qualità della vita lavorativa / qualitad da la vita al plaz da lavur
- interprète → interpreter / Dolmetscher:in / interprete / interpret/interpreta
- pair·e aidant·e → peer supporter / Peer-Begleitung / pari di supporto (pair-aidance) / cumpogn d'agid
- représailles → retaliation / Repressalien / ritorsioni / represaglias
- Sigles : DMS, CIRS, PREMs, ANQ, PatBox, CC BY… restent tels quels. LAMal : en → LAMal (Swiss health insurance act), de → KVG (LAMal), it → LAMal, rm → LAMal. LAVI : de → OHG (LAVI), en → LAVI (Victims Assistance Act), it/rm → LAVI. PLAFA : en → PLAFA (placement for care purposes), de → FU (fürsorgerische Unterbringung), it → collocamento a scopo di assistenza (CSA), rm → PLAFA.
