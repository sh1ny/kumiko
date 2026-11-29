/* Kumiko UX pass, shared kit: sample data and the components all three directions use.
   SAMPLE DATA: every project, agent, issue, PR, branch and number below is invented
   for the mockups. Project names echo the owner's real repos so the lists look familiar. */

const ICON = {
  folder:'<path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>',
  branch:'<circle cx="6" cy="5" r="2"/><circle cx="6" cy="19" r="2"/><circle cx="18" cy="8" r="2"/><path d="M6 7v10M18 10c0 5-8 3-11 7"/>',
  moon:'<path d="M20 14.5A8 8 0 1 1 9.5 4a6.5 6.5 0 0 0 10.5 10.5z"/>',
  chat:'<path d="M4 5h16v11H9l-5 4z"/>',
  term:'<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M7 9l3 3-3 3M12 15h5"/>',
  doc:'<path d="M6 3h8l4 4v14H6z"/><path d="M14 3v4h4M9 12h6M9 16h6"/>',
  tasks:'<path d="M9 6h11M9 12h11M9 18h11"/><path d="M4 6l1 1 2-2M4 12l1 1 2-2M4 18l1 1 2-2"/>',
  agents:'<circle cx="9" cy="8" r="3"/><path d="M3 20c0-3.5 2.7-6 6-6s6 2.5 6 6"/><circle cx="17" cy="9" r="2.5"/><path d="M15.5 14.2c3 .2 5.5 2.4 5.5 5.8"/>',
  plan:'<path d="M3 6l6-2 6 2 6-2v14l-6 2-6-2-6 2z"/><path d="M9 4v14M15 6v14"/>',
  projects:'<rect x="3" y="4" width="7" height="7" rx="1.5"/><rect x="14" y="4" width="7" height="7" rx="1.5"/><rect x="3" y="14" width="7" height="7" rx="1.5"/><rect x="14" y="14" width="7" height="7" rx="1.5"/>',
  search:'<circle cx="11" cy="11" r="6"/><path d="M20 20l-4.5-4.5"/>',
  plus:'<path d="M12 5v14M5 12h14"/>',
  x:'<path d="M6 6l12 12M18 6L6 18"/>',
  check:'<path d="M5 12.5l4.5 4.5L19 7"/>',
  chev:'<path d="M9 6l6 6-6 6"/>',
  chevd:'<path d="M6 9l6 6 6-6"/>',
  git:'<circle cx="6" cy="6" r="2"/><circle cx="6" cy="18" r="2"/><circle cx="18" cy="12" r="2"/><path d="M6 8v8M8 6h4a4 4 0 0 1 4 4v0"/>',
  files:'<path d="M4 4h6l2 2h8v13H4z"/>',
  hist:'<path d="M3 12a9 9 0 1 0 3-6.7L3 8"/><path d="M3 3v5h5M12 7v5l3 2"/>',
  shield:'<path d="M12 3l8 3v6c0 4.5-3.4 8-8 9-4.6-1-8-4.5-8-9V6z"/>',
  bolt:'<path d="M13 2L4 14h7l-1 8 9-12h-7z"/>',
  pin:'<path d="M9 4h6l-1 6 4 3H6l4-3zM12 13v8"/>',
  filter:'<path d="M4 5h16l-6 8v6l-4-2v-4z"/>',
  refresh:'<path d="M20 11a8 8 0 0 0-14.6-4M4 13a8 8 0 0 0 14.6 4"/><path d="M5 3v4h4M19 21v-4h-4"/>',
  ext:'<path d="M14 4h6v6M20 4l-9 9M18 14v6H4V6h6"/>',
  gear:'<circle cx="12" cy="12" r="3"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M4.9 4.9l2.1 2.1M17 17l2.1 2.1M4.9 19.1L7 17M17 7l2.1-2.1"/>',
  pr:'<circle cx="6" cy="6" r="2"/><circle cx="6" cy="18" r="2"/><circle cx="18" cy="18" r="2"/><path d="M6 8v8M18 16V9a3 3 0 0 0-3-3h-4M13 4l-2 2 2 2"/>',
  issue:'<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="1.5"/>',
  splitr:'<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M12 4v16"/>',
  splitd:'<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M3 12h18"/>',
  home:'<path d="M4 11l8-7 8 7v9H4z"/><path d="M10 20v-6h4v6"/>',
  play:'<path d="M7 5l12 7-12 7z"/>',
  stop:'<rect x="6" y="6" width="12" height="12" rx="2"/>',
  dots:'<circle cx="5" cy="12" r="1"/><circle cx="12" cy="12" r="1"/><circle cx="19" cy="12" r="1"/>',
  panel:'<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M15 4v16"/>',
  bell:'<path d="M6 16V11a6 6 0 0 1 12 0v5l2 2H4z"/><path d="M10 21h4"/>',
  layers:'<path d="M12 3l9 5-9 5-9-5z"/><path d="M3 13l9 5 9-5"/>',
  cycle:'<path d="M4 12a8 8 0 0 1 14-5.3L20 9"/><path d="M20 4v5h-5M20 12a8 8 0 0 1-14 5.3L4 15"/><path d="M4 20v-5h5"/>',
  flag:'<path d="M5 21V4h11l-2 4 2 4H5"/>',
};
const ic = (n, cls='') => `<svg class="i ${cls}" viewBox="0 0 24 24">${ICON[n]||''}</svg>`;
const esc = s => String(s).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;');

/* ---------- sample data ---------- */
const PROJECTS = [
  {id:'kumiko', name:'kumiko', path:'F:\\Dev\\kumiko', plan:'kumiko', checkouts:['kumiko','kumiko-git','kumiko-stream']},
  {id:'blackgrid', name:'blackgrid', path:'F:\\Dev\\blackgrid', plan:'blackgrid', checkouts:['blackgrid']},
  {id:'correlia', name:'correlia', path:'F:\\Dev\\correlia', plan:'correlia', checkouts:['correlia']},
  {id:'kaname', name:'kaname', path:'F:\\Dev\\kaname', plan:'kaname', checkouts:['kaname']},
  {id:'mythspine', name:'mythspine', path:'F:\\Dev\\mythspine', plan:'mythspine', checkouts:['mythspine']},
];
// A checkout is a project's main folder or one of its git worktrees. Each one owns a surface.
const CHECKOUTS = {
  'kumiko':        {project:'kumiko', label:'main', branch:'main', wt:false, st:{run:0,need:1,dirty:0,ahead:0,checks:'ok'}, last:'4m'},
  'kumiko-git':    {project:'kumiko', label:'workspace-git-panel', branch:'feat/workspace-git-panel', wt:true, st:{run:1,need:0,dirty:5,ahead:4,checks:'run',pr:53}, last:'now'},
  'kumiko-stream': {project:'kumiko', label:'stream-batching', branch:'fix/stream-batching', wt:true, st:{run:1,need:0,dirty:7,ahead:2,checks:'none'}, last:'now'},
  'blackgrid':     {project:'blackgrid', label:'main', branch:'main', wt:false, st:{run:0,need:0,dirty:0,ahead:0,checks:'ok'}, last:'38m'},
  'correlia':      {project:'correlia', label:'main', branch:'feat/dead-letter-replay', wt:false, st:{run:1,need:0,dirty:3,ahead:1,checks:'ok',pr:88}, last:'2m'},
  'kaname':        {project:'kaname', label:'main', branch:'main', wt:false, st:{run:0,need:0,dirty:0,ahead:0,checks:'ok'}, last:'1d', idle:true},
  'mythspine':     {project:'mythspine', label:'main', branch:'main', wt:false, st:{run:0,need:0,dirty:1,ahead:1,checks:'err'}, last:'3h', asleep:'3 h'},
  'personal':      {project:null, label:'Personal', branch:null, wt:false, st:{run:0,need:0,dirty:0,ahead:0}, last:'1h'},
};
const projOf = co => PROJECTS.find(p => p.id === CHECKOUTS[co].project);
// A worktree sits beside its repo, in <repo>-<label>.
const SCRATCH_PATH = 'C:\\Users\\you\\Kumiko\\scratch'; const coPath = co => { const c = CHECKOUTS[co], p = projOf(co); return !p ? '' : c.wt ? p.path + '-wt\\' + c.label : p.path; };
// A checkout's agents are working while one of its chats is starting, running or streaming; the row, header and sleep label all read this.
const LIVE = ['Starting', 'Running', 'Streaming'];
const chatsOf = t => t.panes.filter(p => p.k === 'chat'), sessStatus = (t, p) => p.status ?? t.status, working = co => (SURF[co]?.tabs || []).flatMap(t => chatsOf(t).map(p => sessStatus(t, p))).filter(s => LIVE.includes(s)).length,
  setSess = (t, sess, v) => { const cs = chatsOf(t); cs.forEach(p => p.status ??= t.status); const p = cs.find(q => (q.sess || q.id) === sess); if (p) p.status = v; const ss = cs.map(q => q.status); t.status = ss.find(s => /wait/i.test(s)) || ss.find(s => LIVE.includes(s)) || ss[0]; };
const streamTab = () => SURF['kumiko-stream']?.tabs.find(t => t.panes.some(p => p.id === 'stream'));
const coTitle = co => { const c = CHECKOUTS[co]; return c.project ? (c.wt ? `${c.project} › ${c.label}` : c.project) : c.label; };

// Each open request keeps one id for its lifetime, so an answer never lands on the request that moved into its place.
let NEED_SEQ = 0;
const needId = (a, n) => n.id ||= `${a.id}-${++NEED_SEQ}`;
const AGENTS = [
  {id:'mori', name:'Mori', ch:'森', role:'Personal assistant', runtime:'Claude Code · opus', state:'need',
   working:'Reviewing PR #53 (workspace Git panel) in kumiko', since:'14m',
   needs:[{p:'kumiko', min:14, kind:'review', q:'I finished the review of #53. Post it as a PR comment, or keep it here for you to read first?', a:['Post comment','Keep here'], res:[['run','Posting the review of #53'],['idle','Holding the review of #53 here for you to read']]}],
   chats:[{t:'Home', last:'Review of #53 is ready.', when:'2m', live:true},{t:'Weekly plan', last:'Moved M2 change 7 after the streaming fix.', when:'1d'},{t:'Lattice tokens', last:'Wrote the contrast table.', when:'1d'}],
   wakes:['When you @mention it in any chat','Every weekday at 09:00 (morning brief)','When a PR you own gets a review'],
   who:[['You','always'],['Team members with maintainer role','ask in project chat'],['GitHub @kumiko-mori on kumiko, blackgrid','from collaborators only']],
   may:[['Read code and history','al'],['Run commands in its own worktree','al'],['Edit files','as'],['Comment on issues and PRs','as'],['Push branches','as'],['Merge or release','no'],['Spend more than $5 on one task','as']],
   scope:['kumiko','blackgrid','correlia','kaname','mythspine']},
  {id:'kura', name:'Kura', ch:'蔵', role:'Repo keeper', runtime:'Codex · gpt-5.5', state:'run',
   working:'Nightly dependency audit, 3 of 5 projects done', since:'6m', needs:[],
   chats:[{t:'Audit 27 Nov', last:'correlia: 2 advisories, both dev-only.', when:'now', live:true},{t:'Toolchain bumps', last:'Flutter 3.50 is safe for kumiko.', when:'2d'}],
   wakes:['Every night at 02:00','When a lockfile changes on main'],
   who:[['You','always'],['Schedules','nightly audit'],['Other agents','Mori only']],
   may:[['Read code and history','al'],['Run commands in its own worktree','al'],['Edit files','al'],['Comment on issues and PRs','al'],['Push branches','as'],['Merge or release','no'],['Spend more than $5 on one task','no']],
   scope:['kumiko','blackgrid','correlia','kaname','mythspine']},
  {id:'tobi', name:'Tobi', ch:'飛', role:'Issue triage', runtime:'OMP · sonnet', state:'need',
   working:'Waiting for you', since:'31m',
   needs:[{p:'blackgrid', min:31, kind:'question', q:'blackgrid #212 looks like a duplicate of #198 (floor selector overlaps at 1280 px). Close it as a duplicate?', a:['Close as duplicate','Leave open'], res:[['idle','Closed blackgrid #212 as a duplicate of #198',{close:['blackgrid',212]}],['idle','Left blackgrid #212 open']]},
          {p:'mythspine', min:12, kind:'question', q:'Label the 3 new mythspine issues as "board"?', a:['Apply labels','Show them'], res:[['idle','Labelled 3 mythspine issues "board"'],['idle','Listed the 3 new mythspine issues in its chat, unlabelled']]}],
   chats:[{t:'Triage',last:'Two questions for you.',when:'31m',live:true}],
   wakes:['When an issue is opened in a watched repo','Every 4 hours'],
   who:[['You','always'],['GitHub issue authors','can ask it to re-check']],
   may:[['Read code and history','al'],['Run commands in its own worktree','no'],['Edit files','no'],['Comment on issues and PRs','al'],['Label and close issues','as'],['Push branches','no'],['Merge or release','no']],
   scope:['blackgrid','mythspine','kaname']},
];
const agent = id => AGENTS.find(a => a.id === id);

