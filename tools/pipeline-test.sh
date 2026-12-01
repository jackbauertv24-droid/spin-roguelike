#!/usr/bin/env bash
# Self-test for tools/pipeline.mjs using fake shell agents (no LLM quota used).
# Builds a throwaway PIPE_HOME with a bare "remote", runs scenarios, checks the digest. Exit 0 = all pass.
set -u
SRC=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d -t pipeline-test.XXXXXX); trap '[ "${KEEP:-}" ] || rm -rf "$T"' EXIT; export PIPE_HOME=$T PIPE_POLL_MS=500 SESSION_TOKEN_CAP=1000 PIPE_CI=0
git init -q --bare "$T/remote.git"; git clone -q "$T/remote.git" "$T/repo" 2>/dev/null
cd "$T/repo" && git config user.email t@t && git config user.name t && mkdir -p tools tasks reports && cp "$SRC/tools/verify.mjs" "$SRC/tools/pipeline.mjs" tools/
echo "# test" > README.md && touch reports/.keep && git add -A && git commit -q -m init && git branch -M main && git push -q -u origin main
mkdir -p "$T/runs" "$T/wt"
printf '#!/bin/sh\nmkdir -p scratch && printf %s \x27{"status":"done","summary":"ok","claims":[]}\x27 > scratch/result.json\n' > "$T/res.sh"; RES="sh $T/res.sh"
task() { echo "$2" > "tasks/$1.json"; echo "# $1" > "tasks/$1.md"; }
# A: plain success.  B: fails gates first, passes on retry.  C: quota on shell-a -> falls back to shell-b.
task A '{"id":"A","title":"ok","agent":"shell","role":"eng","allowed":["reports/A.md"],"deliverables":["reports/A.md"],"gates":["result-json"],"fallback":null,
 "command":"echo a > reports/A.md; '"$RES"'"}'
task B '{"id":"B","title":"retry","agent":"shell","role":"eng","allowed":["reports/B.md"],"deliverables":["reports/B.md"],"gates":["result-json"],"fallback":null,
 "command":"if [ -f scratch/tried ]; then echo b > reports/B.md; '"$RES"'; else mkdir -p scratch; touch scratch/tried; fi"}'
task C '{"id":"C","title":"quota","agent":"shell-a","role":"eng","fallback":"shell-b","allowed":["reports/C.md"],"deliverables":["reports/C.md"],"gates":["result-json"],
 "command":"if [ \"$PIPE_AGENT\" = shell-a ]; then echo \"error: Individual quota reached. Resets in 0h1m0s.\"; exit 3; fi; echo c > reports/C.md; '"$RES"'"}'
# D: session cap / milestone: role session pre-seeded over the cap and from another milestone.
echo '{"shell:capd":{"id":"shell-session","milestone":"M1","tokens":5000},"shell:des":{"id":"shell-session","milestone":"M1","tokens":10}}' > "$T/runs/sessions.json"
task D '{"id":"D","title":"cap","agent":"shell","role":"capd","session":"resume","milestone":"M1","fallback":null,"allowed":["reports/D.md"],"deliverables":["reports/D.md"],"gates":["result-json"],
 "command":"echo resume=$PIPE_RESUME > reports/D.md; '"$RES"'"}'
task E '{"id":"E","title":"milestone","agent":"shell","role":"des","session":"resume","milestone":"M2","fallback":null,"allowed":["reports/E.md"],"deliverables":["reports/E.md"],"gates":["result-json"],
 "command":"echo resume=$PIPE_RESUME > reports/E.md; '"$RES"'"}'
# Q: QA report with one FAIL -> fix task QF + re-check QR (which passes).
task Q '{"id":"Q","title":"qa","agent":"shell","role":"qa","fallback":null,"deps":["A"],"allowed":["reports/Q.md"],"deliverables":["reports/Q.md"],"gates":["result-json"],
 "qa":{"report":"reports/Q.md","fixAllowed":["reports/QF.md"],"fixGates":["result-json"],
   "fixCommand":"echo fixed > reports/QF.md; '"$RES"'",
   "recheckCommand":"printf \"| item | **PASS** |\\n\" > reports/QR.md; '"$RES"'"},
 "command":"printf \"| a | **PASS** |\\n| b | **FAIL** | button dead |\\n| c | **NOT OBSERVED** |\\n\" > reports/Q.md; '"$RES"'"}'
