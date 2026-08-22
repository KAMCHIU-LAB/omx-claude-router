#!/bin/zsh
set -euo pipefail
ROOT=$(cd "$(dirname "$0")" && pwd)
HOME_DIR=$HOME
SKIP_NPM=0; SKIP_SETUP=0; SKIP_ROUTER=0; LOCAL_PERMS=1
for arg in "$@"; do
  case "$arg" in
    --skip-npm) SKIP_NPM=1;;
    --skip-setup) SKIP_SETUP=1;;
    --skip-router) SKIP_ROUTER=1;;
    --no-local-permissions) LOCAL_PERMS=0;;
    -h|--help) print "./install.sh [--skip-npm] [--skip-setup] [--skip-router] [--no-local-permissions]"; exit 0;;
    *) print -u2 "Unknown option: $arg"; exit 2;;
  esac
done
STAMP=$(date +%Y%m%d-%H%M%S)
BACKUP="$HOME_DIR/.omx-claude-migration-backups/$STAMP"
mkdir -p "$BACKUP"
backup() { local p="$1"; [[ -e "$p" ]] || return 0; local rel=$(print -r -- "$p" | sed "s#^$HOME_DIR/##"); mkdir -p "$BACKUP/$(dirname "$rel")"; cp -R "$p" "$BACKUP/$rel"; }
for p in "$HOME_DIR/.codex" "$HOME_DIR/.claude" "$HOME_DIR/.omx" "$HOME_DIR/.litellm" "$HOME_DIR/.config/omx-claude-router" "$HOME_DIR/Library/LaunchAgents/com.omx-claude-router.plist" "$HOME_DIR/.zshrc"; do backup "$p"; done
command -v node >/dev/null || { print -u2 "Node.js 20+ is required."; exit 1; }
if (( ! SKIP_NPM )); then
  command -v npm >/dev/null || { print -u2 "npm is required."; exit 1; }
  # npmjs.org 在本网络基本不可达(挂起 >300s),必须先切 npmmirror;中断的全局安装会弄坏原生依赖
  npm config set registry "https://registry.npmmirror.com"
  npm config set prefix "$HOME_DIR/.npm-global"
  export PATH="$HOME_DIR/.npm-global/bin:$PATH"
  npm install -g --registry=https://registry.npmmirror.com @openai/codex@0.147.0 @anthropic-ai/claude-code@2.1.239 oh-my-codex@0.19.1
