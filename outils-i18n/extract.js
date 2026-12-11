// Extrait les textes français affichables de index.html (texte JSX, attributs, littéraux) avec le Babel embarqué.
const fs = require('fs');
const html = fs.readFileSync('C:/carewatch/carewat.ch/index.html', 'utf8');
global.window = global; global.self = global;
const mod = require('C:/carewatch/carewat.ch/vendor/babel.min.js');
const Babel = (mod && mod.transform) ? mod : global.Babel;
const code = [...html.matchAll(/<script type="text\/babel"[^>]*>([\s\S]*?)<\/script>/g)][0][1];

const jsx = new Map(), attr = new Map(), lit = new Map(), tpl = new Map();
const ajoute = (m, s, ligne) => { if (!m.has(s)) m.set(s, { n: 0, ligne }); m.get(s).n++; };
const norm = (s) => s.replace(/\s+/g, ' ').trim();
const ATTRS = new Set(['placeholder', 'title', 'aria-label', 'alt', 'label', 'texte', 'libelle', 'description']);
const lettres = /[A-Za-zÀ-ÿ]/;
const technique = (s) => /^(https?:|mailto:|tel:|\/|#|\.|data:)/.test(s) || /^[a-z0-9_\-:\/.#\[\]%@+*]+$/i.test(s) && !/[ àâäéèêëîïôöùûüç]/i.test(s) && !/^[A-ZÉÈÀ][a-zéèêàâîôûç]{3,}$/.test(s) || /\$\{|=>|function|px |rgba?\(|#[0-9a-f]{3,6}\b/.test(s);

const plugin = () => ({ visitor: {
  JSXText(p) { const s = norm(p.node.value); if (s && lettres.test(s)) ajoute(jsx, s, p.node.loc.start.line); },
  JSXAttribute(p) {
    const nom = p.node.name.name; const v = p.node.value;
    if (nom === 'className' || !v) return;
    if (v.type === 'StringLiteral' && ATTRS.has(nom)) { const s = norm(v.value); if (s && lettres.test(s)) ajoute(attr, s, v.loc.start.line); }
  },
  StringLiteral(p) {
    if (p.parent.type === 'JSXAttribute' || p.parent.type === 'ImportDeclaration') return;
    if (p.parent.type === 'ObjectProperty' && p.parent.key === p.node) return;
    if (p.parent.type === 'MemberExpression' && p.parent.property === p.node) return;
    const s = norm(p.node.value);
    if (s.length < 3 || !lettres.test(s) || technique(s)) return;
    if (!/[ ]/.test(s) && !/^[A-ZÉÈÀ]/.test(s)) return;
    ajoute(lit, s, p.node.loc.start.line);
  },
  TemplateLiteral(p) {
    const q = p.node.quasis.map(x => x.value.cooked).join('§');
    if (p.node.expressions.length && /[a-zà-ÿ]{3,} [a-zà-ÿ]{2,}/i.test(q) && !/^[a-z0-9 :\-\/\[\]\.]+$/.test(q) && p.parent.type !== 'JSXAttribute') ajoute(tpl, q, p.node.loc.start.line);
  },
} });
Babel.transform(code, { presets: ['react'], plugins: [plugin], compact: false });
const mots = (m) => [...m.keys()].reduce((a, s) => a + s.split(' ').length, 0);

const lignes = new Map();
[jsx, attr, lit].forEach(m => m.forEach((v, k) => { if (!lignes.has(k) || v.ligne < lignes.get(k)) lignes.set(k, v.ligne); }));
tpl.forEach((v, k) => { let i = 0; const g = k.replace(/§/g, () => '{' + (i++) + '}'); const kk = norm(g); if (!lignes.has(kk)) lignes.set(kk, v.ligne); });
const liste = [...lignes.entries()].sort((a, b) => a[1] - b[1]).map(([s, l]) => s);
fs.writeFileSync(__dirname + '/chaines.json', JSON.stringify(liste));
console.log('total', liste.length, 'mots', liste.reduce((a, s) => a + s.split(' ').length, 0));
