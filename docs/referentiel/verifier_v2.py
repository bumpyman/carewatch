"""Vérifie les livrables de la deuxième édition du référentiel CareWatch.

Usage : python docs/referentiel/verifier_v2.py [--sans-reseau]
"""
import json, os, re, sys, urllib.request, ssl
from concurrent.futures import ThreadPoolExecutor

ICI = os.path.dirname(os.path.abspath(__file__))
RACINE = os.path.dirname(os.path.dirname(ICI))
sys.stdout.reconfigure(encoding='utf-8')

def charger(chemin):
    with open(chemin, encoding='utf-8') as f:
        return json.load(f)

erreurs, avertissements = [], []
existant = charger(os.path.join(RACINE, 'carewat.ch', 'referentiel', 'referentiel.json'))
ids_existants = {f['id'] for f in existant['fiches']}
fichiers = {n: os.path.join(ICI, n) for n in ['referentiel_v2_ajouts.json', 'referentiel_v2_corrections.json',
                                              'referentiel_v2_presse_existantes.json', 'problemes_v1.json']}
data = {}
for n, p in fichiers.items():
    try:
        data[n] = charger(p)
    except Exception as e:
        erreurs.append(f"{n} : JSON invalide ({e})")
if erreurs:
    print('\n'.join(erreurs)); sys.exit(1)

ajouts = data['referentiel_v2_ajouts.json']
CHAMPS = ['id', 'titre', 'theme', 'probleme', 'en_pratique', 'pour_qui', 'declencheurs', 'niveau', 'pourquoi', 'limites',
          'references', 'revise_le', 'mesures_liees', 'exemples', 'presse', 'etapes', 'outils', 'innovations',
          'indicateur_suivi', 'revisions']
THEMES = {'patients', 'climat', 'gouvernance', 'rh', 'formation', 'autorites'}
NIVEAUX = {"Efficace", "Probablement efficace", "Preuves mitigées", "Preuves faibles", "Pratique recommandée sans évaluation"}
POUR_QUI = {'direction', 'qualite', 'equipe', 'rh', 'canton', 'conseil', 'federal', 'commune', 'surveillance'}

ids_nouveaux = [f.get('id') for f in ajouts]
if len(set(ids_nouveaux)) != len(ids_nouveaux):
    erreurs.append("ids en double dans les ajouts")
for i in set(ids_nouveaux) & ids_existants:
    erreurs.append(f"id déjà existant : {i}")
tous_ids = ids_existants | set(ids_nouveaux)

urls = set()
def collecter(o):
    if isinstance(o, dict):
        for k, v in o.items():
            if k == 'url' or k == 'source':
                if isinstance(v, str) and v.startswith('http'):
                    urls.add(v)
            else:
                collecter(v)
    elif isinstance(o, list):
        for v in o:
            collecter(v)

for f in ajouts:
    fid = f.get('id')
    for c in CHAMPS:
        if c not in f:
            erreurs.append(f"{fid} : champ manquant {c}")
    if f.get('theme') not in THEMES: erreurs.append(f"{fid} : thème inconnu")
    if f.get('niveau') not in NIVEAUX: erreurs.append(f"{fid} : niveau inconnu")
    if f.get('revise_le') != '2026-12-11': erreurs.append(f"{fid} : revise_le")
    for p in f.get('pour_qui', []):
        if p not in POUR_QUI: erreurs.append(f"{fid} : pour_qui inconnu {p}")
    for m in f.get('mesures_liees', []):
        if m not in tous_ids: erreurs.append(f"{fid} : mesure liée inconnue {m}")
    if not 4 <= len(f.get('etapes', [])) <= 8: erreurs.append(f"{fid} : {len(f.get('etapes', []))} étapes")
    for e in f.get('etapes', []):
        for c in ['titre', 'qui', 'comment', 'livrable']:
            if not e.get(c): erreurs.append(f"{fid} : étape sans {c}")
    if len(f.get('references', [])) < 2: avertissements.append(f"{fid} : moins de 2 références")
    if not f.get('outils'): avertissements.append(f"{fid} : aucun outil")
    if not f.get('innovations'): avertissements.append(f"{fid} : aucune innovation")
    for r in f.get('references', []) + f.get('exemples', []):
        if not r.get('url') or r.get('verifie_le') != '2026-12-11':
            erreurs.append(f"{fid} : référence ou exemple sans url ou date")