const PRS = [
  {n:53, p:'kumiko', t:'Workspace Git panel and session history', br:'feat/workspace-git-panel', by:'KintsugiBot', checks:['run','3 of 5 running'], merge:'Draft', up:'12 min', act:'Resume', co:'kumiko-git', sess:'gitpanel', risk:'high'},
  {n:51, p:'kumiko', t:'Record Windows qualification for OMP RPC', br:'omp-rpc-qualification', by:'KintsugiBot', checks:['err','1 failing'], merge:'Blocked', up:'41 min', act:'Resume', co:'kumiko', sess:'review'},
  {n:148,p:'blackgrid', t:'Floor deck rail', br:'feat/floor-deck-rail', by:'KintsugiBot', checks:['ok','6 of 6 passed'], merge:'Ready', up:'2 h', act:'Start', rev:true},
  {n:88, p:'correlia', t:'Bound pipeline queues and add dead-letter replay', br:'feat/dead-letter-replay', by:'KintsugiBot', checks:['ok','4 of 4 passed'], merge:'Ready', up:'54 min', act:'Resume', co:'correlia', sess:'dlq'},
  {n:120,p:'mythspine', t:'Hosted Windows checks and owner releases', br:'add-ci-and-releases', by:'KintsugiBot', checks:['err','1 failing'], merge:'Draft', up:'2 d', act:'Start'},
  {n:31, p:'kaname', t:'Member accounts with main and linked alts', br:'feat/member-accounts', by:'sh1ny', checks:['ok','3 of 3 passed'], merge:'Review', up:'1 d', act:'Start'},
  {n:50, p:'kumiko', t:'OMP history restore and child activity', br:'omp-rpc-history-and-children', by:'KintsugiBot', checks:['ok','5 of 5 passed'], merge:'Merged', up:'1 d', act:'Start', closed:true},
];
const ISSUES = [
  {n:54, p:'kumiko', t:'Per-session notifier instead of whole-page rebuilds', lab:['streaming','M2'], who:'Claude Code', state:'In progress', up:'now', act:'Resume', co:'kumiko-stream', sess:'stream'},
  {n:55, p:'kumiko', t:'Right panel follows the selected project', lab:['workbench','M2'], who:'-', state:'Todo', up:'3 h', act:'Start', mine:true},
  {n:56, p:'kumiko', t:'Hidden project surfaces go to sleep', lab:['workbench'], who:'-', state:'Todo', up:'3 h', act:'Start'},
  {n:26, p:'kumiko', t:'Tests must not fail because the runner is slow', lab:['ci','flaky'], who:'-', state:'Review', up:'1 d', act:'Start', mine:true},
  {n:57, p:'kumiko', t:'Rename workspaces to projects in specs and UI', lab:['naming','review'], who:'-', state:'Backlog', up:'1 h', act:'Start'},
  {n:212,p:'blackgrid', t:'Floor selector overlaps the rail at 1280 px', lab:['bug'], who:'Tobi', state:'Triage', up:'31 min', act:'Start'},
  {n:90, p:'correlia', t:'Retention window for dead letters', lab:['pipeline'], who:'-', state:'Todo', up:'5 h', act:'Start'},
  {n:131,p:'mythspine', t:'Board view loses its scroll position on reopen', lab:['board'], who:'-', state:'Todo', up:'2 d', act:'Start'},
  {n:14, p:'kaname', t:'Invite flow for linked alts', lab:['accounts'], who:'-', state:'Backlog', up:'4 d', act:'Start'},
  {n:48, p:'kumiko', t:'OMP history restore and child activity', lab:['M2'], who:'Claude Code', state:'Done', up:'1 d', act:'Start', closed:true}, {n:49, p:'kumiko', t:'Composer keys: Enter sends', lab:['M2'], who:'Codex', state:'Done', up:'5 d', act:'Start', closed:true}, {n:141, p:'blackgrid', t:'Selector keeps focus after a drop', lab:['M1'], who:'Claude Code', state:'Done', up:'9 d', act:'Start', closed:true}, {n:84, p:'correlia', t:'Queue length metric', lab:['M1'], who:'Codex', state:'Done', up:'6 d', act:'Start', closed:true},
];

/* plans: one per project, plus a cross-repo plan used only by direction B */
// What a plan's overview lists under Needs you: its own requests, or those of the plans of the repos it spans.
// What a plan's overview lists under Needs you: the permissions its repos' checkouts wait on, and the agent requests about its repos still open.
const planNeeds = P => {
  const perms = Object.values(CHECKOUTS).filter(c => P.repos.includes(c.project)).reduce((n, c) => n + (c.st.need || 0), 0);
  const asks = AGENTS.flatMap(a => a.needs.filter(n => P.repos.includes(n.p)));
  const count = (n, w) => `${n} ${w}${n === 1 ? '' : 's'}`;
  return [perms ? count(perms, 'permission') : '', ...[...new Set(asks.map(n => n.kind))].map(k => count(asks.filter(n => n.kind === k).length, k))].filter(Boolean).join(', ');
};
const PLANS = {
  kumiko:{name:'Kumiko', repos:['kumiko'], cycle:'Cycle 14 · 24 Nov – 7 Dec',
    activity:['Codex pushed 2 commits to #53 · 12m', 'Claude Code ticked task 3 of session-streaming · 20m', 'You archived omp-rpc-history-and-children · 1d'],
    ms:[
      {k:'M1', n:'Local development loop', st:'done', pct:100, when:'Closed 8 Nov'},
      {k:'M2', n:'Daily-driver workbench', st:'now', pct:52, when:'Now'},
      {k:'M3', n:'Personal agents and planning', st:'next', pct:0, when:'Next'},
      {k:'M4', n:'Team server and collaboration', st:'later', pct:0, when:'Later'},
      {k:'M5', n:'Integrations and attention', st:'later', pct:0, when:'Later'},
      {k:'M6', n:'Distribution and operations', st:'later', pct:0, when:'Later'},
    ],
    changes:[
      {n:'codex-app-server-session', ms:'M2', st:'Archived', tasks:[18,18], agent:'Codex', pr:'#38'},
      {n:'omp-rpc-transport', ms:'M2', st:'Archived', tasks:[14,14], agent:'OMP', pr:'#42'},
      {n:'omp-rpc-permissions-and-tools', ms:'M2', st:'Archived', tasks:[16,16], agent:'OMP', pr:'#46'},
      {n:'omp-rpc-history-and-children', ms:'M2', st:'Archived', tasks:[12,12], agent:'Claude Code', pr:'#50'},
      {n:'omp-rpc-qualification', ms:'M2', st:'In progress', tasks:[11,14], agent:'Codex', pr:'#51'},
      {n:'session-streaming', ms:'M2', st:'In progress', tasks:[3,9], agent:'Claude Code', pr:'-'}, {n:'theme-tokens', ms:'M2', st:'Planned', tasks:[0,0], agent:'-', pr:'-'}, {n:'project-surfaces', ms:'M2', st:'Planned', tasks:[0,0], agent:'-', pr:'-'}, {n:'surface-sleep', ms:'M2', st:'Planned', tasks:[0,0], agent:'-', pr:'-'}, {n:'mode-switch-and-needs-you', ms:'M2', st:'Planned', tasks:[0,0], agent:'-', pr:'-'},
      {n:'project-git-and-session-history', ms:'M2', st:'In progress', tasks:[6,15], agent:'Codex', pr:'#53'},
      {n:'files-and-source-editor', ms:'M2', st:'Proposed', tasks:[0,0], agent:'-', pr:'-'},
      {n:'quick-open-and-review-to-chat', ms:'M2', st:'Planned', tasks:[0,0], agent:'-', pr:'-'}, {n:'tasks-view', ms:'M2', st:'Planned', tasks:[0,0], agent:'-', pr:'-'},
    ]},
  blackgrid:{name:'Blackgrid', repos:['blackgrid'], cycle:'Cycle 6 · 24 Nov – 7 Dec',
    ms:[{k:'M1',n:'Levels and floors',st:'done',pct:100,when:'Closed 2 Nov'},{k:'M2',n:'Floor deck rail',st:'now',pct:80,when:'Now'},{k:'M3',n:'Public website',st:'next',pct:0,when:'Next'}],
    changes:[{n:'floor-selector-redesign',ms:'M1',st:'Archived',tasks:[9,9],agent:'Claude Code',pr:'#140'},{n:'floor-deck-rail',ms:'M2',st:'In review',tasks:[12,12],agent:'Codex',pr:'#148'},{n:'rename-before-website',ms:'M3',st:'Planned',tasks:[0,0],agent:'-',pr:'-'}]},
  correlia:{name:'Correlia', repos:['correlia'], cycle:'Cycle 9 · 24 Nov – 7 Dec',
    ms:[{k:'M1',n:'Rule simulator',st:'done',pct:100,when:'Closed 20 Nov'},{k:'M2',n:'Pipeline hardening',st:'now',pct:65,when:'Now'},{k:'M3',n:'Classification',st:'next',pct:0,when:'Next'}],
    changes:[{n:'dead-letter-replay',ms:'M2',st:'In review',tasks:[10,10],agent:'Codex',pr:'#88'},{n:'retention-window',ms:'M2',st:'Proposed',tasks:[0,6],agent:'-',pr:'-'}]},
  kaname:{name:'Kaname', repos:['kaname'], cycle:'No active cycle',
    ms:[{k:'M3',n:'Accounts',st:'now',pct:30,when:'Now'},{k:'M4',n:'Guild tools',st:'later',pct:0,when:'Later'}],
    changes:[{n:'member-accounts',ms:'M3',st:'In review',tasks:[8,8],agent:'Claude Code',pr:'#31'}]},
  mythspine:{name:'Mythspine', repos:['mythspine'], cycle:'Cycle 4 · paused',
    ms:[{k:'M5',n:'Messages with undo',st:'done',pct:100,when:'Closed 21 Nov'},{k:'M6',n:'Releases',st:'now',pct:20,when:'Now'}],
    changes:[{n:'add-ci-and-releases',ms:'M6',st:'In progress',tasks:[2,10],agent:'Codex',pr:'#120'}]},
  release:{name:'Release ops', repos:['kumiko','blackgrid','mythspine'], cycle:'Cycle 2 · 24 Nov – 7 Dec', cross:true,
    ms:[{k:'R1',n:'Signed Windows builds',st:'now',pct:40,when:'Now'},{k:'R2',n:'Shared release notes',st:'next',pct:0,when:'Next'}],
    changes:[{n:'kumiko: windows-signing',ms:'R1',st:'In progress',tasks:[3,7],agent:'Codex',pr:'-'},{n:'mythspine: add-ci-and-releases',ms:'R1',st:'In progress',tasks:[2,10],agent:'Codex',pr:'#120'},{n:'blackgrid: release-workflow',ms:'R2',st:'Planned',tasks:[0,0],agent:'-',pr:'-'}]},
};

/* ---------- per-checkout surfaces: each has its own tabs, active tab and splits ---------- */
const SURF = {
  'kumiko-stream':{active:'t1', tabs:[
    {id:'t1', title:'Batch streamed text', kind:'chat', runtime:'Claude Code', status:'Streaming', split:'row', panes:[{k:'chat', id:'stream'},{k:'term', id:'tests'}]},
    {id:'t2', title:'design.md', kind:'doc', panes:[{k:'doc', id:'design'}]},
    {id:'t3', title:'pwsh', kind:'term', panes:[{k:'term', id:'pwsh'}]},
  ]},
  'kumiko-git':{active:'t1', tabs:[
    {id:'t1', title:'Git panel: change list', kind:'chat', runtime:'Codex', status:'Running', panes:[{k:'chat', id:'gitpanel'}]},
    {id:'t2', title:'flutter test', kind:'term', panes:[{k:'term', id:'flutter'}]},
  ]},
  'kumiko':{active:'t1', tabs:[
    {id:'t1', title:'Review PR #51 fix', kind:'chat', runtime:'OMP', status:'Waiting for approval', panes:[{k:'chat', id:'review'}]},
    {id:'t2', title:'roadmap.md', kind:'doc', panes:[{k:'doc', id:'roadmap'}]},
  ]},
  'blackgrid':{active:'t1', tabs:[
    {id:'t1', title:'Floor deck rail', kind:'chat', runtime:'Claude Code', status:'Done', split:'col', panes:[{k:'chat', id:'floor'},{k:'term', id:'bgdev'}]},
  ]},
  'correlia':{active:'t1', tabs:[
    {id:'t1', title:'Dead-letter replay', kind:'chat', runtime:'Codex', status:'Running', panes:[{k:'chat', id:'dlq'}]},
    {id:'t2', title:'cargo test', kind:'term', panes:[{k:'term', id:'cargo'}]},
  ]},
  'kaname':{active:'t1', tabs:[{id:'t1', title:'pwsh', kind:'term', panes:[{k:'term', id:'pwsh-kaname'}]}]},
  'mythspine':{active:'t1', tabs:[
    {id:'t1', title:'Board scroll bug', kind:'chat', runtime:'Codex', status:'Idle', panes:[{k:'chat', id:'myth'}]},
    {id:'t2', title:'pwsh', kind:'term', panes:[{k:'term', id:'pwsh-myth'}]},
    {id:'t3', title:'wsl: ubuntu', kind:'term', panes:[{k:'term', id:'wsl-myth'}]},
    {id:'t4', title:'board.md', kind:'doc', panes:[{k:'doc', id:'board'}]},
  ]},
  'personal':{active:'t1', tabs:[
    {id:'t1', title:'Mori · Home', kind:'chat', runtime:'Claude Code', status:'Done', panes:[{k:'chat', id:'mori-home'}]},
    {id:'t2', title:'scratch.md', kind:'doc', panes:[{k:'doc', id:'scratch'}]},
    {id:'t3', title:'pwsh ~', kind:'term', panes:[{k:'term', id:'pwsh-home'}]},
  ]},
};

