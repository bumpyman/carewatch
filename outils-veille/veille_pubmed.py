#!/usr/bin/env python3
"""Veille PubMed du référentiel des mesures CareWatch (adaptée de la veille BeeMyBlood).

Rejoue chaque requête enregistrée dans docs/referentiel/requetes_veille.json et liste les articles
parus depuis la dernière revue. Ne modifie aucune fiche : produit docs/referentiel/veille/nouveautes_pubmed.json,
que la revue (humaine ou assistée) lit ensuite pour décider des mises à jour.

Vérifie aussi que chaque PMID cité dans le référentiel publié existe toujours.

Usage : python veille_pubmed.py [AAAA-MM-JJ]   (date de départ ; par défaut, la date de la dernière revue)
"""
import datetime
import json
import os
import re
import sys
import time
import urllib.parse
import urllib.request

ICI = os.path.dirname(os.path.abspath(__file__))
RECH = os.path.join(ICI, '..', 'docs', 'referentiel')
PUBLIE = os.path.join(ICI, '..', 'carewat.ch', 'referentiel', 'referentiel.json')
EUTILS = 'https://eutils.ncbi.nlm.nih.gov/entrez/eutils/'
AUJ = datetime.date.today()


def api(chemin, **params):
    params.setdefault('retmode', 'json')
    params.setdefault('tool', 'carewatch-veille')
    url = EUTILS + chemin + '?' + urllib.parse.urlencode(params)
    for essai in range(3):
        try:
            with urllib.request.urlopen(url, timeout=60) as r:
                return json.loads(r.read())
        except Exception:
            if essai == 2:
                raise
            time.sleep(3 * (essai + 1))


def main():
    requetes_chemin = os.path.join(RECH, 'requetes_veille.json')
    if not os.path.exists(requetes_chemin):
        print('Fichier absent : ' + requetes_chemin)
        return 2
    config = json.load(open(requetes_chemin, encoding='utf-8'))
    depuis = sys.argv[1] if len(sys.argv) > 1 else config.get('derniere_revue', (AUJ - datetime.timedelta(days=35)).isoformat())
    connus = set()
    fiches = []
    if os.path.exists(PUBLIE):
        fiches = json.load(open(PUBLIE, encoding='utf-8')).get('fiches', [])
        for f in fiches:
            for r in f.get('references', []):
                m = re.search(r'pubmed\.ncbi\.nlm\.nih\.gov/(\d+)', r.get('url') or '')
                if r.get('pmid') or m:
                    connus.add(str(r.get('pmid') or m.group(1)))

    nouveautes = []
    for q in config.get('requetes', []):
        res = api('esearch.fcgi', db='pubmed', term=q['requete'], datetype='edat',
                  mindate=depuis.replace('-', '/'), maxdate=AUJ.strftime('%Y/%m/%d'), retmax=100)['esearchresult']
        ids = [i for i in res.get('idlist', []) if i not in connus]
        time.sleep(0.4)
        if not ids:
            continue
        resume = api('esummary.fcgi', db='pubmed', id=','.join(ids))['result']
        time.sleep(0.4)
        for i in ids:
            a = resume.get(i, {})
            nouveautes.append({
                'pmid': i, 'titre': a.get('title'), 'revue': a.get('source'), 'date': a.get('pubdate'),
                'premier_auteur': a.get('sortfirstauthor'), 'types': a.get('pubtype', []),
                'maillon': q.get('theme'), 'requete': q['requete'], 'url': 'https://pubmed.ncbi.nlm.nih.gov/%s/' % i,
            })
    # dédoublonnage : un article trouvé par plusieurs requêtes garde la liste de ses maillons
    par_pmid = {}
    for n in nouveautes:
        e = par_pmid.setdefault(n['pmid'], dict(n, maillons=[], requetes=[]))
        if n['maillon'] and n['maillon'] not in e['maillons']:
            e['maillons'].append(n['maillon'])
        e['requetes'].append(n['requete'])
    for e in par_pmid.values():
        e.pop('maillon', None)
        e.pop('requete', None)

    # contrôle des références publiées
    manquants = []
    liste = sorted(connus)
    for k in range(0, len(liste), 100):
        r = api('esummary.fcgi', db='pubmed', id=','.join(liste[k:k + 100]))['result']
        for i in liste[k:k + 100]:
            if i not in r or 'error' in r.get(i, {}):
                manquants.append(i)
        time.sleep(0.4)

    os.makedirs(os.path.join(RECH, 'veille'), exist_ok=True)
    sortie = {
        'releve_le': AUJ.isoformat(), 'depuis': depuis, 'requetes_rejouees': len(config.get('requetes', [])),
        'nouveaux_articles': sorted(par_pmid.values(), key=lambda e: (e['maillons'], e['pmid'])),
        'references_introuvables': manquants,
    }
    with open(os.path.join(RECH, 'veille', 'nouveautes_pubmed.json'), 'w', encoding='utf-8', newline='\n') as f:
        json.dump(sortie, f, ensure_ascii=False, indent=1)
    print('%d requêtes rejouées depuis le %s : %d articles nouveaux à examiner, %d références introuvables.' % (
        sortie['requetes_rejouees'], depuis, len(par_pmid), len(manquants)))
    return 0


if __name__ == '__main__':
    sys.exit(main())
