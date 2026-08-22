#!/bin/zsh
set -u
H=$HOME; fail=0
ok() { print "[OK] $1"; }; bad() { print "[FAIL] $1"; fail=1; }; warn() { print "[WARN] $1"; }
for c in node npm omx codex claude; do command -v "$c" >/dev/null 2>&1 && ok "$c available" || warn "$c unavailable in current shell"; done
[[ -f "$H/.config/omx-claude-router/proxy.mjs" ]] && node --check "$H/.config/omx-claude-router/proxy.mjs" >/dev/null 2>&1 && ok "router syntax" || bad "router syntax/missing"
for w in claude-deepseek claude-qwen; do [[ -x "$H/.npm-global/bin/$w" ]] && ok "$w wrapper" || warn "$w wrapper unavailable"; done
if curl -fsS --max-time 5 http://127.0.0.1:4000/health >/tmp/omx-health.$$ 2>/dev/null; then grep -q '"status":"ok"' /tmp/omx-health.$$ && ok "router health" || bad "router health payload"; else bad "router health unavailable"; fi; rm -f /tmp/omx-health.$$
if curl -fsS --max-time 5 http://127.0.0.1:4000/v1/models >/tmp/omx-models.$$ 2>/dev/null; then for x in deepseek qwen gpt; do grep -q "$x" /tmp/omx-models.$$ && ok "model list $x" || bad "model list missing $x"; done; else bad "router models unavailable"; fi; rm -f /tmp/omx-models.$$
[[ -r "$H/.config/omx-claude-router/secrets.env" ]] && ok "router secrets.env" || warn "router secrets.env missing"
launchctl list com.omx-claude-router >/dev/null 2>&1 && ok "router LaunchAgent loaded" || bad "router LaunchAgent not loaded"
if [[ -x "$H/.npm-global/bin/omx" ]]; then "$H/.npm-global/bin/omx" doctor --team >/tmp/omx-doctor.$$ 2>&1 && ok "omx doctor --team" || { bad "omx doctor --team"; tail -20 /tmp/omx-doctor.$$; }; rm -f /tmp/omx-doctor.$$; fi
for f in "$H/.codex/config.toml" "$H/.claude/settings.json" "$H/.config/omx-claude-router/proxy.mjs"; do [[ -f "$f" && ! -f "$f.old" ]] && ! grep -q '/Users/' "$f" && ok "portable $(basename "$f")" || bad "old path/missing $(basename "$f")"; done
print ""
if (( fail )); then print "Verification found failures."; exit 1; else print "Local verification passed. No paid upstream request was sent."; print "Manual smoke test: claude-deepseek -p '只回复：OK'"; fi
