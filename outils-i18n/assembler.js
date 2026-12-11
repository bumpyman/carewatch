// Assemble les lots traduits en /i18n/<langue>.json (fr normalisé -> traduction) et signale les anomalies.
const fs = require('fs');
const base = __dirname.split('\\').join('/') + '/';
const chaines = JSON.parse(fs.readFileSync(base + 'chaines.json', 'utf8'));
const LANGS = ['en', 'de', 'it', 'rm'];
const dict = { en: {}, de: {}, it: {}, rm: {} };
const rapport = { lots: 0, manquants: [], nulls: 0, placeholders: [], vides: 0, total: chaines.length, traduits: 0 };
const ph = (s) => (s.match(/\{\d+\}/g) || []).sort().join(',');
for (let k = 1; k <= 31; k++) {
  const nom = String(k).padStart(2, '0');
  const src = JSON.parse(fs.readFileSync(base + 'trad/src_' + nom + '.json', 'utf8'));
  let out = null;
  try { out = JSON.parse(fs.readFileSync(base + 'trad/out_' + nom + '.json', 'utf8')); } catch (e) { rapport.manquants.push('lot ' + nom + ' absent ou invalide'); continue; }
  rapport.lots++;
  for (const { id, fr } of src) {
    const v = out[String(id)];
    if (v === undefined) { rapport.manquants.push(nom + ':' + id); continue; }
    if (v === null) { rapport.nulls++; continue; }
    if (!Array.isArray(v) || v.length !== 4) { rapport.manquants.push(nom + ':' + id + ' format'); continue; }
    rapport.traduits++;
    LANGS.forEach((l, i) => {
      const t = typeof v[i] === 'string' ? v[i] : '';
      if (!t.trim()) { rapport.vides++; return; }
      if (ph(t) !== ph(fr)) rapport.placeholders.push(l + ' ' + nom + ':' + id);
      if (t !== fr) dict[l][fr] = t;
    });
  }
}
try { const ex = JSON.parse(fs.readFileSync(base + 'extras.json', 'utf8')); Object.keys(ex).forEach(fr => LANGS.forEach((l, i) => { if (ex[fr][i]) dict[l][fr] = ex[fr][i]; })); } catch (e) { console.error('extras :', e.message); }
fs.mkdirSync('C:/carewatch/carewat.ch/i18n', { recursive: true });
LANGS.forEach(l => fs.writeFileSync('C:/carewatch/carewat.ch/i18n/' + l + '.json', JSON.stringify(dict[l])));
console.log(JSON.stringify({ lots: rapport.lots, total: rapport.total, traduits: rapport.traduits, nulls: rapport.nulls, vides: rapport.vides, manquants: rapport.manquants.slice(0, 15), nbManquants: rapport.manquants.length, nbPlaceholders: rapport.placeholders.length, exPh: rapport.placeholders.slice(0, 8), tailles: LANGS.map(l => l + ':' + Math.round(JSON.stringify(dict[l]).length / 1024) + 'Ko') }));
