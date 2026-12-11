#!/usr/bin/env python3
"""Veille par citations du référentiel des mesures CareWatch (OpenAlex, toutes disciplines).

PubMed ignore la gestion, la sociologie des organisations et une partie de la littérature grise.
Ce script part des références déjà citées dans le référentiel publié et relève, depuis la dernière
revue, les revues de littérature et méta-analyses qui les citent. Il suit aussi les revues Campbell
(interventions sociales) et Cochrane sur les thèmes du référentiel.
Écrit docs/referentiel/veille/nouveautes_openalex.json. Ne modifie aucune fiche.

Usage : python veille_openalex.py [AAAA-MM-JJ]
"""
import datetime, json, os, re, sys, time, urllib.parse, urllib.request

ICI = os.path.dirname(os.path.abspath(__file__))
RECH = os.path.join(ICI, '..', 'docs', 'referentiel')
PUBLIE = os.path.join(ICI, '..', 'carewat.ch', 'referentiel', 'referentiel.json')
API = 'https://api.openalex.org/'
AUJ = datetime.date.today()
THEMES = ['interpreter', 'health literacy', 'shared decision', 'discrimination health care', 'racism health care',
          'implicit bias training', 'diversity training', 'bystander', 'psychological safety', 'speaking up',
          'just culture', 'whistleblowing', 'incident reporting feedback', 'burnout intervention', 'hospital board governance',
          'structured interview selection', 'mentoring underrepresented', 'health equity measurement', 'complaint handling']


def get(chemin, **params):
    params['mailto'] = 'veille@carewat.ch'
    url = API + chemin + '?' + urllib.parse.urlencode(params)
    for essai in range(3):
        try:
            with urllib.request.urlopen(url, timeout=60) as r:
                return json.loads(r.read())
        except Exception:
            if essai == 2:
                return {}
            time.sleep(3 * (essai + 1))


def ident(ref):
    u = ref.get('url') or ''
    m = re.search(r'pubmed\.ncbi\.nlm\.nih\.gov/(\d+)', u)
    if m:
        return 'pmid:' + m.group(1)
    m = re.search(r'doi\.org/(10\.[^\s]+)', u)
    if m:
        return 'doi:' + m.group(1)
    return None


def main():
    cfg = json.load(open(os.path.join(RECH, 'requetes_veille.json'), encoding='utf-8'))
    depuis = sys.argv[1] if len(sys.argv) > 1 else cfg.get('derniere_revue')
    fiches = json.load(open(PUBLIE, encoding='utf-8')).get('fiches', [])
    sources = {}
    for f in fiches:
        for r in f.get('references', []):
            i = ident(r)
            if i:
                sources.setdefault(i, []).append(f['id'])
    trouves = {}
    def garder(w, motif, fiches_liees):
        e = trouves.setdefault(w['id'], {'titre': w.get('title'), 'date': w.get('publication_date'), 'type': w.get('type'),
                                         'revue': ((w.get('primary_location') or {}).get('source') or {}).get('display_name'),
                                         'doi': w.get('doi'), 'openalex': w['id'], 'motifs': [], 'fiches': []})
        if motif not in e['motifs']:
            e['motifs'].append(motif)
        for x in fiches_liees:
            if x not in e['fiches']:
                e['fiches'].append(x)
    # 1. Citations des références du référentiel
    for i, fl in sources.items():
        w = get('works/' + i)
        if not w.get('id'):
            continue
        wid = w['id'].rsplit('/', 1)[-1]
        r = get('works', filter='cites:%s,from_publication_date:%s,type:review' % (wid, depuis), per_page=50)
        for x in r.get('results', []):
            garder(x, 'cite une référence du référentiel', fl)
        time.sleep(0.2)
    # 2. Revues Cochrane et Campbell sur les thèmes
    for t in THEMES:
        r = get('works', search=t, filter='from_publication_date:%s,type:review' % depuis, per_page=50)
        for x in r.get('results', []):
            src = (((x.get('primary_location') or {}).get('source') or {}).get('display_name') or '')
            if re.search(r'Cochrane|Campbell', src):
                garder(x, 'revue Cochrane ou Campbell : ' + t, [])
        time.sleep(0.2)
    os.makedirs(os.path.join(RECH, 'veille'), exist_ok=True)
    sortie = {'releve_le': AUJ.isoformat(), 'depuis': depuis, 'references_suivies': len(sources),
              'nouveautes': sorted(trouves.values(), key=lambda e: (-len(e['fiches']), e['date'] or ''))}
    json.dump(sortie, open(os.path.join(RECH, 'veille', 'nouveautes_openalex.json'), 'w', encoding='utf-8', newline='\n'), ensure_ascii=False, indent=1)
    print('%d références suivies depuis le %s : %d revues nouvelles à examiner.' % (len(sources), depuis, len(trouves)))
    return 0


if __name__ == '__main__':
    sys.exit(main())
