// Smoke check for the built final mockup. It runs the page's script against a stub DOM,
// then walks the flows the pre-ship reviews named by clicking the rendered controls:
// each step finds a button or row in the current HTML by its label, title or handler,
// and runs that control's onclick. A missing control fails the step.
// Run: node design/ux-pass-2026-11/_src/smoke.mjs [path to a built final.html]
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const pagePath = process.argv[2] || join(dirname(fileURLToPath(import.meta.url)), '..', 'final.html');
const page = readFileSync(pagePath, 'utf8');
const script = [...page.matchAll(/<script>([\s\S]*?)<\/script>/g)].map(m => m[1]).join('\n;\n');

// Stub DOM. Replacing the app's HTML drops whatever was typed into its textareas, as a browser does.
const typed = {};
const el = () => ({ innerHTML: '', dataset: {}, style: {}, className: '', textContent: '',
  classList: { toggle() {}, remove() {}, add() {} }, querySelector() { return el(); }, querySelectorAll: () => [],
  addEventListener() {}, dispatchEvent() {}, scrollTo() {}, appendChild() {}, remove() { this.removed = true; },
  insertAdjacentHTML(_, h) { this.innerHTML += h; }, getBoundingClientRect: () => ({ right: 0, top: 0, left: 0, bottom: 0 }) });
let appHtml = '';
const app = Object.assign(el(), {});
Object.defineProperty(app, 'innerHTML', { get: () => appHtml, set: v => { appHtml = v; for (const k in typed) delete typed[k]; } });
const els = new Map([['app', app]]);
const added = [];
const document = {
  getElementById: id => { if (!els.has(id)) els.set(id, el()); return els.get(id); },
  createElement: el, addEventListener() {},
  body: Object.assign(el(), { appendChild(n) { added.push(n); if (n.id) els.set(n.id, n); } }),
  querySelectorAll: sel => !sel.startsWith('textarea[data-draft]') ? [] :
    [...appHtml.matchAll(/<textarea data-draft="([^"]*)"/g)].map(m => ({ dataset: { draft: m[1] },
      get value() { return typed[m[1]] ?? ''; }, set value(v) { typed[m[1]] = v; } })),
};
const timers = [];
const ctx = vm.createContext({ document, location: { hash: '' }, URLSearchParams, console, Math, Date,
  setInterval: f => { timers.push(f); return timers.length; }, clearInterval: n => { timers[n - 1] = null; },
  setTimeout: () => 0, clearTimeout() {}, Event: class {}, event: { stopPropagation() {}, preventDefault() {} } });
vm.runInContext(script + '\n;globalThis.__T = {K, SURF, CHECKOUTS, agent};', ctx);
const { K, SURF, CHECKOUTS, agent } = ctx.__T;
const html = () => appHtml;
const tick = (n = 6) => { for (let i = 0; i < n; i++) timers.forEach(f => f && f()); };

