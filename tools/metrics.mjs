// Summarise agent runs: wall time, exit, tokens, session id, deliverable present.
// Usage: node tools/metrics.mjs <runs-dir>   (each task folder holds run.meta + agent logs)
import fs from 'fs'; import path from 'path';
const root = process.argv[2];
const secs = t => { const [h, m, s] = t.split(':').map(Number); return h * 3600 + m * 60 + s; };
const rows = [];
function scan(dir, task) {
  const meta = path.join(dir, 'run.meta');
  if (!fs.existsSync(meta)) return;
  const m = fs.readFileSync(meta, 'utf8');
  const start = (m.match(/start (\d+:\d+:\d+)/) || [])[1], end = (m.match(/end (\d+:\d+:\d+)/) || [])[1];
  const exit = (m.match(/exit (\d+)/) || [])[1];
  let wall = start && end ? secs(end) - secs(start) : null; if (wall !== null && wall < 0) wall += 86400;
  let agent = '?', tokens = null, session = null, note = '';
  const f = n => path.join(dir, n);
  if (fs.existsSync(f('run.log'))) {               // codex
    agent = 'codex'; const log = fs.readFileSync(f('run.log'), 'utf8');
    const t = [...log.matchAll(/tokens used\s*\n\s*([\d,]+)/g)].pop(); if (t) tokens = +t[1].replace(/,/g, '');
    session = (log.match(/session id: (\S+)/) || [])[1];
  } else if (fs.existsSync(f('run.json')) && fs.statSync(f('run.json')).size) {   // agy
    agent = 'agy'; try { const j = JSON.parse(fs.readFileSync(f('run.json'), 'utf8'));
      tokens = j.usage?.total_tokens ?? null; session = j.conversation_id;
      if (j.usage?.cache_read_tokens) note = `cache_read ${j.usage.cache_read_tokens}`; } catch { note = 'unparsable'; }
  } else if (fs.existsSync(f('run.jsonl'))) {     // opencode
    agent = 'opencode'; let tot = 0, reasons = [];
    for (const l of fs.readFileSync(f('run.jsonl'), 'utf8').split('\n')) { try { const e = JSON.parse(l);
      if (e.type === 'step_finish') { tot += e.part.tokens.total; reasons.push(e.part.reason); }
      session ??= e.sessionID; } catch {} }
    tokens = tot; if (reasons.includes('length')) note = 'hit output length';
  }
  rows.push({ task, agent, start, wall_min: wall === null ? '' : (wall / 60).toFixed(1), exit: exit ?? '', tokens: tokens ?? '', session: session ?? '', note });
}
for (const d of fs.readdirSync(root).sort()) {
  const p = path.join(root, d); if (!fs.statSync(p).isDirectory()) continue;
  scan(p, d); scan(path.join(p, 'out'), d); for (const s of ['try3']) scan(path.join(p, s), `${d}/${s}`);
}
console.log('| Task | Agent | Start | Wall (min) | Exit | Tokens | Notes |\n|---|---|---|---|---|---|---|');
for (const r of rows) console.log(`| ${r.task} | ${r.agent} | ${r.start} | ${r.wall_min} | ${r.exit} | ${r.tokens} | ${r.note} |`);
if (process.argv.includes('--sessions')) for (const r of rows) console.error(`${r.task}\t${r.agent}\t${r.session}`);
