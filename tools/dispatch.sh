#!/usr/bin/env bash
# dispatch.sh <agent> <workdir> <outdir-relative> <prompt>
# Runs one agent non-interactively in <workdir>, logs into <workdir>/<outdir>.
# Private settings (e.g. OPENCODE_MODEL) come from tools/agents.env.private, which is never committed.
[ -f "$(dirname "$0")/agents.env.private" ] && . "$(dirname "$0")/agents.env.private"
set -u
agent=$1; wd=$2; out=$3; prompt=$4
cd "$wd" || exit 1
mkdir -p "$out"
echo "start $(date +%T)" > "$out/run.meta"
case $agent in
  codex)    timeout 2700 codex exec --skip-git-repo-check -C "$wd" --dangerously-bypass-approvals-and-sandbox \
              -c tools.web_search=true -o "$out/last-message.txt" "$prompt" > "$out/run.log" 2>&1 ;;
  agy)      timeout 2700 agy -p "$prompt" --add-dir "$wd" --mode accept-edits --output-format json \
              > "$out/run.json" 2> "$out/run.err" ;;
  opencode) timeout 2700 opencode run --dir "$wd" -m "${OPENCODE_MODEL:?set OPENCODE_MODEL in private env}" ${OPENCODE_VARIANT:+--variant "$OPENCODE_VARIANT"} --auto --format json \
              "$prompt" > "$out/run.jsonl" 2> "$out/run.err" ;;
  *) echo "unknown agent $agent" >> "$out/run.meta"; exit 2 ;;
esac
echo "exit $? end $(date +%T)" >> "$out/run.meta"
