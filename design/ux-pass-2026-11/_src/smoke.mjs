// Smoke check for the built final mockup: runs its script against a stub DOM and
// walks the flows the pre-ship review named. Run: node design/ux-pass-2026-11/_src/smoke.mjs
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const page = readFileSync(join(dirname(fileURLToPath(import.meta.url)), '..', 'final.html'), 'utf8');
const script = [...page.matchAll(/<script>([\s\S]*?)<\/script>/g)].map(m => m[1]).join('\n;\n');

const els = new Map();
const el = () => ({ innerHTML: '', dataset: {}, style: {}, className: '', textContent: '',
  classList: { toggle() {}, remove() {}, add() {} }, querySelector() { return el(); }, querySelectorAll: () => [],
  addEventListener() {}, dispatchEvent() {}, scrollTo() {}, appendChild() {}, remove() {},
  insertAdjacentHTML(_, h) { this.innerHTML += h; }, getBoundingClientRect: () => ({ right: 0, top: 0 }) });
const document = { getElementById: id => { if (!els.has(id)) els.set(id, el()); return els.get(id); },
  createElement: el, body: el(), addEventListener() {} };
const timers = [];
const ctx = vm.createContext({ document, location: { hash: '' }, URLSearchParams, console, Math, Date,
  setInterval: f => { timers.push(f); return timers.length; }, clearInterval: n => { timers[n - 1] = null; },
  setTimeout: () => 0, clearTimeout() {}, Event: class {} });
vm.runInContext(script + '\n;globalThis.__T = {K, SURF, CHECKOUTS, agent};', ctx);
const { K, SURF, CHECKOUTS, agent } = ctx.__T;
const html = () => document.getElementById('app').innerHTML;
let failed = 0;
const check = (name, ok) => { console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}`); if (!ok) failed++; };

K.select('blackgrid'); K.go({ rp: 'files' });
check('Files shows the selected checkout', html().includes('deck_rail.ts') && !html().includes('main.dart'));
K.go({ rp: 'sessions' });
check('Sessions shows only that checkout', html().includes('Floor deck rail') && !html().includes('PR #51'));

K.tab('kumiko-git', 't2'); K.openChat('kumiko-git', 't1');
check('Resume focuses the item chat', K.state.co === 'kumiko-git' && SURF['kumiko-git'].active === 't1');
K.tab('kumiko', 't2'); K.openChat('kumiko', 't1');
check('Open chat from Needs you focuses the requesting chat', SURF.kumiko.active === 't1');

K.answer('mori', 0, 1);
check('Keep here does not post', !/Posting/.test(agent('mori').working) && agent('mori').state !== 'run');

K.go({ mode: 'projects' }); K.select('scratch'); K.go({ view: 'tasks' });
check('Scratch Tasks does not scope to kumiko', !html().includes('repo:kumiko'));

K.go({ view: 'surface' }); K.select('mythspine');
K.tab('mythspine', 't2');
check('A tab click keeps the wake running', K.state.view === 'wake');
for (let i = 0; i < 6; i++) timers.forEach(f => f && f());
check('Wake finishes and clears the asleep marker', !CHECKOUTS.mythspine.asleep && K.state.view === 'surface');

process.exit(failed ? 1 : 0);