for p in data['problemes_v1.json']:
    for c in ['id', 'titre', 'en_clair', 'chiffres', 'presse', 'references', 'fiches_liees']:
        if c not in p: erreurs.append(f"problème {p.get('id')} : champ manquant {c}")
    for m in p.get('fiches_liees', []):
        if m not in tous_ids: erreurs.append(f"problème {p.get('id')} : fiche inconnue {m}")
for e in data['referentiel_v2_presse_existantes.json']:
    if e['id'] not in ids_existants: erreurs.append(f"presse : id inconnu {e['id']}")
for c in data['referentiel_v2_corrections.json']:
    if c['id'] not in ids_existants: erreurs.append(f"correction : id inconnu {c['id']}")
    for k in ['id', 'champ', 'ancien', 'nouveau', 'raison']:
        if k not in c: erreurs.append(f"correction {c.get('id')} : champ manquant {k}")

# Règles de langue sur les textes rédigés en français (titres de presse et références exclus)
INTERDITS = [(r'—', 'tiret long'), (r'\bce que\b', '« ce que »'), (r'\bce qui\b', '« ce qui »'), (r'\bmais\b', '« mais »'),
             (r'\bni\b[^.]*\bni\b', '« ni… ni »'), (r'seul·e·s', '« seul·e·s »'), (r'drépanocytaires?\b(?! ?(crise|sympt))', '« drépanocytaire »'),
             (r' [;:?!]', 'espace avant ponctuation'), (r'[a-zé]: [a-z]', 'deux-points dans une phrase')]
EXCLUS = {'texte_ref', 'titre_presse', 'url', 'source', 'nom'}
def textes(o, cle=None, contexte=None):
    if isinstance(o, dict):
        est_ref = 'url' in o and 'texte' in o and contexte in ('references',)
        for k, v in o.items():
            if est_ref and k == 'texte': continue
            if contexte == 'presse' and k == 'titre': continue
            if k in EXCLUS: continue
            yield from textes(v, k, k if isinstance(v, list) else contexte)
    elif isinstance(o, list):
        for v in o:
            yield from textes(v, cle, contexte)
    elif isinstance(o, str) and cle not in ('url',):
        yield cle, o
for n in fichiers:
    for cle, t in textes(data[n]):
        if t.startswith('http') or re.fullmatch(r'[a-z:_\-]+', t): continue
        for motif, nom in INTERDITS:
            if re.search(motif, t, flags=re.I):
                avertissements.append(f"{n} [{cle}] {nom} : {t[:90]}")

for d in data.values():
    collecter(d)

print(f"Fiches nouvelles : {len(ajouts)} | problèmes : {len(data['problemes_v1.json'])} | corrections : {len(data['referentiel_v2_corrections.json'])} | URL distinctes : {len(urls)}")

if '--sans-reseau' not in sys.argv:
    ctx = ssl.create_default_context(); ctx.check_hostname = False; ctx.verify_mode = ssl.CERT_NONE
    pmids = sorted({re.match(r'https://pubmed\.ncbi\.nlm\.nih\.gov/(\d+)/', u).group(1) for u in urls if u.startswith('https://pubmed.ncbi.nlm.nih.gov/')})
    connus = set()
    for k in range(0, len(pmids), 150):  # PubMed bloque les robots : vérification groupée par E-utilities
        lot = ','.join(pmids[k:k + 150])
        with urllib.request.urlopen('https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esummary.fcgi?db=pubmed&retmode=json&id=' + lot, timeout=60, context=ctx) as r:
            res = json.load(r)['result']
        connus |= {i for i in res.get('uids', []) if 'error' not in res[i]}
    def tester(u):
        m = re.match(r'https://pubmed\.ncbi\.nlm\.nih\.gov/(\d+)/', u)
        if m:
            return u, 200 if m.group(1) in connus else 404
        req = urllib.request.Request(u, headers={'User-Agent': 'Mozilla/5.0 (verification referentiel)'}, method='GET')
        try:
            with urllib.request.urlopen(req, timeout=30, context=ctx) as r:
                return u, r.status
        except urllib.error.HTTPError as e:
            return u, e.code
        except Exception as e:
            return u, str(e)[:60]
    with ThreadPoolExecutor(3) as ex:
        for u, s in ex.map(tester, sorted(urls)):
            if s != 200 and not (isinstance(s, int) and 300 <= s < 400):
                (avertissements if s in (202, 403, 429) else erreurs).append(f"URL {s} : {u}")

for a in avertissements: print('AVERTISSEMENT', a)
for e in erreurs: print('ERREUR', e)
print('OK' if not erreurs else f'{len(erreurs)} erreur(s)')
sys.exit(1 if erreurs else 0)
