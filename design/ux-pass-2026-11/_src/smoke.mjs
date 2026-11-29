// Smoke check for the built final mockup. It runs the page's script against a stub DOM, not a browser,
// then walks the flows the pre-ship reviews named by clicking the rendered controls:
// each step finds a button or row in the current HTML by its label, title or handler,
// and runs that control's onclick. A control inside an inert element does not count as reachable:
// the open agent drawer makes the region it covers inert. A missing control
// fails the step. The stub cannot check CSS or layout: it checks what the page renders and
// what its handlers do. Focus is only document.activeElement, which a repaint clears and .focus() sets; a draft field's selection is cleared with it. Keys reach the page's own keydown listeners.
// An element's scroll listeners run when a check dispatches a scroll event on it; nothing scrolls by itself. Every element
// is 1000 px tall in a 300 px view, so scrollTop stays between 0 and 700.
// Run: node design/ux-pass-2026-11/_src/smoke.mjs [path to a built final.html]
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const pagePath = process.argv[2] || join(dirname(fileURLToPath(import.meta.url)), '..', 'final.html');
const page = readFileSync(pagePath, 'utf8');
const scriptOf = html => [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].map(m => m[1]).join('\n;\n');
const script = scriptOf(page);
// Directions B and C share the kit; a few checks boot them from the built pages beside the final one.
// Directions A, B and C are frozen (owner decision, 2026-11-29, Itsaplan item 106): a check that boots one is skipped, not run.
const FROZEN = ['a-titlebar-switch.html', 'b-left-rail.html', 'c-pane-switch.html'];
class Frozen extends Error {}
const sibling = name => { if (FROZEN.includes(name)) throw new Frozen(name); return scriptOf(readFileSync(join(dirname(pagePath), name), 'utf8')); };

// One page load per boot(), with its own stub DOM, timers and fragment.
// Replacing the app's HTML drops whatever was typed into its fields and the focus, as a browser does.
let gen = 0, doc, ctx, K, SURF, CHECKOUTS, PERM, agent, appHtml, typed, sels, added, timers, later, listeners;
const el = () => ({ innerHTML: '', dataset: {}, style: {}, className: '', textContent: '', scrollHeight: 1000, clientHeight: 300, on: {}, top: 0,
  get scrollTop() { return this.top; }, set scrollTop(v) { this.top = Math.max(0, Math.min(v, this.scrollHeight - this.clientHeight)); },
  classList: { toggle() {}, remove() {}, add() {} }, querySelector(sel) { return Object.assign(el(), { sel }); }, querySelectorAll: () => [],
  focus(o) { doc.activeElement = this; doc.focusOpts = o; }, scrollIntoView() { doc.revealed = this; },
  addEventListener(type, f) { (this.on[type] ||= []).push(f); }, dispatchEvent(e) { (this.on[e.type] || []).forEach(f => f(e)); }, scrollTo(o) { this.scrolledTo = o?.top; }, appendChild() {}, remove() { this.removed = true; },
  insertAdjacentHTML(_, h) { this.innerHTML += h; }, getBoundingClientRect: () => ({ right: 0, top: 0, left: 0, bottom: 0 }) });
// The page sees a clock that never advances, so nothing may depend on two calls returning different times.
class FrozenDate extends Date { constructor(...a) { super(...(a.length ? a : [0])); } static now() { return 0; } }
function boot(hash, src = script) {
  appHtml = ''; typed = {}; sels = {}; added = []; timers = []; later = []; listeners = {};
  const app = el();
  Object.defineProperty(app, 'innerHTML', { get: () => appHtml, set: v => { appHtml = v; gen++; for (const k in typed) delete typed[k]; for (const k in sels) delete sels[k]; document.activeElement = null; els.delete('stream-scroll'); } });
  const els = new Map([['app', app]]); const scrolled = new Map();
  const scrollers = sel => { const cls = sel.split(',').map(s => s.slice(1)); return [...appHtml.matchAll(/class="([^"]*)"/g)].filter(m => m[1].split(' ').some(c => cls.includes(c))).map((m, i) => { const k = gen + ':' + i; if (!scrolled.has(k)) scrolled.set(k, Object.assign(el(), { cls: m[1], className: m[1] })); return scrolled.get(k); }); };
  const document = {
    getElementById: id => { if (id === 'stream-scroll' && !appHtml.includes('id="stream-scroll"')) return null;
      if (id === 'dlg') return added.find(n => n.id === 'dlg' && !n.removed) || null;
      if (!els.has(id)) els.set(id, el()); return els.get(id); },
    createElement: el, addEventListener: (type, f) => { (listeners[type] ||= []).push(f); },
    body: Object.assign(el(), { appendChild(n) { added.push(n); if (n.id) els.set(n.id, n); } }),
    // Draft fields: a textarea starts empty, an input starts with its value attribute.
    // Controls: one element per reachable onclick, with its handler as the attribute and its text.
    // A tool card found by its data-tool: toggling its class rewrites the rendered HTML, as the browser's live DOM would.
    querySelector: sel => { const fk = sel.match(/^\[data-fk=([\w-]+)\]$/); if (fk) return appHtml.includes(`data-fk="${fk[1]}"`) && !new RegExp(`onclick="[^"]*"[^>]*data-fk="${fk[1]}"|data-fk="${fk[1]}"[^>]*onclick=`).test(appHtml) ? { sel, dataset: { fk: fk[1] }, focus(o) { document.activeElement = this; document.focusOpts = o; } } : null; if (/^\.[\w-]+$/.test(sel)) return new RegExp(`class="${sel.slice(1)}"`).test(appHtml) ? { sel, focus(o) { document.activeElement = this; document.focusOpts = o; } } : null; const m = sel.match(/^\[data-tool="([^"]+)"\]$/); if (!m || !appHtml.includes(`data-tool="${m[1]}"`)) return null;
      return { classList: { toggle(c, on) { appHtml = appHtml.replace(new RegExp(`class="tool(?: ${c})?" data-tool="${m[1]}"`), `class="tool${on ? ' ' + c : ''}" data-tool="${m[1]}"`); } } }; },
    querySelectorAll: sel => /^\[data-tool="[^"]+"\]$/.test(sel) ? (m => { const nth = (re, i, s) => { let k = 0; appHtml = appHtml.replace(re, x => k++ === i ? s : x); };
      return [...Array(appHtml.split(`data-tool="${m}"`).length - 1)].map((_, i) => ({ classList: { toggle(c, on) { nth(new RegExp(`class="tool(?: ${c})?" data-tool="${m}"`, 'g'), i, `class="tool${on ? ' ' + c : ''}" data-tool="${m}"`); } },
        querySelector: q => q === '.tool-h' ? { setAttribute(a, v) { nth(new RegExp(`data-tool="${m}"><button class="tool-h" ${a}="[^"]*"`, 'g'), i, `data-tool="${m}"><button class="tool-h" ${a}="${v}"`); } } : null })); })(sel.slice(12, -2)) : /^\.[\w-]+(,\.[\w-]+)*$/.test(sel) ? scrollers(sel) : sel === '[onclick]' ? controls(true).map(c => ({ g: gen, closest: s => s === '[inert]' && c.covered ? {} : null, get isConnected() { return gen === this.g; }, getAttribute: a => a === 'onclick' ? c.code : null, textContent: c.text, dataset: c.fk ? { fk: c.fk } : {},
        focus(o) { document.activeElement = this; document.focusOpts = o; }, scrollIntoView() { document.revealed = this; } })) : !/^(textarea)?\[data-draft\]$/.test(sel) ? [] :
      [...appHtml.matchAll(/<(textarea|input) data-draft="([^"]*)"(?: value="([^"]*)")?/g)]
        .filter(m => sel === '[data-draft]' || m[1] === 'textarea').map(m => ({ dataset: { draft: decode(m[2]) },
        get value() { return typed[decode(m[2])] ?? decode(m[3] || ''); }, set value(v) { typed[decode(m[2])] = v; },
        get selectionStart() { return sels[decode(m[2])]?.[0] ?? null; }, get selectionEnd() { return sels[decode(m[2])]?.[1] ?? null; },
        get selectionDirection() { return sels[decode(m[2])]?.[2] ?? 'none'; }, setSelectionRange(a, b, d = 'none') { sels[decode(m[2])] = [a, b, d]; },
        focus(o) { document.activeElement = this; document.focusOpts = o; }, scrollIntoView() { document.revealed = this; } })),
    activeElement: null,
  };
  doc = document;
  ctx = vm.createContext({ document, location: { hash }, URLSearchParams, console, Math, Date: FrozenDate, Number,
    setInterval: f => { timers.push(f); return timers.length; }, clearInterval: n => { timers[n - 1] = null; },
    setTimeout: f => { later.push(f); return later.length; }, clearTimeout() {}, Event: class { constructor(type) { this.type = type; } }, event: { stopPropagation() {}, preventDefault() {}, currentTarget: el() },
    alert: () => { ctx.__alerted = true; } });
  vm.runInContext(src + '\n;globalThis.__T = {K, SURF, CHECKOUTS, PERM, agent};', ctx);
  ({ K, SURF, CHECKOUTS, PERM, agent } = ctx.__T);
}
const html = () => appHtml;
const sessOf = (co, tab) => { const p = SURF[co]?.tabs.find(t => t.id === tab)?.panes.find(p => p.k === 'chat'); return p && (p.sess || p.id); }, resumeCode = (co, tab) => `K.openSess('${co}','${sessOf(co, tab)}')`;
const tick = (n = 6) => { for (let i = 0; i < n; i++) timers.forEach(f => f && f()); };
// Runs the timeouts the page has queued, as a browser would after their delay.
const flush = () => { while (later.length) later.shift()(); };
const key = k => (listeners.keydown || []).forEach(f => f({ key: k, preventDefault() {} }));
const permOffers = () => controls().filter(c => c.code.startsWith("K.perm('review'")).map(c => c.text.replace(/ [YN]$/, ''));

