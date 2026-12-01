// Grades a "fresh eyes" answer against a rubric of concept groups. Zero LLM tokens.
// Usage: node tools/comprehension-grade.mjs <answer.json> <spec.json>
// answer.json: {"objective": "...", "where_to_aim": "...", "what_is_the_number": "...", "confidence": 1-5}
// spec.rubric: { "<concept>": ["keyword", ...], ... }  -> every concept needs at least one keyword in the answer.
import fs from 'fs';
const ans = JSON.parse(fs.readFileSync(process.argv[2], 'utf8')), spec = JSON.parse(fs.readFileSync(process.argv[3], 'utf8'));
const text = Object.values(ans).join(' ').toLowerCase();
// Rubric entries are either keyword lists (any must appear) or {field, equals} for multiple-choice answers.
const res = Object.entries(spec.rubric).map(([c, r]) => ({ c, ok: Array.isArray(r) ? r.some(k => new RegExp(`\\b${k}`, 'i').test(text))
  : String(ans[r.field] ?? '').trim().toUpperCase().startsWith(String(r.equals).toUpperCase()) }));
const pass = res.every(r => r.ok);
console.log(`${spec.id} ${pass ? 'PASS' : 'FAIL'} comprehension — ` + res.map(r => `${r.ok ? '✓' : '✗'} ${r.c}`).join(' · ') + ` · confidence ${ans.confidence ?? '?'}`);
process.exit(pass ? 0 : 1);
