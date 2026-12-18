// Inlines the shared kit into each direction so every mockup is one self-contained file.
// Run from anywhere: node design/ux-pass-2026-11/_src/build.mjs
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const src = dirname(fileURLToPath(import.meta.url));
const out = join(src, '..');
const css = readFileSync(join(src, 'kit.css'), 'utf8');
const js = readFileSync(join(src, 'kit.js'), 'utf8');
const targets = { 'a.html': 'a-titlebar-switch.html', 'b.html': 'b-left-rail.html', 'c.html': 'c-pane-switch.html', 'final.html': 'final.html', 'project-surfaces.html': 'project-surfaces.html', 'index.html': 'index.html' };
// Pages that show more states of the final design take its styles from final.html, so the two cannot drift apart.
const finalCss = readFileSync(join(src, 'final.html'), 'utf8').split('/*@include kit.css*/')[1].split('</style>')[0];

// Every page inlines the shared styles, and every page but the index the shared script; a missing marker stops the build.
for (const [from, to] of Object.entries(targets)) {
  const tpl = readFileSync(join(src, from), 'utf8');
  for (const marker of ['/*@include kit.css*/', ...(from === 'index.html' ? [] : ['//@include kit.js'])])
    if (tpl.split(marker).length !== 2) { console.error(`${from}: expected one ${marker}`); process.exit(1); }
  const html = tpl
    .replace('/*@include kit.css*/', () => css)
    .replace('/*@include final.css*/', () => finalCss)
    .replace('//@include kit.js', () => js);
  writeFileSync(join(out, to), html);
  console.log('wrote', to);
}