// Every reachable element with an onclick, in the app and in open dialogs, with its text and title.
const decode = s => s.replace(/&quot;/g, '"').replace(/&#39;/g, "'").replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&');
function controls(withInert = false) {
  const out = [];
  for (const src of [appHtml, ...added.filter(n => !n.removed).map(n => n.innerHTML)]) {
    // The extent of every inert element, matched by depth on its tag.
    const inert = [];
    for (const m of src.matchAll(/<([a-z]+)\b(?:\s+[a-z-]+(?:="[^"]*")?)*?\s+inert(?=[\s>])[^>]*>/g)) {
      const re = new RegExp(`<(/?)${m[1]}\\b[^>]*>`, 'g'); re.lastIndex = m.index + m[0].length; let depth = 1, t;
      while (depth && (t = re.exec(src))) depth += t[1] ? -1 : 1;
      inert.push([m.index, t ? t.index : src.length]);
    }
    for (const m of src.matchAll(/<([a-z]+)\b([^>]*?)\sonclick="([^"]*)"([^>]*)>/g)) {
      const covered = inert.some(([a, b]) => m.index > a && m.index < b); if (covered && !withInert) continue;
      const tag = m[1], start = m.index + m[0].length, re = new RegExp(`<(/?)${tag}\\b[^>]*>`, 'g');
      re.lastIndex = start; let depth = 1, t;
      while (depth && (t = re.exec(src))) depth += t[1] ? -1 : 1;
      const inner = src.slice(start, t ? t.index : start + 400);
      const attrs = m[2] + m[4];
      out.push({ tag, covered, nested: tag === 'button' && /<button\b/.test(inner), code: decode(m[3]), cls: (attrs.match(/class="([^"]*)"/) || [])[1] || '', fk: (attrs.match(/data-fk="([^"]*)"/) || [])[1] || '',
        title: decode((attrs.match(/title="([^"]*)"/) || [])[1] || ''),
        text: inner.replace(/<[^>]*>/g, ' ').replace(/\s+/g, ' ').trim() });
    }
  }
  return out;
}
function click(desc, pred) {
  const hit = controls().find(pred);
  if (!hit) throw new Error(`no reachable control: ${desc}`);
  vm.runInContext(hit.code, ctx); if (/K\.closeTab\(/.test(hit.code)) confirmClose();
}
// Final asks before closing a tab with a working agent or a running terminal (D7). A click on a close button answers
// Stop and close, so checks about what closing does still close; the D7 check below tests the question and Cancel.
const closeNote = () => ctx.document.getElementById('note'), yesCode = () => decode(closeNote()?.innerHTML?.match(/data-fk="close-yes" onclick="([^"]*)"/)?.[1] || '');
function confirmClose() { const code = yesCode(); if (code) { closeNote().innerHTML = ''; vm.runInContext(code.replace("this.closest('.note')?.remove();", ''), ctx); } }
// The tab strip's + opens a menu; choose New terminal from it.
function newTerminal(co) { click(`${co} + menu`, c => c.code === `newMenu(event,'${co}')`); const m = added.filter(n => n.id === 'menu' && !n.removed).pop(); const code = decode(m?.innerHTML?.match(/<button onclick="([^"]*)">[^<]*<[^>]*>[^<]*<\/[^>]*>\s*New terminal/)?.[1] || m?.innerHTML?.match(/onclick="(closeMenu\(\);K\.newTab\([^"]*)"/)?.[1] || ''); if (!code) throw new Error(`no New terminal in the ${co} + menu`); vm.runInContext(code, ctx); }
let failed = 0, skipped = 0;
const check = (name, fn) => {
  let ok = false, why = '';
  try { ok = !!fn(); } catch (e) { if (e instanceof Frozen) { skipped++; console.log(`skip ${name} (frozen: ${e.message})`); return; } why = ` (${e.message})`; }
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${why}`); if (!ok) failed++;
};
const row = co => c => c.code === `K.select('${co}')`;
// The rendered row of a checkout, from its select button to the end of that button.
const rowHtml = co => { const h = html(), i = h.indexOf(`onclick="K.select('${co}')"`); return i < 0 ? '' : h.slice(i, h.indexOf('</button>', i)); };
const workingIn = co => vm.runInContext(`working('${co}')`, ctx), sleepLabel = co => vm.runInContext(`sleepText('${co}')`, ctx);
const rpTab = id => c => new RegExp(`rp:'${id}'`).test(c.code) && !/rpHidden:true/.test(c.code);
const tasksLink = c => c.cls.includes('ql') && c.text.startsWith('Tasks');
const agentsLink = c => c.cls.includes('ql') && c.text.startsWith('Agents');
const modeBtn = m => c => c.code === `K.go({mode:'${m}'})`;
const tabOf = (co, id) => c => c.code === `K.tab('${co}','${id}')`;
const leaveTasks = () => { if (K.state.view === 'tasks') click('close Tasks', c => c.title.startsWith('Back to the project')); };
const draftKeys = re => [...html().matchAll(/<(?:textarea|input) data-draft="([^"]*)"/g)].map(m => decode(m[1])).filter(k => re.test(k));
// The right panel's HTML only, so a title in the tab strip cannot satisfy a panel check.
const panel = () => { const i = html().indexOf('<div class="rp">'), j = html().indexOf('<div class="statusbar"'); return i < 0 ? '' : html().slice(i, j > i ? j : undefined); };

// ---- First launch and deep links ----
boot('');
check('First launch opens Scratch, empty, with New terminal', () => {
  const ok = K.state.co === 'scratch' && SURF.scratch.tabs.length === 0 && !controls().some(row('kumiko'))
    && !/open question/i.test(html()) && controls().some(c => c.text.startsWith('New terminal'));
  click('New terminal', c => c.text.startsWith('New terminal'));
  const scratch = 'C:\\Users\\you\\Kumiko\\scratch', shown = html().replace(/&gt;/g, '>');
  return ok && SURF.scratch.tabs.length === 1 && shown.includes(`PS ${scratch}>`) && !shown.includes('PS C:\\Users\\you>') && html().includes(`<div class="statusbar">`) && html().slice(html().indexOf('<div class="statusbar">')).includes(scratch);
});
check('First launch can show the sample projects', () => {
  click('Show the sample projects', c => c.text.startsWith('Show the sample projects'));
  return controls().some(row('kumiko')) && K.state.co === 'kumiko-stream';
});
check('A deep link still opens its view', () => {
  boot('#co=mythspine'); const wake = K.state.view === 'wake' && K.state.co === 'mythspine';
  boot('#mode=agents&agent=mori&achat=1'); const chat = K.state.achat === 1 && html().includes('Moved M2 change 7');
  return wake && chat;
});
check('A crafted fragment sets no unknown field and injects no markup', () => {
  boot('#mode=agents&agent=mori&achat=%22%3E%3Cimg%20src%3Dx%20onerror%3Dalert(1)%3E&foo=%3Cb%3Ex%3C%2Fb%3E&start=%27)%3Balert(1)%2F%2F&co=%22%3E%3Cb%3E');
  const a = K.state.achat === undefined && K.state.foo === undefined && !/onerror|<b>x/.test(html()) && !added.length && !ctx.__alerted;
  boot('#mode=agents&agent=mori&achat=7'); const b = K.state.achat === undefined;
  boot('#mode=agents&agent=mori&achat=1.5'); const c = K.state.achat === undefined;
  return a && b && c;
});

// ---- The tour, from the sample projects ----
boot('#co=kumiko-stream');
check('Files shows the selected checkout', () => {
  click('blackgrid row', row('blackgrid')); click('Files tab', rpTab('files'));
  return panel().includes('deck_rail.ts') && !panel().includes('main.dart');
});
check('Files shows a worktree its own tree, not its main checkout', () => {
  click('stream-batching row', row('kumiko-stream')); click('Files tab', rpTab('files'));
  const wt = panel().includes('session_feed.dart') && !panel().includes('main.dart') && !panel().includes('README.md');
  click('kumiko row', row('kumiko')); click('Files tab', rpTab('files'));
  const main = panel().includes('main.dart') && !panel().includes('session_feed.dart');
  click('workspace-git-panel row', row('kumiko-git')); click('Files tab', rpTab('files'));
  return wt && main && panel().includes('change_list.dart') && !panel().includes('session_feed.dart');
});
check('Sessions shows only that checkout', () => {
  click('blackgrid row', row('blackgrid')); click('Sessions tab', rpTab('sessions'));
  return panel().includes('Floor selector at 1280 px') && !panel().includes('OMP history restore') && !panel().includes('Queue bounds');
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
  return K.state.co === 'kumiko-git' && SURF['kumiko-git'].active === 't1' && K.state.view === 'surface' && doc.activeElement?.dataset?.draft === 'chat:kumiko-git:gitpanel';
});
check('Selecting a sibling worktree keeps Tasks open and its scroll offset', () => {
  const tbl = () => ctx.document.querySelectorAll(vm.runInContext('SCROLLERS', ctx)).find(n => n.cls.split(' ').includes('tbl-wrap'));
  click('Tasks link', tasksLink); if (!tbl()) throw new Error('no Tasks table'); tbl().scrollTop = 120; click('stream-batching row', row('kumiko-stream'));
  return K.state.view === 'tasks' && K.state.co === 'kumiko-stream' && tbl()?.scrollTop === 120;
});
check('A started item turns into Resume for its chat', () => {
  click('Issues', c => c.code === "K.tasks({tab:'issues'})");
  click('Start on #56', c => c.text.startsWith('Start') && c.code === "K.startTask('kumiko','','kumiko:issue:56')");
  click('New worktree', c => c.text.startsWith('New worktree') && c.code.startsWith('startIn('));
  const co = K.state.co, tab = SURF[co].active;
  click('Tasks link', tasksLink);
  return controls().some(c => c.text.startsWith('Resume') && c.code === resumeCode(co, tab));
});
check('Two started chats keep separate drafts', () => {
  const start = re => { click('Tasks link', tasksLink); click('Issues', c => c.code === "K.tasks({tab:'issues'})"); click('Start', c => c.text.startsWith('Start') && re.test(c.code));
    click('Main checkout', c => c.text.startsWith('Main checkout') && c.code.startsWith('startIn(')); return SURF.kumiko.active; };
  const first = start(/K\.startTask\('kumiko'/);
  const [k1] = draftKeys(/^chat:kumiko:/); if (!k1) throw new Error('first chat has no composer');
  typed[k1] = 'first draft'; click('Tasks link', tasksLink); click('close Tasks', c => c.title.startsWith('Back to the project'));
  const second = start(/K\.startTask\('kumiko'/);
  const [k2] = draftKeys(/^chat:kumiko:/);
  const separate = first !== second && k1 !== k2 && (typed[k2] ?? '') === '';
  click('first chat tab', tabOf('kumiko', first));
  return separate && typed[k1] === 'first draft';
});
check('Resume gives way to Start after its chat is closed', () => {
  leaveTasks();
  click('kumiko-git row', row('kumiko-git'));
  click('close the Git panel chat', c => c.code === "event.stopPropagation();K.closeTab('kumiko-git','t1')");
  click('Tasks link', tasksLink); click('PRs', c => c.code === "K.tasks({tab:'prs'})");
  return !controls().some(c => c.code === "K.openSess('kumiko-git','gitpanel')")
    && controls().some(c => c.text.startsWith('Start') && /Its chat was closed/.test(c.title));
});
check('Open chat from Needs you focuses the requesting chat', () => {
  leaveTasks();
  click('kumiko row', row('kumiko')); click('second tab', tabOf('kumiko', 't2'));
  click('Agents link', agentsLink);
  click('Open chat', c => c.text.startsWith('Open chat') && c.code === "K.openReq('review')");
  return SURF.kumiko.active === 't1' && K.state.co === 'kumiko' && K.state.mode === 'projects';
});
check('Needs you can deny a permission in place, offering only OMP\'s one-shot choices', () => {
  const inChat = permOffers().join('|');
  click('Agents link', agentsLink);
  const inbox = permOffers().join('|');
  const offers = inChat === 'Allow once|Deny' && inbox === 'Allow once|Deny';
  click('Deny', c => c.text === 'Deny' && c.code.startsWith("K.perm('review'"));
  return offers && PERM.review === 'Denied' && !CHECKOUTS.kumiko.st.need && K.state.mode === 'agents';
});
check('Keep here does not post', () => {
  click('Keep here', c => c.text === 'Keep here' && c.code.startsWith("K.answer('mori',"));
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
  const a = /class="tab on"[\s\S]{0,200}Weekly plan/.test(html()) && html().includes('Moved M2 change 7');
  click('Lattice tokens tab', c => c.cls.startsWith('tab') && c.text.includes('Lattice tokens'));
  const b = /class="tab on"[\s\S]{0,200}Lattice tokens/.test(html()) && !html().includes('Moved M2 change 7');
  return a && b;
});
check('The agent drawer keeps its draft when it opens in Agents mode', () => {
  click('Projects mode', modeBtn('projects'));
  click("Mori's mark", c => c.code.includes("K.go({peek:'mori'})"));
  const [key] = draftKeys(/^agent:mori:/); if (!key) throw new Error('drawer composer not rendered with a draft key');
  const covered = !controls().some(rpTab('files'));
  typed[key] = 'draft for Mori';
  click('Open in Agents', c => c.text.startsWith('Open in') && c.code.includes("agent:'mori'"));
  return covered && K.state.mode === 'agents' && draftKeys(/^agent:mori:/).includes(key) && typed[key] === 'draft for Mori';
});
check('Scratch Tasks does not scope to kumiko', () => {
  click('Projects mode', modeBtn('projects'));
  click('Scratch row', row('scratch')); click('Tasks link', tasksLink);
  return !html().includes('repo:kumiko');
});
check('A tab click keeps the wake running', () => {
  leaveTasks();
  CHECKOUTS.kaname.asleep = '1 d';
  click('kaname row', row('kaname'));
  const tab = SURF.kaname.tabs[1] || SURF.kaname.tabs[0];
  click('kaname tab', tabOf('kaname', tab.id));
  return K.state.view === 'wake';
});
check('Leaving for Planning and back keeps the wake bar', () => {
  const step = vm.runInContext('WAKE.kaname', ctx);
  click('Planning mode', modeBtn('planning')); click('Projects mode', modeBtn('projects'));
  return K.state.view === 'wake' && K.state.co === 'kaname' && CHECKOUTS.kaname.asleep && vm.runInContext('WAKE.kaname', ctx) === step && html().includes('Waking kaname');
});
check('Opening Tasks during wake still finishes waking', () => {
  click('Tasks link', tasksLink); tick();
  const awake = !CHECKOUTS.kaname.asleep && K.state.view === 'tasks';
  click('kaname row', row('kaname'));
  return awake && K.state.view === 'surface' && K.state.co === 'kaname';
});
check('Two checkouts wake at once, each with its own progress', () => {
  CHECKOUTS.kaname.asleep = '1 d'; CHECKOUTS.correlia.asleep = '2 h';
  click('kaname row', row('kaname')); tick(1); click('correlia row', row('correlia'));
  const own = vm.runInContext('WAKE.kaname', ctx) === 1 && vm.runInContext('WAKE.correlia', ctx) === 0;
  tick(6);
  return own && !CHECKOUTS.kaname.asleep && !CHECKOUTS.correlia.asleep && K.state.co === 'correlia' && K.state.view === 'surface';
});
check('Closing every tab during wake still finishes waking', () => {
  CHECKOUTS.mythspine.asleep = '3 h'; click('blackgrid row', row('blackgrid')); click('mythspine row', row('mythspine'));
  if (K.state.view !== 'wake') throw new Error('mythspine did not start waking');
  for (let i = 0; i < 10 && SURF.mythspine.tabs.length; i++)
    click('close tab', c => /^event\.stopPropagation\(\);K\.closeTab\('mythspine'/.test(c.code));
  tick();
  return SURF.mythspine.tabs.length === 0 && !CHECKOUTS.mythspine.asleep && K.state.view === 'surface';
});
check("A plan's Done column holds only its own repositories' records", () => {
  click('Planning mode', modeBtn('planning'));
  const cycle = id => { click(`${id} plan row`, c => c.code.startsWith(`K.go({plan:'${id}',psec:'overview'`));
    click(`${id} cycle row`, c => c.code.startsWith(`K.go({plan:'${id}',psec:'cycle'`)); };
  cycle('blackgrid');
  const bg = !html().includes('OMP history restore') && !html().includes('Composer keys');
  cycle('kumiko');
  const n49 = (html().match(/Composer keys: Enter sends/g) || []).length;
  return bg && n49 === 1;
});

check('Planning Tasks closes with its button and with Escape', () => {
  click('Planning mode', modeBtn('planning')); click('Tasks link', tasksLink);
  if (K.state.psec !== 'tasks') throw new Error('Planning Tasks did not open');
  click('close Tasks', c => c.code.startsWith("K.go({psec:'overview'})") && c.title === 'Back to the plan (Esc)');
  const byButton = K.state.psec === 'overview' && K.state.mode === 'planning';
  click('Tasks link', tasksLink); key('Escape');
  return byButton && K.state.psec === 'overview' && !html().includes('tasks-bar');
});
check('Escape closes Tasks in Projects mode', () => {
  click('Projects mode', modeBtn('projects')); click('Tasks link', tasksLink);
  const open = K.state.view === 'tasks'; key('Escape');
  return open && K.state.view === 'surface' && K.state.mode === 'projects';
});
check('Inherited names in a link are ignored', () => {
  boot('#constructor=1&__proto__=x&toString=1&hasOwnProperty=1&co=toString&plan=constructor&mode=valueOf&agent=constructor&achat=1');
  const a = K.state.co !== 'toString' && K.state.plan !== 'constructor' && K.state.mode !== 'valueOf' && !K.state.agent && html().length > 0;
  boot('#co=__proto__&plan=__proto__'); const b = K.state.co !== '__proto__' && K.state.plan !== '__proto__' && html().length > 0;
  return a && b;
});
check('A scroll link to a page without the streaming chat does nothing', () => {
  boot('#mode=planning&scroll=1'); flush();
  return K.state.mode === 'planning' && html().length > 0;
});

check('A link with only rejected fields opens like a bare launch', () => {
  boot(''); const bare = html();
  boot('#nonsense=1&co=nowhere&scroll=yes&mode=valueOf');
  return html() === bare && K.state.co === 'scratch' && K.state.first === true;
});
check('Returning to Agents mode restores the selected chat; the bell and the link open Needs you', () => {
  boot('#co=kumiko-stream'); click('Agents mode', modeBtn('agents'));
  const first = !K.state.agent;
  click('Weekly plan row', c => c.text.includes('Weekly plan') && c.code.includes("agent:'mori'"));
  const sel = [K.state.agent, K.state.achat].join(':');
  click('Projects mode', modeBtn('projects')); click('Agents mode', modeBtn('agents'));
  const back = [K.state.agent, K.state.achat].join(':') === sel && K.state.agent === 'mori';
  click('Projects mode', modeBtn('projects')); click('bell', c => c.title === 'Everything that needs you');
  const bell = K.state.mode === 'agents' && !K.state.agent;
  click('Weekly plan row', c => c.text.includes('Weekly plan') && c.code.includes("agent:'mori'"));
  click('Planning mode', modeBtn('planning')); click('Agents link', agentsLink);
  return first && back && bell && K.state.mode === 'agents' && !K.state.agent;
});
check('A linked right panel stays with its checkout', () => {
  boot('#co=kumiko&rp=files'); click('blackgrid row', row('blackgrid')); click('kumiko row', row('kumiko'));
  const files = K.state.rp === 'files';
  boot('#co=kumiko&rpHidden=true'); click('blackgrid row', row('blackgrid')); click('kumiko row', row('kumiko'));
  return files && K.state.rpHidden === true;
});
check('New worktree twice for one item makes two worktrees', () => {
  boot('#co=kumiko'); const start = () => { click('Tasks link', tasksLink); click('Issues', c => c.code === "K.tasks({tab:'issues'})");
    click('Start on #57', c => c.text.startsWith('Start') && c.code === "K.startTask('kumiko','','kumiko:issue:57')");
    click('New worktree', c => c.text.startsWith('New worktree') && c.code.startsWith('startIn(')); return K.state.co; };
  const a = start();
  click('close its chat', c => c.code === `event.stopPropagation();K.closeTab('${a}','${SURF[a].active}')`);
  const b = start();
  return a !== b && CHECKOUTS[a] && CHECKOUTS[b] && SURF[a].tabs.length === 0 && SURF[b].tabs.length === 1;
});
check('PR #51 resumes its waiting chat', () => {
  boot('#co=kumiko&view=tasks&tab=prs');
  click('Resume on #51', c => c.text.startsWith('Resume') && c.code === "K.openSess('kumiko','review')");
  return K.state.co === 'kumiko' && SURF.kumiko.active === 't1' && SURF.kumiko.tabs.filter(t => /PR #51|Windows qualification/.test(t.title)).length === 1;
});
check('Closing the chat behind a request retires it from Needs you', () => {
  boot('#co=kumiko');
  click('close Review PR #51 fix', c => c.code === "event.stopPropagation();K.closeTab('kumiko','t1')");
  click('Agents link', agentsLink);
  return !controls().some(c => c.code.startsWith("K.perm('review'") || c.code === "K.openReq('review')") && !CHECKOUTS.kumiko.st.need;
});
check('A wake that finishes behind Tasks keeps the typed query and its focus', () => {
  boot('#co=kumiko'); CHECKOUTS.mythspine.asleep = '3 h'; click('mythspine row', row('mythspine'));
  click('Tasks link', tasksLink);
  const [q] = draftKeys(/^tasksq:/); if (!q) throw new Error('Tasks query has no draft key');
  const field = ctx.document.querySelectorAll('[data-draft]').find(f => f.dataset.draft === q), rowsOf = () => html().includes('Hosted Windows checks and owner releases'), before = rowsOf(); if (!before) throw new Error('mythspine PR row missing');
  field.value = 'board'; field.focus();
  tick();
  const after = ctx.document.querySelectorAll('[data-draft]').find(f => f.dataset.draft === q), held = rowsOf();
  const code = decode(html().match(/<input data-draft="tasksq[^>]*onkeydown="([^"]*)"/)?.[1] || ''); if (!code) throw new Error('Tasks query has no Enter handler');
  const kept = !CHECKOUTS.mythspine.asleep && K.state.view === 'tasks' && after?.value === 'board' && ctx.document.activeElement?.dataset.draft === q;
  vm.runInContext('(function(event){' + code + '})', ctx).call(after, {key:'Enter'});
  return kept && held && !rowsOf();
});
check('Sessions and the wake steps count a chat that sits in a terminal-led split', () => {
  boot('#co=kumiko'); vm.runInContext("SURF.kumiko.tabs.unshift({id:'tsplit', title:'pwsh + review', kind:'term', panes:[{k:'term', id:'pwsh@kumiko'}, {k:'chat', id:'split-chat', status:'idle'}]}); SURF.kumiko.tabs = SURF.kumiko.tabs.filter(t => t.id === 'tsplit')", ctx);
  const ss = vm.runInContext("sessionsOf('kumiko')", ctx), w = vm.runInContext("wakeCounts('kumiko')", ctx);
  return JSON.stringify(ss).includes('pwsh + review') && w.chat?.id === 'tsplit';
});
check('The Tasks query applies on Enter, and a repaint before then keeps the draft without filtering', () => {
  boot('#co=kumiko'); click('Tasks link', tasksLink);
  const [q] = draftKeys(/^tasksq:/); if (!q) throw new Error('Tasks query has no draft key');
  const find = () => ctx.document.querySelectorAll('[data-draft]').find(f => f.dataset.draft === q);
  const before = html().split('<tr>').length, field = find();
  field.value = field.value + ' qualification'; field.focus(); vm.runInContext('K.paint()', ctx); tick();
  const held = html().split('<tr>').length === before && find()?.value.endsWith(' qualification') && html().includes('Workspace Git panel');
  const code = decode(html().match(/<input data-draft="tasksq[^>]*onkeydown="([^"]*)"/)?.[1] || ''); if (!code) throw new Error('Tasks query has no Enter handler');
  vm.runInContext('(function(event){' + code + '})', ctx).call(find(), {key:'Enter'});
  const applied = html().split('<tr>').length < before && html().includes('Record Windows qualification') && !html().includes('Workspace Git panel');
  return held && applied && find()?.value.endsWith(' qualification');
});
check('A link that sets only options still opens Scratch on first launch', () => {
  const scratch = h => { boot(h); return K.state.first === true && K.state.co === 'scratch'; };
  const opts = ['#rpHidden=true', '#all=1', '#tab=issues', '#scroll=1', '#peek=null', '#agentTab=perms', '#agent=mori&achat=1', '#plan=blackgrid', '#psec=roadmap', '#mode=projects'].every(scratch);
  boot('#mode=agents&agentTab=perms'); const perms = !K.state.first && K.state.mode === 'agents' && K.state.agentTab === 'perms' && html().includes('from collaborators only');
  boot('#mode=planning&plan=blackgrid'); const plan = !K.state.first && K.state.mode === 'planning' && K.state.plan === 'blackgrid';
  boot('#peek=mori'); const peek = !K.state.first && K.state.peek === 'mori';
  boot('#view=tasks&tab=issues&all=1'); const tasks = !K.state.first && K.state.view === 'tasks' && K.state.tasks.tab === 'issues' && K.state.tasks.all === true;
  boot('#co=kumiko&rpHidden=true'); return opts && perms && plan && peek && tasks && !K.state.first && K.state.co === 'kumiko';
});
check('A link field for another mode does not change that mode, and the scroll option moves only the chat the link opened', () => {
  boot('#co=kumiko&agentTab=perms&plan=blackgrid'); const kept = K.state.co === 'kumiko' && K.state.agentTab !== 'perms' && K.state.plan !== 'blackgrid';
  vm.runInContext("K.go({mode:'agents', agent:null, view:'surface'})", ctx); const needs = K.state.agentTab !== 'perms' && !html().includes('from collaborators only');
  boot('#co=kumiko&scroll=1'); click('stream-batching row', row('kumiko-stream')); flush();
  return kept && needs && vm.runInContext('STREAM.pinned', ctx) === true;
});
check('Agents Tasks closes back to Agents by button and Escape', () => {
  boot('#mode=agents&view=tasks'); const titled = /title="Back to Agents \(Esc\)"/.test(html());
  click('Back to Agents', c => c.title === 'Back to Agents (Esc)'); const byButton = K.state.mode === 'agents' && K.state.view === 'surface' && !html().includes('class="tasks-bar"');
  boot('#mode=agents&view=tasks'); key('Escape'); const byEsc = K.state.mode === 'agents' && K.state.view === 'surface' && !html().includes('class="tasks-bar"') && ctx.document.activeElement?.dataset?.fk === 'tasks-link';
  return titled && byButton && byEsc;
});
check("Search titles matches typed words literally, colons included, and a plan's Tasks row counts open records as the quick link does", () => {
  boot('#co=kumiko&view=tasks&tab=issues'); vm.runInContext("K.tasks({state:'closed'})", ctx);
  const [q] = draftKeys(/^tasksq:/); if (!q) throw new Error('Tasks query has no draft key'); const field = ctx.document.querySelectorAll('[data-draft]').find(f => f.dataset.draft === q);
  field.value = 'keys:'; const code = decode(html().match(/<input data-draft="tasksq[^>]*onkeydown="([^"]*)"/)?.[1] || ''); vm.runInContext('(function(event){' + code + '})', ctx).call(field, {key:'Enter'});
  const literal = html().includes('Composer keys: Enter sends') && html().split('class="ttl"').length === 2;
  boot('#mode=planning&plan=blackgrid'); const nums = c => (c.text.match(/(\d+)\s*$/) || [])[1];
  const ql = controls().find(c => c.text.startsWith('Tasks') && c.text.includes('·')), row = controls().find(c => c.code === "K.go({plan:'blackgrid',psec:'tasks',peek:null})");
  if (!ql || !row) throw new Error('missing Tasks entries'); return literal && nums(ql) === nums(row);
});
check("The scroll option leaves a chat behind an agent drawer alone", () => {
  boot('#co=kumiko-stream&peek=mori&scroll=1'); flush(); return vm.runInContext('STREAM.pinned', ctx) === true;
});
check('Starting a chat from under an agent drawer closes the drawer', () => {
  boot('#start=kumiko&peek=mori'); click('Main checkout', c => c.text.startsWith('Main checkout') && c.code.startsWith('startIn('));
  const f = !K.state.peek && K.state.co === 'kumiko' && SURF.kumiko.tabs.some(t => t.id === SURF.kumiko.active && t.kind === 'chat');
  boot('#co=kumiko-stream&scroll=1'); vm.runInContext("K.go({peek:'mori'})", ctx); flush(); const late = vm.runInContext('STREAM.pinned', ctx) === true;
  return f && late;
});
check("Final's status bar shows a checkout path only in Projects", () => {
  const path = () => { const bar = html().slice(html().indexOf('<div class="statusbar">')); const co = vm.runInContext('coPath(K.state.co) || SCRATCH_PATH', ctx); return bar.slice(0, bar.indexOf('</div>')).includes(co); };
  boot('#mode=agents&agent=mori'); const ag = !path(); boot('#mode=planning&plan=blackgrid'); const pl = !path(); boot('#co=kumiko'); return ag && pl && !!path();
});
check("Direction B's left pane opens an agent's chat with any drawer closed, and Direction A's Tasks link names the scope it opens", () => {
  boot('#mode=agents&agent=mori', sibling('b-left-rail.html')); vm.runInContext("K.go({peek:'mori'})", ctx);
  click('Tobi row', c => c.code.startsWith("K.go({agent:'tobi', achat:0")); const b = K.state.agent === 'tobi' && !K.state.peek;
  const label = h => { boot(h, sibling('a-titlebar-switch.html')); return controls().find(c => c.fk === 'tasks-link' || c.code === "K.go({view:'tasks', mode:'projects'})")?.text || ''; };
  const own = label('#co=kumiko'), wide = label('#co=kumiko&all=1'), scratch = label('#co=personal');
  return b && /kumiko · \d+$/.test(own) && /all projects · \d+$/.test(wide) && /all projects · \d+$/.test(scratch);
});
check('The Tasks scope control keeps keyboard focus when it or Widen changes the scope', () => {
  boot('#co=kumiko&view=tasks'); const els = () => ctx.document.querySelectorAll('[onclick]'), scope = () => els().find(n => n.dataset?.fk === 'tasks-scope');
  const press = n => { n.focus(); vm.runInContext(n.getAttribute('onclick'), ctx); }, on = () => ctx.document.activeElement?.dataset?.fk === 'tasks-scope';
  if (!scope()) throw new Error('no Tasks scope control'); press(scope()); const wide = K.state.tasks.all === true && on();
  press(scope()); const narrow = K.state.tasks.all === false && on();
  const widen = els().find(n => (n.getAttribute('onclick') || '').startsWith('K.tasks({all:true})') && n.dataset?.fk !== 'tasks-scope'); if (!widen) throw new Error('no Widen button');
  press(widen); const widened = K.state.tasks.all === true && on();
  return wide && narrow && widened;
});
check("The index's Jump to latest link opens the streaming chat scrolled away from the latest text", () => {
  const link = decode(readFileSync(join(dirname(pagePath), 'index.html'), 'utf8').match(/href="final\.html(#[^"]*)">Jump to latest/)?.[1] || ''); if (!link) throw new Error('no Jump to latest link');
  boot(link); const sc = () => ctx.document.getElementById('stream-scroll'), opened = !K.state.first && K.state.co === 'kumiko-stream' && !!sc();
  if (!opened) return false; sc().scrollTop = sc().scrollHeight; flush();
  return sc().scrollTop === 0 && vm.runInContext('STREAM.pinned', ctx) === false;
});
check("Final's Panel button ends the project header line instead of covering the tab strip", () => {
  boot('#co=kumiko&rpHidden=true'); const h = html(), head = h.indexOf('<div class="phead"'), strip = h.indexOf('<div class="tabstrip"'), btn = h.indexOf('class="btn sm showrp"');
  return head >= 0 && btn > head && btn < strip;
});
check("The permissions matrix keeps each caller's restriction", () => {
  boot('#mode=agents'); vm.runInContext("K.go({agent:null, agentTab:'perms'})", ctx);
  return ['from collaborators only', 'Kura, for audit follow-ups'].every(s => html().includes(s));
});
check('A new terminal shows its own checkout folder', () => {
  boot('#co=kumiko'); newTerminal('kumiko');
  const main = html().includes('PS F:\\Dev\\kumiko&gt;') && !html().includes('F:\\Dev\\kaname&gt;');
  click('stream-batching row', row('kumiko-stream')); newTerminal('kumiko-stream');
  const wt = 'F:\\Dev\\kumiko-wt\\' + CHECKOUTS['kumiko-stream'].label;
  const status = html().slice(html().indexOf('<div class="statusbar"'));
  return main && html().includes(`PS ${wt}&gt;`) && status.includes(wt) && vm.runInContext("TERM.pwsh", ctx).includes(`PS ${wt}&gt;`);
});

check('A Tasks link in Planning sets Planning filters and leaves Projects alone', () => {
  boot(''); const projects = JSON.stringify(vm.runInContext('TASKS_BY.projects', ctx));
  boot('#mode=planning&plan=blackgrid&psec=tasks&all=1&tab=prs');
  const T = vm.runInContext('TASKS_BY', ctx);
  return K.state.mode === 'planning' && K.state.tasks === T.planning && T.planning.tab === 'prs' && T.planning.all === true
    && JSON.stringify(T.projects) === projects && html().includes('#51');
});
check('The woken chat is a running idle session, and Sessions says where saved chats come from', () => {
  boot('#co=mythspine'); tick();
  if (CHECKOUTS.mythspine.asleep) throw new Error('mythspine did not wake');
  const s = vm.runInContext("sessionsOf('mythspine')", ctx).find(r => r[0] === 'Board scroll bug');
  click('Sessions tab', rpTab('sessions'));
  return s?.[2] === 'idle' && SURF.mythspine.tabs[0].status === 'Idle' && /keeps no copy of transcripts/.test(panel()) && !/saved on this PC/.test(html());
});
check('An ended terminal offers Start shell, which starts one in its own folder', () => {
  const words = /new shell when (you )?focus|fresh shells/i.test(page);
  click('pwsh tab', tabOf('mythspine', 't2'));
  click('Start shell', c => c.text === 'Start shell' && c.code === "K.restartTerm('pwsh-myth')"); const focusPwsh = ctx.document.activeElement?.getAttribute?.('onclick') === "K.tab('mythspine','t2')";
  const pwsh = focusPwsh && SURF.mythspine.tabs[1].panes[0].id === 'pwsh@mythspine' && html().includes(`PS ${vm.runInContext("coPath('mythspine')", ctx).replace(/\\/g, '\\')}&gt;`) && !html().includes('Ended while asleep');
  click('wsl tab', tabOf('mythspine', 't3'));
  click('Start shell', c => c.text === 'Start shell' && c.code === "K.restartTerm('wsl-myth')");
  return !words && pwsh && ctx.document.activeElement?.getAttribute?.('onclick') === "K.tab('mythspine','t3')" && SURF.mythspine.tabs[2].panes[0].id === 'wsl@mythspine' && /you@wsl:\/mnt\//.test(html());
});
check("Only Kumiko's M2 page shows Kumiko's outcome, and only the current milestone lists changes", () => {
  boot('#mode=planning&plan=blackgrid&psec=milestone');
  const other = !html().includes('Outcome: the author uses Kumiko') && !html().includes('Hidden surfaces sleep') && html().includes('Changes</h2>');
  boot('#mode=planning&plan=kumiko&psec=milestone&pms=M2');
  const own = html().includes('Outcome: the author uses Kumiko') && html().includes('Hidden surfaces sleep') && !/personal/i.test(html().slice(html().indexOf('Exit criteria')))
    && html().includes('M3 Personal agents and planning');
  boot('#mode=planning&plan=kumiko&psec=milestone&pms=M1');
  return other && own && !html().includes('Changes</h2>') && !html().includes('Outcome: the author uses Kumiko');
});
check('First launch shows no sample tasks', () => {
  boot(''); click('Tasks link', tasksLink);
  const none = K.state.view === 'tasks' && !html().includes('#51') && !controls().some(c => c.text.startsWith('Start') || c.text.startsWith('Resume'));
  const quiet = h => !h.includes('GitHub · synced') && !h.includes('GitHub synced') && !h.includes('Refresh from GitHub') && !h.includes('repo:') && h.includes('No GitHub repositories yet');
  const bar = quiet(html()); click('PRs', c => c.code === "K.tasks({tab:'prs'})");
  return none && bar && quiet(html()) && !html().includes('#51');
});

check('First launch shows no sample agents, requests or plans in any mode', () => {
  boot(''); click('Agents mode', modeBtn('agents'));
  const agents = !html().includes('Mori') && !permOffers().length && !controls().some(c => c.code === "K.openReq('review')") && !/class="badge"[^>]*>[1-9]/.test(html());
  click('bell', c => c.title === 'Everything that needs you');
  const bell = !html().includes('OMP wants to edit') && K.state.first === true;
  click('Planning mode', modeBtn('planning'));
  const plans = !html().includes('Blackgrid') && !html().includes('Cycle 14') && !controls().some(c => /psec:'cycle'/.test(c.code));
  click('Show the sample projects', c => c.text.startsWith('Show the sample projects'));
  return agents && bell && plans && K.state.first === false && html().includes('Blackgrid');
});
check('A Tasks link to a sleeping checkout stays on Tasks while it wakes', () => {
  boot('#co=mythspine&view=tasks'); const open = K.state.view === 'tasks' && K.state.co === 'mythspine';
  tick();
  return open && !CHECKOUTS.mythspine.asleep && K.state.view === 'tasks';
});
check("A repaint keeps an unpinned reader's place in the streaming chat", () => {
  boot('#co=kumiko-stream');
  const before = ctx.document.getElementById('stream-scroll'); if (!before) throw new Error('no streaming chat');
  vm.runInContext('STREAM.pinned = false', ctx); before.scrollTop = 120;
  click('Files tab', rpTab('files'));
  const after = ctx.document.getElementById('stream-scroll');
  return after && after !== before && after.scrollTop === 120;
});

check('While waking, the terminal step says the shells are ended and offer Start shell', () => {
  boot('#co=mythspine'); tick(2); const bar = html();
  return K.state.view === 'wake' && CHECKOUTS.mythspine.asleep && /terminals \(ended; each offers Start shell\)/.test(bar) && !/fresh shells/.test(bar);
});
check('First launch shows no sample activity in the title or status bar, in any mode', () => {
  boot(''); const bars = () => html().slice(0, html().indexOf('<div class="main')) + html().slice(html().indexOf('<div class="statusbar"'));
  const clean = () => !/agents working|asleep ·|Kumiko<\/b><span>plan|<span class="badge">[1-9]/.test(bars());
  const projects = clean();
  click('Agents mode', modeBtn('agents')); const agents = clean();
  click('Planning mode', modeBtn('planning')); const planning = clean() && bars().includes('<b>Planning</b>');
  return projects && agents && planning;
});
check("Switching tabs away from the streaming chat and back keeps an unpinned reader's place", () => {
  boot('#co=kumiko-stream');
  const sc = ctx.document.getElementById('stream-scroll'); if (!sc) throw new Error('no streaming chat');
  vm.runInContext('STREAM.pinned = false', ctx); sc.scrollTop = 120;
  click('design.md tab', tabOf('kumiko-stream', 't2'));
  const away = !ctx.document.getElementById('stream-scroll');
  click('chat tab', tabOf('kumiko-stream', 't1'));
  const back = ctx.document.getElementById('stream-scroll');
  return away && back && back !== sc && back.scrollTop === 120;
});
check('Escape closes the Start dialog first and keeps Tasks open', () => {
  boot('#co=kumiko'); click('Tasks link', tasksLink); click('Issues', c => c.code === "K.tasks({tab:'issues'})");
  click('Start on #57', c => c.text.startsWith('Start') && c.code === "K.startTask('kumiko','','kumiko:issue:57')");
  const open = !!ctx.document.getElementById('dlg');
  key('Escape');
  return open && !ctx.document.getElementById('dlg') && K.state.view === 'tasks';
});

const scrollTo = (sc, top) => { sc.scrollTop = top; sc.dispatchEvent({ type: 'scroll' }); };
check('Any scroll up by the reader pauses following, and Jump\'s smooth scroll does not undo the jump', () => {
  boot('#co=kumiko-stream'); const sc = ctx.document.getElementById('stream-scroll'); if (!sc) throw new Error('no streaming chat');
  scrollTo(sc, 700); const following = vm.runInContext('STREAM.pinned', ctx);
  scrollTo(sc, 690); const paused = !vm.runInContext('STREAM.pinned', ctx);
  scrollTo(sc, 200); click('Jump to latest', c => c.code.startsWith('streamJump('));
  const asked = ctx.document.getElementById('stream-scroll').scrolledTo >= sc.scrollHeight - sc.clientHeight;
  const focused = ctx.document.activeElement === ctx.document.getElementById('stream-scroll');
  scrollTo(sc, 450); const midway = vm.runInContext('STREAM.pinned', ctx);
  scrollTo(sc, 700); const landed = vm.runInContext('STREAM.pinned && !STREAM.jumping', ctx);
  return following && paused && asked && midway && landed && focused;
});
check('An open tool card stays open after a repaint, so a restored offset is the same text', () => {
  boot('#co=kumiko-stream');
  const card = controls().find(c => c.code.startsWith('toolToggle(')); if (!card) throw new Error('no tool card');
  const id = card.code.match(/toolToggle\('([^']+)'\)/)[1];
  const closedBtn = html().includes(`<div class="tool collapsed" data-tool="${id}"><button class="tool-h" aria-expanded="false" onclick="toolToggle('${id}')">`);
  vm.runInContext(card.code, ctx); const opened = html().includes(`<div class="tool" data-tool="${id}">`);
  click('design.md tab', tabOf('kumiko-stream', 't2')); click('chat tab', tabOf('kumiko-stream', 't1'));
  return closedBtn && opened && html().includes(`<div class="tool" data-tool="${id}"><button class="tool-h" aria-expanded="true" onclick="toolToggle('${id}')">`) && html().includes('<div class="tool collapsed" data-tool=');
});
check('A background wake keeps keyboard focus on a Tasks button', () => {
  boot('#co=kumiko'); CHECKOUTS.mythspine.asleep = '3 h'; click('mythspine row', row('mythspine'));
  click('Tasks link', tasksLink);
  const btn = ctx.document.querySelectorAll('[onclick]').find(n => n.getAttribute('onclick') === "K.tasks({tab:'issues'})");
  if (!btn) throw new Error('no Issues button'); btn.focus();
  tick();
  return !CHECKOUTS.mythspine.asleep && K.state.view === 'tasks' && ctx.document.activeElement?.getAttribute('onclick') === "K.tasks({tab:'issues'})";
});
check('Keep awake covers the whole project, main checkout and worktrees', () => {
  boot('#co=kumiko-stream');
  click('Keep the project awake', c => c.code === "K.keepAwake('kumiko-stream')");
  const wt = html().includes('Kept awake</span>') || /title="Let the project sleep"/.test(html());
  click('kumiko row', row('kumiko'));
  const main = /title="Let the project sleep"/.test(html()) && html().includes('Kept awake');
  const pins = (html().match(/<span title="Kept awake">/g) || []).length;
  return wt && main && pins >= 2;
});
check('A plan other than Kumiko shows its own agents and requests, and no Kumiko activity', () => {
  boot('#co=kumiko'); click('Planning mode', modeBtn('planning')); K.go({plan: 'blackgrid', psec: 'overview'});
  const other = !html().includes('Codex pushed 2 commits') && !html().includes('1 permission, 1 review') && /Needs you<\/dt><dd class="warn">1 question</.test(html());
  K.go({plan: 'kumiko'});
  return other && html().includes('Codex pushed 2 commits') && html().includes('1 permission, 1 review');
});
check('Scratch Tasks offers no scope toggle', () => {
  boot('#co=kumiko'); click('Scratch row', row('scratch')); click('Tasks link', tasksLink);
  return K.state.view === 'tasks' && html().includes('All projects') && !controls().some(c => /^K\.tasks\(\{all:/.test(c.code));
});
check('On first launch, the Planning Tasks link and view name no sample plan', () => {
  boot(''); click('Planning mode', modeBtn('planning'));
  const link = controls().find(tasksLink); const label = link && !/Kumiko/.test(link.text);
  click('Tasks link', tasksLink);
  const at = html().indexOf('<div class="tasks">'); if (at < 0) throw new Error('Tasks did not open');
  return label && html().includes('Nothing here for All projects') && !/Kumiko/.test(html().slice(at, html().indexOf('<div class="statusbar"'))) && !controls().some(c => /^K\.tasks\(\{all:/.test(c.code));
});

check('Replaying the stream at the bottom keeps following when the transcript gets shorter', () => {
  boot('#co=kumiko-stream'); const sc = ctx.document.getElementById('stream-scroll'); if (!sc) throw new Error('no streaming chat');
  scrollTo(sc, 700);
  click('Replay stream', c => c.code === 'streamRestart()');
  sc.scrollHeight = 500; tick(1); sc.dispatchEvent({ type: 'scroll' });
  return vm.runInContext('STREAM.pinned', ctx);
});
check('The project menu reads the project pin set from a worktree, and unpins from there', () => {
  boot('#co=kumiko-stream'); click('Keep the project awake', c => c.code === "K.keepAwake('kumiko-stream')");
  click('kumiko menu', c => c.code === "event.stopPropagation();openMenu(event,'kumiko')");
  const label = controls().some(c => c.code === "closeMenu();K.keepAwake('kumiko')" && c.text === 'Let the project sleep');
  click('Let the project sleep', c => c.code === "closeMenu();K.keepAwake('kumiko')");
  return label && !/title="Let the project sleep"/.test(html()) && !html().includes('<span title="Kept awake">');
});
check('A focused right-strip icon keeps focus when its action changes', () => {
  boot('#co=kumiko-stream');
  const files = ctx.document.querySelectorAll('[onclick]').find(n => n.dataset.fk === 'rstrip-files'); if (!files) throw new Error('no Files icon');
  const before = files.getAttribute('onclick'); files.focus(); vm.runInContext(before, ctx);
  const now = ctx.document.activeElement;
  return now?.dataset?.fk === 'rstrip-files' && now.getAttribute('onclick') !== before;
});
check("D7: closing a working or approval-waiting agent's tab, or a terminal running a program, asks first and names the program; Cancel keeps it; a shell at its prompt and an ended terminal close at once", () => {
  const ask = (co, id) => { vm.runInContext(`K.closeTab('${co}','${id}')`, ctx); return yesCode().includes(`K.closeTab('${co}','${id}',true)`); };
  const cancel = () => { const code = decode(closeNote()?.innerHTML?.match(/<button class="btn quiet sm" onclick="([^"]*)">Cancel</)?.[1] || ''); closeNote().innerHTML = ''; vm.runInContext(code.replace("this.closest('.note')?.remove();", ''), ctx); };
  boot('#co=kumiko-git'); const agentAsks = ask('kumiko-git', 't1') && closeNote().innerHTML.includes('Are you sure you want to stop the running agent?'); cancel();
  const kept = SURF['kumiko-git'].tabs.some(t => t.id === 't1') && CHECKOUTS['kumiko-git'].st.run > 0;
  ask('kumiko-git', 't1'); confirmClose(); const stopped = !SURF['kumiko-git'].tabs.some(t => t.id === 't1');
  boot('#co=blackgrid'); const dev = ask('blackgrid', 't1') ? closeNote().innerHTML : ''; cancel(); const devAsks = dev.includes('<code>bun run dev</code>') && !dev.includes('running agent'), devKept = SURF.blackgrid.tabs.some(t => t.id === 't1');
  boot('#co=kumiko'); const wait = ask('kumiko', 't1') ? closeNote().innerHTML : ''; cancel();
  const waitAsks = wait.includes('waiting for your approval') && SURF.kumiko.tabs.some(t => t.id === 't1') && vm.runInContext("openReqs().some(r => r.id === 'review')", ctx);
  boot('#co=kumiko-stream'); vm.runInContext("SURF['kumiko-stream'].tabs[0].panes[1].id = 'cargo'", ctx); const mixed = ask('kumiko-stream', 't1') ? closeNote().innerHTML : ''; cancel();
  const both = mixed.includes('running agent') && mixed.includes('<code>cargo test -p pipeline</code>');
  boot('#co=kumiko-stream'); closeNote().innerHTML = ''; const idleCloses = !ask('kumiko-stream', 't3') && !SURF['kumiko-stream'].tabs.some(t => t.id === 't3');
  boot('#co=mythspine'); closeNote().innerHTML = ''; const ended = vm.runInContext("SURF.mythspine.tabs.find(t => t.panes.every(p => p.k === 'term' && (TERM[p.id] || '').includes('Ended while asleep')))?.id", ctx);
  const endedCloses = !!ended && !ask('mythspine', ended) && !SURF.mythspine.tabs.some(t => t.id === ended);
  return agentAsks && kept && stopped && devAsks && devKept && waitAsks && both && idleCloses && endedCloses;
});
check('D7: a closed chat, idle or stopped, stays in Sessions, and Resume reopens that same conversation through its own runtime', () => {
  boot('#co=blackgrid&rp=sessions'); click('saved Floor selector row', c => c.code === "K.resume('blackgrid',0)");
  const open = vm.runInContext("SURF.blackgrid.tabs.find(t => t.title === 'Floor selector at 1280 px')?.id", ctx); if (!open) throw new Error('resume opened no tab');
  vm.runInContext(`K.closeTab('blackgrid','${open}')`, ctx); const gone = !SURF.blackgrid.tabs.some(t => t.id === open);
  const back = gone && vm.runInContext("SAVED.blackgrid.some(s => s[0] === 'Floor selector at 1280 px')", ctx) && html().includes("K.resume('blackgrid',0)");
  boot('#co=blackgrid&rp=sessions'); vm.runInContext("K.closeTab('blackgrid','t1')", ctx); confirmClose();
  const kept = !SURF.blackgrid.tabs.some(t => t.id === 't1') && vm.runInContext("SAVED.blackgrid.some(s => s[0] === 'Floor deck rail')", ctx) && html().includes('Floor deck rail');
  boot('#co=kumiko&rp=sessions'); const i = vm.runInContext("SAVED.kumiko.findIndex(s => s[0] === 'Composer keys')", ctx); click('saved Composer keys row', c => c.code === `K.resume('kumiko',${i})`);
  const page = html(), same = page.includes('Resumed <strong>Composer keys</strong> through Codex') && !page.includes('Pick this up') && vm.runInContext("SURF.kumiko.tabs.at(-1).panes[0].sess", ctx) === 'kumiko/saved/Composer keys';
  return back && kept && same;
});
check('D58: Start, a new chat and a new terminal for a sleeping checkout wait for its wake steps, then open in the loaded view, without taking the user back from a view chosen meanwhile', () => {
  boot('#co=kumiko'); const n0 = SURF.mythspine.tabs.length;
  vm.runInContext("startIn('mythspine', 'Board scroll fix', '')", ctx);
  const waiting = K.state.view === 'wake' && K.state.co === 'mythspine' && SURF.mythspine.tabs.length === n0 && ctx.document.getElementById('note')?.innerHTML.includes('opens once the wake steps finish');
  vm.runInContext("K.newTab('mythspine'); newChat('mythspine')", ctx); const stillNone = SURF.mythspine.tabs.length === n0;
  vm.runInContext("K.finishWake('mythspine')", ctx); const t = SURF.mythspine.tabs;
  const here = waiting && stillNone && t.length === n0 + 3 && t.some(x => x.title === 'Board scroll fix' && x.status === 'Starting') && t.some(x => x.title === 'New chat') && K.state.view === 'surface';
  boot('#co=kumiko'); vm.runInContext("startIn('mythspine', 'Board scroll fix', ''); newChat('mythspine'); K.go({mode:'agents'})", ctx); vm.runInContext("K.finishWake('mythspine')", ctx);
  const away = K.state.mode === 'agents' && SURF.mythspine.tabs.some(x => x.title === 'Board scroll fix') && SURF.mythspine.tabs.some(x => x.title === 'New chat');
  boot('#co=kumiko'); vm.runInContext("startIn('mythspine', 'Board scroll fix', ''); K.go({view:'tasks'})", ctx); vm.runInContext("K.finishWake('mythspine')", ctx);
  return here && away && K.state.view === 'tasks' && SURF.mythspine.tabs.some(x => x.title === 'Board scroll fix');
});
check('D58: an item whose Start waits for a wake offers no second Start, and Resume reaches the one chat once it opens', () => {
  boot('#co=kumiko'); const ref = 'mythspine:issue:131', n0 = SURF.mythspine.tabs.length;
  vm.runInContext(`dlgItem = '${ref}'; dlgTitle = 'Board view loses its scroll position on reopen'; startIn('mythspine', undefined, '')`, ctx); vm.runInContext("K.go({view:'tasks'}); K.tasks({tab:'issues'})", ctx);
  const page = html(), start = controls().some(c => c.code.includes(`'${ref}'`));
  const pending = !start && page.includes('disabled title="Its chat opens once') && SURF.mythspine.tabs.length === n0;
  vm.runInContext("K.finishWake('mythspine')", ctx); const chats = SURF.mythspine.tabs.filter(t => t.title === 'Board view loses its scroll position on reopen');
  const it = vm.runInContext(`ISSUES.find(r => itemRef(r) === '${ref}')`, ctx);
  const linked = pending && chats.length === 1 && !it.pending && it.sess === 'mythspine/' + chats[0].id;
  click('Resume on #131', c => c.code === `K.openSess('mythspine','${it.sess}')`);
  return linked && K.state.co === 'mythspine' && K.state.view === 'surface' && SURF.mythspine.active === chats[0].id && SURF.mythspine.tabs.filter(t => t.title === chats[0].title).length === 1;
});
check("The tab strip's + opens a labelled menu of new views, while the empty state's New terminal stays direct", () => {
  boot('#co=kumiko'); const n0 = SURF.kumiko.tabs.length; click('+ in the kumiko tab strip', c => c.code === "newMenu(event,'kumiko')"); const m = added.filter(n => n.id === 'menu' && !n.removed).pop()?.innerHTML || '';
  const menu = SURF.kumiko.tabs.length === n0 && m.includes('New terminal') && m.includes('New agent chat') && html().includes('aria-haspopup="menu"');
  vm.runInContext(decode(m.match(/onclick="(closeMenu\(\);newChat\([^"]*)"/)?.[1] || ''), ctx); const t = SURF.kumiko.tabs.find(x => x.id === SURF.kumiko.active);
  const chat = SURF.kumiko.tabs.length === n0 + 1 && t?.kind === 'chat' && K.state.co === 'kumiko';
  boot(''); const empty = !SURF.scratch.tabs.length && controls().find(c => c.text.includes('New terminal') && c.code === "K.newTab('scratch')"); click('+ in Scratch', c => c.code === "newMenu(event,'scratch')");
  const sm = added.filter(n => n.id === 'menu' && !n.removed).pop()?.innerHTML || '';
  return menu && chat && !!empty && sm.includes('New terminal') && !sm.includes('New agent chat');
});
check("A + menu dismissed with Escape leaves no outside-click listener that closes the next one", () => {
  boot('#co=kumiko'); const plus = c => c.code === "newMenu(event,'kumiko')", open = () => added.filter(n => n.id === 'menu' && !n.removed);
  click('+ in the kumiko tab strip', plus); flush(); key('Escape'); const closed = !open().length;
  // The second opening click bubbles to the document before the new menu installs its own listener.
  const fire = () => (listeners.click || []).splice(0).forEach(f => f({ type: 'click' }));
  click('+ again', plus); const m = open().pop(); fire(); const kept = !!m && !m.removed;
  flush(); fire();
  return closed && kept && m.removed === true;
});
check("First launch's Open folder follows D56's repository check: a folder inside a checkout becomes its folder row, and a nested repository its own project", () => {
  boot(''); const c = controls().find(c => c.text.includes('Open folder'));
  return !!c && c.code.includes('which repository the folder belongs to') && c.code.includes('which comes in too if it is not open yet') && c.code.includes('a nested repository such as a submodule') && !c.code.includes('a checkout Kumiko knows');
});
check('Closing the only running chat clears the checkout\'s working state', () => {
  boot('#co=kumiko-git');
  click('close the Git panel chat', c => c.code === "event.stopPropagation();K.closeTab('kumiko-git','t1')");
  return !SURF['kumiko-git'].tabs.some(t => t.id === 't1') && CHECKOUTS['kumiko-git'].st.run === 0 && vm.runInContext("sleepText('kumiko-git')", ctx) !== 'Awake: agent working';
});
check('A background wake keeps the caret and selection in the Tasks query', () => {
  boot('#co=kumiko'); CHECKOUTS.mythspine.asleep = '3 h'; click('mythspine row', row('mythspine')); click('Tasks link', tasksLink);
  const [q] = draftKeys(/./); if (!q) throw new Error('no Tasks query');
  const field = () => ctx.document.querySelectorAll('[data-draft]').find(t => t.dataset.draft === q);
  field().value = 'is:pr board'; field().focus(); ctx.document.activeElement.setSelectionRange(3, 5, 'forward');
  tick();
  const a = ctx.document.activeElement;
  return !CHECKOUTS.mythspine.asleep && a?.dataset?.draft === q && a.selectionStart === 3 && a.selectionEnd === 5 && a.selectionDirection === 'forward';
});

check('Answering a request clears it from its plan only', () => {
  boot('#co=kumiko'); click('Agents mode', modeBtn('agents'));
  click('Tobi', c => c.code.includes("agent:'tobi'")); click('Close as duplicate', c => c.code.startsWith("K.answer('tobi',") && c.text.startsWith('Close'));
  const plan = id => { K.go({mode: 'planning', plan: id, psec: 'overview'}); return (html().match(/Needs you<\/dt><dd[^>]*>([^<]*)</) || [])[1]; };
  return plan('blackgrid') === 'Nothing' && plan('mythspine') === '1 question' && plan('kumiko') === '1 permission, 1 review';
});
check('Closing a just-started worktree chat clears the working state', () => {
  boot('#co=kumiko'); click('Tasks link', tasksLink); click('Issues', c => c.code === "K.tasks({tab:'issues'})");
  click('Start on #57', c => c.text.startsWith('Start') && c.code === "K.startTask('kumiko','','kumiko:issue:57')");
  click('New worktree', c => c.code.startsWith("startIn('kumiko'") && !c.code.endsWith("'')"));
  const co = K.state.co, tab = SURF[co].tabs[0]?.id; if (!CHECKOUTS[co].wt || !tab) throw new Error('no new worktree chat');
  click('close the new chat', c => c.code === `event.stopPropagation();K.closeTab('${co}','${tab}')`);
  return CHECKOUTS[co].st.run === 0 && vm.runInContext(`sleepText('${co}')`, ctx) !== 'Awake: agent working';
});
check('A milestone page lists only its own changes', () => {
  boot('#co=kumiko'); click('Planning mode', modeBtn('planning'));
  const ms = k => { K.go({plan: 'blackgrid', psec: 'milestone', pms: k}); const h = html(); return h.slice(h.indexOf('<div class="plan">')); };
  const m2 = ms('M2'), m3 = ms('M3');
  return m2.includes('floor-deck-rail') && !m2.includes('rename-before-website') && !m2.includes('floor-selector-redesign') && m3.includes('rename-before-website') && m3.includes('landing-page') && !m3.includes('floor-deck-rail')
    && ms('M1').includes('floor-selector-redesign');
});
check('A change with no milestone is on no milestone page', () => {
  boot('#co=kumiko'); click('Planning mode', modeBtn('planning'));
  vm.runInContext("PLANS.blackgrid.changes.push({n:'unassigned-change', st:'Proposed', tasks:[0,0], agent:'-', pr:'-'})", ctx);
  const page = k => { K.go({plan: 'blackgrid', psec: k ? 'milestone' : 'overview', pms: k || 'M2'}); const h = html(); return h.slice(h.indexOf('<div class="plan">')); };
  return ['M1', 'M2', 'M3'].every(k => !page(k).includes('unassigned-change')) && !page().includes('unassigned-change');
});
check('The Start dialog takes focus, makes the page inert and gives focus back on Escape', () => {
  boot('#co=kumiko'); click('Tasks link', tasksLink); click('Issues', c => c.code === "K.tasks({tab:'issues'})");
  const start = ctx.document.querySelectorAll('[onclick]').find(n => n.getAttribute('onclick') === "K.startTask('kumiko','','kumiko:issue:57')");
  if (!start) throw new Error('no Start on #57'); start.focus(); vm.runInContext(start.getAttribute('onclick'), ctx);
  const app = ctx.document.getElementById('app');
  const modal = app.inert === true && ctx.document.activeElement?.sel === '.opt' && /role="dialog" aria-modal="true"/.test(ctx.document.getElementById('dlg')?.innerHTML || '');
  key('Escape');
  return modal && !ctx.document.getElementById('dlg') && app.inert === false && ctx.document.activeElement === start && K.state.view === 'tasks';
});
check('The strong border meets 3:1 against the base, raised, sunken and selected surfaces', () => {
  const tok = n => (page.match(new RegExp(`--${n}:#([0-9A-Fa-f]{6})`)) || [])[1];
  const lum = h => { const c = [0, 2, 4].map(i => parseInt(h.slice(i, i + 2), 16) / 255).map(x => x <= 0.03928 ? x / 12.92 : ((x + 0.055) / 1.055) ** 2.4); return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]; };
  const ratio = (a, b) => (Math.max(lum(a), lum(b)) + 0.05) / (Math.min(lum(a), lum(b)) + 0.05);
  return ['surface-base', 'surface-raised', 'surface-sunken', 'surface-selected'].every(s => ratio(tok('border-strong'), tok(s)) >= 3);
});

check('Answering a request never moves focus to another request, and a retired answer does nothing', () => {
  boot('#co=kumiko'); click('Agents mode', modeBtn('agents')); click('Tobi', c => c.code.includes("agent:'tobi'"));
  const first = ctx.document.querySelectorAll('[onclick]').find(n => n.getAttribute('onclick').startsWith("K.answer('tobi',"));
  if (!first) throw new Error('no answer button'); const code = first.getAttribute('onclick');
  first.focus(); vm.runInContext(code, ctx);
  const left = agent('tobi').needs.length, focus = ctx.document.activeElement?.getAttribute?.('onclick') || '';
  const home = code.match(/data-fk=(nb-[\w-]+)\]/)?.[1], kept = home && ctx.document.activeElement?.dataset?.fk === home;
  vm.runInContext(code, ctx); const retired = agent('tobi').needs.length === 1;
  const quiet = !html().includes('No questions waiting'); vm.runInContext(ctx.document.querySelectorAll('[onclick]').find(n => n.getAttribute('onclick').startsWith("K.answer('tobi',")).getAttribute('onclick'), ctx);
  const cleared = agent('tobi').needs.length === 0 && html().includes('No questions waiting') && ctx.document.activeElement?.dataset?.fk?.startsWith('nb-');
  return left === 1 && !focus.startsWith("K.answer(") && kept && retired && quiet && cleared;
});
check('Starting in the main checkout shows an agent working', () => {
  boot('#co=kumiko'); click('Tasks link', tasksLink); click('Issues', c => c.code === "K.tasks({tab:'issues'})");
  click('Start on #57', c => c.text.startsWith('Start') && c.code === "K.startTask('kumiko','','kumiko:issue:57')");
  click('Main checkout', c => c.code.startsWith("startIn('kumiko'") && c.code.endsWith("'')"));
  const on = K.state.co === 'kumiko' && workingIn('kumiko') === 1 && html().includes('1 agent working') && rowHtml('kumiko').includes('dot run') && sleepLabel('kumiko') === 'Awake: agent working';
  const tab = SURF.kumiko.tabs.at(-1).id; click('close the new chat', c => c.code === `event.stopPropagation();K.closeTab('kumiko','${tab}')`);
  return on && workingIn('kumiko') === 0 && html().includes('No agents working') && !rowHtml('kumiko').includes('dot run') && sleepLabel('kumiko') !== 'Awake: agent working';
});
check('A wake that repaints behind the Start dialog still gives focus back to Start', () => {
  boot('#co=kumiko'); CHECKOUTS.mythspine.asleep = '3 h'; click('mythspine row', row('mythspine'));
  click('Tasks link', tasksLink); click('Issues', c => c.code === "K.tasks({tab:'issues'})");
  const find = () => ctx.document.querySelectorAll('[onclick]').find(n => n.getAttribute('onclick') === "K.startTask('mythspine','','mythspine:issue:131')");
  const start = find(); if (!start) throw new Error('no Start on #131'); const code = start.getAttribute('onclick');
  start.focus(); vm.runInContext(code, ctx);
  K.note('<b>Woke.</b>'); const toast = ctx.document.getElementById('note').inert === true;
  tick(); if (CHECKOUTS.mythspine.asleep) throw new Error('mythspine did not wake');
  const replaced = !start.isConnected; key('Escape');
  const now = ctx.document.activeElement;
  return toast && replaced && now !== start && now?.isConnected && now.getAttribute('onclick') === code && ctx.document.getElementById('note').inert === false;
});

check("An answer in Direction C's chat and in Direction B's drawer keeps focus in that block, not in another block for the same agent", () => {
  const answerIn = (who, fk) => { const b = ctx.document.querySelectorAll('[onclick]').find(n => n.getAttribute('onclick').startsWith(`K.answer('${who}',`) && n.getAttribute('onclick').includes(`[data-fk=${fk}]`));
    if (!b) throw new Error('no answer in ' + fk); b.focus(); vm.runInContext(b.getAttribute('onclick'), ctx); return ctx.document.activeElement?.dataset?.fk === fk; };
  boot('#co=kumiko', sibling('c-pane-switch.html')); vm.runInContext("K.go({mode:'agents', agent:'tobi'})", ctx);
  const c = html().includes('data-fk="nb-board-tobi"') && answerIn('tobi', 'nb-chat-tobi');
  boot('#co=kumiko', sibling('b-left-rail.html')); vm.runInContext("K.go({mode:'agents', agent:'mori'}); K.go({peek:'mori'})", ctx);
  const b = html().includes('data-fk="nb-chat-mori"') && answerIn('mori', 'nb-peek-mori');
  return c && b;
});
check("Direction B's drawer makes the chat and panel it covers inert, so a draft typed in the drawer is the only one", () => {
  boot('#co=kumiko', sibling('b-left-rail.html')); vm.runInContext("K.go({mode:'agents', agent:'mori'}); K.go({peek:'mori'})", ctx);
  const covered = (html().match(/<div inert[ >]/g) || []).length === 2 && html().search(/<div inert[ >]/) < html().indexOf('<div class="drawer"');
  vm.runInContext("K.go({peek:null})", ctx);
  return covered && !/<div inert[ >]/.test(html());
});
check("A tool card in Direction B's drawer opens the visible card, and the copy behind the drawer agrees", () => {
  boot('#co=kumiko', sibling('b-left-rail.html')); vm.runInContext("K.go({mode:'agents', agent:'kura'}); K.go({peek:'kura'})", ctx);
  const card = controls().find(c => c.code.startsWith('toolToggle(')); if (!card) throw new Error('no reachable tool card in the drawer');
  const id = card.code.match(/toolToggle\('([^']+)'\)/)[1]; const copies = html().split(`data-tool="${id}"`).length - 1;
  vm.runInContext(card.code, ctx);
  return copies === 2 && html().split(`<div class="tool" data-tool="${id}"><button class="tool-h" aria-expanded="true"`).length - 1 === 2;
});
check("A repaint in Direction B keeps focus on the drawer's tool header, not its inert copy behind the drawer", () => {
  boot('#co=kumiko', sibling('b-left-rail.html')); vm.runInContext("K.go({mode:'agents', agent:'kura'}); K.go({peek:'kura'})", ctx);
  const h = ctx.document.querySelectorAll('[onclick]').find(n => n.getAttribute('onclick').startsWith('toolToggle(') && !n.closest('[inert]')); if (!h) throw new Error('no drawer tool header');
  h.focus(); vm.runInContext('K.paint()', ctx); const a = ctx.document.activeElement;
  return a?.getAttribute?.('onclick')?.startsWith('toolToggle(') && !a.closest('[inert]');
});
check("Directions A and B open the conversation a chat row or tab names", () => {
  const on = i => html().includes(`<button class="tab on" aria-current="true" onclick="K.go({achat:${i}})">`);
  boot('#co=kumiko', sibling('a-titlebar-switch.html')); vm.runInContext("K.go({mode:'agents', agent:'kura'})", ctx);
  click("Mori's Weekly plan row", c => c.code.replace(', peek:null', '') === "K.go({agent:'mori', achat:1})"); const a = K.state.agent === 'mori' && on(1) && html().includes('Moved M2 change 7');
  click('Home tab', c => c.code === 'K.go({achat:0})'); const aTab = on(0);
  boot('#co=kumiko', sibling('b-left-rail.html')); vm.runInContext("K.go({mode:'agents', agent:'mori'})", ctx);
  click('Weekly plan tab', c => c.code === 'K.go({achat:1})' && /\btab\b/.test(c.cls)); const b = on(1);
  click('Mori\'s third sidebar conversation', c => c.code.replace(', peek:null', '') === "K.go({agent:'mori', achat:2})" && /\bprow\b/.test(c.cls)); const bRow = on(2);
  click("Kura's row", c => c.code.replace(', peek:null', '') === "K.go({agent:'kura', achat:0})");
  return a && aTab && b && bRow && K.state.agent === 'kura' && on(0);
});
check("Direction A's overview card and Direction B's Open in Agents start at the first chat, and their conversation rows are buttons", () => {
  boot('#co=kumiko', sibling('a-titlebar-switch.html')); vm.runInContext("K.go({mode:'agents', agent:'mori', achat:2}); K.go({agent:null})", ctx);
  const aRows = controls().filter(c => /^K\.go\(\{agent:'\w+', achat:\d\}\)$/.test(c.code) && /\bprow\b/.test(c.cls)).every(c => c.tag === 'button');
  click("Kura's overview card's Open chat", c => c.text === 'Open chat' && c.code.replace(', peek:null', '') === "K.go({agent:'kura', achat:0})"); const a = K.state.agent === 'kura' && K.state.achat === 0;
  boot('#co=kumiko', sibling('b-left-rail.html')); vm.runInContext("K.go({mode:'agents', agent:'kura', achat:1}); K.go({peek:'mori'})", ctx);
  click('Open in Agents', c => c.code.startsWith("K.go({mode:'agents',agent:'mori',achat:0,peek:null})")); const f = ctx.document.activeElement;
  const b = K.state.agent === 'mori' && K.state.achat === 0 && f?.getAttribute?.('onclick') === 'K.go({achat:0})' && controls().filter(c => c.code === 'K.go({achat:0})').every(c => /\btab\b/.test(c.cls));
  const bRows = controls().filter(c => /\bwt\b/.test(c.cls) && /^K\.go\(\{agent:'mori', achat:\d(, peek:null)?\}\)$/.test(c.code));
  return aRows && a && b && bRows.length === 3 && bRows.every(c => c.tag === 'button');
});
check("Sidebar row buttons in Directions A, B and C leave the hover and selected backgrounds to the row styles", () => {
  return ['a-titlebar-switch.html', 'b-left-rail.html', 'c-pane-switch.html'].every(f => {
    boot('#co=kumiko', sibling(f)); vm.runInContext("K.go({mode:'agents', agent:'mori'})", ctx);
    return !/<button class="prow[^"]*"[^>]*style="[^"]*background/.test(html()) && /button\.prow\{[^}]*background:none/.test(readFileSync(join(dirname(pagePath), f), 'utf8'));
  });
});
check("Every click control in Directions A, B and C is a button or link, a drawer's scrim aside, and Direction B's Needs you row returns from an agent chat to the inbox", () => {
  const states = ["K.go({mode:'projects'})", "K.go({mode:'agents', agent:'mori'})", "K.go({mode:'agents', agent:null})", "K.go({mode:'planning'})", "K.go({mode:'planning', psec:'milestone'})", "K.go({mode:'projects', peek:'mori'})"];
  const bad = ['a-titlebar-switch.html', 'b-left-rail.html', 'c-pane-switch.html'].flatMap(f => states.flatMap(st => {
    boot('#co=kumiko', sibling(f)); vm.runInContext(st, ctx); return controls().filter(c => c.nested || !['button', 'a'].includes(c.tag) && !/\bscrim\b/.test(c.cls)).map(c => `${f} ${st}: <${c.tag} class="${c.cls}">${c.nested ? ' holding a button' : ''}`);
  }));
  if (bad.length) throw new Error('click-only controls: ' + [...new Set(bad)].join('; '));
  const rows = true;
  boot('#co=kumiko', sibling('b-left-rail.html')); vm.runInContext("K.go({mode:'agents', agent:'mori', achat:1})", ctx);
  click('Needs you row', c => c.code.startsWith('K.go({agent:null') && c.tag === 'button' && /\bprow\b/.test(c.cls));
  return rows && K.state.agent === null && html().includes('Needs you');
});
check("Direction C's agent rows and board cards open the chat from a button", () => {
  boot('#co=kumiko', sibling('c-pane-switch.html')); vm.runInContext("K.go({mode:'agents', agent:'mori'})", ctx);
  const kura = controls().filter(c => c.code.replace(', peek:null', '') === "K.go({agent:'kura', achat:0})");
  return kura.some(c => c.tag === 'button' && /\bprow\b/.test(c.cls)) && kura.some(c => c.tag === 'button' && c.text === 'Open chat') && kura.every(c => c.tag === 'button');
});
check("Direction C opens another agent at its first chat, not the previous agent's chat index", () => {
  boot('#co=kumiko', sibling('c-pane-switch.html')); vm.runInContext("K.go({mode:'agents', agent:'mori', achat:1})", ctx);
  click("Kura's card", c => c.text === 'Open chat' && c.code.replace(', peek:null', '') === "K.go({agent:'kura', achat:0})");
  return K.state.agent === 'kura' && K.state.achat === 0;
});
check('Directions B and C answer a request by its id', () => ['b-left-rail.html', 'c-pane-switch.html'].every(name => {
  boot(name.startsWith('b') ? '#mode=agents&agent=null' : '#co=kumiko', sibling(name));
  const answer = controls().find(c => /K\.answer\('(\w+)','\1-/.test(c.code)); if (!answer) throw new Error(`no rendered answer in ${name}`);
  const id = answer.code.match(/K\.answer\('(\w+)'/)[1], before = agent(id).needs.length;
  vm.runInContext(answer.code, ctx); return agent(id).needs.length === before - 1;
}));

check('Answering the OMP permission shows work in the row, header and sleep label, and a stale answer changes nothing', () => {
  boot('#co=kumiko'); const before = !rowHtml('kumiko').includes('dot run') && html().includes('No agents working');
  click('Allow once', c => c.code === "K.perm('review','Allowed once')");
  const after = rowHtml('kumiko').includes('dot run') && html().includes('1 agent working') && sleepLabel('kumiko') === 'Awake: agent working';
  vm.runInContext("K.perm('review','Denied')", ctx);
  return before && after && PERM.review === 'Allowed once';
});
check('A stream that finishes stops showing work, and a replay shows it again', () => {
  boot('#co=kumiko-stream'); const streaming = workingIn('kumiko-stream') === 1 && rowHtml('kumiko-stream').includes('dot run');
  vm.runInContext('STREAM.pos = STREAM_TEXT.length', ctx); tick(1);
  const done = workingIn('kumiko-stream') === 0 && !rowHtml('kumiko-stream').includes('dot run') && html().includes('No agents working') && sleepLabel('kumiko-stream') !== 'Awake: agent working';
  click('Replay', c => c.code === 'streamRestart()');
  return streaming && done && workingIn('kumiko-stream') === 1 && rowHtml('kumiko-stream').includes('dot run');
});
check('A folder project with no Git opens Tasks for all projects, and its Changes tab says it is not a repository', () => {
  boot('#co=lattice-notes'); if (K.state.co !== 'lattice-notes') throw new Error('no folder project');
  const head = html().includes('no repository') && html().includes('not a Git repository');
  const link = controls().find(tasksLink); if (!link?.text.includes('all projects')) return false;
  click('Tasks link', tasksLink);
  const all = K.state.view === 'tasks' && html().includes('All projects</span>') && !controls().some(c => c.text === 'Widen to all projects' || c.code.startsWith('K.tasks({all:'));
  leaveTasks();
  return head && all && K.state.co === 'lattice-notes' && K.state.view === 'surface';
});
check('The quick links and the project, agent and plan rows are buttons, so Tab reaches them', () => {
  const ok = () => controls().filter(c => /^(prow|ql|go)\b/.test(c.cls) || c.code.startsWith('K.select(')).every(c => c.tag === 'button');
  boot('#co=kumiko'); const projects = ok() && controls().some(c => c.tag === 'button' && c.code === "K.select('kumiko')") && controls().filter(tasksLink).every(c => c.tag === 'button') && controls().filter(agentsLink).every(c => c.tag === 'button');
  click('Agents mode', modeBtn('agents')); const agents = ok() && controls().some(c => c.tag === 'button' && c.cls.startsWith('prow') && c.code.startsWith("K.go({agent:'tobi'"));
  click('Planning mode', modeBtn('planning')); const plans = ok() && controls().some(c => c.tag === 'button' && c.code.startsWith("K.go({plan:'blackgrid'"));
  return projects && agents && plans;
});

check('A folder project with no Git offers no worktree, and opens its own plan', () => {
  boot('#co=lattice-notes'); if (K.state.co !== 'lattice-notes') throw new Error('no folder project');
  click('lattice-notes menu', c => c.code === "event.stopPropagation();openMenu(event,'lattice-notes')");
  const menu = added.find(n => n.id === 'menu' && !n.removed)?.innerHTML || '';
  const noMenu = menu.includes('Keep the project awake') && !menu.includes('New git worktree') && menu.includes("plan:'lattice-notes'") && menu.includes('Open plan');
  vm.runInContext("closeMenu()", ctx);
  click('lattice-notes menu', c => c.code === "event.stopPropagation();openMenu(event,'lattice-notes')");
  click('Open plan', c => c.text === 'Open plan' && c.code.startsWith('closeMenu();'));
  const plan = /^K\.go\(\{plan:'lattice-notes',psec:'overview'[,}]/.test(doc.activeElement?.getAttribute?.('onclick') || '') && K.state.mode === 'planning' && K.state.plan === 'lattice-notes' && K.state.psec === 'overview' && html().includes('Lattice notes') && controls().some(c => c.tag === 'button' && c.code.startsWith("K.go({plan:'lattice-notes'"));
  return noMenu && plan && Object.keys(CHECKOUTS).filter(k => CHECKOUTS[k].project === 'lattice-notes').length === 1;
});

check('The open drawer makes the covered checkout inert and leaves the left pane and the drawer reachable', () => {
  boot('#co=kumiko'); const before = controls().some(c => c.code === "K.perm('review','Allowed once')");
  click("Mori's mark", c => c.code.includes("K.go({peek:'mori'})"));
  const h = html(), cov = !controls().some(c => c.code === "K.perm('review','Allowed once')" || c.code === "K.perm('review','Denied')") && !controls().some(rpTab('files'));
  const live = controls().some(c => c.code === "K.select('kumiko')") && controls().some(c => c.code.includes("K.go({mode:'agents',agent:'mori',peek:null})"));
  return before && cov && live && h.includes('<div inert class="center">') && h.includes('<div inert class="right">');
});
check('Blackgrid stays awake while its dev server runs, and the label says why', () => {
  boot('#co=blackgrid'); const on = sleepLabel('blackgrid') === 'Awake: terminal running bun run dev' && html().includes('Awake: terminal running bun run dev');
  vm.runInContext("SURF.blackgrid.tabs.forEach(t => t.panes = t.panes.filter(p => p.id !== 'bgdev'))", ctx);
  return on && sleepLabel('blackgrid') === 'Sleeps after 30 min hidden';
});
check('The status bar counts working project chats and follows them', () => {
  boot('#co=kumiko-stream'); const bar = () => html().slice(html().indexOf('<div class="statusbar"'));
  const total = () => vm.runInContext('Object.keys(CHECKOUTS).reduce((n, co) => n + working(co), 0)', ctx);
  const n0 = total(), first = n0 > 0 && bar().includes(`${n0} project chat${n0 > 1 ? 's' : ''} working`) && !bar().includes('3 agents working');
  vm.runInContext('STREAM.pos = STREAM_TEXT.length', ctx); tick(1);
  const n1 = total(); return first && n1 === n0 - 1 && bar().includes(n1 ? `${n1} project chat${n1 > 1 ? 's' : ''} working` : 'No project chats working');
});
check("Closing Tobi's duplicate closes blackgrid #212 in Tasks and on the cycle board", () => {
  const col = name => { const h = html(), i = h.indexOf(`<div class="bcol"><h4>${name}<`); if (i < 0) throw new Error(`no ${name} column`); const j = h.indexOf('<div class="bcol">', i + 1); return h.slice(i, j < 0 ? undefined : j); };
  // Each view is reached by navigation within one page load, so the answer stays applied.
  const board = () => { vm.runInContext("K.go({mode:'planning', plan:'blackgrid', psec:'cycle'})", ctx); return [col('Todo').includes('#212'), col('Done').includes('#212')]; };
  const tasks = state => { vm.runInContext(`K.go({mode:'projects', co:'blackgrid', view:'tasks'}); K.tasks({tab:'issues', state:'${state}'})`, ctx); return html().includes('#212</td>'); };
  boot('#mode=agents'); const [todo0, done0] = board(), open0 = tasks('open');
  click('Agents mode', modeBtn('agents')); click('Close as duplicate', c => c.code.startsWith("K.answer('tobi'") && c.text === 'Close as duplicate');
  const [todo1, done1] = board(), open1 = tasks('open'), closed1 = tasks('closed');
  return todo0 && !done0 && open0 && !todo1 && done1 && !open1 && closed1;
});
check('A sleeping row keeps its text at full colour and dims only its icons', () => {
  boot('#co=kumiko'); const row = (() => { const h = html();
    const at = h.indexOf(`onclick="K.select('mythspine')"`); const s = h.lastIndexOf('<div class="prow', at); return s < 0 ? '' : h.slice(s, h.indexOf('</button>', at)); })();
  return row.includes('asleep') && /<svg class="i/.test(row) && !/\.prow\.asleep(:hover)?\{opacity/.test(page) && /\.prow\.asleep svg\.i\{opacity:\.55\}/.test(page);
});

check('Agents-mode Tasks lists all projects and cannot narrow to the last selected project', () => {
  boot('#co=kumiko'); click('Agents mode', modeBtn('agents'));
  const link = controls().find(tasksLink); if (!link?.text.includes('all projects')) return false;
  click('Tasks link', tasksLink);
  const total = vm.runInContext("PRS.filter(r => !r.closed).length", ctx);
  const rows = (html().match(/<td class="num">/g) || []).length;
  return K.state.view === 'tasks' && K.state.mode === 'agents' && html().includes('All projects</span>') && !controls().some(c => c.code.startsWith('K.tasks({all:') || c.text === 'Widen to all projects') && rows === total && link.text.includes(`· ${total + vm.runInContext("ISSUES.filter(r => !r.closed).length + LOCAL_TASKS.length", ctx)}`);
});
check('Running test terminals keep their checkouts awake once the agent chat closes', () => {
  const after = co => { boot(`#co=${co}`); const tab = SURF[co].tabs.find(t => t.kind === 'chat').id;
    click(`close the ${co} chat`, c => c.code === `event.stopPropagation();K.closeTab('${co}','${tab}')`); return [workingIn(co), sleepLabel(co), html()]; };
  const [w1, l1, h1] = after('kumiko-git'), [w2, l2, h2] = after('correlia');
  return w1 === 0 && l1 === 'Awake: terminal running mise run test:desktop' && h1.includes(l1) && w2 === 0 && l2 === 'Awake: terminal running cargo test -p pipeline' && h2.includes(l2);
});

check("Planning lists every project's default plan, and Blackgrid's plan still lists blackgrid-site", () => {
  boot('#mode=planning&plan=blackgrid&psec=overview');
  const rows = controls().filter(c => c.tag === 'button' && /^K\.go\(\{plan:'[^']+',psec:'overview'(,peek:null)?\}\)$/.test(c.code)).map(c => c.code.match(/plan:'([^']+)'/)[1]);
  const own = vm.runInContext("PROJECTS.every(p => PLANS[p.plan]) && PROJECTS.find(p => p.id === 'blackgrid-site').plan", ctx) === 'blackgrid-site';
  const lists = vm.runInContext("PLANS.blackgrid.repos.join()", ctx) === 'blackgrid,blackgrid-site';
  const want = vm.runInContext("[...new Set(PROJECTS.map(p => p.plan))]", ctx);
  return own && lists && want.every(id => rows.includes(id)) && !rows.includes('release') && rows.length === new Set(rows).size;
});

check('Start in a new worktree of a folded project unfolds it and shows the new row as selected', () => {
  boot('#co=kumiko'); click('Hide worktrees', c => c.code === "event.stopPropagation();K.go({'collapse_kumiko':true})");
  const folded = !rowHtml('kumiko-git');
  vm.runInContext("startIn('kumiko', 'Right panel follows the selected project', 'right-panel')", ctx);
  const co = K.state.co, h = html(), i = h.indexOf(`onclick="K.select('${co}')"`), row = i < 0 ? '' : h.slice(h.lastIndexOf('<div class="prow', i), i);
  return folded && co.startsWith('kumiko-right-panel') && !K.state.collapse_kumiko && row.includes(' on ') && controls().some(c => c.code === "event.stopPropagation();K.go({'collapse_kumiko':true})");
});
check("Checkout tabs and their close controls are buttons, and so are an agent's chat tabs", () => {
  boot('#co=mythspine'); vm.runInContext("K.finishWake('mythspine')", ctx);
  const tabs = controls().filter(c => /^K\.tab\('mythspine',/.test(c.code)), xs = controls().filter(c => c.code.startsWith("event.stopPropagation();K.closeTab('mythspine',"));
  const ok = tabs.length === SURF.mythspine.tabs.length && tabs.every(c => c.tag === 'button') && xs.length === tabs.length && xs.every(c => c.tag === 'button' && c.title.startsWith('Close '));
  boot('#mode=agents&agent=mori'); const chats = controls().filter(c => /^K\.go\(\{achat:/.test(c.code));
  return ok && chats.length > 1 && chats.every(c => c.tag === 'button');
});

check('Tasks opened from the left pane closes the agent drawer, so its table can be used', () => {
  boot('#co=kumiko&peek=mori'); const drawer = K.state.peek === 'mori';
  click('Tasks', tasksLink);
  return drawer && K.state.view === 'tasks' && K.state.peek === null && controls().some(c => c.code.startsWith("K.go({view:'surface'})"));
});
check('Start focuses the new chat tab, and closing a tab from its strip focuses the tab shown next or New tab', () => {
  boot('#co=kumiko'); vm.runInContext("K.startTask('kumiko', 'Right panel follows the selected project')", ctx);
  const start = controls().find(c => c.code.startsWith("startIn('kumiko'") && c.code.endsWith("'')")); vm.runInContext(start.code, ctx);
  const co = K.state.co, id = SURF[co].active, onNew = doc.activeElement?.getAttribute?.('onclick') === `K.tab('${co}','${id}')`;
  boot('#co=mythspine'); vm.runInContext("K.finishWake('mythspine')", ctx);
  const ids = SURF.mythspine.tabs.map(t => t.id); let ok = true;
  for (const t of ids){
    const x = [...doc.querySelectorAll('[onclick]')].find(n => n.getAttribute('onclick') === `event.stopPropagation();K.closeTab('mythspine','${t}')`); x.focus(); vm.runInContext(x.getAttribute('onclick'), ctx);
    const want = SURF.mythspine.active ? `K.tab('mythspine','${SURF.mythspine.active}')` : "K.newTab('mythspine')";
    ok = ok && doc.activeElement?.getAttribute?.('onclick') === want && (!SURF.mythspine.active || doc.revealed?.getAttribute?.('onclick') === want);
  }
  return onNew && ok && SURF.mythspine.tabs.length === 0;
});
check('The active checkout tab and agent chat tab are marked for assistive technology', () => {
  boot('#co=mythspine'); vm.runInContext("K.finishWake('mythspine')", ctx);
  const s = SURF.mythspine, marked = [...html().matchAll(/onclick="K\.tab\('mythspine','([^']+)'\)"[^>]*aria-current="true"/g)].map(m => m[1]);
  boot('#mode=agents&agent=mori&achat=1'); const chats = [...html().matchAll(/<button class="tab[^"]*"( aria-current="true")? onclick="K\.go\(\{achat:(\d+)\}\)"/g)].filter(m => m[1]).map(m => m[2]);
  return marked.length === 1 && marked[0] === s.active && chats.length === 1 && chats[0] === '1';
});
check("Planning lists a plan that is no project's default, and a deep link cannot open Direction B's plan", () => {
  boot('#mode=planning&plan=release&psec=overview');
  const noB = K.state.plan !== 'release' && !html().includes(vm.runInContext("PLANS.release.name", ctx));
  boot('#mode=planning&plan=kumiko&psec=overview');
  vm.runInContext("PLANS.extra = {name:'Extra plan', repos:['kumiko'], cycle:'No active cycle', ms:[{k:'M1',n:'One',st:'now',pct:0,when:'Now'}], changes:[]}; K.paint()", ctx);
  const listed = controls().some(c => c.tag === 'button' && c.code.startsWith("K.go({plan:'extra',psec:'overview'"));
  return noB && listed && vm.runInContext("PROJECTS.every(p => p.plan !== 'extra') && K.parse('#plan=extra').state.plan === 'extra' && K.parse('#plan=release').state.plan === undefined", ctx);
});

check("Each project row's menu button has a name and shows on keyboard focus", () => {
  boot('#co=kumiko');
  const menus = controls().filter(c => /^event\.stopPropagation\(\);openMenu\(event,'[^']+'\)$/.test(c.code));
  const css = page.includes('.prow .more:focus-visible') && page.includes('.prow:focus-within .more');
  return css && menus.length === vm.runInContext('PROJECTS.length', ctx) && menus.every(c => c.tag === 'button' && / menu$/.test(c.title));
});
check("Direction A's project menus are named, show on keyboard focus, take focus when opened, and close on Escape or Tab", () => {
  boot('#co=kumiko', sibling('a-titlebar-switch.html'));
  const src = readFileSync(join(dirname(pagePath), 'a-titlebar-switch.html'), 'utf8'), css = src.includes('.prow .more:focus-visible') && src.includes('.prow:focus-within .more');
  const menus = controls().filter(c => /^event\.stopPropagation\(\);openMenu\(event,'[^']+'\)$/.test(c.code));
  const named = menus.length === vm.runInContext('PROJECTS.length', ctx) && menus.every(c => c.tag === 'button' && / menu$/.test(c.title));
  const open = () => { click('first project menu', c => c.code === menus[0].code); return added.find(n => n.id === 'menu' && !n.removed); };
  const m1 = open(); const focused = ctx.document.activeElement?.sel === 'button:not([disabled])'; key('Escape'); const esc = !!m1?.removed;
  const m2 = open(), inside = ctx.document.activeElement; if (!m2 || !inside) return false; m2.contains = n => n === inside;
  key('Tab'); flush(); const kept = !m2.removed;
  const outside = { sel: 'outside' }; ctx.document.activeElement = outside; key('Tab'); flush();
  return css && named && !!m1 && focused && esc && kept && !!m2.removed && ctx.document.activeElement === outside;
});
check("Direction A's project menu keeps the project awake and lets it sleep again", () => {
  boot('#co=kumiko', sibling('a-titlebar-switch.html')); const menu = () => { click('kumiko menu', c => c.code === "event.stopPropagation();openMenu(event,'kumiko')"); return added.filter(n => n.id === 'menu' && !n.removed).pop()?.innerHTML || ''; };
  const m1 = menu(), pin = () => vm.runInContext("Object.values(CHECKOUTS).filter(c => (c.project || '') === 'kumiko' || c === CHECKOUTS.kumiko).every(c => c.pinned)", ctx);
  if (m1.includes('Put to sleep now') || !m1.includes("K.keepAwake('kumiko')") || pin()) return false;
  vm.runInContext("closeMenu();K.keepAwake('kumiko')", ctx); const on = pin(), m2 = menu();
  return on && m2.includes('Let the project sleep');
});
check("Direction A's Open plan puts keyboard focus on the plan's row", () => {
  boot('#co=kumiko', sibling('a-titlebar-switch.html')); click('kumiko menu', c => c.code === "event.stopPropagation();openMenu(event,'kumiko')");
  const m = added.filter(n => n.id === 'menu' && !n.removed).pop()?.innerHTML || '', code = decode(m.split('<button').find(b => b.includes('Open plan'))?.match(/onclick="([^"]*)"/)?.[1] || '');
  if (!code) return false; vm.runInContext(code, ctx);
  return K.state.mode === 'planning' && K.state.plan === 'kumiko' && ctx.document.activeElement?.getAttribute?.('onclick') === "K.go({plan:'kumiko',psec:'overview'})";
});
check("Direction A's Panel button sits beside the tab strip, not over New tab", () => {
  boot('#co=kumiko', sibling('a-titlebar-switch.html')); vm.runInContext('K.go({rpHidden:true})', ctx); const src = readFileSync(join(dirname(pagePath), 'a-titlebar-switch.html'), 'utf8');
  return !/\.showrp\{[^}]*position:absolute/.test(src) && /<div class="tsrow"><div class="tabstrip"[^]*?title="New tab"[^]*?<\/div><button class="btn sm showrp"/.test(html());
});
check("Direction B's project header shows a branch's failing check without a pull request", () => {
  boot('#co=mythspine', sibling('b-left-rail.html')); vm.runInContext("K.finishWake('mythspine')", ctx); const h = html(), i = h.indexOf('<div class="phead">');
  return i >= 0 && h.slice(i, h.indexOf('</div>', i)).includes('1 failing');
});
check("Direction C's Tasks link in Planning opens the selected plan's tasks", () => {
  boot('#co=kumiko', sibling('c-pane-switch.html')); vm.runInContext("K.go({mode:'planning', plan:'blackgrid', psec:'overview'})", ctx);
  const t = controls().find(c => c.text.startsWith('Tasks') && c.code.includes("psec:'tasks'")); return !!t && t.code.includes("plan:'blackgrid'");
});
check("Direction A's Panel button hands keyboard focus to Hide panel", () => {
  boot('#co=kumiko', sibling('a-titlebar-switch.html')); click('Hide panel', c => c.code.startsWith('K.go({rpHidden:true})'));
  const hidden = K.state.rpHidden && ctx.document.activeElement?.getAttribute?.('onclick')?.startsWith('K.go({rpHidden:false})');
  click('Panel', c => c.code.startsWith('K.go({rpHidden:false})')); return hidden && !K.state.rpHidden && !!ctx.document.activeElement?.getAttribute?.('onclick')?.startsWith('K.go({rpHidden:true})');
});
check("Directions B and C count the open records their Tasks lists open with", () => {
  const want = all => vm.runInContext(`[...PRS, ...ISSUES].filter(r => !r.closed && (${all} || r.p === 'blackgrid')).length`, ctx);
  boot('#co=blackgrid', sibling('b-left-rail.html')); const badge = () => html().match(/class="pin-tasks"[^]*?class="badge dim"[^>]*>(\d+)</)?.[1];
  const b1 = badge() === String(want(false)); vm.runInContext('K.tasks({all:true})', ctx); const b2 = badge() === String(want(true)) && html().includes('issues and PRs · all projects');
  boot('#co=kumiko', sibling('c-pane-switch.html')); vm.runInContext("K.go({mode:'planning', plan:'blackgrid', psec:'overview'})", ctx);
  const row = () => (controls().find(c => c.code.startsWith("K.go({plan:'blackgrid',psec:'tasks'"))?.text.match(/(\d+)\s*$/) || [])[1];
  const c1 = row() === String(want(false)); vm.runInContext('K.tasks({all:true})', ctx); const c2 = row() === String(want(true));
  return want(false) < want(true) && b1 && b2 && c1 && c2;
});
check("Direction B's panel strip icon keeps keyboard focus when it toggles", () => {
  boot('#co=kumiko', sibling('b-left-rail.html')); const icon = () => ctx.document.querySelectorAll('[onclick]').find(n => n.dataset?.fk === 'strip-changes');
  const n = icon(); if (!n) return false; n.focus(); vm.runInContext(n.getAttribute('onclick'), ctx); const hid = K.state.rpHidden && ctx.document.activeElement?.dataset?.fk === 'strip-changes';
  icon().focus(); vm.runInContext(icon().getAttribute('onclick'), ctx); return hid && !K.state.rpHidden && ctx.document.activeElement?.dataset?.fk === 'strip-changes';
});
check("Direction A's status bar names a worktree's own folder", () => {
  boot('#co=kumiko-git', sibling('a-titlebar-switch.html'));
  const i = html().indexOf('<div class="statusbar">'), bar = i < 0 ? '' : html().slice(i);
  return bar.includes(vm.runInContext("coPath('kumiko-git')", ctx)) && vm.runInContext("CHECKOUTS['kumiko-git'].wt", ctx);
});

check('Start on one of two items with the same title gives Resume to that item only', () => {
  boot('#co=kumiko&view=tasks&tab=issues');
  vm.runInContext("ISSUES.push({n:999, p:'kumiko', t:'Right panel follows the selected project', lab:['M2'], who:'-', state:'Todo', up:'now', act:'Start'}); K.paint()", ctx);
  click('Start on #999', c => c.text.startsWith('Start') && c.code.endsWith(",'kumiko:issue:999')"));
  click('Main checkout', c => c.code.startsWith("startIn('kumiko'") && c.code.endsWith("'')"));
  const r = n => vm.runInContext(`ISSUES.find(i => i.n === ${n})`, ctx);
  return r(999).act === 'Resume' && r(999).co === 'kumiko' && r(55).act === 'Start' && !r(55).co;
});
check('A waking pane is inert, while its saved tab strip stays usable', () => {
  boot('#co=mythspine'); const waking = K.state.view === 'wake';
  return waking && html().includes('<div class="waking" inert>') && !controls().some(c => c.code.startsWith('K.restartTerm(')) && controls().some(c => /^K\.tab\('mythspine',/.test(c.code));
});
check('Escape closes the project menu before Tasks', () => {
  boot('#co=kumiko&view=tasks');
  click('kumiko menu', c => c.code === "event.stopPropagation();openMenu(event,'kumiko')");
  const open = added.some(n => n.id === 'menu' && !n.removed); key('Escape');
  const shut = !added.some(n => n.id === 'menu' && !n.removed) && K.state.view === 'tasks'; key('Escape');
  return open && shut && K.state.view === 'surface';
});

check('Start from All projects gives Resume to the item in its own repository when numbers collide', () => {
  boot('#co=kumiko&view=tasks&tab=issues&all=1');
  vm.runInContext("ISSUES.push({n:55, p:'blackgrid', t:'Blackgrid issue fifty-five', lab:['M1'], who:'-', state:'Todo', up:'now', act:'Start'}); K.paint()", ctx);
  click('Start on blackgrid #55', c => c.text.startsWith('Start') && c.code.endsWith(",'blackgrid:issue:55')"));
  click('Main checkout', c => c.code.startsWith("startIn('blackgrid'") && c.code.endsWith("'')"));
  const r = p => vm.runInContext(`ISSUES.find(i => i.n === 55 && i.p === '${p}')`, ctx);
  return r('blackgrid').act === 'Resume' && r('blackgrid').co === 'blackgrid' && r('kumiko').act === 'Start' && !r('kumiko').co;
});
check('New worktree for a title with no ASCII letters or digits still creates a worktree', () => {
  boot('#co=kumiko'); vm.runInContext("K.startTask('kumiko', '\u30bf\u30b9\u30af', 'kumiko:issue:955')", ctx);
  const wt = controls().find(c => c.text.startsWith('New worktree') && c.code.startsWith("startIn('kumiko'"));
  if (!wt || wt.code.endsWith("'')")) return false;
  vm.runInContext(wt.code, ctx);
  return K.state.co === 'kumiko-issue-955' && CHECKOUTS['kumiko-issue-955']?.wt === true && CHECKOUTS['kumiko-issue-955'].branch === 'feat/issue-955';
});
check("A checkout shows a pull request only for its own branch", () => {
  boot('#co=kumiko&rp=changes'); click('kumiko-git row', row('kumiko-git')); const wt = panel();
  click('kumiko row', row('kumiko')); const main = panel();
  if (!(wt.includes('#53') && !main.includes('#53') && main.includes('No pull request'))) return false;
  return vm.runInContext("Object.values(CHECKOUTS).filter(c => c.st.pr).every(c => PRS.some(r => r.n === c.st.pr && r.p === c.project && r.br === c.branch))", ctx)
    && vm.runInContext("Object.values(CHECKOUTS).filter(c => c.st.pr).length", ctx) >= 2;
});
check('Tab out of the project menu closes it', () => {
  boot('#co=kumiko&view=tasks');
  click('kumiko menu', c => c.code === "event.stopPropagation();openMenu(event,'kumiko')");
  const m = added.find(n => n.id === 'menu' && !n.removed), inside = ctx.document.activeElement; if (!m || !inside) return false; m.contains = n => n === inside;
  key('Tab'); flush(); const kept = !m.removed;
  const outside = { sel: 'outside' }; ctx.document.activeElement = outside; key('Tab'); flush();
  return kept && !!m.removed && ctx.document.activeElement === outside && K.state.view === 'tasks';
});
check('The project menu closes when focus leaves it, and the next Escape closes Tasks', () => {
  boot('#co=kumiko&view=tasks');
  click('kumiko menu', c => c.code === "event.stopPropagation();openMenu(event,'kumiko')");
  const m = added.find(n => n.id === 'menu' && !n.removed); if (!m) return false;
  m.dispatchEvent({ type: 'focusout', relatedTarget: null });
  const shut = !!m.removed && K.state.view === 'tasks'; key('Escape');
  return shut && K.state.view === 'surface';
});
check("A waking checkout's whole right column, its strip included, is inert until the wake finishes", () => {
  boot('#co=mythspine'); const waking = K.state.view === 'wake' && html().includes('<div inert class="right">') && !controls().some(c => c.fk.startsWith('rstrip-'));
  vm.runInContext("K.finishWake('mythspine')", ctx);
  return waking && K.state.view !== 'wake' && !html().includes('<div inert class="right">') && controls().some(c => c.fk.startsWith('rstrip-'));
});
check('Wake messages count the tabs and terminals that are left, and name no other branch\'s PR', () => {
  boot('#co=mythspine'); const bar0 = html();
  for (const t of SURF.mythspine.tabs.slice()) vm.runInContext(`K.closeTab('mythspine','${t.id}')`, ctx);
  K.go({}); const bar1 = html(); tick(6); const note = vm.runInContext("document.getElementById('note').innerHTML", ctx);
  return bar0.includes('layout and 4 tabs') && bar1.includes('layout and 0 tabs') && !note.includes('terminal') && note.includes('is awake') && !bar0.includes('#120');
});
check("A waking checkout's saved terminal offers Start shell only once the wake finishes", () => {
  boot('#co=mythspine'); click('pwsh tab', c => c.code === "K.tab('mythspine','t2')");
  const waking = K.state.view === 'wake' && SURF.mythspine.active === 't2' && html().includes('Ended while asleep') && !controls().some(c => c.code === "K.restartTerm('pwsh-myth')");
  vm.runInContext("K.finishWake('mythspine')", ctx);
  return waking && K.state.view !== 'wake' && controls().some(c => c.code === "K.restartTerm('pwsh-myth')");
});
check('A shell opened during a wake is not counted as one that ended during sleep', () => {
  boot('#co=mythspine');
  for (const id of ['t2', 't3']) vm.runInContext(`K.closeTab('mythspine','${id}')`, ctx);
  newTerminal('mythspine'); tick(6);
  const note = vm.runInContext("document.getElementById('note').innerHTML", ctx);
  return note.includes('is awake') && !note.includes('ended during sleep');
});
check("A plan's section rows close the agent drawer", () => {
  boot('#mode=planning&plan=kumiko&psec=overview&peek=mori'); const drawer = K.state.peek === 'mori';
  click('Tasks row', c => c.code.startsWith("K.go({plan:'kumiko',psec:'tasks'"));
  return drawer && K.state.psec === 'tasks' && K.state.peek === null;
});
check('The direction pages show which projects are asleep from checkout state', () => {
  const bars = ['a-titlebar-switch.html', 'b-left-rail.html'].map(f => { boot('#co=kumiko', sibling(f)); const before = html(); vm.runInContext("K.finishWake('mythspine')", ctx); return [before, html()]; });
  return bars[0][0].includes('mythspine asleep') && bars[0][1].includes('None asleep') && bars[1][0].includes('1 project asleep') && bars[1][1].includes('No projects asleep');
});
check("An issue in a plan's Done column is listed in Closed Tasks", () => {
  boot('#mode=planning&plan=blackgrid&psec=tasks'); click('Closed filter', c => c.text.trim() === 'Closed');
  const h = html();
  const done = vm.runInContext("CLOSED.filter(x => !PRS.some(p => p.p === x.p && p.n === x.n)).map(x => x.p + ':' + x.n)", ctx);
  const listed = vm.runInContext("ISSUES.filter(i => i.closed).map(i => i.p + ':' + i.n)", ctx);
  return done.length > 0 && done.every(k => listed.includes(k)) && h.includes('Selector keeps focus after a drop');
});
check('Choosing Projects during a wake keeps the wake view in directions A and C', () => ['a-titlebar-switch.html', 'c-pane-switch.html'].every(f => {
  boot('#co=mythspine', sibling(f)); const waking = K.state.view === 'wake';
  click('Projects segment', c => c.text.includes('Projects') && /mode:'projects'|modeTo\('projects'\)/.test(c.code));
  const kept = K.state.view === 'wake' && CHECKOUTS.mythspine.asleep && !controls().some(c => c.code.startsWith('K.restartTerm('));
  return waking && kept;
}));
check("An agent mark keeps keyboard focus when it opens and closes the drawer", () => {
  boot('#co=kumiko');
  const mark = ctx.document.querySelectorAll('[onclick]').find(n => n.getAttribute('onclick') === "event.stopPropagation();K.go({peek:'mori'})"); if (!mark) throw new Error("no Mori mark");
  mark.focus(); vm.runInContext(mark.getAttribute('onclick'), ctx);
  const open = ctx.document.activeElement, opened = K.state.peek === 'mori' && open?.getAttribute?.('onclick') === 'event.stopPropagation();K.go({peek:null})';
  vm.runInContext('K.go({peek:null})', ctx); const shut = ctx.document.activeElement;
  return opened && K.state.peek === null && shut?.getAttribute?.('onclick') === "event.stopPropagation();K.go({peek:'mori'})";
});
check('A branch with a failing check and no pull request shows the check in the header and the Changes panel', () => {
  boot('#co=mythspine&rp=changes'); vm.runInContext("K.finishWake('mythspine')", ctx);
  const head = html().slice(0, html().indexOf('class="tabstrip"'));
  return K.state.view !== 'wake' && panel().includes('No pull request') && panel().includes('1 failing') && head.includes('1 failing');
});
check('Tasks during a wake returns to the wake in directions A and B', () => {
  boot('#co=mythspine', sibling('a-titlebar-switch.html'));
  click('Tasks', c => c.code.includes("view:'tasks'")); const tasks = K.state.view === 'tasks';
  click('Close Tasks', c => c.code === "K.go({view:'surface'})" || c.code.startsWith("K.go({view:'surface'});tasksBack("));
  const a = tasks && K.state.view === 'wake' && CHECKOUTS.mythspine.asleep && !controls().some(c => c.code.startsWith('K.restartTerm('));
  boot('#co=mythspine', sibling('b-left-rail.html')); click('pinned Tasks card', c => c.code === 'openTasksTab()');
  const openBtn = () => { const h = html(), i = h.indexOf(`onclick="K.finishWake('mythspine')"`); return i < 0 ? null : h.slice(h.lastIndexOf('<button', i), i); };
  const b = K.state.view === 'wake' && CHECKOUTS.mythspine.asleep && !controls().some(c => c.code.startsWith('K.restartTerm(')) && !html().includes('class="rside"') && !html().includes('<tbody') && openBtn()?.includes('disabled');
  tick(8); if (openBtn() === null || openBtn().includes('disabled')) return false;
  click('Open project', c => c.code === "K.finishWake('mythspine')");
  return a && b && K.state.view === 'surface' && SURF.mythspine.active === 'tasks' && html().includes('<tbody');
});
check("The drawer's close button is named and gives focus back to the agent's mark", () => {
  boot('#co=kumiko&peek=mori');
  const all = ctx.document.querySelectorAll('[onclick]'), x = all.find(n => n.getAttribute('onclick').startsWith('K.go({peek:null});focusCode(')) || all.filter(n => n.getAttribute('onclick') === 'K.go({peek:null})').pop(); if (!x) throw new Error('no close button');
  const named = /aria-label="Close Mori's chat"/.test(html());
  x.focus(); vm.runInContext(x.getAttribute('onclick'), ctx);
  return named && K.state.peek === null && ctx.document.activeElement?.getAttribute?.('onclick') === "event.stopPropagation();K.go({peek:'mori'})";
});
check('Directions B and C wake a sleeping checkout reached by a Tasks link or by choosing Projects', () => {
  const linked = ['b-left-rail.html', 'c-pane-switch.html'].every(f => { boot('#co=mythspine&view=tasks', sibling(f)); return K.state.view === 'wake' && !controls().some(c => c.code.startsWith('K.restartTerm(')); });
  boot('#mode=agents&co=mythspine', sibling('b-left-rail.html')); click('Projects in the rail', c => c.code.startsWith("K.go({mode:'projects'"));
  const rail = K.state.mode === 'projects' && K.state.view === 'wake' && CHECKOUTS.mythspine.asleep;
  boot('#co=mythspine&view=tasks', sibling('a-titlebar-switch.html')); const a = K.state.view === 'tasks';
  return linked && rail && a;
});
check('Open in Agents moves focus to the agent\'s chat tab', () => {
  boot('#co=kumiko&peek=mori');
  const open = ctx.document.querySelectorAll('[onclick]').find(n => n.getAttribute('onclick').startsWith("K.go({mode:'agents',agent:'mori',peek:null})")); if (!open) throw new Error('no Open in Agents');
  open.focus(); vm.runInContext(open.getAttribute('onclick'), ctx);
  return K.state.mode === 'agents' && K.state.agent === 'mori' && ctx.document.activeElement?.getAttribute?.('onclick') === 'K.go({achat:0})';
});
check('Mine lists only issues assigned to the viewer', () => {
  boot('#co=kumiko&view=tasks&tab=issues'); click('Mine', c => c.text.trim() === 'Mine');
  const h = html(), rows = h.slice(h.indexOf('<tbody'), h.indexOf('</tbody>'));
  return h.includes('assignee:@me') && rows.includes('</svg> #55<') && !rows.includes('</svg> #54<');
});
check('A sleeping row keeps its last known changed files and failing check', () => {
  boot('#co=kumiko'); const h = html(), i = h.indexOf("K.select('mythspine')"), r = h.slice(i, h.indexOf('</button>', i));
  return CHECKOUTS.mythspine.asleep && r.includes('±1') && r.includes('↑1') && r.includes('title="Checks failing"') && r.includes('3 h');
});
check('Escape closes the agent drawer before the Tasks view it covers, and focus returns to the mark', () => {
  boot('#co=kumiko&view=tasks&peek=mori'); key('Escape');
  const first = K.state.peek === null && K.state.view === 'tasks' && ctx.document.activeElement?.getAttribute?.('onclick') === "event.stopPropagation();K.go({peek:'mori'})";
  key('Escape'); return first && K.state.view === 'surface';
});
check('Reviewing lists only rows that match its query', () => {
  boot('#co=kumiko&view=tasks&tab=issues&all=1'); click('Reviewing', c => c.text.trim() === 'Reviewing');
  const rowsOf = h => h.slice(h.indexOf('<tbody'), h.indexOf('</tbody>')), ids = h => (rowsOf(h).match(/<\/svg> #(\d+)</g) || []).map(m => m.match(/\d+/)[0]);
  const issueQuery = html().includes('label:review'), issues = ids(html());
  click('Pull requests', c => c.code.includes("tab:'prs'"));
  const prs = ids(html());
  return issueQuery && html().includes('review-requested:@me') && issues.includes('57') && !issues.includes('26') && prs.includes('148') && !prs.includes('31');
});
check("Escape closes Direction B's crew drawer in Agents and Projects, and focus returns to the crew button", () => ['#mode=agents&peek=mori', '#co=kumiko&peek=mori'].every(hash => {
  boot(hash, sibling('b-left-rail.html'));
  const x = ctx.document.querySelectorAll('[onclick]').find(n => n.getAttribute('onclick').startsWith('K.go({peek:null});refocus(')); if (!x) throw new Error("no close button inside the drawer");
  x.focus(); const mode = K.state.mode; key('Escape');
  return K.state.peek === null && K.state.mode === mode && ctx.document.activeElement?.dataset?.fk === 'mark-mori';
}));
check("Direction B's Open chat on the OMP request opens the requesting chat, not the Tasks tab", () => {
  boot('#co=kumiko', sibling('b-left-rail.html')); click('pinned Tasks card', c => c.code === 'openTasksTab()');
  click('Agents', c => c.code.startsWith("K.go({mode:'agents'")); if (K.state.agent !== null) return false;
  click('Open chat', c => c.text.trim() === 'Open chat' && c.code === "K.openReq('review')");
  return K.state.mode === 'projects' && K.state.co === 'kumiko' && SURF.kumiko.active === 't1';
});
check("Direction B's drawer close button is named and gives focus back to the crew button", () => {
  boot('#mode=agents&peek=mori', sibling('b-left-rail.html'));
  const x = ctx.document.querySelectorAll('[onclick]').find(n => /^K\.go\(\{peek:null\}\);refocus\(/.test(n.getAttribute('onclick'))); if (!x) throw new Error('no close button that returns focus');
  const named = /aria-label="Close Mori's chat"/.test(html()); x.focus(); vm.runInContext(x.getAttribute('onclick'), ctx);
  return named && K.state.peek === null && ctx.document.activeElement?.dataset?.fk === 'mark-mori';
});
check("Direction C's inline OMP approval does not also open the card", () => {
  boot('#co=blackgrid', sibling('c-pane-switch.html'));
  const allow = controls().find(c => c.text.trim() === 'Allow' && c.code.includes("K.perm('review'")); if (!allow) throw new Error('no Allow');
  const h = html(), at = h.indexOf("K.perm('review','Allowed once')"), card = h.slice(0, at).match(/class="it" onclick="([^"]*)"[^>]*>(?![\s\S]*class="it")/)?.[1] || '';
  ctx.__ev = {stopped:false, stopPropagation(){ this.stopped = true; }};
  vm.runInContext(`(function(event){ ${allow.code} })(__ev); if (!__ev.stopped) { ${card} }`, ctx);
  return CHECKOUTS.kumiko.st.need === 0 && K.state.co === 'blackgrid' && !controls().some(c => c.text.trim() === 'Allow' && c.code.includes("K.perm('review'"));
});
check('The worktree fold toggle keeps keyboard focus through Hide and Show', () => {
  boot('#co=kumiko');
  const flip = () => { const b = ctx.document.querySelectorAll('[onclick]').find(n => n.dataset.fk === 'fold-kumiko'); if (!b) return false; b.focus(); vm.runInContext(b.getAttribute('onclick'), ctx); return ctx.document.activeElement?.dataset?.fk === 'fold-kumiko'; };
  return flip() && K.state.collapse_kumiko === true && flip() && K.state.collapse_kumiko === false;
});
check("A folder project's header keeps session status and the keep-awake pin", () => {
  const headOf = () => { const h = html(); return h.slice(h.indexOf('class="phead"'), h.indexOf('</div>', h.indexOf('class="phead"'))); };
  boot('#co=lattice-notes'); const idle = headOf();
  vm.runInContext("SURF['lattice-notes'].tabs.push({id:'w1', title:'Tidy', kind:'chat', runtime:'Claude Code', status:'Running', panes:[{k:'chat', id:'new', sess:'ln-w1'}]}); REQS.push({id:'ln1', co:'lattice-notes', sess:'ln-w1', min:2, what:'Claude Code wants to edit a note', chat:'Tidy', file:'index.md'}); K.paint()", ctx); const busy = headOf();
  return idle.includes('no repository') && idle.includes('No agents working') && idle.includes("K.keepAwake('lattice-notes')") && !idle.includes('changed') && busy.includes('1 agent working') && busy.includes('1 needs you') && !busy.includes('changed');
});
check("A stream tick during Jump's smooth scroll retargets the scroll instead of snapping to the bottom", () => {
  boot('#co=kumiko-stream'); const sc = ctx.document.getElementById('stream-scroll'); if (!sc) throw new Error('no streaming chat');
  scrollTo(sc, 700); scrollTo(sc, 200); click('Jump to latest', c => c.code.startsWith('streamJump('));
  sc.scrolledTo = null; tick(1);
  const ticked = vm.runInContext('STREAM.jumping', ctx) && sc.scrollTop === 200 && sc.scrolledTo === sc.scrollHeight;
  click('Files tab', rpTab('files')); const sc2 = ctx.document.getElementById('stream-scroll');
  return ticked && sc2 !== sc && sc2.scrollTop === 200 && sc2.scrolledTo === sc2.scrollHeight;
});
check("Direction B's Keep awake names the selected project and repaints its header", () => {
  boot('#co=kumiko-stream', sibling('b-left-rail.html')); click('Keep awake', c => c.code === "K.keepAwake('kumiko-stream')");
  const note = vm.runInContext("document.getElementById('note').innerHTML", ctx);
  const on = note.includes('kumiko') && !note.includes('Mythspine') && html().includes('Kept awake') && CHECKOUTS.kumiko.pinned && CHECKOUTS['kumiko-stream'].pinned && !CHECKOUTS.mythspine.pinned;
  click('Let the project sleep', c => c.code === "K.keepAwake('kumiko-stream')");
  return on && !CHECKOUTS.kumiko.pinned && !CHECKOUTS['kumiko-stream'].pinned && !html().includes('Kept awake');
});
check("Direction B's Agents keeps the selected agent on return from Projects", () => {
  boot('#co=kumiko', sibling('b-left-rail.html'));
  click('Agents', c => c.code.startsWith("K.go({mode:'agents'")); const first = K.state.agent === null;
  const other = vm.runInContext("AGENTS[1].id", ctx); vm.runInContext(`K.go({agent:'${other}'})`, ctx);
  click('Projects', c => c.code.startsWith("K.go({mode:'projects'")); click('Agents', c => c.code.startsWith("K.go({mode:'agents'"));
  return first && K.state.mode === 'agents' && K.state.agent === other;
});
check('Scratch has the shared sleep status and a keep-awake pin, without Git fields', () => {
  boot('#co=scratch'); const h = html(), head = h.slice(h.indexOf('class="phead"'), h.indexOf('</div>', h.indexOf('class="phead"')));
  const ok = head.includes("K.keepAwake('scratch')") && !head.includes('changed') && !head.includes('branch');
  click('Keep Scratch awake', c => c.code === "K.keepAwake('scratch')");
  const note = vm.runInContext("document.getElementById('note').innerHTML", ctx);
  return ok && html().includes('Kept awake') && note.includes('Scratch') && !note.includes('worktrees');
});
check('Closing Tasks from inside the view gives focus back to the Tasks link', () => {
  const link = () => ctx.document.activeElement?.getAttribute?.('onclick') === "K.go({view:'tasks',peek:null})";
  boot('#co=kumiko&view=tasks');
  const x = ctx.document.querySelectorAll('[onclick]').find(n => n.getAttribute('onclick').startsWith("K.go({view:'surface'})")); if (!x) throw new Error('no Tasks close button');
  x.focus(); vm.runInContext(x.getAttribute('onclick'), ctx); const byButton = K.state.view === 'surface' && link();
  boot('#co=kumiko&view=tasks'); const q = ctx.document.querySelectorAll('[data-draft]')[0]; if (!q) throw new Error('no query field');
  q.focus(); key('Escape'); const byEsc = K.state.view === 'surface' && link();
  boot('#mode=planning&psec=tasks'); const p = ctx.document.querySelectorAll('[data-draft]')[0]; p?.focus(); key('Escape');
  const plan = K.state.psec === 'overview' && ctx.document.activeElement?.getAttribute?.('onclick') === "K.go({psec:'tasks',peek:null})";
  return byButton && byEsc && plan;
});
check("The wake screen's pin button names what it will do", () => ['a-titlebar-switch.html', 'b-left-rail.html', 'c-pane-switch.html'].every(f => {
  boot('#co=mythspine', sibling(f)); vm.runInContext("K.go({view:'wake'})", ctx);
  const label = () => controls().find(c => c.code === "K.keepAwake('mythspine')" && c.tag === 'button' && /Keep awake|Let it sleep/.test(c.text))?.text.trim();
  const before = label(); click('Keep awake', c => c.code === "K.keepAwake('mythspine')" && /Keep awake/.test(c.text));
  return before === 'Keep awake' && label() === 'Let it sleep';
}));
check("Scratch's Files column hides and reopens", () => {
  boot('#co=scratch'); const shown = html().includes('todo-lattice.md');
  click('Hide Files', c => c.code.startsWith('K.go({rpHidden:true})')); const hidden = !html().includes('todo-lattice.md');
  click('Show Files', c => c.code.startsWith('K.go({rpHidden:false})') && c.fk === 'rstrip-scratch-files'); const again = html().includes('todo-lattice.md');
  boot('#co=scratch&rpHidden=true'); const linked = !html().includes('todo-lattice.md');
  return shown && hidden && again && linked;
});
check("Start in a folder project comes with M3's local tasks: the plan's local task opens the chat in the folder without asking", () => {
  const every = ['#co=lattice-notes&view=tasks&tab=issues', '#mode=agents&view=tasks&tab=issues', '#co=scratch&view=tasks&tab=issues'].every(h => { boot(h); return html().includes('Index the lattice notes'); });
  boot('#co=kumiko&view=tasks&tab=issues'); const narrow = !html().includes('Index the lattice notes'); click('Widen to all projects', c => c.code.startsWith('K.tasks({all:true})')); const m2 = every && narrow && html().includes('Index the lattice notes');
  boot('#mode=planning&plan=lattice-notes'); const counted = /Tasks<\/span><span class="st-in"><span class="mini">1</.test(html());
  boot('#mode=planning&plan=lattice-notes&psec=tasks'); const local = html().includes('local task · M3');
  click('Start on the local task', c => c.code === "startLocal('local:lattice-notes:L1')");
  const s = SURF['lattice-notes'], tab = s.tabs.find(t => t.id === s.active);
  const direct = !added.some(n => n.id === 'dlg' && !n.removed) && K.state.mode === 'projects' && K.state.co === 'lattice-notes' && tab?.kind === 'chat' && tab.title === 'Index the lattice notes';
  vm.runInContext("K.go({mode:'planning', plan:'lattice-notes', psec:'tasks'})", ctx);
  const resume = controls().some(c => c.code === resumeCode('lattice-notes', tab.id));
  return m2 && counted && local && direct && resume && Object.keys(CHECKOUTS).filter(k => CHECKOUTS[k].project === 'lattice-notes').length === 1;
});
check("Widening a plan's Tasks widens its local tasks too, and narrowing hides them again", () => {
  boot('#mode=planning&plan=blackgrid&psec=tasks'); const narrow = !html().includes('Index the lattice notes');
  click('Widen to all projects', c => c.code.startsWith('K.tasks({all:true})')); const wide = html().includes('Index the lattice notes');
  click('Narrow back', c => c.code === 'K.tasks({all:false})');
  return narrow && wide && !html().includes('Index the lattice notes');
});
check("Scratch's Files column stacks its header above the list inside the panel wrapper", () => {
  boot('#co=scratch'); const h = html(), i = h.indexOf('<div class="right">'), r = h.slice(i, h.indexOf('class="rstrip"', i));
  return /^<div class="right"><div class="rp"><div class="rp-tabs">[\s\S]*<div class="rp-body"><div class="rp-plain">/.test(r);
});
check('The Start shortcut opens the Git Start dialog and ignores a folder project', () => {
  boot(''); const bare = [K.state.co, K.state.first, K.state.mode].join();
  boot('#start=lattice-notes'); const folder = !SURF['lattice-notes'].tabs.some(t => t.kind === 'chat') && !added.some(n => n.id === 'dlg' && !n.removed) && [K.state.co, K.state.first, K.state.mode].join() === bare;
  boot('#start=kumiko'); return folder && added.some(n => n.id === 'dlg' && !n.removed);
});
check("Kumiko's cycle board lists closed issues, not merged pull requests", () => {
  boot('#mode=planning&plan=kumiko&psec=cycle'); const h = html(), done = h.slice(h.indexOf('<h4>Done'));
  return h.includes('<h4>Done') && done.includes('kumiko#48') && !done.includes('kumiko#50');
});
check("Direction A's bell opens an overview that shows every request it counts", () => {
  boot('#co=kumiko', sibling('a-titlebar-switch.html')); click('bell', c => c.code === "K.go({mode:'agents',agent:null})" && c.title === 'Everything that needs you');
  const h = html(), allow = controls().find(c => c.code === "K.perm('review','Allowed once')"); if (!allow) return false;
  vm.runInContext(allow.code, ctx); return h.includes('OMP wants to edit a file in kumiko') && CHECKOUTS.kumiko.st.need === 0;
});
check("The sample Kumiko plan lists M2's changes in the roadmap's order", () => {
  boot('#mode=planning&plan=kumiko&psec=changes'); const h = html();
  const names = ['codex-app-server-session','omp-rpc-transport','omp-rpc-permissions-and-tools','omp-rpc-history-and-children','omp-rpc-qualification','session-streaming','theme-tokens','project-surfaces','surface-sleep','mode-switch-and-needs-you','project-git-and-session-history','files-and-source-editor','quick-open-and-review-to-chat','tasks-view'];
  const at = names.map(n => h.indexOf(`<span class="cn">${n}</span>`));
  return at.every((x, i) => x >= 0 && (i === 0 || x > at[i - 1])) && !h.includes('<span class="cn">stream-batching</span>') && !h.includes('workspace-git-and-session-history');
});
check("M3 Tasks labels local tasks, and GitHub's sync and query cover only GitHub records", () => {
  boot('#mode=planning&plan=lattice-notes&psec=tasks'); const m3 = html();
  boot('#mode=planning&plan=kumiko&psec=tasks'); const git = html();
  return m3.includes('Issues and local tasks') && m3.includes('No GitHub repository in scope') && !m3.includes('repo:lattice-notes') && !m3.includes('GitHub synced') && !m3.includes('Refresh from GitHub') && m3.includes('Local tasks from plans')
    && git.includes('repo:kumiko');
});
check('A background repaint keeps the scroll position of the view in front, and a new view starts at the top', () => {
  boot('#co=mythspine'); vm.runInContext("K.go({mode:'planning', plan:'kumiko', psec:'cycle'})", ctx);
  const list = () => ctx.document.querySelectorAll(vm.runInContext('SCROLLERS', ctx)), plan = () => list().find(n => n.cls.split(' ').includes('plan'));
  const before = plan(); if (!before) throw new Error('no plan scroller'); before.scrollTop = 250;
  vm.runInContext("K.finishWake('mythspine')", ctx); const after = plan();
  const kept = after !== before && after.scrollTop === 250;
  vm.runInContext("K.go({psec:'roadmap'})", ctx); return kept && plan().scrollTop === 0;
});
check('A background repaint keeps horizontal offsets, a change list and a personal-agent chat', () => {
  const list = () => ctx.document.querySelectorAll(vm.runInContext('SCROLLERS', ctx)), find = c => list().find(n => n.cls.split(' ').includes(c));
  boot('#co=mythspine'); vm.runInContext("K.go({mode:'planning', plan:'kumiko', psec:'cycle'})", ctx);
  find('plan').scrollLeft = 300; vm.runInContext("K.finishWake('mythspine')", ctx); const board = find('plan').scrollLeft === 300;
  boot('#co=mythspine'); vm.runInContext("K.go({mode:'planning', plan:'kumiko', psec:'changes'})", ctx);
  find('clist').scrollLeft = 140; vm.runInContext("K.finishWake('mythspine')", ctx); const changes = find('clist').scrollLeft === 140;
  boot('#co=mythspine'); vm.runInContext("K.go({mode:'agents', agent:'mori', view:'surface'})", ctx);
  const c0 = find('chat-scroll'); if (!c0) throw new Error('no chat scroller'); c0.scrollTop = 90; vm.runInContext("K.finishWake('mythspine')", ctx);
  return board && changes && find('chat-scroll') !== c0 && find('chat-scroll').scrollTop === 90;
});
check("The M2 milestone page lists M2's changes in the roadmap's order", () => {
  boot('#mode=planning&plan=kumiko&psec=milestone&pms=M2'); const h = html(), cut = h.slice(h.indexOf('<h2 class="h">Changes'));
  const names = ['session-streaming','theme-tokens','project-surfaces','surface-sleep','mode-switch-and-needs-you','project-git-and-session-history','files-and-source-editor','quick-open-and-review-to-chat','tasks-view'];
  const at = names.map(n => cut.indexOf(`<span class="cn">${n}</span>`));
  return h.includes('<h2 class="h">Changes') && at.every((x, i) => x >= 0 && (i === 0 || x > at[i - 1]));
});
check('A local task belongs to its plan: another plan listing the same project does not show it until widened', () => {
  boot('#mode=planning&plan=lattice-notes&psec=tasks'); const own = html().includes('Index the lattice notes');
  vm.runInContext("PLANS['notes-review'] = {name:'Notes review', repos:['lattice-notes'], cycle:'No active cycle', ms:[{k:'M1',n:'Review',st:'now',pct:0,when:'Now'}], changes:[]}; K.go({plan:'notes-review', psec:'tasks'})", ctx);
  const other = !html().includes('Index the lattice notes'), count = /Notes review plan · 0</.test(html());
  click('Widen to all projects', c => c.code.startsWith('K.tasks({all:true})')); const widened = html().includes('Index the lattice notes');
  return own && other && count && widened;
});
check('A Git project with no worktrees still shows New worktree, and a folder project does not', () => {
  boot('#co=kumiko'); const h = html();
  const rowsAfter = id => { const i = h.indexOf(`K.select('${id}')`); const j = h.indexOf("K.select('", i + 10); return h.slice(i, j < 0 ? undefined : j); };
  return vm.runInContext("PROJECTS.find(p => p.id === 'blackgrid-site').checkouts.length", ctx) === 1 && rowsAfter('blackgrid-site').includes('New worktree</span>') && !rowsAfter('lattice-notes').includes('New worktree</span>');
});
check("Two plans' local tasks with the same number start and resume separately", () => {
  boot('#mode=planning&plan=lattice-notes&psec=tasks');
  vm.runInContext("PLANS['notes-review'] = {name:'Notes review', repos:['lattice-notes'], cycle:'No active cycle', ms:[{k:'M1',n:'Review',st:'now',pct:0,when:'Now'}], changes:[]}; LOCAL_TASKS.push({n:'L1', p:'lattice-notes', t:'Draft the review notes', local:true, plan:'notes-review'}); K.go({plan:'notes-review', psec:'tasks'}); K.tasks({all:true})", ctx);
  click("Start on the second plan's L1", c => c.code === "startLocal('local:notes-review:L1')");
  const tab = SURF['lattice-notes'].active; vm.runInContext("K.go({mode:'planning', plan:'notes-review', psec:'tasks'})", ctx);
  const cs = controls();
  vm.runInContext('K.tasks({all:false})', ctx); const narrow = !html().includes('chip ghost">plan:'); vm.runInContext("LOCAL_TASKS.at(-1).t = 'Index the lattice notes'; K.tasks({all:true})", ctx); const wide = html();
  return narrow && wide.includes('plan: Lattice notes') && wide.includes('plan: Notes review') && cs.some(c => c.code === "startLocal('local:lattice-notes:L1')") && cs.some(c => c.code === resumeCode('lattice-notes', tab)) && cs.filter(c => c.code.startsWith("K.openSess('lattice-notes'")).length === 1;
});
check("Repaints match scroll offsets by container: the roadmap timeline keeps its offset, and a tab switch does not hand one tab's offset to another", () => {
  const list = () => ctx.document.querySelectorAll(vm.runInContext('SCROLLERS', ctx)), find = c => list().find(n => n.cls.split(' ').includes(c));
  boot('#co=mythspine'); vm.runInContext("K.go({mode:'planning', plan:'kumiko', psec:'roadmap'})", ctx);
  const tl = find('tl-scroll'); if (!tl) throw new Error('no timeline scroller'); tl.scrollLeft = 220; vm.runInContext("K.finishWake('mythspine')", ctx); const road = find('tl-scroll').scrollLeft === 220;
  boot('#co=kumiko-stream'); const s = SURF['kumiko-stream'], first = s.active, other = s.tabs.find(t => t.id !== first);
  const panel = () => find('rp-body') || find('rp-plain'), centre = () => list().filter(n => !/tabstrip|left-scroll|rp-body|rp-plain/.test(n.cls));
  centre().forEach(n => { n.scrollTop = 400; }); if (panel()) panel().scrollTop = 30;
  vm.runInContext(`K.tab('kumiko-stream','${other.id}')`, ctx);
  const fresh = centre().every(n => n.scrollTop !== 400), keptPanel = !panel() || panel().scrollTop === 30;
  return road && fresh && keptPanel;
});
check("A local task whose title has an apostrophe starts and resumes", () => {
  boot('#mode=planning&plan=lattice-notes&psec=tasks');
  vm.runInContext(`LOCAL_TASKS.push({n:'L2', p:'lattice-notes', t:"Review Mori's notes", local:true, plan:'lattice-notes'}); K.go({psec:'overview'}); K.go({psec:'tasks'})`, ctx);
  click('Start on L2', c => c.code === "startLocal('local:lattice-notes:L2')");
  const s = SURF['lattice-notes'], tab = s.tabs.find(t => t.id === s.active);
  vm.runInContext("K.go({mode:'planning', plan:'lattice-notes', psec:'tasks'})", ctx);
  return tab?.kind === 'chat' && tab.title === "Review Mori's notes" && controls().some(c => c.code === resumeCode('lattice-notes', tab.id));
});
check("Direction B's drawer keeps its own chat offset in Agents mode, whichever conversation is open behind it", () => {
  const list = () => ctx.document.querySelectorAll(vm.runInContext('SCROLLERS', ctx)), find = (...cs) => list().find(n => cs.every(c => n.cls.split(' ').includes(c)));
  boot('#co=kumiko', sibling('b-left-rail.html')); vm.runInContext("K.go({mode:'agents', agent:'mori', achat:0}); K.go({peek:'kura'})", ctx);
  const d = find('chat-kura-0', 'at-peek'); if (!d) throw new Error('no drawer chat'); d.scrollTop = 70;
  vm.runInContext("K.go({peek:null}); K.go({agent:'mori', achat:1}); K.go({peek:'kura'})", ctx); const kept = find('chat-kura-0', 'at-peek')?.scrollTop === 70;
  vm.runInContext("K.go({peek:null}); K.go({agent:'kura', achat:0}); K.go({peek:'kura'})", ctx);
  return kept && find('chat-kura-0', 'at-peek')?.scrollTop === 70 && find('chat-kura-0', 'at-chat')?.scrollTop !== 70;
});
check("A repaint keeps the tab strip's offset, and switching drawers does not hand one agent's chat offset to another", () => {
  const list = () => ctx.document.querySelectorAll(vm.runInContext('SCROLLERS', ctx)), find = c => list().find(n => n.cls.split(' ').includes(c));
  boot('#co=mythspine'); vm.runInContext("K.go({co:'kumiko'})", ctx);
  const strip = find('tabstrip'); if (!strip) throw new Error('no tab strip scroller'); strip.scrollLeft = 180; vm.runInContext("K.finishWake('mythspine')", ctx);
  const keptStrip = find('tabstrip').scrollLeft === 180;
  vm.runInContext("K.go({peek:'mori'})", ctx); const mori = find('chat-mori-0'); if (!mori) throw new Error('no drawer chat'); mori.scrollTop = 70;
  vm.runInContext("K.go({peek:'kura'})", ctx); const kura = find('chat-kura-0'); if (!kura) throw new Error('no Kura drawer chat');
  return keptStrip && kura.scrollTop !== 70;
});
check('Hiding the right panel from its icon strip moves focus to the Panel button that reopens it', () => {
  boot('#co=kumiko'); const hide = controls().find(c => c.fk === 'rstrip-changes'); if (!hide) throw new Error('no Changes icon');
  vm.runInContext(hide.code, ctx); tick(50);
  return K.state.rpHidden === true && hide.code.startsWith('K.go({rpHidden:true})') && ctx.document.activeElement?.getAttribute?.('onclick')?.startsWith('K.go({rpHidden:false})');
});
check("Start in a Git project keeps a title's apostrophe through the checkout chooser", () => {
  boot('#mode=planning&plan=kumiko&psec=tasks');
  vm.runInContext(`LOCAL_TASKS.push({n:'L3', p:'kumiko', t:"Check Kura's audit", local:true, plan:'kumiko'}); ISSUES.push({n:99, p:'kumiko', t:"Fix Tobi's triage", lab:[], who:'-', state:'Todo', up:'1 h', act:'Start'}); K.go({psec:'overview'}); K.go({psec:'tasks'})`, ctx);
  click('Start on L3', c => c.code === "startLocal('local:kumiko:L3')");
  click('Main checkout', c => c.code === "startIn('kumiko',null,'')"); const s = SURF.kumiko, a = s.tabs.find(t => t.id === s.active);
  vm.runInContext("K.go({mode:'planning', plan:'kumiko', psec:'tasks'})", ctx);
  click('Start on #99', c => c.code === "K.startTask('kumiko','','kumiko:issue:99')");
  const dlgTitle = added.some(n => n.id === 'dlg' && !n.removed && n.innerHTML.includes("Start: Fix Tobi&#39;s triage") || n.id === 'dlg' && !n.removed && n.innerHTML.includes("Start: Fix Tobi's triage"));
  click('New worktree', c => c.code.startsWith("startIn('kumiko',null,'") && !c.code.endsWith("'')"));
  const co = K.state.co, b = SURF[co].tabs.find(t => t.id === SURF[co].active);
  return a?.title === "Check Kura's audit" && dlgTitle && b?.title === "Fix Tobi's triage" && co !== 'kumiko';
});
check('Scroll offsets are remembered per checkout and per panel tab', () => {
  const list = () => ctx.document.querySelectorAll(vm.runInContext('SCROLLERS', ctx)), find = c => list().find(n => n.cls.split(' ').includes(c));
  boot('#co=kumiko&rp=changes'); find('tabstrip').scrollLeft = 160; const body = () => find('rp-body');
  if (!body()) throw new Error('no right panel body'); body().scrollTop = 90;
  vm.runInContext("K.go({rp:'files'})", ctx); const filesFresh = body() && body().scrollTop !== 90;
  vm.runInContext("K.go({rp:'changes'})", ctx); const changesBack = body().scrollTop === 90;
  vm.runInContext("K.go({co:'blackgrid'})", ctx); const otherStrip = find('tabstrip').scrollLeft !== 160;
  vm.runInContext("K.go({co:'kumiko'})", ctx); const stripBack = find('tabstrip').scrollLeft === 160;
  return filesFresh && changesBack && otherStrip && stripBack;
});
check("Agents mode and agent profiles keep their own scroll offsets, apart from the checkout's", () => {
  const list = () => ctx.document.querySelectorAll(vm.runInContext('SCROLLERS', ctx)), find = c => list().find(n => n.cls.split(' ').includes(c));
  boot('#co=kumiko'); find('tabstrip').scrollLeft = 160;
  vm.runInContext("K.go({mode:'agents', agent:'mori', view:'surface'})", ctx); const agentStrip = find('tabstrip'); if (!agentStrip) throw new Error('no agent tab strip');
  const fresh = agentStrip.scrollLeft !== 160; agentStrip.scrollLeft = 0;
  vm.runInContext("K.go({mode:'projects'})", ctx); const back = find('tabstrip').scrollLeft === 160;
  vm.runInContext("K.go({mode:'agents', agent:'mori', view:'surface'})", ctx); const prof = () => find('rp-plain') || find('rp-body');
  if (!prof()) throw new Error('no agent profile panel'); prof().scrollTop = 80;
  vm.runInContext("K.go({agent:'kura'})", ctx); const other = prof().scrollTop !== 80;
  vm.runInContext("K.go({agent:'mori'})", ctx); const again = prof().scrollTop === 80;
  return fresh && back && other && again;
});
check('A repaint restores focus without scrolling, and GitHub Start rows pass only the item key', () => {
  boot('#co=kumiko');
  const t = controls().find(c => c.code.startsWith("K.tab('kumiko'")); if (!t) throw new Error('no tab');
  const node = ctx.document.querySelectorAll('[onclick]').find(n => n.getAttribute('onclick') === t.code); node.focus();
  ctx.document.focusOpts = null; vm.runInContext("K.finishWake('mythspine')", ctx); const kept = ctx.document.activeElement?.getAttribute?.('onclick') === t.code && ctx.document.focusOpts?.preventScroll === true;
  if (!kept) throw new Error('focus after wake: ' + JSON.stringify([ctx.document.activeElement?.getAttribute?.('onclick'), ctx.document.focusOpts]));
  boot('#co=kumiko-stream&view=tasks&tab=issues'); const rows = controls().filter(c => c.code.startsWith('K.startTask('));
  return kept && rows.length > 0 && rows.every(c => /^K\.startTask\('[\w-]+','','[\w-]+:(issue|pr):\d+'\)$/.test(c.code));
});
check('GitHub Start in directions A, B and C gives the chat the item title, and the row turns into Resume', () => ['a-titlebar-switch.html', 'b-left-rail.html', 'c-pane-switch.html'].every(f => {
  if (f.startsWith('b-')) { boot('#co=kumiko', sibling(f)); click('pinned Tasks card', c => c.code === 'openTasksTab()'); vm.runInContext("K.tasks({tab:'issues'})", ctx); } else boot(f.startsWith('c-') ? '#mode=planning&plan=kumiko&psec=tasks' : '#co=kumiko-stream&view=tasks&tab=issues', sibling(f)); vm.runInContext("K.tasks({tab:'issues'})", ctx); const s = controls().find(c => /^K\.startTask\('kumiko','','kumiko:issue:\d+'\)$/.test(c.code)); if (!s) throw new Error('no Start in ' + f);
  const n = +s.code.match(/issue:(\d+)/)[1], title = vm.runInContext(`ISSUES.find(i => i.p === 'kumiko' && i.n === ${n}).t`, ctx);
  ctx.document.revealed = null; vm.runInContext(s.code, ctx); const co = K.state.co, tab = SURF[co].tabs.find(t => t.id === SURF[co].active);
  const shown = ctx.document.revealed?.getAttribute?.('onclick') === `K.tab('${co}','${tab?.id}')` && ctx.document.activeElement?.getAttribute?.('onclick') === `K.tab('${co}','${tab?.id}')`;
  if (f.startsWith('b-')) { click('pinned Tasks card', c => c.code === 'openTasksTab()'); vm.runInContext("K.tasks({tab:'issues'})", ctx); } else vm.runInContext(f.startsWith('c-') ? "K.go({mode:'planning', plan:'kumiko', psec:'tasks'}); K.tasks({tab:'issues'})" : "K.go({view:'tasks'}); K.tasks({tab:'issues'})", ctx);
  const resume = controls().find(c => c.code === resumeCode(co, tab?.id)), foot = !html().includes('Start opens a new worktree');
  if (resume) { ctx.document.revealed = null; vm.runInContext(resume.code, ctx); }
  return shown && foot && tab?.title === title && /^Resume/.test(resume?.text || '') && SURF[co].active === tab.id && ctx.document.revealed?.getAttribute?.('onclick') === `K.tab('${co}','${tab.id}')`;
}));
check('Start reveals its new tab, and Resume reveals the chat it returns to', () => {
  boot('#co=kumiko-stream&view=tasks&tab=issues'); ctx.document.revealed = null;
  click('Start on #57', c => c.code === "K.startTask('kumiko','','kumiko:issue:57')"); click('Main checkout', c => c.code === "startIn('kumiko',null,'')");
  const id = SURF.kumiko.active, started = ctx.document.revealed?.getAttribute?.('onclick') === `K.tab('kumiko','${id}')`;
  vm.runInContext("K.go({view:'tasks'})", ctx); ctx.document.revealed = null;
  const r = controls().find(c => c.code === resumeCode('kumiko', id)); if (!r) throw new Error('no Resume');
  vm.runInContext(r.code, ctx); return started && ctx.document.revealed?.getAttribute?.('onclick') === `K.tab('kumiko','${id}')`;
});
check('Agent profiles keep their offset across a panel-tab switch in Projects, and Tasks result sets keep their own', () => {
  const list = () => ctx.document.querySelectorAll(vm.runInContext('SCROLLERS', ctx)), find = c => list().find(n => n.cls.split(' ').includes(c));
  boot('#co=kumiko&rp=changes'); vm.runInContext("K.go({mode:'agents', agent:'mori', view:'surface'})", ctx);
  const prof = () => find('rp-plain') || find('rp-body'); prof().scrollTop = 80;
  vm.runInContext("K.go({mode:'projects'}); K.go({rp:'files'}); K.go({mode:'agents', agent:'mori', view:'surface'})", ctx); const kept = prof().scrollTop === 80;
  vm.runInContext("K.go({mode:'projects', view:'tasks'}); K.tasks({tab:'issues'})", ctx); find('tbl-wrap').scrollTop = 120;
  vm.runInContext("K.tasks({tab:'prs'})", ctx); const prsFresh = find('tbl-wrap').scrollTop !== 120;
  vm.runInContext("K.tasks({tab:'issues'})", ctx); const issuesBack = find('tbl-wrap').scrollTop === 120;
  return kept && prsFresh && issuesBack;
});
check('Needs you lists requests newest first', () => {
  boot('#mode=agents'); const asks = html().split('<div class="item">').slice(1).filter(s => /\d+m ago<\/div>/.test(s)).map(s => (s.match(/font-weight:500">([^<]*)/) || [])[1] || '');
  const want = ['OMP wants to edit a file in kumiko', 'Label the 3 new mythspine issues', 'I finished the review of #53', 'blackgrid #212 looks like a duplicate'];
  const inOrder = a => a.length === want.length && want.every((w, i) => a[i].startsWith(w)), final = inOrder(asks);
  return final;
});
check('The Projects Tasks table keeps its offset across a visit to another Planning section', () => {
  const tbl = () => ctx.document.querySelectorAll(vm.runInContext('SCROLLERS', ctx)).find(n => n.cls.split(' ').includes('tbl-wrap'));
  boot('#co=kumiko&view=tasks&tab=issues'); if (!tbl()) throw new Error('no Tasks table'); tbl().scrollTop = 120;
  vm.runInContext("K.go({mode:'planning', plan:'kumiko', psec:'cycle'}); K.go({mode:'projects', view:'tasks'})", ctx);
  return K.state.psec === 'cycle' && tbl()?.scrollTop === 120;
});
check('Widened Planning Tasks keeps its offset across a change of plan', () => {
  const tbl = () => ctx.document.querySelectorAll(vm.runInContext('SCROLLERS', ctx)).find(n => n.cls.split(' ').includes('tbl-wrap'));
  boot('#mode=planning&plan=kumiko&psec=tasks'); vm.runInContext("K.tasks({all:true})", ctx); if (!tbl()) throw new Error('no Tasks table'); tbl().scrollTop = 140;
  vm.runInContext("K.go({plan:'lattice-notes'}); K.go({psec:'tasks'})", ctx); const kept = tbl()?.scrollTop === 140;
  vm.runInContext("K.tasks({all:false})", ctx); return kept && tbl()?.scrollTop !== 140;
});
check('Answers inside agent cards in directions A and C answer in place without opening the chat', () => ['a-titlebar-switch.html', 'c-pane-switch.html'].every(f => {
  boot('#mode=agents', sibling(f)); vm.runInContext('K.go({agent:null})', ctx); const before = K.state.agent;
  const ans = controls().find(c => c.code.startsWith("K.answer('tobi',")); if (!ans) throw new Error('no answer in ' + f);
  const nid = ans.code.match(/K\.answer\('tobi','([^']+)'/)[1]; ctx.__ev = {stopped:false, stopPropagation(){ this.stopped = true; }};
  vm.runInContext(`(function(event){ ${ans.code} })(__ev); if (!__ev.stopped) K.go({agent:'tobi'})`, ctx);
  return K.state.agent === before && !vm.runInContext(`AGENTS.find(a => a.id === 'tobi').needs.some(n => n.id === '${nid}')`, ctx);
}));
check('A worktree request shows on the folded row, the bell and Needs you, and answering or withdrawing it leaves the main checkout request', () => {
  const add = id => vm.runInContext(`REQS.push({id:'${id}', co:'kumiko-git', sess:'gitpanel', min:4, what:'Claude Code wants to push from workspace-git-panel', chat:'Workspace Git panel', file:'origin feat/workspace-git-panel'}); K.paint()`, ctx);
  const inbox = id => { vm.runInContext("K.go({mode:'agents', agent:null, agentTab:'needs'})", ctx); const has = controls().some(c => c.code.startsWith(`K.perm('${id}','Denied')`)); vm.runInContext("K.go({mode:'projects'})", ctx); return has; };
  const badge = () => html().includes('title="Needs you in hidden worktrees">1<'), bell = () => +(html().match(/title="Everything that needs you"[^>]*>(?:(?!<\/button>)[\s\S])*?<span class="badge">(\d+)<\/span>/)?.[1] || 0), main = () => CHECKOUTS.kumiko.st.need === 1 && !vm.runInContext('PERM.review', ctx);
  boot('#co=blackgrid'); vm.runInContext('K.go({collapse_kumiko:true})', ctx); const n0 = bell(); add('wt1');
  const shown = badge() && bell() === n0 + 1 && inbox('wt1'); vm.runInContext("K.go({mode:'projects', co:'kumiko'})", ctx);
  const notMain = html().includes('id="perm-review"') && !html().includes('id="perm-wt1"'); vm.runInContext("K.go({mode:'agents', agent:null, agentTab:'needs'})", ctx);
  click('Open chat for the worktree request', c => c.code === "K.openReq('wt1')"); const inChat = K.state.co === 'kumiko-git' && html().includes('id="perm-wt1"') && !html().includes('id="perm-review"');
  click('Deny in the worktree chat', c => c.code === "K.perm('wt1','Denied')"); vm.runInContext("K.go({mode:'projects', co:'blackgrid', collapse_kumiko:true})", ctx); const answered = notMain && inChat && !badge() && bell() === n0 && main() && !inbox('wt1');
  add('wt2'); const again = badge() && inbox('wt2'); vm.runInContext("K.withdrawReq('wt2')", ctx); const withdrawn = !badge() && bell() === n0 && main() && !inbox('wt2') && SURF['kumiko-git'].tabs.some(t => t.id === 't1');
  add('wt3'); vm.runInContext("K.perm('wt2','Denied')", ctx); const later = badge() && bell() === n0 + 1 && inbox('wt3') && !vm.runInContext('PERM.wt3', ctx);
  vm.runInContext("K.closeTab('kumiko-git','t1',true)", ctx); const closed = !badge() && bell() === n0 && main() && vm.runInContext('PERM.wt3', ctx)?.startsWith('Cancelled');
  return shown && answered && again && withdrawn && later && closed;
});
check('Open PR shows only beside a pull request', () => {
  boot('#co=kumiko-stream&rp=changes'); const none = !html().includes('<button class="btn sm">Open PR</button>') && html().includes('No pull request');
  boot('#co=kumiko-git&rp=changes'); return none && html().includes('<button class="btn sm">Open PR</button>');
});
check("The agent drawer's chat keeps its offset when the checkout behind it changes", () => {
  const find = c => ctx.document.querySelectorAll(vm.runInContext('SCROLLERS', ctx)).find(n => n.cls.split(' ').includes(c));
  boot('#co=kumiko'); const other = SURF.kumiko.tabs.find(t => t.id !== SURF.blackgrid.active); if (!other) throw new Error('no distinct tab');
  vm.runInContext(`K.tab('kumiko','${other.id}'); K.go({peek:'mori'})`, ctx); const d = find('chat-mori-0'); if (!d) throw new Error('no drawer chat'); d.scrollTop = 70;
  vm.runInContext("K.go({co:'blackgrid'})", ctx); return SURF.kumiko.active !== SURF.blackgrid.active && K.state.peek === 'mori' && find('chat-mori-0')?.scrollTop === 70;
});
check("An agent chat keeps its offset across a change of inbox tab", () => {
  const find = c => ctx.document.querySelectorAll(vm.runInContext('SCROLLERS', ctx)).find(n => n.cls.split(' ').includes(c));
  boot('#mode=agents'); vm.runInContext("K.go({agent:'mori', view:'surface'})", ctx); const chat = find('chat-scroll'); if (!chat) throw new Error('no agent chat'); chat.scrollTop = 90;
  vm.runInContext("K.go({agent:null, agentTab:'perms'}); K.go({agent:'mori'})", ctx); return find('chat-scroll')?.scrollTop === 90;
});
check("Final's sidebar highlights the milestone the detail shows when the link names none of the plan's", () => {
  boot('#mode=planning&plan=mythspine&psec=milestone');
  return html().includes(`class="prow l2 on" onclick="K.go({plan:'mythspine',psec:'milestone',pms:'M6',peek:null})"`);
});
check('Roadmap milestone cards are buttons', () => {
  boot('#mode=planning&plan=kumiko&psec=roadmap');
  return /<button class="ms[^"]*" style="[^"]*" onclick="K\.go\(\{psec:'milestone'/.test(html()) && !/<div class="ms[^>]*onclick/.test(html());
});
check('Opening a milestone focuses its detail, and Roadmap returns focus to that milestone card', () => {
  boot('#mode=planning&plan=kumiko&psec=roadmap');
  click('M1 card', c => c.code.startsWith("K.go({psec:'milestone',pms:'M1'})"));
  const opened = K.state.psec === 'milestone' && ctx.document.activeElement?.dataset?.fk === 'ms-detail';
  click('Roadmap', c => c.text.trim() === 'Roadmap' && c.code.startsWith("K.go({psec:'roadmap'})"));
  return opened && K.state.psec === 'roadmap' && ctx.document.activeElement?.getAttribute?.('onclick')?.startsWith("K.go({psec:'milestone',pms:'M1'})") && ctx.document.revealed === ctx.document.activeElement;
});
check('Answering a permission card in the chat moves focus to its answered line', () => {
  boot('#co=kumiko');
  click('Allow once', c => c.text === 'Allow once' && c.code.startsWith("K.perm('review'"));
  return PERM.review && ctx.document.activeElement?.dataset?.fk === 'perm-review';
});
check("Returning to the roadmap from a milestone keeps the roadmap's offset", () => {
  boot('#mode=planning&plan=kumiko&psec=roadmap'); const list = () => ctx.document.querySelectorAll(vm.runInContext('SCROLLERS', ctx));
  const sc = list(); if (!sc.length) throw new Error('no roadmap scrollers'); sc.forEach(n => { n.scrollTop = 50; n.scrollLeft = 30; });
  vm.runInContext("K.go({psec:'milestone', pms:'M1'}); K.go({psec:'roadmap'})", ctx);
  return list().every(n => /left-scroll|tabstrip/.test(n.cls) || (n.scrollTop === 50 && n.scrollLeft === 30));
});
check('A background wake keeps the left-pane filter text and focus', () => {
  boot('#co=kumiko'); CHECKOUTS.mythspine.asleep = '3 h'; click('mythspine row', row('mythspine')); vm.runInContext("K.go({mode:'planning'})", ctx);
  const f = ctx.document.querySelectorAll('[data-draft]').find(t => t.dataset.draft === 'filter:planning'); if (!f) throw new Error('no plan filter');
  f.value = 'lat'; f.focus(); tick(); const a = ctx.document.activeElement;
  return !CHECKOUTS.mythspine.asleep && a?.dataset?.draft === 'filter:planning' && a.value === 'lat';
});
check('The permission card advertises no keyboard shortcut', () => { boot('#co=kumiko'); return html().includes("K.perm('review','Allowed once')") && !/Allow once <kbd>|Deny <kbd>/.test(html()); });
check("Direction B's OMP request offers Deny as well as Allow once", () => {
  boot('#mode=agents', sibling('b-left-rail.html')); vm.runInContext('K.go({agent:null})', ctx);
  const cs = controls(); return cs.some(c => c.code.startsWith("K.perm('review','Allowed once')")) && cs.some(c => c.code.startsWith("K.perm('review','Denied')"));
});
check("Direction B's Needs you inbox keeps focus on its heading after Allow, Deny or an agent answer", () => {
  const after = (desc, pred) => { boot('#mode=agents', sibling('b-left-rail.html')); vm.runInContext('K.go({agent:null})', ctx); click(desc, pred); return ctx.document.activeElement?.sel === '[data-fk=b-inbox-h]'; };
  const allow = after('Allow once', c => c.code.startsWith("K.perm('review','Allowed once')")), deny = after('Deny', c => c.code.startsWith("K.perm('review','Denied')"));
  const answer = after('first agent answer', c => c.code.startsWith('K.answer('));
  boot('#mode=agents', sibling('b-left-rail.html')); vm.runInContext('K.go({agent:null})', ctx);
  for (let i = 0; i < 20; i++) { const c = controls().find(c => c.code.startsWith('K.answer(') || c.code.startsWith('K.perm(')); if (!c) break; click('next answer', x => x.code === c.code); }
  const last = !controls().some(c => c.code.startsWith('K.answer(') || c.code.startsWith('K.perm(')) && ctx.document.activeElement?.sel === '[data-fk=b-inbox-h]' && html().includes('data-fk="b-inbox-h" tabindex="-1"');
  return allow && deny && answer && last;
});
check("Direction B's plan rows close an open crew drawer", () => {
  boot('#mode=planning', sibling('b-left-rail.html')); const rows = controls().filter(c => /^K\.go\(\{plan:'[^']+'/.test(c.code));
  const other = rows.find(c => !c.code.startsWith(`K.go({plan:'${K.state.plan}'`)); if (!other) return false;
  click('a crew mark', c => /^K\.go\(\{peek:'[^']+'\}\)$/.test(c.code)); const opened = !!K.state.peek && html().includes('<div inert');
  click('another plan row', c => c.code === other.code); const plan = K.state.plan;
  return opened && K.state.peek == null && other.code.includes(`plan:'${plan}'`) && !html().includes('<div inert') && html().includes(`<button class="prow on" onclick="K.go({plan:'${plan}', peek:null})">`);
});
check('A widened Planning Tasks view and its plan row count the same records', () => {
  boot('#mode=planning&plan=blackgrid'); vm.runInContext("K.go({psec:'tasks'}); K.tasks({all:true})", ctx); const nums = c => (c.text.match(/(\d+)\s*$/) || [])[1];
  const ql = controls().find(c => c.text.startsWith('Tasks') && c.text.includes('all projects')), row = controls().find(c => c.code === "K.go({plan:'blackgrid',psec:'tasks',peek:null})");
  const shown = tab => { vm.runInContext(`K.tasks({tab:'${tab}'})`, ctx); return html().split('class="ttl"').length - 1; };
  const records = (tab, list) => { vm.runInContext(`K.tasks({tab:'${tab}'})`, ctx); const h = html(), rs = vm.runInContext(`${list}.map(r => ({t: esc(r.t), closed: !!r.closed, out: !PLANS.blackgrid.repos.includes(r.p)}))`, ctx);
    return rs.some(r => !r.closed && r.out) && rs.every(r => h.includes(`class="ttl">${r.t}<`) === !r.closed); };
  return !!ql && !!row && nums(ql) === nums(row) && String(shown('issues') + shown('prs')) === nums(row) && records('issues', 'ISSUES') && records('prs', 'PRS');
});
check('Each Run card shows output from its own command', () => {
  boot('#co=kumiko'); const card = a => vm.runInContext(`toolCard('Run', ${JSON.stringify(a)}, 'done', '')`, ctx);
  const chat = card('mise exec -- flutter test test/chat'), git = card('mise exec -- flutter test test/git');
  return chat.includes('All tests passed!') && !chat.includes('change_list_test') && git.includes('change_list_test') && !card('cargo test -p pipeline').includes('change_list_test');
});
check('A second Start of the same item previews the suffixed branch it creates', () => {
  boot('#co=kumiko-stream&view=tasks&tab=issues'); const go = () => { vm.runInContext("K.go({view:'tasks'}); K.tasks({tab:'issues'})", ctx);
    click('Start on #57', c => c.code === "K.startTask('kumiko','','kumiko:issue:57')");
    const dlg = added.find(n => n.id === 'dlg' && !n.removed), shown = dlg?.innerHTML.match(/<span class="mono muted"[^>]*>([^<]+)<\/span>/)?.[1];
    click('New worktree', c => c.code.startsWith("startIn('kumiko',null,'") && !c.code.endsWith("'')")); const co = K.state.co, b = CHECKOUTS[co].branch; vm.runInContext(`K.closeTab('${co}','${SURF[co].active}',true)`, ctx); return [shown, b]; };
  const [s1, b1] = go(), [s2, b2] = go(); return s1 === b1 && s2 === b2 && b1 !== b2;
});
check("Start's new worktree avoids an existing checkout's branch and folder whose ID differs", () => {
  const one = (n, t, want) => { vm.runInContext(`ISSUES.push({n:${n}, p:'kumiko', t:'${t}', lab:[], st:'Todo'}); K.go({view:'tasks'}); K.tasks({tab:'issues'})`, ctx);
    click('Start on #' + n, c => c.code === `K.startTask('kumiko','','kumiko:issue:${n}')`);
    const shown = added.find(n => n.id === 'dlg' && !n.removed)?.innerHTML.match(/<span class="mono muted"[^>]*>([^<]+)<\/span>/)?.[1];
    click('New worktree', c => c.code.startsWith("startIn('kumiko',null,'") && !c.code.endsWith("'')")); return shown === want && CHECKOUTS[K.state.co].branch === want; };
  boot('#co=kumiko-stream&view=tasks&tab=issues');
  vm.runInContext("CHECKOUTS['kumiko-x1'] = {project:'kumiko', label:'other-folder', branch:'feat/alpha-task', wt:true, st:{run:0,dirty:0,ahead:0,checks:'none'}, last:'1h'}; CHECKOUTS['kumiko-x2'] = {project:'kumiko', label:'beta-task', branch:'feat/unrelated', wt:true, st:{run:0,dirty:0,ahead:0,checks:'none'}, last:'1h'}; PROJECTS.find(x => x.id === 'kumiko').checkouts.push('kumiko-x1', 'kumiko-x2'); SURF['kumiko-x1'] = {active:'t1', tabs:[]}; SURF['kumiko-x2'] = {active:'t1', tabs:[]}", ctx);
  vm.runInContext("CHECKOUTS['kumiko-x3'] = {project:'kumiko', label:'Gamma-Task', branch:'feat/unrelated-2', wt:true, st:{run:0,dirty:0,ahead:0,checks:'none'}, last:'1h'}; PROJECTS.find(x => x.id === 'kumiko').checkouts.push('kumiko-x3'); SURF['kumiko-x3'] = {active:'t1', tabs:[]}", ctx);
  return one(977, 'Workspace Git panel', 'feat/workspace-git-panel-2') && one(978, 'Alpha task', 'feat/alpha-task-2') && one(979, 'Beta task', 'feat/beta-task-2') && one(980, 'Gamma task', 'feat/gamma-task-2') && CHECKOUTS[K.state.co].label.toLowerCase() !== 'gamma-task';
});
check("Start on a local task assigned to a plan's second project opens it there, and Resume returns to it", () => {
  boot('#mode=planning&plan=kumiko&psec=tasks');
  vm.runInContext("PLANS.duo = {name:'Duo', repos:['kumiko','blackgrid'], cycle:'No active cycle', ms:[{k:'M1',n:'Duo',st:'now',pct:0,when:'Now'}], changes:[]}; LOCAL_TASKS.push({n:'L5', p:'blackgrid', t:'Check the floor docs', local:true, plan:'duo'}); K.go({plan:'duo', psec:'overview'}); K.go({psec:'tasks'})", ctx);
  click('Start on L5', c => c.code === "startLocal('local:duo:L5')"); const dlg = added.find(n => n.id === 'dlg' && !n.removed)?.innerHTML || '';
  click('Main checkout', c => c.code === "startIn('blackgrid',null,'')"); const id = SURF.blackgrid.active, tab = SURF.blackgrid.tabs.find(t => t.id === id);
  const other = SURF.blackgrid.tabs.find(t => t.id !== id); if (other) vm.runInContext(`K.tab('blackgrid','${other.id}')`, ctx);
  vm.runInContext("K.go({mode:'planning', plan:'duo', psec:'tasks'})", ctx); click('Resume on L5', c => c.code === resumeCode('blackgrid', id));
  return dlg.includes('in blackgrid') && !!other && tab?.title === 'Check the floor docs' && K.state.mode === 'projects' && K.state.co === 'blackgrid' && SURF.blackgrid.active === id;
});
check('A runtime withdrawing the OMP request clears the waiting state its chat showed', () => {
  boot('#co=kumiko'); const t1 = () => SURF.kumiko.tabs.find(t => t.id === 't1'); const waiting = t1().status === 'Waiting for approval';
  vm.runInContext("REQS.push({id:'second', co:'kumiko', sess:'review', min:1, what:'OMP wants to run a test', chat:'Review PR #51 fix', file:'dart test'}); K.withdrawReq('review', 'Idle')", ctx); const stillWaiting = t1().status === 'Waiting for approval';
  vm.runInContext("K.withdrawReq('second', 'Idle')", ctx);
  return waiting && stillWaiting && t1().status === 'Idle' && !html().includes('Waiting for approval') && CHECKOUTS.kumiko.st.need === 0;
});
check('The final page takes no link to the retired Personal surface', () => {
  boot('#co=personal'); return K.state.co === 'scratch' && controls().some(c => c.text.includes('New terminal')) && !SURF.scratch.tabs.length;
});
check("Direction B links to the Release ops plan's second milestone, R2", () => {
  boot('#mode=planning&plan=release&psec=milestone&pms=R2', sibling('b-left-rail.html')); const r2 = K.state.pms === 'R2' && html().includes('Shared release notes') && !html().includes('Signed Windows builds');
  return r2 && !('pms' in K.parse('#mode=planning&plan=release&psec=milestone&pms=M2').state) && K.parse('#plan=kumiko&pms=M2').state.pms === 'M2';
});
check('Answering one of two requests on a chat keeps it waiting until the second is answered', () => {
  boot('#co=kumiko'); const t1 = () => SURF.kumiko.tabs.find(t => t.id === 't1');
  vm.runInContext("REQS.push({id:'second', co:'kumiko', sess:'review', min:1, what:'OMP wants to run a test', chat:'Review PR #51 fix', file:'dart test'}); K.perm('review','Allowed once')", ctx); const still = t1().status === 'Waiting for approval' && CHECKOUTS.kumiko.st.need === 1;
  vm.runInContext("K.perm('second','Allowed once')", ctx); return still && t1().status === 'Running' && CHECKOUTS.kumiko.st.need === 0;
});
check('The chat shows every open request on it, and Open chat leads to the remaining one', () => {
  boot('#co=kumiko'); vm.runInContext("REQS.push({id:'second', co:'kumiko', sess:'review', min:1, what:'OMP wants to run a test in kumiko', chat:'Review PR #51 fix', file:'dart test'}); K.paint()", ctx);
  const both = html().includes('id="perm-review"') && html().includes('id="perm-second"');
  click('Allow once on the first card', c => c.code === "K.perm('review','Allowed once')"); vm.runInContext("K.go({mode:'agents', agent:null, agentTab:'needs'})", ctx);
  click('Open chat for the second request', c => c.code === "K.openReq('second')"); const shown = K.state.mode === 'projects' && html().includes('id="perm-second"') && !html().includes('id="perm-review"');
  click('Allow once on the second card', c => c.code === "K.perm('second','Allowed once')");
  return both && shown && SURF.kumiko.tabs.find(t => t.id === 't1').status === 'Running' && CHECKOUTS.kumiko.st.need === 0;
});
check("Start's fallback worktree name avoids a folder that differs only in case", () => {
  boot('#mode=planning&plan=kumiko&psec=tasks');
  vm.runInContext("PLANS.solo = {name:'Solo', repos:['kumiko'], cycle:'No active cycle', ms:[{k:'M1',n:'Solo',st:'now',pct:0,when:'Now'}], changes:[]}; LOCAL_TASKS.push({n:'L6', p:'kumiko', t:'設定', local:true, plan:'solo'}); CHECKOUTS['kumiko-x4'] = {project:'kumiko', label:'Solo-L6', branch:'feat/unrelated-3', wt:true, st:{run:0,dirty:0,ahead:0,checks:'none'}, last:'1h'}; PROJECTS.find(x => x.id === 'kumiko').checkouts.push('kumiko-x4'); SURF['kumiko-x4'] = {active:'t1', tabs:[]}; K.go({plan:'solo', psec:'overview'}); K.go({psec:'tasks'})", ctx);
  click('Start on L6', c => c.code === "startLocal('local:solo:L6')");
  const shown = added.find(n => n.id === 'dlg' && !n.removed)?.innerHTML.match(/<span class="mono muted"[^>]*>([^<]+)<\/span>/)?.[1];
  click('New worktree', c => c.code.startsWith("startIn('kumiko',null,'") && !c.code.endsWith("'')"));
  return shown === 'feat/solo-l6-2' && CHECKOUTS[K.state.co].branch === shown && CHECKOUTS[K.state.co].label.toLowerCase() !== 'solo-l6';
});
check('The final project menu offers no manual sleep', () => {
  boot('#co=kumiko'); click('kumiko menu', c => c.code === "event.stopPropagation();openMenu(event,'kumiko')"); const m = added.find(n => n.id === 'menu' && !n.removed)?.innerHTML || '';
  return m.includes('Keep the project awake') && !m.includes('Put to sleep now');
});
check("Two chats in one split tab each show only their own session's request, and Open chat follows a moved chat", () => {
  boot('#co=kumiko'); const count = s => html().split(s).length - 1;
  vm.runInContext("{ const t1 = SURF.kumiko.tabs.find(t => t.id === 't1'); t1.split = 'row'; t1.panes.push({k:'chat', id:'new', sess:'side'}); REQS.push({id:'side1', co:'kumiko', sess:'side', min:2, what:'OMP wants to edit a file in kumiko', chat:'Review PR #51 fix', file:'README.md'}); K.paint(); }", ctx);
  const panes = () => html().split(/<div class="pane(?=[ "])/).slice(1), own = (i, mine, other) => panes()[i]?.includes(`id="perm-${mine}"`) && !panes()[i].includes(`id="perm-${other}"`);
  const split = count('id="perm-review"') === 1 && count('id="perm-side1"') === 1 && own(0, 'review', 'side1') && own(1, 'side1', 'review');
  vm.runInContext("K.go({mode:'agents', agent:null, agentTab:'needs'})", ctx); click('Open chat for the second pane', c => c.code === "K.openReq('side1')");
  const focused = SURF.kumiko.active === 't1' && /^ focus/.test(panes()[1] || '') && !/^ focus/.test(panes()[0] || '') && ctx.document.activeElement?.dataset?.draft === 'chat:kumiko:side';
  const st = () => [vm.runInContext('working("kumiko")', ctx), SURF.kumiko.tabs.find(t => t.id === 't1').status, vm.runInContext("sessionsOf('kumiko').map(s => s[2]).join()", ctx)].join('|');
  vm.runInContext("K.perm('side1','Allowed once')", ctx); const perSession = st().startsWith('1|Waiting for approval|waiting,live');
  vm.runInContext("K.withdrawReq('review', 'Idle')", ctx); const resumed = st().startsWith('1|Running|idle,live');
  vm.runInContext("REQS.push({id:'side3', co:'kumiko', sess:'side', min:1, what:'OMP wants to edit a file in kumiko', chat:'Review PR #51 fix', file:'README.md'}); K.paint()", ctx);
  vm.runInContext("{ const t1 = SURF.kumiko.tabs.find(t => t.id === 't1'); const p = t1.panes.pop(); delete t1.split; SURF.kumiko.tabs.push({id:'t9', title:'Side chat', kind:'chat', runtime:'OMP', status:'Waiting for approval', panes:[p]}); K.go({mode:'agents', agent:null, agentTab:'needs'}); }", ctx);
  click('Open chat for the moved request', c => c.code === "K.openReq('side3')");
  const moved = K.state.mode === 'projects' && SURF.kumiko.active === 't9' && count('id="perm-side3"') === 1 && !html().includes('id="perm-review"');
  click('Allow once in the moved chat', c => c.code === "K.perm('side3','Allowed once')");
  return split && focused && perSession && resumed && moved && SURF.kumiko.tabs.find(t => t.id === 't9').panes[0].status === 'Running';
});
for (const [f, open] of [['a-titlebar-switch.html', "K.go({mode:'agents', agent:null})"], ['b-left-rail.html', "K.go({mode:'agents', agent:null, agentTab:'needs'})"], ['c-pane-switch.html', '']]) check(`Direction ${f[0].toUpperCase()} opens the asking chat from a recorded request, not the checkout's active tab`, () => {
  boot('#co=kumiko', sibling(f)); vm.runInContext("SURF.kumiko.tabs.push({id:'t8', title:'Docs', kind:'doc', panes:[{k:'doc', id:'roadmap'}]}); SURF.kumiko.active = 't8'; REQS.push({id:'extra', co:'kumiko', sess:'review', min:3, what:'OMP wants to run a test in kumiko', chat:'Review PR #51 fix', file:'dart test'}); K.paint()", ctx); if (open) vm.runInContext(open, ctx);
  const listed = html().includes('OMP wants to run a test in kumiko'); click('Open chat for the recorded request', c => c.code === "K.openReq('extra')");
  return listed && K.state.co === 'kumiko' && SURF.kumiko.active === 't1';
});
check('Resume follows the chat working on an item after it moves to another tab, and while the old tab is gone', () => {
  boot('#co=kumiko-stream&view=tasks&tab=prs'); vm.runInContext("K.go({view:'tasks'}); K.tasks({tab:'prs'})", ctx);
  const before = controls().some(c => c.text.startsWith('Resume') && c.code === "K.openSess('kumiko','review')");
  vm.runInContext("K.go({co:'kumiko', view:'surface'})", ctx); const field = () => ctx.document.querySelectorAll('[data-draft]').find(f => f.dataset.draft === 'chat:kumiko:review');
  if (!field()) throw new Error('the review chat has no session-keyed composer'); field().value = 'keep this';
  vm.runInContext("{ const t1 = SURF.kumiko.tabs.find(t => t.id === 't1'); SURF.kumiko.tabs.push({id:'t7', title:'Review PR #51 fix', kind:'chat', runtime:'OMP', status:t1.status, split:'row', fp:0, panes:[{k:'chat', id:'new', sess:'other'}, t1.panes[0]]}); t1.panes = [{k:'term', id:'tests'}]; t1.kind = 'term'; K.go({view:'tasks'}); }", ctx);
  vm.runInContext("K.closeTab('kumiko','t1'); K.go({view:'tasks'})", ctx); click('Resume on #51 after the move', c => c.text.startsWith('Resume') && c.code === "K.openSess('kumiko','review')");
  const t7 = SURF.kumiko.tabs.find(t => t.id === 't7');
  return before && K.state.co === 'kumiko' && SURF.kumiko.active === 't7' && t7.fp === 1 && ctx.document.activeElement?.dataset?.draft === 'chat:kumiko:review' && field()?.value === 'keep this';
});
check("Stream completion and replay move the streamed chat's own status while a sibling chat waits", () => {
  boot('#co=kumiko-stream'); const t = SURF['kumiko-stream'].tabs.find(x => x.id === 't1');
  vm.runInContext("{ const t = SURF['kumiko-stream'].tabs.find(x => x.id === 't1'); t.panes[1] = {k:'chat', id:'new', sess:'sib'}; REQS.push({id:'sib1', co:'kumiko-stream', sess:'sib', min:1, what:'Claude Code wants to run a test in kumiko-stream', chat:'Batch streamed text', file:'dart test'}); K.withdrawReq('none'); }", ctx);
  vm.runInContext("setSess(SURF['kumiko-stream'].tabs.find(x => x.id === 't1'), 'sib', 'Waiting for approval'); K.paint()", ctx);
  tick(400); const done = t.panes[0].status === 'Idle' && t.status === 'Waiting for approval' && vm.runInContext("working('kumiko-stream')", ctx) === 0;
  vm.runInContext('streamRestart()', ctx); const replay = t.panes[0].status === 'Streaming' && t.status === 'Waiting for approval' && vm.runInContext("working('kumiko-stream')", ctx) === 1;
  return done && replay;
});
for (const f of ['a-titlebar-switch.html', 'b-left-rail.html', 'c-pane-switch.html']) check(`Direction ${f[0].toUpperCase()} shows the working chat after its request is allowed, and counts every recorded request`, () => {
  boot('#co=blackgrid', sibling(f)); const before = vm.runInContext("working('kumiko')", ctx);
  vm.runInContext("REQS.push({id:'extra', co:'kumiko-git', sess:'gitpanel', min:3, what:'Codex wants to push from workspace-git-panel', chat:'Git panel: change list', file:'origin feat/workspace-git-panel'}); K.perm('review','Allowed once')", ctx);
  const after = vm.runInContext("working('kumiko')", ctx) === before + 1, h = html(), want = vm.runInContext('AGENTS.reduce((n, a) => n + a.needs.length, 0) + openReqs().length', ctx);
  const row = h.split(`K.select('kumiko')"`)[1]?.split("K.select('")[0] || '', busy = vm.runInContext("PROJECTS.flatMap(p => p.checkouts).filter(co => working(co)).length", ctx);
  const dot = f[0] === 'c' ? h.includes(`${busy} checkouts with agents working`) : row.includes('title="Agent working"');
  const badges = [...h.matchAll(/class="badge"[^>]*>(\d+)</g)].map(m => +m[1]), counted = f[0] === 'c' ? true : f[0] === 'a' ? badges.filter(n => n === want).length >= 3 : badges.includes(want);
  const foot = f[0] === 'c' ? true : h.includes(`${vm.runInContext("PROJECTS.flatMap(p => p.checkouts).reduce((s, co) => s + working(co), 0)", ctx)} agent`) && !h.includes('3 agents working');
  return after && dot && counted && foot;
});
check('A Sessions row opens its chat: a saved one resumes in its own checkout, a live one switches to its tab', () => {
  boot('#co=blackgrid&rp=sessions'); click('saved Floor selector chat', c => c.code === "K.resume('blackgrid',0)");
  const t = vm.runInContext("SURF.blackgrid.tabs.find(t => t.id === SURF.blackgrid.active)", ctx);
  const resumed = K.state.co === 'blackgrid' && t?.title === 'Floor selector at 1280 px' && t.kind === 'chat' && !vm.runInContext("(SAVED.blackgrid || []).some(s => s[0] === 'Floor selector at 1280 px')", ctx);
  const live = controls().find(c => c.tag === 'button' && c.code === `K.tab('blackgrid','${t?.id}')` && c.cls?.includes('srow'));
  return resumed && !!live;
});
check('Resume into a sleeping checkout leaves focus where the user moved it during the wake', () => {
  boot('#co=blackgrid'); CHECKOUTS['kumiko-git'].asleep = '2 h'; vm.runInContext("K.openSess('kumiko-git','gitpanel')", ctx);
  const other = ctx.document.querySelectorAll('[onclick]').find(n => n.dataset?.fk === 'tasks-link'); if (!other) return false; other.focus(); tick(6);
  return !CHECKOUTS['kumiko-git'].asleep && ctx.document.activeElement?.dataset?.draft !== 'chat:kumiko-git:gitpanel' && ctx.document.activeElement?.dataset?.fk === 'tasks-link';
});
check('Resume into a sleeping checkout focuses the chat composer once the wake finishes, and not after the user moved to another tab', () => {
  const draft = () => ctx.document.activeElement?.dataset?.draft;
  boot('#co=blackgrid'); CHECKOUTS['kumiko-git'].asleep = '2 h'; vm.runInContext("K.openSess('kumiko-git','gitpanel')", ctx);
  const waking = K.state.view === 'wake' && draft() !== 'chat:kumiko-git:gitpanel'; tick(6);
  const woke = !CHECKOUTS['kumiko-git'].asleep && K.state.view === 'surface' && draft() === 'chat:kumiko-git:gitpanel';
  boot('#co=blackgrid'); CHECKOUTS['kumiko-git'].asleep = '2 h'; vm.runInContext("K.openSess('kumiko-git','gitpanel')", ctx);
  vm.runInContext("K.tab('kumiko-git','t2')", ctx); tick(6); const moved = !CHECKOUTS['kumiko-git'].asleep && draft() !== 'chat:kumiko-git:gitpanel';
  boot('#co=blackgrid'); CHECKOUTS['kumiko-git'].asleep = '2 h'; vm.runInContext("K.openSess('kumiko-git','gitpanel')", ctx);
  vm.runInContext("K.tab('kumiko-git','t2'); K.tab('kumiko-git','t1')", ctx); tick(6); const back = draft() !== 'chat:kumiko-git:gitpanel';
  boot('#co=blackgrid'); CHECKOUTS['kumiko-git'].asleep = '2 h'; vm.runInContext("K.openSess('kumiko-git','gitpanel')", ctx);
  newTerminal('kumiko-git'); vm.runInContext("K.tab('kumiko-git','t1')", ctx); tick(6);
  return waking && woke && moved && back && !CHECKOUTS['kumiko-git'].asleep && draft() !== 'chat:kumiko-git:gitpanel';
});
check("Direction C's project card lists a just-started chat and each chat of a split tab by its own status", () => {
  boot('#co=kumiko', sibling('c-pane-switch.html'));
  vm.runInContext("{ const t1 = SURF.kumiko.tabs.find(t => t.id === 't1'); t1.split = 'row'; t1.panes.push({k:'chat', id:'new', sess:'side', status:'Running'}); SURF.kumiko.tabs.push({id:'t8', title:'Fresh chat', kind:'chat', runtime:'Claude Code', status:'Starting', panes:[{k:'chat', id:'new', sess:'fresh'}]}); K.paint(); }", ctx);
  const card = html().split('class="pcard"')[1] || '';
  const shown = card.includes('Claude Code · Fresh chat') && card.includes('Review PR #51 fix · chat 1') && card.includes('Review PR #51 fix · chat 2') && card.includes('>Starting<') && card.includes('>Running<') && card.includes('>Waiting for approval<') && !card.includes('No agents working here');
  boot('#co=blackgrid', sibling('c-pane-switch.html'));
  vm.runInContext("{ const t1 = SURF.kumiko.tabs.find(t => t.id === 't1'); t1.split = 'row'; t1.fp = 1; t1.panes.push({k:'chat', id:'new', sess:'side', status:'Running'}); K.go({co:'kumiko'}); }", ctx);
  click('the waiting chat row', c => c.code === "K.openSess('kumiko','review')");
  const buttons = ["K.openSess('kumiko','review')", "K.openSess('kumiko','side')"].every(code => html().includes(`<button class="row" style="cursor:pointer;width:100%;background:none;border:0;padding:0;color:inherit;font:inherit;text-align:left" onclick="${code}">`));
  return shown && buttons && SURF.kumiko.tabs.find(t => t.id === 't1').fp === 0 && ctx.document.activeElement?.dataset?.draft === 'chat:kumiko:review';
});
const needBadge = {a: h => +(h.match(/title="Everything that needs you"[\s\S]*?class="badge">(\d+)</) || [])[1], b: h => +(h.match(/Needs you<\/span><span class="r"><span class="badge">(\d+)</) || [])[1], c: h => +(h.match(/Needs you <span class="badge">(\d+)</) || [])[1]};
for (const f of ['a-titlebar-switch.html', 'b-left-rail.html', 'c-pane-switch.html']) check(`Direction ${f[0].toUpperCase()}'s Needs you count rises when a request is recorded and falls when one is answered`, () => {
  boot('#co=blackgrid', sibling(f)); const read = () => { vm.runInContext("K.go({mode:'agents', agent:null})", ctx); return needBadge[f[0]](html()); }, start = read();
  vm.runInContext("for (let i = 0; i < 10; i++) REQS.push({id:'many' + i, co:'kumiko-git', sess:'gitpanel', min:i, what:'Codex wants to run step ' + i + ' in workspace-git-panel', chat:'Git panel: change list', file:'step ' + i}); K.paint()", ctx);
  const added = read(); vm.runInContext("K.perm('many0','Denied')", ctx); const answered = read();
  let listed = true; if (f[0] === 'c'){ vm.runInContext("K.go({mode:'projects', co:'blackgrid', inboxOpen:true})", ctx); listed = [1,2,3,4,5,6,7,8,9].every(i => html().includes('run step ' + i + ' in')) && !html().includes('run step 0 in'); }
  return Number.isFinite(start) && added === start + 10 && answered === start + 9 && listed;
});
check('Text fields show a focus ring on their container, since the fields drop their own outline', () => {
  const css = readFileSync(new URL('./kit.css', import.meta.url), 'utf8');
  return /\.composer-in:focus-within[^{]*\{[^}]*outline:2px solid/.test(css) && /\.search:focus-within[^{]*\{[^}]*outline:2px solid/.test(css);
});
check("Direction C's Hide panel hides the right panel and its Panel button brings it back", () => {
  boot('#co=kumiko', sibling('c-pane-switch.html')); const shown = html().includes('class="pcard"');
  click('Hide panel', c => c.code.includes('rpHidden:true')); const hidden = !html().includes('class="pcard"') && html().includes('norp');
  const toPanel = ctx.document.activeElement?.getAttribute?.('onclick')?.startsWith('K.go({rpHidden:false})');
  click('Panel', c => c.code.startsWith('K.go({rpHidden:false})')); const back = ctx.document.activeElement?.getAttribute?.('onclick')?.startsWith('K.go({rpHidden:true})');
  return shown && hidden && toPanel && back && html().includes('class="pcard"') && html().includes('<div class="center" style="position:relative">');
});
check("Direction C's conversation rows open the conversation they name", () => {
  boot('#mode=agents&agent=tobi', sibling('c-pane-switch.html'));
  click("Mori's Weekly plan row", c => c.code === "K.go({mode:'agents', agent:'mori', achat:1})"); const weekly = html().includes('<span class="muted">Weekly plan</span>') && html().includes('data-draft="agent:mori:1"');
  click("Mori's Home row", c => c.code === "K.go({mode:'agents', agent:'mori', achat:0})");
  return weekly && html().includes('<span class="muted">Home</span>') && html().includes('data-draft="agent:mori:0"');
});
check("Direction C's Needs you row for an agent's question opens the conversation holding it, and its conversation rows are buttons", () => {
  boot('#mode=agents&agent=mori&achat=1', sibling('c-pane-switch.html')); const buttons = html().includes(`<button class="prow l2 on" onclick="K.go({mode:'agents', agent:'mori', achat:1})">`);
  const q = vm.runInContext("needsItems().find(x => x.go.startsWith(\"K.openNeed('mori'\"))?.go", ctx); if (!q) throw new Error("no question from Mori");
  click("Mori's question in Needs you", c => c.code === q);
  return buttons && K.state.achat === 0 && html().includes('data-draft="agent:mori:0"') && html().includes(`<button class="q" style="background:none;border:0;padding:0;color:inherit;font:inherit;text-align:left;cursor:pointer;flex:1;min-width:0" onclick="${q}">`);
});
check("Reopening the right panel in Final puts focus on the panel's own Hide button, ahead of the strip icon (below 1440 px the visible-first rule picks the icon; checked in a browser)", () => {
  const ok = ['kumiko', 'scratch'].map(co => {
    boot('#co=' + co); const strip = controls().find(c => c.fk?.startsWith('rstrip-') && c.code.startsWith('K.go({rpHidden:true})')); if (!strip) throw new Error('no active strip icon in ' + co); vm.runInContext(strip.code, ctx);
    click('Panel', c => c.code.startsWith('K.go({rpHidden:false})') && c.text.includes('Panel')); const a = ctx.document.activeElement;
    const order = controls().filter(c => c.code.startsWith('K.go({rpHidden:true});')).map(c => c.fk || 'hide');
    return !K.state.rpHidden && a?.getAttribute?.('onclick')?.startsWith('K.go({rpHidden:true});') && !a.dataset?.fk && order[0] === 'hide' && order.includes(strip.fk);
  });
  return ok.every(Boolean);
});
check("Scratch's Files panel hands focus to its replacement when hidden from the panel and when reopened", () => {
  boot('#co=scratch'); const attr = () => ctx.document.activeElement?.getAttribute?.('onclick') || '';
  click("Scratch's Hide panel", c => c.code.startsWith('K.go({rpHidden:true})') && c.fk !== 'rstrip-scratch-files'); const hidden = K.state.rpHidden && attr().startsWith('K.go({rpHidden:false})');
  click('Panel', c => c.code.startsWith('K.go({rpHidden:false})') && c.text.includes('Panel'));
  return hidden && !K.state.rpHidden && attr().startsWith('K.go({rpHidden:true});');
});
check("Direction C's Needs you expander is a button that reveals the next question and moves focus to it", () => {
  boot('#co=blackgrid', sibling('c-pane-switch.html'));
  vm.runInContext("{ const m = AGENTS.find(a => a.id === 'mori'); if (m.needs.length) K.answer('mori', needId(m, m.needs[0]), 0); K.paint(); }", ctx);
  const items = vm.runInContext('needsItems().map(x => x.go)', ctx), third = items[2]; if (!third) throw new Error('fewer than three items');
  if (new Set(items).size !== items.length) throw new Error('two questions share a handler');
  const more = controls().find(c => c.code.startsWith('K.go({inboxOpen:true})')); if (!more) throw new Error('no expander');
  const button = /<button class="it"[^>]*onclick="K\.go\(\{inboxOpen:true\}\)/.test(html()) || html().includes('<button class="it" style="justify-content:center');
  vm.runInContext(more.code, ctx);
  const heading = html().includes(`<button class="h" style="width:100%;background:none;border:0;color:inherit;font:inherit;text-align:left;cursor:pointer" onclick="K.go({mode:'agents',agent:null,agentTab:'board'})">`);
  return button && heading && K.state.inboxOpen && ctx.document.activeElement?.getAttribute?.('onclick') === third;
});
check("Answering from Direction C's Needs you list moves focus to its heading, then to the Agents link once the list is empty", () => {
  boot('#co=blackgrid', sibling('c-pane-switch.html')); const at = () => ctx.document.activeElement?.getAttribute?.('onclick') || ''; const seen = [];
  for (let i = 0; i < 30 && vm.runInContext('needsItems().length', ctx); i++) {
    const b = ctx.document.querySelectorAll('[onclick]').find(n => n.getAttribute('onclick').startsWith('event.stopPropagation();K.') && n.getAttribute('onclick').endsWith(';K.miniFocus()'));
    if (!b) throw new Error('no inline answer'); b.focus(); vm.runInContext(b.getAttribute('onclick'), ctx); seen.push(at());
  }
  const left = vm.runInContext('needsItems().length', ctx); if (left || seen.length < 2) throw new Error('list did not empty: ' + left);
  return seen.slice(0, -1).every(c => c === "K.go({mode:'agents',agent:null,agentTab:'board'})") && seen.at(-1) === "K.go({mode:'agents', agent:null})";
});
check("Answering in Final's Needs you moves focus to its heading, including when the last item clears", () => {
  boot('#co=kumiko'); vm.runInContext("K.go({mode:'agents', agent:null, agentTab:'needs'})", ctx); const n = () => vm.runInContext('openReqs().length + AGENTS.reduce((s, a) => s + a.needs.length, 0)', ctx); let ok = true, steps = 0;
  for (; steps < 40 && n(); steps++) {
    const b = ctx.document.querySelectorAll('[onclick]').find(c => /^K\.(perm|answer)\(/.test(c.getAttribute('onclick')) && c.getAttribute('onclick').endsWith(";document.querySelector('[data-fk=needs-h]')?.focus()"));
    if (!b) throw new Error('no answer button with ' + n() + ' left'); b.focus(); vm.runInContext(b.getAttribute('onclick'), ctx);
    ok = ok && ctx.document.activeElement?.dataset?.fk === 'needs-h';
  }
  return ok && steps > 1 && !n() && html().includes('<h1 class="needs-h" data-fk="needs-h" tabindex="-1">Needs you</h1>') && html().includes('Nothing waits for you.');
});
check("Final's Needs you heading keeps focus when a checkout finishes waking in the background", () => {
  boot('#co=kumiko'); vm.runInContext("K.go({mode:'agents', agent:null, agentTab:'needs'})", ctx); if (!CHECKOUTS.mythspine.asleep) throw new Error('mythspine is awake');
  const b = ctx.document.querySelectorAll('[onclick]').find(c => /^K\.(perm|answer)\(/.test(c.getAttribute('onclick')) && c.getAttribute('onclick').endsWith('?.focus()'));
  if (!b) throw new Error('no answer button'); b.focus(); vm.runInContext(b.getAttribute('onclick'), ctx); const first = ctx.document.activeElement?.dataset?.fk === 'needs-h';
  vm.runInContext("K.finishWake('mythspine')", ctx);
  return first && !CHECKOUTS.mythspine.asleep && K.state.mode === 'agents' && ctx.document.activeElement?.dataset?.fk === 'needs-h';
});
check("Final's crew cards are buttons that open the agent's chat", () => {
  boot('#co=kumiko'); vm.runInContext("K.go({mode:'agents', agent:null, agentTab:'needs'})", ctx);
  const card = html().includes(`<button class="acard" style="display:block;width:100%;text-align:left;font:inherit;color:inherit" onclick="K.go({agent:'mori',view:'surface'});focusCode(&quot;K.go({achat:0})&quot;)">`) && !html().includes('<div class="acard"');
  click("Mori's crew card", c => c.code === `K.go({agent:'mori',view:'surface'});focusCode("K.go({achat:0})")`);
  const cardFocus = ctx.document.activeElement?.getAttribute?.('onclick') === 'K.go({achat:0})';
  vm.runInContext("K.go({mode:'agents', agent:null, agentTab:'needs'})", ctx);
  const q = ctx.document.querySelectorAll('[onclick]').find(c => c.textContent.trim().startsWith('Open chat') && /^K\.go\(\{agent:'\w+'\}\)/.test(c.getAttribute('onclick')));
  if (!q) throw new Error('no Open chat on a personal-agent question'); vm.runInContext(q.getAttribute('onclick'), ctx);
  return card && cardFocus && K.state.mode === 'agents' && ctx.document.activeElement?.getAttribute?.('onclick') === 'K.go({achat:0})';
});
check("Direction C opens the personal-agent chat the link names", () => {
  boot('#mode=agents&agent=mori&achat=1', sibling('c-pane-switch.html'));
  return html().includes('<span class="muted">Weekly plan</span>') && html().includes('data-draft="agent:mori:1"');
});

console.log(`${skipped} skipped: they boot directions A, B or C, which are frozen (D12)`);
process.exit(failed ? 1 : 0);