printf '#!/bin/sh\nmkdir -p scratch && printf %s \x27{"status":"blocked","summary":"no access","claims":[]}\x27 > scratch/result.json\n' > "$T/blocked.sh"
task K '{"id":"K","title":"blocked","agent":"shell","role":"eng","fallback":null,"allowed":["reports/K.md"],"deliverables":["reports/K.md"],"gates":["result-json"],"command":"echo k > reports/K.md; sh '"$T"'/blocked.sh"}'
task V '{"id":"V","title":"qa-cov","agent":"shell","role":"qa","fallback":null,"allowed":["reports/V.md"],"deliverables":["reports/V.md"],"gates":["result-json"],
 "qa":{"report":"reports/V.md","coverageCommand":"printf \"| a | **PASS** |\\n\" > reports/VC.md; '"$RES"'"},
 "command":"printf \"| a | **PASS** |\\n| b | **NOT OBSERVED** |\\n| c | **NOT OBSERVED** |\\n\" > reports/V.md; '"$RES"'"}'
git add tasks && git commit -q -m tasks && git push -q
# L: lock — two runners for the same task at once; one must SKIP.
task L '{"id":"L","title":"lock","agent":"shell","role":"eng","fallback":null,"allowed":["reports/L.md"],"deliverables":["reports/L.md"],"gates":["result-json"],"command":"sleep 3; echo l > reports/L.md; '"$RES"'"}'
git add tasks && git commit -q -m lock && git push -q
node tools/pipeline.mjs run L > /dev/null 2>&1 & sleep 0.5; node tools/pipeline.mjs run L > /dev/null 2>&1; wait
node tools/pipeline.mjs run A B C D E Q K V > /dev/null 2>&1
D="$T/runs/digest.log"; pass=0; fail=0
chk() { if grep -qE "$2" "$D"; then echo "PASS $1"; pass=$((pass+1)); else echo "FAIL $1 (expected /$2/)"; fail=$((fail+1)); fi; }
chk "plain task merges"            ' A MERGED'
chk "gate failure is retried"      ' B RETRY'
chk "retry then merges"            ' B MERGED'
chk "quota detected"               ' C QUOTA shell-a exhausted'
chk "fallback agent used"          ' C QUOTA shell-a out until .* -> using shell-b|C START shell-b'
chk "quota task merges"            ' C MERGED'
chk "session over cap -> fresh"    ' D FRESH shell:capd: session at 5000'
chk "new milestone -> fresh"       ' E FRESH shell:des: new milestone M2'
chk "QA FAIL queues fix+recheck"   ' Q QA-FAIL 1 item\(s\) -> queued QF, QR'
chk "QA coverage logged"           ' Q COVERAGE 1 item'
chk "fix task merges"              ' QF MERGED'
chk "re-check merges"              ' QR MERGED'
chk "duplicate runner skipped"     ' L SKIP already running'
chk "locked task still merges"     ' L MERGED'
chk "agent blocked -> escalate"    ' K ESCALATE agent reported blocked: no access'
chk "low coverage queues re-check" ' V QA-COVERAGE 2/3 not observed -> queued VC'
chk "coverage re-check merges"     ' VC MERGED'
grep -q 'resume=$' "$T/repo/reports/D.md" 2>/dev/null || (cd "$T/repo" && git pull -q && grep -q 'resume=$' reports/D.md) && { echo "PASS capped session not resumed"; pass=$((pass+1)); } || { echo "FAIL capped session was resumed"; fail=$((fail+1)); }
echo "pipeline self-test: $pass passed, $fail failed  (workdir $T)"
[ $fail -eq 0 ]