fi
export PATH="$HOME_DIR/.npm-global/bin:$PATH"
if (( ! SKIP_SETUP )) && command -v omx >/dev/null; then omx setup --legacy --mcp none --scope user; fi
NPM_PREFIX=$(npm config get prefix 2>/dev/null || print "$HOME_DIR/.npm-global")
[[ "$NPM_PREFIX" == "undefined" || "$NPM_PREFIX" == "global" ]] && NPM_PREFIX="$HOME_DIR/.npm-global"
NODE_BIN=$(command -v node)
NOTIFY_HOOK="$NPM_PREFIX/lib/node_modules/oh-my-codex/dist/scripts/notify-hook.js"
mkdir -p "$HOME_DIR/.codex" "$HOME_DIR/.claude" "$HOME_DIR/.omx" "$HOME_DIR/.config/omx-claude-router" "$HOME_DIR/Library/LaunchAgents"
render() { local src="$1" dst="$2"; mkdir -p "$(dirname "$dst")"; sed -e "s|__HOME__|$HOME_DIR|g" -e "s|__NPM_PREFIX__|$NPM_PREFIX|g" -e "s|__NODE__|$NODE_BIN|g" -e "s|__NOTIFY_HOOK__|$NOTIFY_HOOK|g" "$src" > "$dst"; }
for f in "$ROOT"/files/codex/*.template; do [[ -f "$f" ]] || continue; render "$f" "$HOME_DIR/.codex/$(basename "$f" .template)"; done
for f in "$ROOT"/files/codex/rules/*.template; do [[ -f "$f" ]] || continue; render "$f" "$HOME_DIR/.codex/rules/$(basename "$f" .template)"; done
for d in agents prompts skills; do [[ -d "$ROOT/files/codex/$d" ]] || continue; mkdir -p "$HOME_DIR/.codex/$d"; cp -R "$ROOT/files/codex/$d/." "$HOME_DIR/.codex/$d/"; done
# MCP/hooks 外挂移除(2026-08-22):omx setup 会重建 hooks.json 并打开 features.hooks;
# 本包模板 config.toml 已不含 hooks 开关,这里清掉 setup 生成的 hooks.json,
# 避免每轮工具调用拉起 node 进程,也没有首次启动的 hooks 信任询问。
rm -f "$HOME_DIR/.codex/hooks.json"
for f in "$ROOT"/files/claude/*.json; do [[ -f "$f" ]] || continue; n=$(basename "$f"); [[ "$n" == settings.local.json && $LOCAL_PERMS -eq 0 ]] && continue; render "$f" "$HOME_DIR/.claude/$n"; done
mkdir -p "$NPM_PREFIX/bin"; for f in "$ROOT"/files/claude/bin/*; do [[ -f "$f" ]] || continue; n=$(basename "$f"); render "$f" "$NPM_PREFIX/bin/$n"; chmod 755 "$NPM_PREFIX/bin/$n"; done
if [[ -d "$ROOT/files/claude/skills" ]]; then mkdir -p "$HOME_DIR/.claude/skills"; cp -R "$ROOT/files/claude/skills/." "$HOME_DIR/.claude/skills/"; fi
# --- Optional: Claude auto-memory / artifacts / plugin marketplace index ---
if [[ -d "$ROOT/files/optional/claude-memory" ]]; then
  MEMDIR="$HOME_DIR/.claude/projects/-Users-$(whoami)/memory"
  mkdir -p "$MEMDIR"; cp -R "$ROOT/files/optional/claude-memory/." "$MEMDIR/"
  print "Restored Claude auto-memory -> $MEMDIR"
fi
if [[ -d "$ROOT/files/optional/claude-artifacts" ]]; then
  mkdir -p "$HOME_DIR/.claude/artifacts"; cp -R "$ROOT/files/optional/claude-artifacts/." "$HOME_DIR/.claude/artifacts/"
  print "Restored Claude artifacts (interview-prep / LTV handbooks)"
fi
if [[ -f "$ROOT/files/optional/known_marketplaces.json.template" ]]; then
  mkdir -p "$HOME_DIR/.claude/plugins"
  render "$ROOT/files/optional/known_marketplaces.json.template" "$HOME_DIR/.claude/plugins/known_marketplaces.json"
fi
render "$ROOT/files/omx/hud-config.json" "$HOME_DIR/.omx/hud-config.json"
render "$ROOT/files/omx/setup-scope.json" "$HOME_DIR/.omx/setup-scope.json"
if (( ! SKIP_ROUTER )); then
  render "$ROOT/files/router/proxy.mjs" "$HOME_DIR/.config/omx-claude-router/proxy.mjs"
  render "$ROOT/files/router/run-router.sh.template" "$HOME_DIR/.config/omx-claude-router/run-router.sh"
  chmod 700 "$HOME_DIR/.config/omx-claude-router/run-router.sh"
  touch "$HOME_DIR/.config/omx-claude-router/proxy.log"; chmod 600 "$HOME_DIR/.config/omx-claude-router/proxy.log"
  SECRETS="$HOME_DIR/.config/omx-claude-router/secrets.env"; : > "$SECRETS"; chmod 600 "$SECRETS"
  write_secret() { local name="$1" value=""; eval "value=\$$name" 2>/dev/null || true; if [[ -z "$value" ]]; then print -n "Enter $name (hidden; blank to skip): "; read -r -s value; print; fi; [[ -n "$value" ]] && print -r -- "export $name=$value" >> "$SECRETS"; }
  print "Keys are entered locally and never printed by this script."
  write_secret DEEPSEEK_API_KEY; write_secret QWEN_API_KEY; write_secret APIROUTER_API_KEY
  print "Optional direct providers (blank is safe):"
  write_secret GEMINI_API_KEY; write_secret OPENAI_API_KEY; write_secret DEEPSEEK_PROXY_API_KEY
fi
if ! grep -q 'omx-claude-migration' "$HOME_DIR/.zshrc" 2>/dev/null; then print "" >> "$HOME_DIR/.zshrc"; cat "$ROOT/shell-snippet.zsh" >> "$HOME_DIR/.zshrc"; fi
if (( ! SKIP_ROUTER )); then
  render "$ROOT/files/launchd/com.omx-claude-router.plist.template" "$HOME_DIR/Library/LaunchAgents/com.omx-claude-router.plist"; chmod 600 "$HOME_DIR/Library/LaunchAgents/com.omx-claude-router.plist"
  launchctl bootout "gui/$(id -u)/com.omx-claude-router" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$HOME_DIR/Library/LaunchAgents/com.omx-claude-router.plist"
  launchctl kickstart -k "gui/$(id -u)/com.omx-claude-router" 2>/dev/null || true
fi
print "Migration install complete. Backup: $BACKUP. Next: source ~/.zshrc && ./verify.sh"