/* ---------- Markdown, small and only for this sample text ---------- */
function inl(s){
  return esc(s).replace(/`([^`]+)`/g,'<code>$1</code>').replace(/\*\*([^*]+)\*\*/g,'<strong>$1</strong>').replace(/\[([^\]]+)\]\(([^)]+)\)/g,'<a href="#" onclick="return false">$1</a>');
}
function md(src){
  const L = src.split('\n'); let o = '', i = 0;
  while (i < L.length){
    const l = L[i];
    if (l.startsWith('```')){ const lang = l.slice(3); const c = []; i++; while (i < L.length && !L[i].startsWith('```')){ c.push(L[i]); i++; } i++; o += `<pre class="code"><span class="lang">${esc(lang)}</span><code>${esc(c.join('\n'))}</code></pre>`; continue; }
    if (/^#{1,4} /.test(l)){ o += `<h3>${inl(l.replace(/^#+ /,''))}</h3>`; i++; continue; }
    if (/^[-*] /.test(l)){ o += '<ul>'; while (i < L.length && /^[-*] /.test(L[i])){ o += `<li>${inl(L[i].slice(2))}</li>`; i++; } o += '</ul>'; continue; }
    if (/^\d+\. /.test(l)){ o += '<ol>'; while (i < L.length && /^\d+\. /.test(L[i])){ o += `<li>${inl(L[i].replace(/^\d+\. /,''))}</li>`; i++; } o += '</ol>'; continue; }
    if (!l.trim()){ i++; continue; }
    const p = []; while (i < L.length && L[i].trim() && !/^(```|#{1,4} |[-*] |\d+\. )/.test(L[i])){ p.push(L[i]); i++; }
    o += `<p>${inl(p.join(' '))}</p>`;
  }
  return o;
}

/* ---------- chats ---------- */
const STREAM_TEXT = `### What I changed so far

- \`SessionFeed\` owns one session's entries and notifies **only** the panes showing that session.
- Text deltas wait in a 48 ms batch. A tool call, permission request or turn end flushes the batch first, so the order on screen matches the order the agent sent.
- \`WorkbenchController\` no longer forwards transcript changes, so the sidebar and the tab strip stop rebuilding while an agent types.

### Why the batch is time-based but the tests are not

The batch window comes from an injected \`Clock\`. The tests drive a fake clock and assert what was flushed and in which order. None of them measures elapsed time:

\`\`\`dart
test('a tool call flushes pending text first', () {
  final clock = FakeClock();
  final feed = SessionFeed(clock: clock);
  feed.addText('Reading the ');
  feed.addText('controller');
  feed.addTool(ToolStarted(name: 'Read'));
  expect(feed.entries.map((e) => e.kind), [Kind.text, Kind.tool]);
  expect(feed.entries.first.text, 'Reading the controller');
});
\`\`\`

### Next

1. Swap \`SelectableText\` for block-wise Markdown, so a settled block, one no later text can change, is parsed once, and a block later text changes re-parses while text streams in.
2. Replace the 80 px "near the bottom" check with a pinned flag that tells my scrolls from yours.
3. Run \`mise run test:desktop\` again and then the OMP walk.

The block cache keys each block by its start offset and its text hash. A block stays unsettled while later text can still change how it renders, such as a later link reference definition, so only unsettled keys miss. When the agent sends a tool call and no later text can change a block, it settles and joins the cache. I checked this against the two transcripts in the walk recording: the first has 2,000 entries and 41 blocks change during the busiest turn; the second shows the same pattern with fewer entries.`;

function chatStatic(id){
  switch(id){
    case 'review': return `
      <div class="msg-u">Look at the failing check on #51 and fix it if it is a test that depends on timing.</div>
      <div class="msg-a"><div class="who">${ic('chat','s')} OMP · sonnet</div><div class="md">${md("The failing row is `terminal_close_test.dart`. It asserts that close finishes in under 250 ms, which breaks rule 1 in `AGENTS.md`. I'll change it to wait for the exit handle and assert the order of events instead.")}</div></div>
      ${toolCard('Read','packages/host/test/it/terminal_close_test.dart','done','L1-L118')}`;
    case 'gitpanel': return `
      <div class="msg-u">Build the change list for the Git panel. Paint the cached result first, then refresh.</div>
      <div class="msg-a"><div class="who">${ic('chat','s')} Codex · gpt-5.5</div><div class="md">${md("The panel keeps the last result per checkout and drops any reply whose key (repo, branch, head) no longer matches. I'm writing the stale-reply test now.")}</div></div>
      ${toolCard('Edit','packages/desktop/lib/git/change_list.dart','done','+84 −0')}
      ${toolCard('Run','mise exec -- flutter test test/git','run','118 of 140')}`;
    case 'floor': return `
      <div class="msg-u">Finish the floor deck rail and open the PR.</div>
      <div class="msg-a"><div class="who">${ic('chat','s')} Claude Code · opus</div><div class="md">${md("PR **#148** is open. All 6 checks passed. The rail keeps its width at 1280 px, and the floor selector no longer overlaps it.")}</div></div>
      <div class="turnline">${ic('check','s')} Turn complete · 38 min ago</div>`;
    case 'dlq': return `
      <div class="msg-u">Add replay for dead letters, bounded by the same queue limits.</div>
      <div class="msg-a"><div class="who">${ic('chat','s')} Codex · gpt-5.5</div><div class="md">${md("Replay reads letters in pages of 200 and stops when the downstream queue reports back-pressure. Running the pipeline tests now.")}</div></div>
      ${toolCard('Run','cargo test -p pipeline','run','61 of 92')}`;
    case 'new': return `<div class="msg-u">Pick this up. Read the item, propose a plan, and wait for my OK before editing.</div>
      <div class="msg-a"><div class="who">${ic('chat','s')} Claude Code · opus <span class="chip acc">starting</span></div><div class="md"><p><span class="caret"></span></p></div></div>`;
    case 'myth': return `<div class="msg-u">Why does the board lose its scroll position when I reopen it?</div>
      <div class="msg-a"><div class="who">${ic('chat','s')} Codex</div><div class="md">${md("The board rebuilds its list with a new key on reopen, so Flutter makes a fresh scroll controller. Keeping the key stable fixes it.")}</div></div>`;
    case 'mori-home': return `<div class="msg-u">Morning. What needs me today?</div>
      <div class="msg-a"><div class="who"><span class="mark sm">森</span> Mori</div><div class="md">${md("Three things:\n\n1. **#51** in kumiko has one failing check. OMP is fixing it and waits for your OK to edit the test.\n2. Tobi has two triage questions.\n3. My review of **#53** is ready. I'll post it when you say so.")}</div></div>`;
    default: return '';
  }
}
// Open tool cards, by name and argument, so a repaint draws them open again and a restored offset still lands on the same text.
const OPEN_TOOLS = new Set();
const toolId = (nm, arg) => { let h = 0; for (const ch of nm + ' ' + arg) h = (h * 31 + ch.charCodeAt(0)) >>> 0; return 't' + h.toString(36); };
function toolToggle(id){ if (OPEN_TOOLS.has(id)) OPEN_TOOLS.delete(id); else OPEN_TOOLS.add(id);
  document.querySelectorAll(`[data-tool="${id}"]`).forEach(n => { n.classList.toggle('collapsed', !OPEN_TOOLS.has(id)); n.querySelector?.('.tool-h')?.setAttribute('aria-expanded', String(OPEN_TOOLS.has(id))); }); }
function toolCard(nm, arg, st, extra){
  const id = toolId(nm, arg);
  const icon = st==='run' ? '<span class="spin"></span>' : `<span class="ok">${ic('check','s')}</span>`;
  const right = st==='run' ? `<span class="muted mono">${esc(extra)}</span><div class="prog"><i style="width:${Math.round(parseInt(extra)/parseInt(extra.split(' of ')[1]||100)*100)||40}%"></i></div>` : `<span class="muted mono">${esc(extra||'')}</span>`;
  const out = {'mise exec -- flutter test test/git':'00:41 +118: test/git/change_list_test.dart: drops a reply for an old head\n00:42 +119: test/git/change_list_test.dart: paints the cached list first', 'mise exec -- flutter test test/chat':'00:18 +85: test/chat/transcript_test.dart: keeps a reply while scrolled up\n00:19 +86: All tests passed!', 'cargo test -p pipeline':'test stage::merge_keeps_order ... ok\ntest stage::retry_skips_done ... ok'}[arg] || 'running...', body = nm==='Run' ? `<span class="m">$ ${esc(arg)}</span>\n${out}` :
               nm==='Edit' ? `@@ -0,0 +1,84 @@\n+final class ChangeList {\n+  ChangeList(this._cache);\n+  ...` : `1  import 'package:test/test.dart';\n2  import 'package:kumiko_host/terminal.dart';\n3  ...`;
  return `<div class="tool${OPEN_TOOLS.has(id) ? '' : ' collapsed'}" data-tool="${id}"><button class="tool-h" aria-expanded="${OPEN_TOOLS.has(id)}" onclick="toolToggle('${id}')">${icon}<span class="nm">${nm}</span><span class="arg">${esc(arg)}</span><span class="grow"></span>${right}${ic('chevd','s muted')}</button><div class="tool-b">${esc(body).replace(/^\$ (.*)$/m,'<span class="m">$ $1</span>')}</div></div>`;
}
const PERM = {}, REQS = [{id:'review', co:'kumiko', sess:'review', min:9, what:'OMP wants to edit a file in kumiko', chat:'Review PR #51 fix', file:'packages/host/test/it/terminal_close_test.dart (+9 −14)'}], openReqs = () => REQS.filter(r => !PERM[r.id]), sessTab = (co, sess) => SURF[co]?.tabs.find(t => t.panes.some(p => p.k === 'chat' && (p.sess || p.id) === sess)), reqTab = r => sessTab(r.co, r.sess), reqNeeds = () => Object.entries(CHECKOUTS).forEach(([k, c]) => Object.getOwnPropertyDescriptor(c.st, 'need')?.get || Object.defineProperty(c.st, 'need', {get: () => REQS.filter(r => r.co === k && !PERM[r.id]).length, set(){}, enumerable:true, configurable:true})); reqNeeds();
/* OMP offers only one-shot choices (ADR 0018), so the session option shows only when a runtime supports it. */
function permCard(id, title, detail, session = false){
  if (PERM[id]) return `<div class="perm done row" tabindex="-1" data-fk="perm-${id}">${ic('shield','s')}<span class="sec">${esc(title.replace(' wants to',''))}:</span> <span class="mono">${esc(detail.split('  ')[0])}</span><span class="grow"></span><span class="chip ok">${esc(PERM[id])}</span></div>`;
  return `<div class="perm" id="perm-${id}"><div class="ph">${ic('shield')} ${esc(title)}<span class="grow"></span><span class="chip acc">Needs you</span></div>
    <div class="sec">The agent stops until you choose. Nothing else in this project waits on it.</div>
    <div class="pd">${esc(detail)}</div>
    <div class="pa"><button class="btn pri" onclick="K.perm('${id}','Allowed once')">Allow once</button>${session ? `<button class="btn" onclick="K.perm('${id}','Allowed for this session')">Allow for this session</button>` : ''}<button class="btn danger" onclick="K.perm('${id}','Denied')">Deny</button><span class="grow"></span><button class="btn quiet sm">Show diff</button></div></div>`;
}

/* The one chat shown mid-stream. Its text grows on a timer; only this chat's nodes update. */
const STREAM = {pos:0, timer:null, pinned:true, unseen:0, settled:-1, done:false, lastTop:0, jumping:false};
function chatStream(){
  return `
    <div class="msg-u">Read the streaming section of the Orca comparison report and tell me what Kumiko does today, in five lines.</div>
    <div class="msg-a"><div class="who">${ic('chat','s')} Claude Code · opus</div><div class="md">${md("- The host is solid: bounded queues, flow control, nothing dropped.\n- Each text delta is its own event, with no batching on either side.\n- Every event calls `notifyListeners()` on the workbench, so the whole window rebuilds, hidden tabs included.\n- Chat text is plain `SelectableText`; there is no Markdown.\n- Auto-scroll jumps to the end when you are within 80 px of the bottom.")}</div></div>
    <div class="turnline">${ic('check','s')} Turn complete · 22 min ago</div>
    <div class="msg-u">Batch the streamed agent text. One notifier per session, a short batch on the desktop side, and flush before tool and permission events so the order holds. Keep the tests free of timing asserts.</div>
    <div class="msg-a"><div class="who">${ic('chat','s')} Claude Code · opus · fix/stream-batching</div><div class="md">${md("I'll start with how a delta reaches the chat pane today.")}</div></div>
    ${toolCard('Read','packages/desktop/lib/workbench/workbench_controller.dart','done','L1-L240')}
    ${toolCard('Grep','notifyListeners  packages/desktop/lib','done','14 matches')}
    <div class="perm done row">${ic('shield','s')}<span class="sec">Edit</span> <span class="mono">packages/desktop/lib/chat/session_feed.dart</span><span class="grow"></span><span class="chip ok">Allowed for this session · 6 min ago</span></div>
    ${toolCard('Edit','packages/desktop/lib/chat/session_feed.dart','done','+112 −0')}
    ${toolCard('Run','mise exec -- flutter test test/chat','done','86 passed')}
    <div class="msg-a"><div class="who">${ic('chat','s')} Claude Code · opus <span class="chip acc" id="stream-state">streaming</span></div><div class="md" id="stream-settled"></div><div class="md" id="stream-tail"></div></div>`;
}
function streamSplit(t){ // sample only: settled blocks end at the last blank line outside a code fence (the product settles a block only when no later text can change it, D60)
  let idx = -1, fence = false;
  for (let i = 0; i < t.length; i++){
    if (t.startsWith('```', i) && (i === 0 || t[i-1] === '\n')) fence = !fence;
    if (!fence && t[i] === '\n' && t[i+1] === '\n') idx = i;
  }
  return idx;
}
function streamPaint(){
  const tail = document.getElementById('stream-tail'); if (!tail) return;
  const txt = STREAM_TEXT.slice(0, STREAM.pos);
  const cut = streamSplit(txt);
  const done = document.getElementById('stream-settled'); const prev = done.dataset.cut ? +done.dataset.cut : -1;
  if (cut < prev){ done.innerHTML = cut > 0 ? md(txt.slice(0, cut)) : ''; done.dataset.cut = cut; }
  else if (cut > prev){ done.insertAdjacentHTML('beforeend', md(txt.slice(prev > 0 ? prev + 2 : 0, cut))); done.dataset.cut = cut; }
  STREAM.settled = cut;
  tail.innerHTML = md(cut > 0 ? txt.slice(cut+2) : txt).replace(/<\/(p|li|code|h3)>(<\/(ul|ol|pre)>)?$/, m => '<span class="caret"></span>' + m) || '<span class="caret"></span>';
  if (STREAM.done){ tail.querySelectorAll('.caret').forEach(c => c.remove()); const s = document.getElementById('stream-state'); if (s){ s.className = 'chip ok'; s.textContent = 'turn complete'; } }
  const sc = document.getElementById('stream-scroll'); if (!sc) return;
  if (STREAM.pinned){ if (STREAM.jumping) sc.scrollTo({top: sc.scrollHeight, behavior:'smooth'}); else { sc.scrollTop = sc.scrollHeight; STREAM.lastTop = sc.scrollTop; } }
  const j = document.getElementById('jump');
  if (j){ j.classList.toggle('show', !STREAM.pinned); j.querySelector('.n').textContent = STREAM.unseen ? `${STREAM.unseen} new` : ''; }
}
function streamTick(){
  if (STREAM.pos >= STREAM_TEXT.length){ STREAM.done = true; streamPaint(); clearInterval(STREAM.timer); STREAM.timer = null;
    const t = streamTab(); if (t && sessStatus(t, chatsOf(t).find(p => p.id === 'stream')) === 'Streaming'){ setSess(t, 'stream', 'Idle'); K.paint(); } return; }
  const step = 3 + Math.floor(Math.random()*7);
  const before = STREAM_TEXT.slice(0, STREAM.pos).split('\n').length;
  STREAM.pos = Math.min(STREAM_TEXT.length, STREAM.pos + step);
  const after = STREAM_TEXT.slice(0, STREAM.pos).split('\n').length;
  if (!STREAM.pinned && after > before) STREAM.unseen += after - before;
  streamPaint();
}
function streamMount(){
  const sc = document.getElementById('stream-scroll'); if (!sc) return;
  // Any scroll up is the reader's: it pauses following. Reaching the bottom resumes it. While Jump's smooth
  // scroll runs, scrolls down are the page's own and change nothing until it lands.
  sc.addEventListener('scroll', () => {
    const gap = sc.scrollHeight - sc.scrollTop - sc.clientHeight, up = sc.scrollTop < STREAM.lastTop;
    STREAM.lastTop = sc.scrollTop;
    if (STREAM.jumping && !up){ if (gap < 2) STREAM.jumping = false; return; }
    STREAM.jumping = false;
    if (up) STREAM.pinned = false; else if (gap < 2){ STREAM.pinned = true; STREAM.unseen = 0; }
    const j = document.getElementById('jump'); if (j){ j.classList.toggle('show', !STREAM.pinned); j.querySelector('.n').textContent = STREAM.unseen ? `${STREAM.unseen} new` : ''; }
  }, {passive:true});
  STREAM.settled = -2; streamPaint(); STREAM.lastTop = sc.scrollTop;
  if (!STREAM.timer && !STREAM.done) STREAM.timer = setInterval(streamTick, 70);
}
function streamJump(){ STREAM.pinned = true; STREAM.jumping = true; STREAM.unseen = 0; const sc = document.getElementById('stream-scroll'); sc.scrollTo({top: sc.scrollHeight, behavior:'smooth'}); sc.focus({preventScroll:true}); document.getElementById('jump').classList.remove('show'); }
function streamRestart(){ const t = streamTab(); if (t && sessStatus(t, chatsOf(t).find(p => p.id === 'stream')) !== 'Streaming'){ setSess(t, 'stream', 'Streaming'); K.paint(); }
  STREAM.pos = 0; STREAM.done = false; STREAM.pinned = true; STREAM.unseen = 0; STREAM.settled = -2; const s = document.getElementById('stream-state'); if (s){ s.className='chip acc'; s.textContent='streaming'; } if (!STREAM.timer) STREAM.timer = setInterval(streamTick, 70); }

function chatPane(id, key = id, sess = id){
  const live = id === 'stream';
  const rco = String(key).split(':')[0], body = (live ? chatStream() : chatStatic(id)) + REQS.filter(r => r.co === rco && r.sess === sess).map(r => permCard(r.id, r.what.replace(/ in [a-z-]+$/, ''), r.file.replace(' (', '  ('))).join('');
  return `<div class="chat">
    <div class="chat-scroll" ${live ? 'id="stream-scroll" tabindex="-1" data-fk="stream-scroll"' : ''}><div class="chat-col">${body}</div></div>
    ${live ? `<button class="jump" id="jump" onclick="streamJump()">${ic('chevd','s')} Jump to latest <span class="n"></span></button>` : ''}
    <div class="composer"><div class="composer-in"><textarea data-draft="chat:${String(key).includes(':') ? rco + ':' + sess : key}" placeholder="${live ? 'Queue a follow-up. Enter sends after this turn ends' : 'Message the agent. Enter to send, Shift+Enter for a new line'}"></textarea>
      <div class="cbar">${ic('plus','s')}<span>@ file</span><span>/ command</span><span class="grow"></span>${live ? `<button class="btn quiet sm" onclick="streamRestart()">${ic('refresh','s')} Replay stream</button><button class="btn sm">${ic('stop','s')} Stop</button>` : ''}<button class="btn pri sm">Send</button></div></div></div>
  </div>`;
}

/* ---------- terminals and docs ---------- */
const TERM = {
  tests:`<span class="p">PS F:\\Dev\\kumiko-wt\\stream-batching&gt;</span> mise exec -- flutter test test/chat
<span class="m">00:00 +0: loading test/chat/session_feed_test.dart</span>
00:03 +12: session_feed_test.dart: text deltas share one batch
00:03 +13: session_feed_test.dart: a tool call flushes pending text first
00:04 +14: session_feed_test.dart: a permission request flushes pending text first
00:04 +15: chat_pane_test.dart: only the visible session's pane rebuilds
00:05 +16: chat_pane_test.dart: jump to latest appears when the reader scrolls away
<span class="g">00:06 +86: All tests passed!</span>
<span class="p">PS F:\\Dev\\kumiko-wt\\stream-batching&gt;</span> <span class="caret"></span>`,
  pwsh:`<span class="p">PS F:\\Dev\\kumiko-wt\\stream-batching&gt;</span> git status -sb
## fix/stream-batching...origin/fix/stream-batching [ahead 2]
<span class="g"> M</span> packages/desktop/lib/chat/chat_pane.dart
<span class="g">A </span> packages/desktop/lib/chat/session_feed.dart
<span class="g"> M</span> packages/desktop/lib/workbench/workbench_controller.dart
<span class="p">PS F:\\Dev\\kumiko-wt\\stream-batching&gt;</span> `,
  flutter:`<span class="p">PS F:\\Dev\\kumiko-wt\\workspace-git-panel&gt;</span> mise run test:desktop
00:41 +118: test/git/change_list_test.dart: drops a reply for an old head
<span class="m">running…</span>`,
  bgdev:`<span class="p">PS F:\\Dev\\blackgrid&gt;</span> bun run dev
<span class="g">  ready</span> on http://localhost:5179
<span class="m">  hmr update /src/floor/DeckRail.tsx</span>`,
  cargo:`<span class="p">PS F:\\Dev\\correlia&gt;</span> cargo test -p pipeline
   Compiling pipeline v0.9.0
test replay::pages_of_200 ... <span class="g">ok</span>
test replay::stops_on_backpressure ... <span class="g">ok</span>
<span class="m">test replay::resumes_after_restart ... running</span>`,
  'pwsh-kaname':`<span class="p">PS F:\\Dev\\kaname&gt;</span> `,
  'pwsh-myth':`<span class="m">Ended while asleep.</span> <button class="btn sm" data-restart="pwsh-myth" onclick="K.restartTerm('pwsh-myth')">Start shell</button>`,
  'wsl-myth':`<span class="m">Ended while asleep.</span> <button class="btn sm" data-restart="wsl-myth" onclick="K.restartTerm('wsl-myth')">Start shell</button>`,
  'pwsh-home':`<span class="p">PS C:\\Users\\you&gt;</span> `, 'pwsh-scratch':`<span class="p">PS ${esc(SCRATCH_PATH)}&gt;</span> `,
};
const wslPath = p => '/mnt/' + p.replace(/^([A-Za-z]):\\/, (m, d) => d.toLowerCase() + '/').replace(/\\/g, '/');
const termPane = id => `<div class="term">${TERM[id] ?? (id.startsWith('pwsh@') ? `<span class="p">PS ${esc(coPath(id.slice(5)))}&gt;</span> ` : id.startsWith('wsl@') ? `<span class="p">you@wsl:${esc(wslPath(coPath(id.slice(4))))}$</span> ` : '')}</div>`;
const DOCS = {
  design:['design.md · stream-batching', "### Context\n\nEvery text delta calls `notifyListeners()` on the workbench controller, which rebuilds the sidebar, the strip and every tab body.\n\n### Decisions\n\n- One `SessionFeed` per session. Panes listen to their own feed.\n- A 48 ms batch on the desktop, driven by an injected clock.\n- Tool, permission and turn-end events flush the batch first.\n\n### Risks\n\n- Tests must not assert elapsed time (rule 1)."],
  roadmap:['roadmap.md', "### Now: M2 - Daily-driver workbench\n\n1. `codex-app-server-session`\n2. `omp-rpc-transport`\n3. `omp-rpc-permissions-and-tools`\n4. `omp-rpc-history-and-children`\n5. `omp-rpc-qualification`"],
  board:['board.md', "### Board view\n\nColumns keep their own scroll position."],
  scratch:['scratch.md', "### Notes\n\n- Ask Mori for the Lattice contrast table.\n- Ultrawide: try two chats side by side."],
};
const docPane = id => `<div class="doc"><div class="md"><h1>${esc(DOCS[id][0])}</h1>${md(DOCS[id][1])}</div></div>`;

/* ---------- surface: tab strip + panes ---------- */
function kindIcon(k){ return k==='chat' ? 'chat' : k==='term' ? 'term' : k==='doc' ? 'doc' : k==='tasks' ? 'tasks' : 'doc'; }
function tabStrip(co, extraBefore=''){
  const s = SURF[co];
  return `<div class="tabstrip">${extraBefore}${s.tabs.map(t => {
    const st = t.status ? `<span class="st ${t.status==='Done'||t.status==='Saved'?'done':''}">${esc(t.status)}</span>` : '';
    return `<div class="tab ${t.id===s.active?'on':''}"><button class="tab-go" onclick="K.tab('${co}','${t.id}')" title="${esc(t.title)}"${t.id===s.active?' aria-current="true"':''}>${ic(kindIcon(t.kind),'s')}<span class="t">${esc(t.title)}</span>${t.split?ic(t.split==='row'?'splitr':'splitd','s muted'):''}${st}</button><button class="x" title="Close ${esc(t.title)}" onclick="event.stopPropagation();K.closeTab('${co}','${t.id}')">${ic('x','s')}</button></div>`;
  }).join('')}<button class="add" title="New tab" onclick="K.newTab('${co}')">${ic('plus','s')}</button><span class="grow"></span></div>`;
}
function paneBody(p, key){ return p.k==='chat' ? chatPane(p.id, key, p.sess || p.id) : p.k==='term' ? termPane(p.id) : p.k==='doc' ? docPane(p.id) : p.k==='tasks' ? tasksView(p.opts||{}) : ''; }
function paneHead(p, t){
  const label = p.k==='chat' ? `${t.runtime} · ${t.title}` : p.k==='term' ? (p.id==='tests' ? 'pwsh · tests' : 'pwsh') : 'Document';
  return `<div class="pane-h">${ic(p.k==='chat'?'chat':p.k==='term'?'term':'doc','s')}<span>${esc(label)}</span><span class="grow"></span><button class="ibtn" title="Split right">${ic('splitr','s')}</button><button class="ibtn" title="Split down">${ic('splitd','s')}</button><button class="ibtn" title="Close pane">${ic('x','s')}</button></div>`;
}
function surfaceBody(co){
  const s = SURF[co]; const t = s.tabs.find(x => x.id === s.active) || s.tabs[0];
  if (!t) return `<div class="empty">Nothing open here yet.<div style="margin-top:12px"><button class="btn pri sm" onclick="K.newTab('${co}')">${ic('term','s')} New terminal</button></div></div>`;
  if (t.panes.length === 1) return `<div class="panes"><div class="pane focus">${paneBody(t.panes[0], `${co}:${t.id}:0`)}</div></div>`;
  const [a, b] = t.panes;
  const flexA = t.split === 'row' ? 'style="flex:1.5"' : 'style="flex:1.6"';
  return `<div class="panes ${t.split==='col'?'col':''}"><div class="pane ${t.fp === 1 ? '' : 'focus'}" ${flexA}>${paneHead(a,t)}${paneBody(a, `${co}:${t.id}:0`)}</div><div class="grip"></div><div class="pane ${t.fp === 1 ? 'focus' : ''}">${paneHead(b,t)}${paneBody(b, `${co}:${t.id}:1`)}</div></div>`;
}

/* ---------- wake ---------- */
const nOf = (n, w) => `${n} ${w}${n === 1 ? '' : 's'}`, wakeCounts = co => { const tabs = SURF[co].tabs, panes = tabs.flatMap(t => t.panes); return {tabs: tabs.length, terms: panes.filter(p => p.k === 'term' && /Ended while asleep/.test(TERM[p.id] || '')).length, chat: tabs.find(t => chatsOf(t).length)}; }; function wakeView(co){
  const s = SURF[co]; const c = CHECKOUTS[co];
  const w = wakeCounts(co), steps = [[`Layout and ${nOf(w.tabs, 'tab')}`,'Restored from the saved layout'],[w.chat ? `Chat "${esc(w.chat.title)}"` : 'Chats',w.chat ? 'Reattached to its session, which kept running' : 'None open'],[nOf(w.terms, 'terminal'), w.terms ? `Ended during sleep. ${w.terms === 1 ? 'It offers' : 'Each offers'} Start shell` : 'None ended during sleep'],['Git status and checks',`Refreshed: ${nOf(c.st.dirty, 'changed file')}${c.st.checks === 'err' ? `, 1 failing check on ${c.st.pr ? '#' + c.st.pr : esc(c.branch)}` : ''}`]];
  const n = WAKE[co] ?? (K.state.wakeStep || 0);
  return `<div class="tabstrip">${s.tabs.map(t => `<div class="tab ghost-tab">${ic(kindIcon(t.kind),'s')}<span class="t">${esc(t.title)}</span></div>`).join('')}</div>
  <div class="wake"><div class="wake-card">
    <div class="row" style="margin-bottom:8px">${ic('moon')}<span class="muted">Asleep for ${esc(c.asleep)}</span></div>
    <h2>${n >= steps.length ? 'Mythspine is awake' : 'Waking mythspine'}</h2>
    <div class="sec" style="margin-bottom:12px">Kumiko unloaded this project after 30 minutes out of view. No agent was working and every terminal sat at its prompt, so no work was lost. ${n >= steps.length ? '' : 'This takes a moment.'}</div>
    ${steps.map((st,i) => `<div class="wstep">${i < n ? `<span class="ok">${ic('check')}</span>` : i === n ? '<span class="spin"></span>' : `<span class="dot"></span>`}<div><div style="color:var(--text-primary)">${st[0]}</div><div class="muted" style="font-size:12px">${st[1]}</div></div></div>`).join('')}
    <div class="row" style="margin-top:14px"><button class="btn pri" ${n < steps.length ? 'disabled style="opacity:.5"' : ''} onclick="K.finishWake('${co}')">Open project</button><button class="btn quiet" onclick="K.keepAwake('${co}')">${ic('pin','s')} ${(typeof pinned === 'function' ? pinned(co) : CHECKOUTS[co].pinned) ? 'Let it sleep' : 'Keep awake'}</button><span class="grow"></span><span class="muted" style="font-size:11.5px">Settings › Projects › Sleep after 30 min</span></div>
  </div></div>`;
}

/* ---------- right panel ---------- */
const CHANGES = {
  'kumiko-stream':[['A','packages/desktop/lib/chat/session_feed.dart',112,0],['M','packages/desktop/lib/chat/chat_pane.dart',23,41],['M','packages/desktop/lib/workbench/workbench_controller.dart',4,19],['A','packages/desktop/test/chat/session_feed_test.dart',96,0],['M','packages/desktop/lib/chat/markdown_blocks.dart',31,2],['M','openspec/changes/stream-batching/tasks.md',3,3],['M','packages/desktop/pubspec.yaml',1,0]],
  'kumiko-git':[['A','packages/desktop/lib/git/change_list.dart',88,0],['M','packages/desktop/lib/git/git_panel.dart',41,12],['A','packages/desktop/test/git/change_list_test.dart',64,0],['M','packages/host/lib/src/scm/status.dart',9,3],['M','openspec/changes/workspace-git-panel/tasks.md',4,4]],
  'correlia':[['M','src/pipeline/dead_letter.rs',36,8],['M','src/pipeline/queue.rs',12,3],['A','tests/replay.rs',44,0]],
  'mythspine':[['M','src/board/board_view.gd',6,2]],
};
// One sample diff per checkout, for its highlighted file; a checkout without one shows no diff.
const DIFFS = {
  'kumiko-stream':['-48,9 +48,6', ['d','    controller.addListener(_rebuild);'],['a','    feed.addListener(_onFeed);'],['',  '     final entries = feed.entries;'],['d','    if (_nearBottom(80)) _jumpToEnd();'],['a','    if (_pinned) _keepPinned();']],
  'kumiko-git':['-20,6 +20,9', ['',  '  Widget build(BuildContext context) {'],['d','    return ChangeList(files: repo.files);'],['a','    final head = status.head;'],['a','    if (head != _shownHead) return const SizedBox.shrink();'],['a','    return ChangeList(files: status.files);']],
  'correlia':['-12,4 +12,7', ['',  'impl Queue {'],['d','    pub fn push(&mut self, m: Msg) { self.items.push(m); }'],['a','    pub fn push(&mut self, m: Msg) -> Result<(), Full> {'],['a','        if self.items.len() >= self.cap { return Err(Full(m)); }'],['a','        self.items.push(m); Ok(())']],
  'mythspine':['-31,3 +31,4', ['',  'func _on_reopen():'],['d','    scroll = Vector2.ZERO'],['a','    scroll = saved_scroll']],
};
function diffFor(co, f){ const d = DIFFS[co]; if (!d || !f) return `<div class="muted" style="font-size:11.5px;padding:8px 2px">Select a file to see its diff.</div>`; return `<div class="diff"><div class="h">@@ ${esc(f[1].split('/').pop())} ${d[0]} @@</div>${d.slice(1).map(l => `<div${l[0] ? ` class="${l[0]}"` : ''}>${l[0]==='d'?'-':l[0]==='a'?'+':' '}${esc(l[1])}</div>`).join('')}</div>`; }
const TREES = {
  kumiko:['▾ packages','  ▾ desktop','    ▾ lib','      ▸ chat','      ▸ git','      ▸ workbench','      main.dart','    ▸ test','  ▸ domain','  ▸ host','  ▸ host_protocol','▸ openspec','▸ docs','AGENTS.md','mise.toml'],
  'kumiko-stream':['▾ packages','  ▾ desktop','    ▾ lib','      ▾ chat','        chat_pane.dart','        markdown_blocks.dart','        session_feed.dart','      ▸ workbench','    ▾ test','      ▸ chat','  ▸ host','▸ openspec','AGENTS.md'],
  'kumiko-git':['▾ packages','  ▾ desktop','    ▾ lib','      ▾ git','        change_list.dart','        git_panel.dart','    ▾ test','      ▸ git','  ▾ host','    ▸ lib/src/scm','▾ openspec','  ▸ changes/workspace-git-panel','AGENTS.md'],
  blackgrid:['▾ src','  ▾ floor','    deck_rail.ts','    selector.ts','  ▸ board','  main.ts','▸ tests','package.json','README.md'],
  'blackgrid-site':['▾ pages','  index.astro','▸ public','astro.config.mjs','package.json'],
  correlia:['▾ src','  ▾ pipeline','    queue.rs','    dead_letter.rs','  main.rs','▸ tests','Cargo.toml','README.md'],
  kaname:['▾ app','  ▸ accounts','  ▸ invites','▸ migrations','pyproject.toml','README.md'],
  mythspine:['▾ src','  ▸ board','  ▸ story','  main.gd','▸ assets','project.godot','board.md'],
};
// Saved conversations per checkout; live and waiting ones come from the checkout's own chat tabs.
const SAVED = {
  'kumiko':[['OMP history restore','Claude Code','2d'],['Composer keys','Codex','5d']],
  'kumiko-git':[['Git panel: first sketch','Codex','1d']],
  'kumiko-stream':[['Streaming notes','Claude Code','3h']],
  'blackgrid':[['Floor selector at 1280 px','Claude Code','2d']],
  'correlia':[['Queue bounds','Codex','4d']],
  'mythspine':[['Board scroll repro','Codex','1d']],
};
function sessionsOf(co){
  const live = (SURF[co]?.tabs || []).filter(t => chatsOf(t).length).flatMap(t => chatsOf(t).map((p, i, a) => [a.length > 1 ? `${t.title} (${i + 1})` : t.title, t.runtime || 'Claude Code', /wait/i.test(sessStatus(t, p)||'') ? 'waiting' : /run|stream|start/i.test(sessStatus(t, p)||'') ? 'live' : /idle/i.test(sessStatus(t, p)||'') ? 'idle' : 'saved', 'now', `K.tab('${co}','${t.id}')`]));
  return live.concat((SAVED[co] || []).map((s, i) => [s[0], s[1], 'saved', s[2], `K.resume('${co}',${i})`])); // each row opens its chat: a live one's tab, or a saved one resumed
}
function rightPanel(co, tab, opts={}){
  const c = CHECKOUTS[co];
  const tabs = [['changes','git','Changes'],['files','files','Files'],['sessions','hist','Sessions']];
  let body = '';
  if (!c.project && tab !== 'sessions') body = `<div class="empty">Personal has no repository. Files and changes appear when you open a project.</div>`;
  else if (c.git === false && tab === 'changes') body = `<div class="empty">This folder is not a Git repository, so it has no changes, branch or pull request.</div>`;
  else if (tab === 'changes'){
    const list = CHANGES[co] || []; const sel = Math.min(1, list.length - 1);
    body = `<div class="card"><div class="row">${ic('branch','s')}<span class="mono" style="color:var(--text-primary)">${esc(c.branch)}</span><span class="grow"></span>${c.st.ahead?`<span class="chip">↑${c.st.ahead}</span>`:''}</div>
      <div class="row" style="margin-top:6px;font-size:12px">${c.st.pr ? `${ic('pr','s')}<span>#${c.st.pr}</span>${checksChip(c.st.checks)}<span class="grow"></span><button class="btn sm">Open PR</button>` : `${c.st.checks && c.st.checks !== 'none' ? checksChip(c.st.checks) : ''}<span class="muted">No pull request</span>`}</div></div>
      <div class="sect" style="padding-left:2px">Changes <span class="badge dim">${list.length}</span></div>
      ${list.length ? `<div class="flist">${list.map((f,i) => `<div class="frow ${i===sel?'on':''}"><span class="fst ${f[0]==='A'?'ok':'warn'}">${f[0]}</span><span class="fn">${esc(f[1].split('/').pop())}</span><span class="muted mono" style="font-size:10.5px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap" class="grow">${esc(f[1].split('/').slice(-3,-1).join('/'))}</span><span class="grow"></span><span class="ok mono" style="font-size:10.5px">+${f[2]}</span><span class="err mono" style="font-size:10.5px">−${f[3]}</span></div>`).join('')}</div>
      ${diffFor(co, list[sel])}
      <div class="commit"><textarea data-draft="commit:${co}" placeholder="Commit message"></textarea><div class="row" style="margin-top:6px"><button class="btn pri sm">Commit</button><button class="btn sm">Commit and push</button><span class="grow"></span><span class="muted" style="font-size:11px">Nothing runs until you press</span></div></div>` : `<div class="empty" style="padding:24px">Working tree clean</div>`}`;
  } else if (tab === 'files'){
    body = `<div class="tree">${(TREES[co] || ['README.md']).map(l => `<div style="padding-left:${6 + (l.length - l.trimStart().length)*5}px">${ic(l.trim().startsWith('▸')||l.trim().startsWith('▾')?'folder':'doc','s muted')}<span>${esc(l.trim().replace(/^[▸▾] /,''))}</span></div>`).join('')}</div>`;
  } else {
    const ss = sessionsOf(co);
    body = (ss.length ? '' : `<div class="empty" style="padding:24px">No chats in ${esc(coTitle(co))} yet.</div>`) + ss.map(s => `<button class="srow" onclick="${s[4]}">${ic('chat','s muted')}<div class="grow"><div>${esc(s[0])}</div><div class="muted" style="font-size:11.5px">${s[1]} · ${s[3]}</div></div><span class="chip ${s[2]==='live'?'acc':s[2]==='waiting'?'acc':''}">${s[2]}</span></button>`).join('') + `<div class="muted" style="font-size:11.5px;padding:8px 6px">Live and idle chats are running sessions. Saved chats come from each runtime's own history; Kumiko keeps no copy of transcripts.</div>`;
  }
  return `<div class="rp">${opts.head||''}<div class="rp-tabs">${tabs.map(t => `<button class="${t[0]===tab?'on':''}" onclick="K.go({rp:'${t[0]}'})">${ic(t[1],'s')}${t[2]}</button>`).join('')}<span class="grow"></span><button class="ibtn" title="Hide panel" onclick="K.go({rpHidden:true});focusCode('K.go({rpHidden:false})')">${ic('panel','s')}</button></div><div class="rp-body">${body}</div></div>`;
}
function checksChip(c){ return c==='ok' ? `<span class="chip ok">${ic('check','s')} checks passed</span>` : c==='err' ? `<span class="chip err">1 failing</span>` : c==='run' ? `<span class="chip acc">checks running</span>` : `<span class="chip">no checks</span>`; }

/* ---------- tasks view (issues and PRs, contextual) ---------- */
function tasksView(o){
  const T = K.state.tasks; const own = CHECKOUTS[K.state.co]?.git === false ? null : CHECKOUTS[K.state.co]?.project; const narrow = 'scope' in o ? (o.scope ? [].concat(o.scope) : null) : own ? [own] : null; const scope = T.all ? null : narrow; const scopeName = scope ? scope.join(' + ') : 'All projects';
  const pr = T.tab === 'prs';
  let rows = K.state.first ? [] : (pr ? PRS : ISSUES).filter(r => !scope || scope.includes(r.p));
  if (T.state === 'open') rows = rows.filter(r => !r.closed); else if (T.state === 'closed') rows = rows.filter(r => r.closed);
  if (T.who === 'mine') rows = rows.filter(r => pr ? r.by === 'KintsugiBot' : r.mine);
  else if (T.who === 'review') rows = rows.filter(r => pr ? r.rev : r.lab.includes('review'));
  const head = pr ? '<tr><th>ID</th><th>Title / context</th><th>Project</th><th>Checks</th><th>Merge</th><th>Updated</th><th></th></tr>'
                  : '<tr><th>ID</th><th>Title / context</th><th>Project</th><th>State</th><th>Agent</th><th>Updated</th><th></th></tr>';
  const loc = !pr && o.local && T.state !== 'closed' && T.who === 'everyone' ? o.local(scope) : '', gh = K.state.first ? [] : scope && scope.filter(r => CHECKOUTS[PROJECTS.find(p => p.id === r)?.checkouts[0]]?.git !== false), gq = `is:${pr?'pr':'issue'}${T.state==='all'?'':' is:'+T.state}${T.who==='mine'?(pr?' author:@me':' assignee:@me'):T.who==='review'?(pr?' review-requested:@me':' label:review'):''}${gh?gh.map(r=>' repo:'+r).join(''):''}`; const words = (DRAFTS[`applied:tasksq:${K.state.mode}:${gq}`] ?? '').split(/\s+/).filter(w => w).map(w => w.toLowerCase()); rows = rows.filter(r => words.every(w => r.t.toLowerCase().includes(w))); const body = loc + rows.map(r => pr ? `<tr><td class="num">${ic('pr','s')} #${r.n}</td><td><div class="ttl">${esc(r.t)}</div><div class="ctx"><span>${esc(r.by)}</span>${ic('branch','s')}<span class="mono" style="font-size:11px">${esc(r.br)}</span>${r.risk?'<span class="chip ghost">risk:high</span>':''}</div></td><td><span class="chip">${ic('folder','s')}${r.p}</span></td><td>${r.checks[0]==='ok'?`<span class="chip ok">${ic('check','s')} ${r.checks[1]}</span>`:r.checks[0]==='err'?`<span class="chip err">${r.checks[1]}</span>`:`<span class="chip acc">${r.checks[1]}</span>`}</td><td><span class="chip">${ic('git','s')}${r.merge}</span></td><td class="muted">${r.up} ago</td><td style="text-align:right">${actBtn(r)}</td></tr>`
    : `<tr><td class="num">${ic('issue','s')} #${r.n}</td><td><div class="ttl">${esc(r.t)}</div><div class="ctx">${r.lab.map(l => `<span class="chip ghost">${esc(l)}</span>`).join('')}</div></td><td><span class="chip">${ic('folder','s')}${r.p}</span></td><td><span class="chip ${r.state==='In progress'?'acc':r.state==='Review'?'ok':''}">${r.state}</span></td><td class="muted">${esc(r.who)}</td><td class="muted">${r.up} ago</td><td style="text-align:right">${actBtn(r)}</td></tr>`).join('');
  const segF = (k, v, l) => `<button class="${T[k]===v?'on':''}" onclick="K.tasks({${k}:'${v}'})">${l}</button>`;
  return `<div class="tasks">
    <div class="tasks-bar">${o.close?`<button class="ibtn" title="${o.closeTitle || 'Back to the project (Esc)'}" onclick="${o.close}">${ic('x')}</button>`:''}
      <div class="seg">${segF('tab','issues', o.local ? 'Issues and local tasks' : 'Issues')}${segF('tab','prs','Pull requests')}</div>
      ${narrow ? `<button class="btn sm" data-fk="tasks-scope" onclick="K.tasks({all:${!T.all}})">${ic('folder','s')} ${T.all ? 'All projects' : esc(scopeName)} ${ic('chevd','s')}</button>
      ${T.all ? '' : `<button class="btn quiet sm" onclick="K.tasks({all:true});refocus({fk:'tasks-scope'})">Widen to all projects</button>`}` : `<span class="muted row" style="font-size:12px">${ic('folder','s')} All projects</span>`}
      <span class="grow"></span>${gh && !gh.length ? `<span class="muted" style="font-size:11.5px">${o.local ? 'Local tasks from plans' : 'No GitHub repositories yet'}</span>` : `<span class="muted" style="font-size:11.5px">${o.local ? 'GitHub synced 1 min ago · local tasks from plans' : 'GitHub · synced 1 min ago'}</span><button class="ibtn" title="Refresh from GitHub">${ic('refresh','s')}</button>`}
    </div>
    <div class="tasks-bar"><div class="seg">${segF('state','open','Open')}${segF('state','closed','Closed')}${segF('state','all','All')}</div><div class="seg">${segF('who','everyone','Everyone')}${segF('who','mine','Mine')}${segF('who','review','Reviewing')}</div>
      <button class="btn sm">${ic('filter','s')} Filters</button>${gh && !gh.length ? '<span class="muted" style="font-size:12px">No GitHub repository in scope</span>' : `<div class="search">${o.local ? '<span class="mini">GitHub</span>' : ''}${ic('search','s')}${queryInput(gq)}</div>`}</div>
    <div class="tbl-wrap"><table class="tbl"><thead>${head}</thead><tbody>${body || `<tr><td colspan="7" class="empty">Nothing here for ${esc(scopeName)}.</td></tr>`}</tbody></table></div>
    <div class="muted" style="font-size:11.5px;padding:8px 2px 12px">${(typeof o.foot === 'function' ? o.foot(scope) : o.foot) || 'Start opens an agent chat for the item in the project\'s main checkout; the product also offers a new worktree, as the final design shows. Resume returns to the chat that is already working on it.'}</div>
  </div>`;
}
// The query is a draft keyed by mode and by its default, so a repaint keeps typed text and a filter change resets it.
const queryInput = q => `<span class="mono muted" title="Set by the scope, state and author controls" style="white-space:nowrap">${esc(q)}</span><input data-draft="tasksq:${K.state.mode}:${esc(q)}" value="" placeholder="Search titles" aria-label="Search titles" title="Enter searches titles" onkeydown="if (event.key === 'Enter'){ DRAFTS['applied:' + this.dataset.draft] = this.value; K.paint(); }">`;
const itemRef = r => r.p + ':' + (PRS.includes(r) ? 'pr:' : 'issue:') + r.n; function actBtn(r){
  const lt = r.act === 'Resume' && r.co && sessTab(r.co, r.sess), live = !!lt;
  const closed = r.act === 'Resume' && !live ? ' title="Its chat was closed. Start opens a new one."' : '';
  return live ? `<button class="btn sm" onclick="K.openSess('${r.co}','${r.sess}')">Resume ${ic('chev','s')}</button>` : `<button class="btn pri sm"${closed} onclick="K.startTask('${r.p}','','${itemRef(r)}')">Start ${ic('chev','s')}</button>`;
}

/* ---------- agents ---------- */
function agentStateChip(a){ return a.state==='need' ? `<span class="chip acc">Needs you · ${a.needs.length}</span>` : a.state==='run' ? `<span class="chip acc"><span class="dot run" style="width:6px;height:6px"></span> Working</span>` : `<span class="chip">Idle</span>`; }
function needBlock(a, where = 'chat'){ const fk = `nb-${where}-${a.id}`; return `<div class="needs" tabindex="-1" data-fk="${fk}">` + (a.needs.length || !a.asked ? '' : '<div class="muted" style="font-size:11.5px;padding:4px 0">No questions waiting</div>') + a.needs.map(n => `<div class="need"><div class="q">${esc(n.q)}</div><div class="row">${n.a.map((b,j) => `<button class="btn ${j===0?'pri':''} sm" onclick="K.answer('${a.id}','${needId(a, n)}',${j});event.stopPropagation();document.querySelector('[data-fk=${fk}]')?.focus()">${esc(b)}</button>`).join('')}<span class="grow"></span><span class="muted" style="font-size:11px">${n.min}m ago</span></div></div>`).join('') + '</div>'; }
function permRows(a){
  const lv = v => `<span class="lvl"><span class="al ${v==='al'?'on':''}">Allow</span><span class="as ${v==='as'?'on':''}">Ask</span><span class="no ${v==='no'?'on':''}">Never</span></span>`;
  return `<div class="perm-grid">${a.may.map(m => `<div class="pr"><span>${esc(m[0])}</span>${lv(m[1])}</div>`).join('')}</div>`;
}
function whoRows(a){ return `<div class="perm-grid">${a.who.map(w => `<div class="pr" style="grid-template-columns:1fr auto"><span>${esc(w[0])}</span><span class="muted" style="font-size:11.5px">${esc(w[1])}</span></div>`).join('')}</div>`; }
function agentProfile(a, compact){
  return `<div class="row" style="gap:12px;margin-bottom:12px;flex-wrap:wrap"><span class="mark lg">${a.ch}</span><div><div class="display" style="font-size:20px">${a.name}</div><div class="muted">${a.role} · ${a.runtime}</div></div><span class="grow"></span>${agentStateChip(a)}</div>
    ${a.needs.length ? `<div class="sect" style="padding-left:0">Needs you</div>` : ''}${needBlock(a, compact ? 'drawer' : 'profile')}
    <div class="sect" style="padding-left:0">Working on</div><div class="card row">${a.state==='run'?'<span class="dot run"></span>':a.state==='need'?'<span class="dot ask"></span>':'<span class="dot"></span>'}<span>${esc(a.working)}</span><span class="grow"></span><span class="muted">${a.since}</span></div>
    <div class="sect" style="padding-left:0">Wakes up when</div><div class="sec" style="font-size:12.5px">${a.wakes.map(w => `<div style="padding:2px 0">· ${esc(w)}</div>`).join('')}</div>
    <div class="sect" style="padding-left:0">Who can ask it</div>${whoRows(a)}
    <div class="sect" style="padding-left:0">What it may do</div>${permRows(a)}
    <div class="sect" style="padding-left:0">Projects it can reach</div><div class="row" style="flex-wrap:wrap">${a.scope.map(p => `<span class="chip">${ic('folder','s')}${p}</span>`).join('')}</div>`;
}
function agentChat(a, idx = 0, where = 'chat'){
  const ch = a.chats[idx];
  const c = idx > 0 && ch ? `<div class="msg-u">${esc(ch.t)}</div><div class="msg-a"><div class="who"><span class="mark sm">${a.ch}</span> ${a.name}</div><div class="md">${md(ch.last)}</div></div>`
    : a.id==='mori' ? chatStatic('mori-home') + `<div class="msg-u">Review #53 when Codex marks it ready.</div><div class="msg-a"><div class="who"><span class="mark sm">森</span> Mori</div><div class="md">${md("Done. The change list drops stale replies correctly. Two notes: the panel refreshes on every focus change, which is more often than it needs, and the empty state says \"No repo\" where the spec says \"Working tree clean\".")}</div></div>${needBlock(a, where)}`
    : a.id==='kura' ? `<div class="msg-a"><div class="who"><span class="mark sm">蔵</span> Kura · scheduled run</div><div class="md">${md("Nightly audit, 27 Nov.\n\n- **kumiko**: clean.\n- **blackgrid**: clean.\n- **correlia**: 2 advisories, both in dev dependencies.")}</div></div>${toolCard('Run','mise run audit  (kaname)','run','2 of 5')}`
    : `<div class="msg-a"><div class="who"><span class="mark sm">飛</span> Tobi</div><div class="md">${md("Three new issues since 09:00. One looks like a duplicate.")}</div></div>${needBlock(a, where)}`;
  return `<div class="chat"><div class="chat-scroll chat-${a.id}-${Number(idx) || 0} at-${where}"><div class="chat-col">${c}</div></div><div class="composer"><div class="composer-in"><textarea data-draft="agent:${a.id}:${Number(idx) || 0}" placeholder="Ask ${a.name}…"></textarea><div class="cbar"><span>${a.runtime}</span><span class="grow"></span><button class="btn pri sm">Send</button></div></div></div></div>`;
}

/* ---------- planning ---------- */
// Issues closed this cycle, each in its own repository.
const CLOSED = [{n:48,p:'kumiko',t:'OMP history restore and child activity',lab:['M2'],who:'Claude Code'},{n:49,p:'kumiko',t:'Composer keys: Enter sends',lab:['M2'],who:'Codex'},
  {n:141,p:'blackgrid',t:'Selector keeps focus after a drop',lab:['M1'],who:'Claude Code'},{n:84,p:'correlia',t:'Queue length metric',lab:['M1'],who:'Codex'}];
// Outcome and exit criteria exist only for milestones the sample describes.
const MS_DETAIL = {'kumiko:M2':{outcome:'the author uses Kumiko on Windows as the main place for agent work, source control, light editing and review.', passed:1, exit:['Codex and OMP stream replies, show tool activity, handle permissions and Stop','The Git panel follows the selected checkout','Files open in the lightweight editor; Save is explicit','Quick-open and review target the right checkout','Hidden surfaces sleep and wake without stopping work']}};
function planView(pid, sec, opts={}){
  const P = PLANS[pid]; if (!P) return '<div class="empty">No plan</div>';
  const head = `<div class="plan-h"><div><div class="muted" style="font-size:11.5px;text-transform:uppercase;letter-spacing:.06em">${P.cross ? 'Plan across repositories' : 'Plan'}</div><h1>${esc(P.name)}</h1><div class="sub row">${P.repos.map(r => `<span class="chip">${ic('folder','s')}${r}</span>`).join('')}<span>${esc(P.cycle)}</span></div></div><span class="grow"></span>${opts.tabs||''}<button class="btn sm">${ic('plus','s')} New issue</button><button class="btn sm">${ic('plus','s')} New change</button></div>`;
  let b = '';
  const roadmap = `<div class="road" style="grid-template-columns:repeat(${Math.max(P.ms.length,3)},minmax(170px,1fr))">${P.ms.map(m => `<button class="ms ${m.st==='now'?'now':''}" style="display:block;width:100%;text-align:left;font:inherit;color:inherit" onclick="K.go({psec:'milestone',pms:'${m.k}'});document.querySelector('[data-fk=ms-detail]')?.focus()"><div class="row"><span class="k">${m.k}</span><span class="grow"></span><span class="chip ${m.st==='done'?'ok':m.st==='now'?'acc':''}">${m.when}</span></div><div class="n">${esc(m.n)}</div><div class="bar ${m.st==='done'?'ok':''}"><i style="width:${m.pct}%"></i></div></button>`).join('')}</div>`;
  const nowK = P.ms.find(m => m.st === 'now')?.k;
  const msChanges = k => P.changes.filter(c => c.ms === k);
  const changeList = list => `<div class="clist">${list.map((c,i) => { const pct = c.tasks[1] ? Math.round(c.tasks[0]/c.tasks[1]*100) : 0; return `<div class="crow"><span class="num">${i+1}</span><span class="cn">${esc(c.n)}</span><span class="chip ${c.st==='Archived'?'ok':c.st.startsWith('In')?'acc':''}">${c.st}</span><span class="row"><span class="bar" style="width:70px"><i style="width:${pct}%"></i></span><span class="muted mono" style="font-size:11px">${c.tasks[0]}/${c.tasks[1]} tasks</span></span><span class="muted">${esc(c.agent)}</span><span class="muted mono">${c.pr}</span></div>`; }).join('')}</div>`;
  const changes = changeList(P.changes);
  const pIssues = ISSUES.filter(i => P.repos.includes(i.p));
  const cols = ['Backlog','Todo','In progress','Review','Done'];
  const board = `<div class="board">${cols.map(c => { const items = pIssues.filter(i => i.state===c || (c==='Todo' && i.state==='Triage')); const done = c==='Done' ? CLOSED.filter(x => P.repos.includes(x.p) && !items.some(i => i.p === x.p && i.n === x.n)) : []; return `<div class="bcol"><h4>${c}<span class="badge dim">${items.length+done.length}</span></h4>${items.concat(done).map(i => `<div class="bcard"><div>${esc(i.t)}</div><div class="meta"><span class="mono">${i.p}#${i.n}</span>${i.lab.slice(0,1).map(l=>`<span class="chip ghost">${l}</span>`).join('')}<span class="grow"></span>${i.who!=='-'?`<span>${esc(i.who)}</span>`:''}</div></div>`).join('') || '<div class="muted" style="padding:6px 4px;font-size:12px">Empty</div>'}</div>`; }).join('')}</div>`;
  if (sec === 'overview'){
    b = `<h2 class="h">${ic('flag')} Roadmap</h2>${roadmap}<div style="display:grid;grid-template-columns:minmax(0,1.6fr) minmax(280px,1fr);gap:20px"><div><h2 class="h">${ic('layers')} Changes in ${nowK||''}</h2>${changeList(msChanges(nowK))}</div><div><h2 class="h">${ic('cycle')} ${esc(P.cycle)}</h2><div class="card"><dl class="kv"><dt>Issues</dt><dd>${pIssues.filter(i => i.state !== 'Done').length} open, ${pIssues.filter(i => i.state === 'Done').length + CLOSED.filter(x => P.repos.includes(x.p) && !pIssues.some(i => i.p === x.p && i.n === x.n)).length} done</dd><dt>Agents on it</dt><dd>${esc([...new Set(P.changes.filter(c => c.st !== 'Archived' && c.agent && c.agent !== '-').map(c => c.agent))].join(', ') || '-')}</dd><dt>Needs you</dt><dd class="${planNeeds(P) ? 'warn' : ''}">${esc(planNeeds(P) || 'Nothing')}</dd><dt>Next milestone</dt><dd>${esc(P.ms.find(m=>m.st==='next')?.n || '-')}</dd></dl></div>${P.activity ? `<h2 class="h">${ic('agents')} Activity</h2><div class="sec" style="font-size:12.5px;line-height:1.9">${P.activity.map(a => '· ' + esc(a)).join('<br>')}</div>` : ''}</div></div>`;
  } else if (sec === 'roadmap'){
    b = roadmap + `<h2 class="h">${ic('layers')} Timeline</h2>` + timeline(P);
  } else if (sec === 'milestone'){
    const m = P.ms.find(x => x.k === K.state.pms) || P.ms.find(x=>x.st==='now');
    const det = MS_DETAIL[pid + ':' + m.k];
    b = `<div class="row" style="margin-bottom:12px"><button class="btn quiet sm" onclick="K.go({psec:'roadmap'});focusCode(\`K.go({psec:'milestone',pms:'${m.k}'})\`, true)">${ic('chev','s')} Roadmap</button></div><div class="ms now" style="cursor:default;margin-bottom:18px" tabindex="-1" data-fk="ms-detail"><div class="row"><span class="k">${m.k}</span><span class="n" style="margin:0 0 0 8px;font-size:15px">${esc(m.n)}</span><span class="grow"></span><span class="chip acc">${m.when}</span></div>${det ? `<div class="sec" data-outcome style="margin:8px 0">Outcome: ${esc(det.outcome)}</div>` : ''}<div class="bar"><i style="width:${m.pct}%"></i></div></div>${det ? `<h2 class="h">Exit criteria</h2><div class="clist">${det.exit.map((e,i) => `<div class="crow" style="grid-template-columns:28px 1fr 120px"><span>${i<det.passed?`<span class="ok">${ic('check','s')}</span>`:'<span class="dot"></span>'}</span><span>${esc(e)}</span><span class="chip ${i<det.passed?'ok':''}">${i<det.passed?'Passed':'Open'}</span></div>`).join('')}</div>` : `<div class="empty" style="padding:16px">This sample plan has no outcome or exit criteria for ${esc(m.k)}.</div>`}${msChanges(m.k).length ? `<h2 class="h">Changes</h2>${changeList(msChanges(m.k))}` : `<div class="muted" style="margin-top:12px">No changes in this milestone yet.</div>`}`;
  } else if (sec === 'changes'){ b = changes; }
  else if (sec === 'cycle'){ b = board; }
  else if (sec === 'issues'){ b = `<div class="clist">${pIssues.map(i => `<div class="crow" style="grid-template-columns:70px 1fr 110px 120px 80px"><span class="num">#${i.n}</span><span>${esc(i.t)}</span><span class="chip ${i.state==='In progress'?'acc':''}">${i.state}</span><span class="muted">${esc(i.who)}</span><span class="muted">${i.up}</span></div>`).join('')}</div>`; }
  else if (sec === 'tasks'){ return tasksView({}); }
  return `<div class="plan">${head}${b}</div>`;
}
function timeline(P){
  const weeks = ['Nov 3','Nov 10','Nov 17','Nov 24','Dec 1','Dec 8','Dec 15','Dec 22','Dec 29','Jan 5','Jan 12','Jan 19'];
  const bars = P.changes.slice(-7).map((c,i) => ({c, s:Math.min(i+2,9), w: c.st==='Archived'?2:c.st.startsWith('In')?3:2}));
  return `<div class="card tl-scroll" style="padding:0;overflow:auto"><div style="display:grid;grid-template-columns:260px repeat(${weeks.length},minmax(60px,1fr));min-width:960px">
    <div style="padding:8px 12px;border-bottom:1px solid var(--border-subtle)" class="muted">Change</div>${weeks.map((w,i) => `<div class="muted" style="padding:8px 6px;border-bottom:1px solid var(--border-subtle);border-left:1px solid var(--border-subtle);font-size:11px;${i===3?'color:var(--accent)':''}">${w}</div>`).join('')}
    ${bars.map(b => `<div class="mono" style="padding:7px 12px;font-size:11.5px;border-bottom:1px solid var(--border-subtle);overflow:hidden;text-overflow:ellipsis;white-space:nowrap">${esc(b.c.n)}</div><div style="grid-column:span ${weeks.length};position:relative;border-bottom:1px solid var(--border-subtle)"><div style="position:absolute;top:6px;bottom:6px;left:${b.s/weeks.length*100}%;width:${b.w/weeks.length*100}%;border-radius:4px;background:${b.c.st==='Archived'?'var(--ok-soft)':b.c.st.startsWith('In')?'var(--accent-soft)':'var(--surface-selected)'};border:1px solid ${b.c.st.startsWith('In')?'var(--accent)':'var(--border-strong)'}"></div></div>`).join('')}
  </div></div>`;
}

/* ---------- controller ---------- */
const DRAFTS = {}; // composer and query text by field, kept across repaints
let TABSEQ = 0; const tabId = () => 'n' + (++TABSEQ); // unique within a page load, whatever the clock does
const WAKE = {}, SCROLLERS = '.tabstrip,.plan,.tl-scroll,.tbl-wrap,.clist,.chat-scroll,.left-scroll,.agents-over,.rp-body,.rp-plain,.doc,.term,.matrix'; SCROLL_MEM = new Map(), scrollKeys = (S, at, a) => a.map((n, i) => { const c = n.className, k = c + ':' + a.slice(0, i).filter(m => m.className === c).length; const own = S.peek && /\bat-peek\b/.test(c) ? ['drawer', S.peek] : S.mode === 'agents' ? ['agents', S.agent] : S.peek && /\bchat-[a-z]+-\d+\b/.test(c) ? ['drawer', S.peek] : S.mode === 'planning' ? ['planning', S.plan] : ['projects', S.co]; return (own[0] === 'drawer' ? own : /\btabstrip\b/.test(c) ? own : /\b(rp-body|rp-plain)\b/.test(c) ? (S.mode === 'agents' ? own : own.concat(S.rp)) : /\btbl-wrap\b/.test(c) ? [S.mode, S.mode === 'planning' && !S.tasks?.all ? S.plan : '', S.tasks?.all ? 'all' : [].concat((typeof tasksScope === 'function' ? tasksScope(S) : CHECKOUTS[S.co]?.git === false ? null : CHECKOUTS[S.co]?.project) || 'all').join('+'), S.mode === 'planning' ? S.psec : '', S.tasks && [S.tasks.tab, S.tasks.state, S.tasks.who].join(',')] : /\bleft-scroll\b/.test(c) ? [S.mode] : S.mode === 'agents' ? own.concat(S.view, S.achat, S.agent ? '' : S.agentTab) : S.mode === 'planning' ? own.concat(S.psec, S.psec === 'milestone' ? S.pms : '') : own.concat(S.view, at)).join('|') + '|' + k; }); // wake progress by checkout, for pages that wake several at once; scroll offsets remembered by what each view shows (SCROLL_MEM, design.md State & Ownership)
// A control's identity across a repaint: its data-fk, otherwise its handler and text.
const focusKey = n => !n ? null : n.dataset?.fk ? {fk: n.dataset.fk} : n.getAttribute?.('onclick') ? {code: n.getAttribute('onclick'), text: n.textContent} : null;
const tasksBack = code => { focusCode(code); refocus({fk:'tasks-link'}); }, refocus = ae => { if (!ae) return; const all = [...document.querySelectorAll('[onclick]')].filter(n => !n.closest?.('[inert]'));
  const same = ae.fk ? all.filter(n => n.dataset?.fk === ae.fk) : all.filter(n => !n.dataset?.fk && n.getAttribute('onclick') === ae.code);
  (same.find(n => ae.fk || n.textContent === ae.text) || same[0] || (ae.fk && document.querySelector(`[data-fk=${ae.fk}]`)))?.focus({preventScroll:true}); }, focusCode = (code, reveal) => { const all = [...document.querySelectorAll('[onclick]')].filter(n => !n.closest?.('[inert]')), c = [...all.filter(n => n.getAttribute('onclick') === code), ...all.filter(n => n.getAttribute('onclick')?.startsWith(code + ';'))], n = c.find(n => n.offsetParent !== null) || c[0]; n?.focus({preventScroll:true}); if (reveal) n?.scrollIntoView?.({block:'nearest', inline:'nearest'}); };
const K = {
  state:{mode:'projects', co:'kumiko-stream', view:'surface', rp:'changes', rpHidden:false, agent:'mori', plan:'kumiko', psec:'overview', pms:'M2',
         tasks:{tab:'prs', all:false, state:'open', who:'everyone'}, wakeStep:0},
  render:null,
  go(p){ const f = this.pend; if (f && ((p.co && p.co !== f.co) || (p.mode && p.mode !== 'projects') || (p.view && !['surface', 'wake'].includes(p.view)))) this.pend = null; const co = p.co ?? this.state.co, v = p.view ?? this.state.view, gate = (v === 'surface' || (v === 'tasks' && this.noTasksView)) && (p.mode ?? this.state.mode) === 'projects' && CHECKOUTS[co]?.asleep, was = this.state.view; if (gate) p = {...p, view:'wake'}; Object.assign(this.state, p); this.paint(); if (gate && was !== 'wake' && (this.state.wakeStep || 0) < 4) this.wakeRun(co); },
  paint(){
    reqNeeds(); const fields = () => document.querySelectorAll('[data-draft]');
    fields().forEach(t => { DRAFTS[t.dataset.draft] = t.value; }); const sl = [...document.querySelectorAll(SCROLLERS)]; if (this.ps) scrollKeys(this.ps, this.at, sl).forEach((k, i) => SCROLL_MEM.set(k, [sl[i].scrollTop, sl[i].scrollLeft]));
    const focused = document.activeElement?.dataset?.draft;
    const a0 = document.activeElement;
    const caret = focused && a0.selectionStart != null ? [a0.selectionStart, a0.selectionEnd, a0.selectionDirection] : null;
    const ae = focused ? null : focusKey(a0);
    const sc0 = document.getElementById('stream-scroll'); if (sc0) STREAM.readAt = STREAM.pinned && !STREAM.jumping ? null : sc0.scrollTop;
    document.getElementById('app').innerHTML = this.render(this.state);
    fields().forEach(t => { if (DRAFTS[t.dataset.draft] != null) t.value = DRAFTS[t.dataset.draft]; if (focused && t.dataset.draft === focused){ t.focus({preventScroll:true}); if (caret) t.setSelectionRange(...caret); } });
    streamMount(); this.ps = {...this.state, tasks: this.state.tasks && {...this.state.tasks}}; this.at = SURF[this.state.co]?.active; const nl = [...document.querySelectorAll(SCROLLERS)]; scrollKeys(this.ps, this.at, nl).forEach((k, i) => { if (SCROLL_MEM.has(k) && nl[i].id !== 'stream-scroll') [nl[i].scrollTop, nl[i].scrollLeft] = SCROLL_MEM.get(k); });
    const sc1 = (!STREAM.pinned || STREAM.jumping) && STREAM.readAt != null && document.getElementById('stream-scroll'); if (sc1){ sc1.scrollTop = STREAM.readAt; STREAM.lastTop = sc1.scrollTop; if (STREAM.jumping) sc1.scrollTo({top: sc1.scrollHeight, behavior:'smooth'}); }
    refocus(ae);
  },
  tab(co, id){ if (this.pend && (co !== this.pend.co || id !== this.pend.tab)) this.pend = null; SURF[co].active = id; if (this.state.view === 'wake' && this.state.co === co){ this.paint(); return; } this.go({co, view:'surface'}); },
  closeTab(co, id){ const s = SURF[co], gone = s.tabs.find(t => t.id === id), fromStrip = /^(event\.stopPropagation\(\);)?K\.(tab|closeTab)\(/.test(document.activeElement?.getAttribute?.('onclick') || '');
    for (const r of REQS) if (r.co === co && reqTab(r) === gone && !PERM[r.id]) PERM[r.id] = 'Cancelled: its chat closed';
    s.tabs = s.tabs.filter(t => t.id !== id); if (s.active === id) s.active = s.tabs[0]?.id;
    const live = t => t.status === 'Starting' || t.status === 'Running' || t.status === 'Streaming';
    if (gone && live(gone) && !s.tabs.some(live)) CHECKOUTS[co].st.run = 0;
    this.paint(); if (fromStrip) focusCode(s.active ? `K.tab('${co}','${s.active}')` : `K.newTab('${co}')`, true); },
  restartTerm(id){ let at; for (const [co, s] of Object.entries(SURF)) for (const t of s.tabs) for (const p of t.panes) if (p.k === 'term' && p.id === id){ p.id = (id.startsWith('wsl') ? 'wsl@' : 'pwsh@') + co; at = `K.tab('${co}','${t.id}')`; } this.paint(); if (at) focusCode(at); },
  newTab(co){ this.pend = null; const s = SURF[co]; const id = tabId(); s.tabs.push({id, title: 'pwsh', kind:'term', panes:[{k:'term', id: co === 'scratch' ? 'pwsh-scratch' : 'pwsh@' + co}]}); s.active = id; this.paint(); },
  withdrawReq(id, status){ if (PERM[id]) return; PERM[id] = 'Withdrawn by the runtime'; const r = REQS.find(x => x.id === id), t = r && reqTab(r); if (t && status && !openReqs().some(x => x.co === r.co && x.sess === r.sess)) setSess(t, r.sess, status); this.paint(); }, perm(id, v){ if (PERM[id]) return; PERM[id] = v; const r = REQS.find(x => x.id === id); if (r){ const t = reqTab(r); if (t && !openReqs().some(x => x.co === r.co && x.sess === r.sess)) setSess(t, r.sess, 'Running'); } this.paint(); document.querySelector(`[data-fk=perm-${id}]`)?.focus(); },
  answer(aid, nid, j){ const a = agent(aid); const i = a.needs.findIndex(n => needId(a, n) === nid); if (i < 0) return; const n = a.needs[i]; a.needs.splice(i,1); a.asked = 1; const r = n.res ? n.res[j] : ['idle', 'Idle until the next issue']; a.working = r[1]; a.state = a.needs.length ? 'need' : r[0];
    if (r[2]?.close){ const [p, num] = r[2].close, is = ISSUES.find(x => x.p === p && x.n === num); if (is){ is.closed = true; is.state = 'Done'; } }
    this.paint(); this.note(`<b>${esc(a.name)}: ${esc(n.a[j])}.</b> ${esc(r[1])}.`); },
  tasks(p){ Object.assign(this.state.tasks, p); this.paint(); },
  select(co){
    const c = CHECKOUTS[co];
    if (this.state.view === 'tasks' && this.state.mode === 'projects' && co !== this.state.co && c.project && c.project === CHECKOUTS[this.state.co]?.project){ this.go({co}); return; }
    if (c.asleep){ this.state.wakeStep = 0; this.go({co, view:'wake', mode:'projects'}); this.wakeRun(co); return; }
    this.go({co, view:'surface', mode:'projects'});
  },
  modeTo(m){ const asleep = m === 'projects' && CHECKOUTS[this.state.co]?.asleep, was = this.state.view; this.go({mode:m, view: asleep ? 'wake' : 'surface'}); if (asleep && was !== 'wake' && (this.state.wakeStep || 0) < 4) this.wakeRun(this.state.co); },  wakeRun(co){ clearInterval(this.wakeT); const t = this.wakeT = setInterval(() => { if (this.state.view !== 'wake' || this.state.co !== co){ clearInterval(t); return; } this.state.wakeStep++; this.paint(); if (this.state.wakeStep >= 4) clearInterval(t); }, 650); },
  finishWake(co){ delete CHECKOUTS[co].asleep; CHECKOUTS[co].last = 'now'; if (this.state.view === 'wake' && this.state.co === co) this.go({view:'surface'}); else this.paint(); this.focusSess(); },
  keepAwake(co){ const k = CHECKOUTS[co].project || co, on = !CHECKOUTS[co].pinned; Object.entries(CHECKOUTS).forEach(([id, c]) => { if ((c.project || id) === k) c.pinned = on; }); this.paint(); this.note(on ? `<b>Kept awake.</b> ${esc(k)} and its worktrees will not sleep until you unpin it.` : `<b>Unpinned.</b> ${esc(k)} and its worktrees sleep again after 30 minutes out of view.`); },
  openReq(id){ const r = REQS.find(x => x.id === id); if (r) this.openSess(r.co, r.sess); }, openSess(co, sess){ const t = sessTab(co, sess); if (!t) return; t.fp = Math.max(0, t.panes.findIndex(p => p.k === 'chat' && (p.sess || p.id) === sess)); this.openChat(co, t.id); this.pend = {co, sess, tab:t.id, ae: JSON.stringify(focusKey(document.activeElement))}; this.focusSess(); }, focusSess(){ const f = this.pend, S = this.state; if (!f) return; if (S.co !== f.co || SURF[f.co].active !== f.tab || !['surface', 'wake'].includes(S.view)){ this.pend = null; return; } if (S.view === 'wake') return; this.pend = null; const now = focusKey(document.activeElement); if (now && JSON.stringify(now) !== f.ae) return; [...document.querySelectorAll('[data-draft]')].find(n => n.dataset.draft === `chat:${f.co}:${f.sess}`)?.focus({preventScroll:true}); }, openChat(co, tab){ if (SURF[co].tabs.some(t => t.id === tab)) SURF[co].active = tab; if (this.state.view === 'tasks') this.state.view = 'surface'; this.select(co); focusCode(`K.tab('${co}','${SURF[co].active}')`, true); },
  startTask(p, title, ref){ const it = ref && PRS.concat(ISSUES).find(r => itemRef(r) === ref); if (it) title = it.t;
    const pr = PROJECTS.find(x => x.id === p); const co = pr.checkouts[0];
    if (CHECKOUTS[co].asleep){ delete CHECKOUTS[co].asleep; }
    const id = tabId(); SURF[co].tabs.push({id, title, kind:'chat', runtime:'Claude Code', status:'Starting', panes:[{k:'chat', id:'new', sess:co + '/' + id}]}); SURF[co].active = id; if (it){ it.act = 'Resume'; it.co = co; it.sess = co + '/' + id; }
    this.go({co, view:'surface', mode:'projects'}); focusCode(`K.tab('${co}','${id}')`, true);
    this.note(`<b>Started.</b> A new chat tab opened in ${esc(p)}. In the product, Start also offers a fresh worktree.`);
  }, resume(co, i){ const s = SAVED[co].splice(i, 1)[0], id = tabId(); SURF[co].tabs.push({id, title: s[0], kind:'chat', runtime: s[1], status:'Idle', panes:[{k:'chat', id:'new', sess:co + '/' + id}]}); SURF[co].active = id; this.go({co, view:'surface', mode:'projects'}); focusCode(`K.tab('${co}','${id}')`, true); this.note(`<b>Resumed.</b> ${esc(s[0])} reopened in ${esc(coTitle(co))} through ${esc(s[1])}'s own resume.`); },
  note(html){ let n = document.getElementById('note'); if (!n){ n = document.createElement('div'); n.id='note'; n.className='note'; document.body.appendChild(n); } n.inert = !!document.getElementById('dlg'); n.innerHTML = `<button class="close" onclick="this.parentNode.remove()">${ic('x','s')}</button>${html}`; clearTimeout(this._nt); this._nt = setTimeout(() => n.remove(), 5200); },
};
// Fields a deep link may set, each with the values it accepts; anything else in the fragment is ignored.
const oneOf = list => v => list.includes(v) ? v : undefined;
const bool = v => v === 'true' ? true : v === 'false' ? false : undefined;
const agentId = v => v === 'null' ? null : AGENTS.some(a => a.id === v) ? v : undefined;
const FRAGMENT = {mode:oneOf(['projects','agents','planning']), view:oneOf(['surface','tasks']), rp:oneOf(['changes','files','sessions']), rpHidden:bool,
  agent:agentId, peek:agentId, agentTab:oneOf(['needs','perms']), plan:v => Object.hasOwn(PLANS, v) ? v : undefined,
  psec:oneOf(['overview','roadmap','milestone','changes','cycle','issues','tasks']), pms:v => /^[A-Z][0-9]{1,2}$/.test(v) ? v : undefined};
// Reads a fragment without changing anything; `any` is false when it holds no accepted field, `dest` when it names nothing that renders.
K.parse = function(hash){
  const h = new URLSearchParams(hash.replace(/^#/, '')), state = {}, tasks = {};
  for (const [k,v] of h){ const ok = Object.hasOwn(FRAGMENT, k) ? FRAGMENT[k] : (k.startsWith('collapse_') && PROJECTS.some(p => 'collapse_' + p.id === k) ? bool : null); const val = ok ? ok(v) : undefined; if (val !== undefined) state[k] = val; } if (state.pms && !PLANS[state.plan ?? this.state.plan]?.ms.some(m => m.k === state.pms)) delete state.pms;
  const ag = AGENTS.find(a => a.id === ('agent' in state ? state.agent : this.state.agent)), n = Number(h.get('achat'));
  if (ag && h.has('achat') && Number.isInteger(n) && n >= 0 && n < ag.chats.length) state.achat = n;
  if (['prs','issues'].includes(h.get('tab'))) tasks.tab = h.get('tab');
  if (['1','true'].includes(h.get('all'))) tasks.all = true;
  const co = h.has('co') && Object.hasOwn(CHECKOUTS, h.get('co')) ? h.get('co') : undefined;
  const start = PROJECTS.some(p => p.id === h.get('start') && CHECKOUTS[p.checkouts[0]]?.git !== false) ? h.get('start') : undefined;
  const scroll = h.get('scroll') === '1';
  return {state, tasks, co, start, scroll, any: Object.keys(state).length > 0 || Object.keys(tasks).length > 0 || !!co || !!start || scroll, dest: !!co || !!start || (!!state.mode && state.mode !== 'projects') || state.view === 'tasks' || !!state.peek}; // Agents and Planning fields name a destination only with their mode
};
K.init = function(){
  const f = this.parse(location.hash);
  const fm = f.state.mode ?? this.state.mode; for (const [m, ks] of [['agents', ['agent','achat','agentTab']], ['planning', ['plan','psec','pms']]]) if (fm !== m) ks.forEach(k => delete f.state[k]); Object.assign(this.state, f.state); Object.assign(typeof TASKS_BY === 'object' ? TASKS_BY[this.state.mode] : this.state.tasks, f.tasks);
  if (f.co) { this.state.co = f.co; if (CHECKOUTS[f.co].asleep && this.state.mode === 'projects'){ if (this.state.view !== 'tasks' || this.noTasksView) this.state.view = 'wake'; this.paint(); this.wakeRun(f.co); return; } }
  if (f.scroll) { this.paint(); const view = () => [this.state.mode, this.state.co, SURF[this.state.co]?.active].join(), at = view(), shown = sc => sc && !this.state.peek && !sc.closest?.('[inert]'); if (!shown(document.getElementById('stream-scroll'))) return; setTimeout(() => { const sc = document.getElementById('stream-scroll'); if (!shown(sc) || view() !== at) return; STREAM.pinned = false; sc.scrollTop = 0; sc.dispatchEvent(new Event('scroll')); }, 400); return; }
  this.paint();
};
document.addEventListener('keydown', e => {
  if (e.key !== 'Escape') return; if (typeof closeMenu === 'function' && closeMenu(true)) return;
  const dlg = document.getElementById('dlg'); if (dlg){ if (typeof closeDlg === 'function') closeDlg(); else dlg.remove(); return; }
  if (K.state.peek && (K.state.mode !== 'agents' || K.drawerInAgents)){ const id = K.state.peek; K.go({peek:null}); refocus({fk:`mark-${id}`}); return; } if (K.state.mode === 'planning'){ if (K.state.psec === 'tasks'){ K.go({psec:'overview'}); tasksBack("K.go({psec:'tasks',peek:null})"); } }
  else if (K.state.view === 'tasks'){ K.go({view:'surface'}); tasksBack("K.go({view:'tasks',peek:null})"); } // tasksBack: the Tasks link by its focus key, else by its handler
});
