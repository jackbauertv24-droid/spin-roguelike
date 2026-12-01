#!/usr/bin/env bash
# Fails if tracked files contain secrets or host/setup details that must not be public.
# Usage: tools/check-public.sh            (scan all tracked files)
#        tools/check-public.sh --staged   (scan staged changes)
set -u
if [ "${1:-}" = "--staged" ]; then
  content() { git diff --cached -U0 --no-color -- . ':(exclude)tools/check-public.sh' ':(exclude)tools/verify.mjs' | grep -E '^\+' | grep -vE '^\+\+\+'; }
else
  content() { git ls-files -z | xargs -0 grep -nHI -E '.' 2>/dev/null | grep -vE '^tools/(check-public.sh|verify.mjs):'; }
fi
patterns=(
  '/config/'                      # host paths
  '/tmp/[A-Za-z]'                 # tmp tool locations
  '/home/[a-z]'  '/root/'
  '\b([0-9]{1,3}\.){3}[0-9]{1,3}\b'   # IPv4 addresses
  '[A-Za-z0-9._%+-]+@(gmail|outlook|hotmail|yahoo|proton)\.'  # personal emails
  'sk-[A-Za-z0-9]{16,}'  'ghp_[A-Za-z0-9]{20,}'  'github_pat_'  'AIza[0-9A-Za-z_-]{20,}'
  'BEGIN [A-Z ]*PRIVATE KEY'
  '(api[_-]?key|secret|password|token)[\"'"'"' ]*[:=][\"'"'"' ]*[A-Za-z0-9/_+-]{12,}'
  'tencent-coding-plan|tailscale|\.gemini/|\.codex/|opencode/auth'
)
fail=0
for p in "${patterns[@]}"; do
  hits=$(content | grep -iE -- "$p" | grep -vE '127\.0\.0\.1|0\.0\.0\.0' || true)
  # allow version numbers like 4.7.2.0 in Godot files
  hits=$(echo "$hits" | grep -vE 'config_version|version=' || true)
  if [ -n "$hits" ]; then echo "BLOCKED by pattern: $p"; echo "$hits" | head -5; fail=1; fi
done
[ $fail -eq 0 ] && echo "check-public: clean"
exit $fail