// Every element with an onclick in the app and in open dialogs, with its visible text and title.
const decode = s => s.replace(/&quot;/g, '"').replace(/&#39;/g, "'").replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&');
function controls() {
  const out = [];
  for (const src of [appHtml, ...added.filter(n => !n.removed).map(n => n.innerHTML)]) {
    for (const m of src.matchAll(/<([a-z]+)\b([^>]*?)\sonclick="([^"]*)"([^>]*)>/g)) {
      const tag = m[1], start = m.index + m[0].length, re = new RegExp(`<(/?)${tag}\\b[^>]*>`, 'g');
      re.lastIndex = start; let depth = 1, t;
      while (depth && (t = re.exec(src))) depth += t[1] ? -1 : 1;
      const inner = src.slice(start, t ? t.index : start + 400);
      const attrs = m[2] + m[4];
      out.push({ code: decode(m[3]), cls: (attrs.match(/class="([^"]*)"/) || [])[1] || '',
        title: decode((attrs.match(/title="([^"]*)"/) || [])[1] || ''),
        text: inner.replace(/<[^>]*>/g, ' ').replace(/\s+/g, ' ').trim() });
    }
  }
  return out;
}
function click(desc, pred) {
  const hit = controls().find(pred);
  if (!hit) throw new Error(`no rendered control: ${desc}`);
  vm.runInContext(hit.code, ctx);
}
let failed = 0;
const check = (name, fn) => {
  let ok = false, why = '';
  try { ok = !!fn(); } catch (e) { why = ` (${e.message})`; }
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${why}`); if (!ok) failed++;
};
const row = co => c => c.code === `K.select('${co}')`;
const rpTab = id => c => new RegExp(`rp:'${id}'`).test(c.code) && !/rpHidden:true/.test(c.code);
const tasksLink = c => c.cls.includes('ql') && c.text.startsWith('Tasks');
const agentsLink = c => c.cls.includes('ql') && c.text.startsWith('Agents');
const tabOf = (co, id) => c => c.code === `K.tab('${co}','${id}')`;

check('Files shows the selected checkout', () => {
  click('blackgrid row', row('blackgrid')); click('Files tab', rpTab('files'));
  return html().includes('deck_rail.ts') && !html().includes('main.dart');
});
check('Sessions shows only that checkout', () => {
  click('Sessions tab', rpTab('sessions'));
  return html().includes('Floor deck rail') && !html().includes('PR #51');
});
check('Changes lists the selected checkout and its own diff', () => {
  click('correlia row', row('correlia')); click('Changes tab', rpTab('changes'));
  const a = html().includes('dead_letter.rs') && html().includes('@@ queue.rs') && !html().includes('chat_pane.dart');
  click('mythspine row', row('mythspine')); tick();
  const b = html().includes('board_view.gd') && !html().includes('chat_pane.dart') && !html().includes('replay.rs');
  return a && b;
});
check('Resume focuses the item chat', () => {
  click('kumiko-git row', row('kumiko-git')); click('second tab', tabOf('kumiko-git', 't2'));
  click('Tasks link', tasksLink);
  click('Resume on the item', c => c.text.startsWith('Resume') && c.code.includes("'kumiko-git'"));
  return K.state.co === 'kumiko-git' && SURF['kumiko-git'].active === 't1' && K.state.view === 'surface';
});
check('Selecting a sibling worktree keeps Tasks open', () => {
  click('Tasks link', tasksLink); click('stream-batching row', row('kumiko-stream'));
  return K.state.view === 'tasks' && K.state.co === 'kumiko-stream';
});
check('A started item turns into Resume for its chat', () => {
  click('Start on #51', c => c.text.startsWith('Start') && c.code.includes("K.startTask('kumiko','Record Windows qualification"));
  click('New worktree', c => c.text.startsWith('New worktree') && c.code.startsWith('startIn('));
  const co = K.state.co, tab = SURF[co].active;
  click('Tasks link', tasksLink);
  return controls().some(c => c.text.startsWith('Resume') && c.code === `K.openChat('${co}','${tab}')`);
});
check('Open chat from Needs you focuses the requesting chat', () => {
  click('close Tasks', c => c.title.startsWith('Back to the project'));
  click('kumiko row', row('kumiko')); click('second tab', tabOf('kumiko', 't2'));
  click('Agents link', agentsLink);
  click('Open chat', c => c.text.startsWith('Open chat') && c.code.includes("'kumiko'"));
  return SURF.kumiko.active === 't1' && K.state.co === 'kumiko' && K.state.mode === 'projects';
});
check('Keep here does not post', () => {
  click('Agents link', agentsLink); click('Keep here', c => c.text === 'Keep here' && c.code.startsWith("K.answer('mori'"));
  return !/Posting/.test(agent('mori').working) && agent('mori').state !== 'run';
});
check('The bell opens Needs you from Tasks in Agents mode', () => {
  click('Tasks link', tasksLink);
  const before = K.state.view === 'tasks' && K.state.mode === 'agents';
  click('bell', c => c.title === 'Everything that needs you');
  return before && K.state.view === 'surface' && K.state.mode === 'agents' && !K.state.agent;
});
check("Each of Mori's chats opens itself", () => {
  click('Weekly plan row', c => c.text.includes('Weekly plan') && c.code.includes("agent:'mori'"));
  const a = /class="tab on"[^>]*>[^<]*Weekly plan|class="tab on"[\s\S]{0,200}Weekly plan/.test(html()) && html().includes('Moved M2 change 7');
  click('Lattice tokens tab', c => c.cls.startsWith('tab') && c.text.includes('Lattice tokens'));
  const b = /class="tab on"[\s\S]{0,200}Lattice tokens/.test(html()) && !html().includes('Moved M2 change 7');
  return a && b;
});
check('The agent drawer keeps a composer draft across a repaint', () => {
  click('Projects mode', c => c.code === "K.go({mode:'projects'})");
  click("Mori's mark", c => c.code.includes("K.go({peek:'mori'})"));
  const key = [...html().matchAll(/<textarea data-draft="(agent:mori:[^"]*)"/g)][0]?.[1];
  if (!key) throw new Error('drawer composer not rendered with a draft key');
  typed[key] = 'draft for Mori';
  click('Files tab', rpTab('files'));
  const kept = typed[key] === 'draft for Mori';
  click('close drawer', c => c.code === 'K.go({peek:null})');
  return kept;
});
check('Scratch Tasks does not scope to kumiko', () => {
  click('Scratch row', row('scratch')); click('Tasks link', tasksLink);
  return !html().includes('repo:kumiko');
});
check('A tab click keeps the wake running', () => {
  CHECKOUTS.kaname.asleep = '1 d';
  click('kaname row', row('kaname'));
  const tab = SURF.kaname.tabs[1] || SURF.kaname.tabs[0];
  click('kaname tab', tabOf('kaname', tab.id));
  return K.state.view === 'wake';
});
check('Opening Tasks during wake still finishes waking', () => {
  click('Tasks link', tasksLink); tick();
  const awake = !CHECKOUTS.kaname.asleep && K.state.view === 'tasks';
  click('kaname row', row('kaname'));
  return awake && K.state.view === 'surface' && K.state.co === 'kaname';
});
check('Closing every tab during wake still finishes waking', () => {
  click('Projects mode', c => c.code === "K.go({mode:'projects'})");
  click('mythspine row', row('mythspine'));
  CHECKOUTS.mythspine.asleep = '3 h'; click('blackgrid row', row('blackgrid')); click('mythspine row', row('mythspine'));
  if (K.state.view !== 'wake') throw new Error('mythspine did not start waking');
  for (let i = 0; i < 10 && SURF.mythspine.tabs.length; i++)
    click('close tab', c => /^event\.stopPropagation\(\);K\.closeTab\('mythspine'/.test(c.code));
  tick();
  return SURF.mythspine.tabs.length === 0 && !CHECKOUTS.mythspine.asleep && K.state.view === 'surface';
});

process.exit(failed ? 1 : 0);
