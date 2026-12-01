// Rules-based task pipeline: worktree -> brief -> agent -> gates -> (retry once) -> commit+merge+push -> digest.
// Zero LLM tokens for the coordinator. Usage:
//   node tools/pipeline.mjs run <T..> [<T..> ...]   run tasks; each starts when its deps are merged (parallel where possible)
// Paths: tasks/<id>.json (spec), tasks/<id>.md (brief). Private host settings come from env (see WORKFLOW.md):
//   PIPE_HOME (folder holding repo/, wt/, runs/), GODOT_BIN, OPENCODE_MODEL, BRIEF_PRIVATE_NOTE.
import fs from 'fs'; import path from 'path'; import { execSync, spawn } from 'child_process';
const HOME = process.env.PIPE_HOME; if (!HOME) { console.error('PIPE_HOME not set'); process.exit(2); }
const REPO = path.join(HOME, 'repo'), WT = path.join(HOME, 'wt'), RUNS = path.join(HOME, 'runs');
const STATE = path.join(RUNS, 'state.json'), DIGEST = path.join(RUNS, 'digest.log'), SESS = path.join(RUNS, 'sessions.json');
const sh = (c, cwd = REPO) => execSync(c, { cwd, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim();
const rd = (f, d) => fs.existsSync(f) ? JSON.parse(fs.readFileSync(f, 'utf8')) : d;
const wr = (f, v) => fs.writeFileSync(f, JSON.stringify(v, null, 2));
const now = () => new Date().toTimeString().slice(0, 8);
const log = m => { const line = `${new Date().toISOString().slice(0, 10)} ${now()} ${m}`; fs.appendFileSync(DIGEST, line + '\n'); console.log(line); };
const state = () => rd(STATE, {}); const setState = (id, s) => { const st = state(); st[id] = { ...(st[id] || {}), ...s, at: new Date().toISOString() }; wr(STATE, st); };
const sleep = ms => new Promise(r => setTimeout(r, ms));
let mergeLock = Promise.resolve();

function brief(spec, wt, extra = '') {
  const own = fs.readFileSync(path.join(REPO, 'tasks', spec.id + '.md'), 'utf8');
  return `${own}

## Pipeline rules (apply to every task)
- Work only inside your current directory (a git worktree). Change only these paths: ${spec.allowed.join(', ')}. Scratch files go in scratch/ (never committed).
- Deliverables that must exist: ${spec.deliverables.join(', ')}.
- No git commit/push or other git changes, no installs, no system-wide commands, no searching outside this folder.
- Public repo: never write absolute paths, hostnames, IPs, account names or secrets into committed files.
- Automatic gates will check your work: ${['deliverables', 'allowed-paths', 'public-content', ...(spec.gates || [])].join(', ')}. Make sure they pass.
- Finish by writing scratch/result.json: {"status":"done"|"blocked","summary":"<2 sentences>","claims":[{"claim":"...","evidence":"<command or file that proves it>"}],"open_issues":["..."]}.
${process.env.BRIEF_PRIVATE_NOTE ? '- ' + process.env.BRIEF_PRIVATE_NOTE : ''}
${extra}`;
}

function runAgent(spec, wt, runDir, prompt, resumeId) {
  fs.mkdirSync(runDir, { recursive: true });
  fs.appendFileSync(path.join(runDir, 'run.meta'), `start ${now()}${resumeId ? ' resume ' + resumeId : ''}\n`);
  let cmd, args;
  if (spec.agent === 'codex') { cmd = 'codex'; args = resumeId
      ? ['exec', 'resume', resumeId, '--dangerously-bypass-approvals-and-sandbox', '--skip-git-repo-check', '-o', path.join(runDir, 'last-message.txt'), prompt]
      : ['exec', '--skip-git-repo-check', '-C', wt, '--dangerously-bypass-approvals-and-sandbox', '-c', 'tools.web_search=true', '-o', path.join(runDir, 'last-message.txt'), prompt]; }
  else if (spec.agent === 'agy') { cmd = 'agy'; args = ['-p', prompt, '--add-dir', wt, '--mode', 'accept-edits', '--output-format', 'json', ...(resumeId ? ['--conversation', resumeId] : [])]; }
  else throw new Error('unsupported agent ' + spec.agent);
  return new Promise(res => {
    const outName = spec.agent === 'codex' ? 'run.log' : 'run.json';
    const out = fs.openSync(path.join(runDir, outName), 'a'), err = fs.openSync(path.join(runDir, 'run.err'), 'a');
    const p = spawn('timeout', ['2700', cmd, ...args], { cwd: wt, stdio: ['ignore', out, spec.agent === 'codex' ? out : err] });
    p.on('exit', code => { fs.appendFileSync(path.join(runDir, 'run.meta'), `exit ${code} end ${now()}\n`); res(code); });
  });
}
function sessionOf(spec, runDir) {
  try { if (spec.agent === 'codex') return (fs.readFileSync(path.join(runDir, 'run.log'), 'utf8').match(/session id: (\S+)/) || [])[1];
    if (spec.agent === 'agy') { const j = fs.readFileSync(path.join(runDir, 'run.json'), 'utf8').trim().split('\n').pop(); return JSON.parse(j).conversation_id; } } catch {}
  return null;
}
function quotaHit(runDir) { for (const f of ['run.err', 'run.json', 'run.log']) { const p = path.join(runDir, f);
  if (fs.existsSync(p) && /RESOURCE_EXHAUSTED|quota reached|usage limit|rate limit reached/i.test(fs.readFileSync(p, 'utf8').slice(-4000))) return true; } return false; }
function verify(spec, wt, runDir) {
  try { return { pass: true, digest: sh(`node tools/verify.mjs tasks/${spec.id}.json ${wt} --base main --run-dir ${runDir}`) }; }
  catch (e) { return { pass: false, digest: (e.stdout || String(e)).trim() }; }
}

async function runTask(id) {
  const spec = rd(path.join(REPO, 'tasks', id + '.json'));
  for (const d of spec.deps || []) while (state()[d]?.status !== 'merged') { if (state()[d]?.status === 'escalated') { setState(id, { status: 'blocked' }); log(`${id} BLOCKED (dep ${d} escalated)`); return; } await sleep(15000); }
  const wt = path.join(WT, `${id}-${spec.agent}`), runDir = path.join(RUNS, id), branch = `t-${id.toLowerCase()}`;
  if (!fs.existsSync(wt)) sh(`git worktree add -q -b ${branch} ${wt} main`);
  fs.mkdirSync(path.join(wt, 'scratch'), { recursive: true });
  fs.writeFileSync(path.join(wt, 'scratch/brief.md'), brief(spec, wt));
  const sessions = rd(SESS, {}); const role = `${spec.agent}:${spec.role}`;
  const resume = spec.session === 'resume' ? sessions[role] : null;
  setState(id, { status: 'running', agent: spec.agent, role: spec.role, resume: !!resume }); log(`${id} START ${role}${resume ? ' (resumed session)' : ''}`);
  await runAgent(spec, wt, runDir, `Read scratch/brief.md in ${wt} and follow it exactly. Work only inside ${wt}.`, resume);
  if (quotaHit(runDir) && spec.fallback) { log(`${id} QUOTA ${spec.agent} exhausted -> fallback ${spec.fallback}`);
    spec.agent = spec.fallback; spec.session = 'fresh'; fs.writeFileSync(path.join(wt, 'scratch/brief.md'), brief(spec, wt));
    await runAgent(spec, wt, runDir, `Read scratch/brief.md in ${wt} and follow it exactly. Work only inside ${wt}.`, null); }
  const role2 = `${spec.agent}:${spec.role}`;
  let sid = sessionOf(spec, runDir) || resume; if (sid) { const s = rd(SESS, {}); s[role2] = sid; wr(SESS, s); }
  let v = verify(spec, wt, runDir);
  if (!v.pass && quotaHit(runDir)) { setState(id, { status: 'escalated' }); log(`${id} ESCALATE quota exhausted for ${spec.agent} and no fallback`); return; }
  if (!v.pass && sid) { log(`${id} RETRY ${v.digest}`);
    await runAgent(spec, wt, runDir, `The automatic gates FAILED for your task:\n${v.digest}\nFix exactly these problems in ${wt} (see scratch/verify.json for details), keep everything else, then update scratch/result.json.`, sid);
    v = verify(spec, wt, runDir); }
  if (!v.pass) { setState(id, { status: 'escalated' }); log(`${id} ESCALATE ${v.digest}`); return; }
  await (mergeLock = mergeLock.then(() => {
    sh(`git add -A -- ${spec.allowed.map(a => `':(glob)${a}'`).join(' ')}`, wt);
    const summary = (() => { try { return rd(path.join(wt, 'scratch/result.json')).summary; } catch { return ''; } })();
    sh(`git commit -q -m ${JSON.stringify(`${id} (${spec.agent}, ${spec.role}): ${spec.title || ''}\n\n${summary}\n\nGates: ${v.digest}\n\nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`)}`, wt);
    sh(`git merge -q --no-ff ${branch} -m ${JSON.stringify(`Merge ${id}: ${spec.title || ''} (pipeline, gates passed)\n\nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`)}`);
    sh('git push -q'); sh(`git worktree remove --force ${wt}`); sh(`git branch -q -d ${branch}`);
  }));
  setState(id, { status: 'merged' }); log(`${id} MERGED ${v.digest}`);
}

const [cmd, ...ids] = process.argv.slice(2);
if (cmd === 'run') { await Promise.all(ids.map(id => runTask(id).catch(e => { setState(id, { status: 'escalated' }); log(`${id} ERROR ${String(e.message).split('\n')[0]}`); }))); }
else console.log('usage: node tools/pipeline.mjs run <task-id>...');
