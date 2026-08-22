# 迁移到新 Mac 手册

目标:把本仓库的整套配置(本地路由 + omx/codex + Claude Code)完整装到另一台 Mac,不需要任何官方 OAuth 登录。

## 快速开始

```bash
cd ~/omx-claude-router        # 克隆或解压本仓库后的目录
./install.sh
source ~/.zshrc
./verify.sh
```

`install.sh` 会:备份目标机已有配置 → 设置 npm(npmmirror + prefix)→ 锁定版本安装三个全局包 →
渲染可移植路径 → 恢复 codex/claude/omx 配置 → 隐藏输入 API Key →
生成 127.0.0.1:4000 路由器 → 注册 LaunchAgent(`com.omx-claude-router`)。

## 选项

```bash
./install.sh --skip-npm
./install.sh --skip-npm --skip-router
./install.sh --no-local-permissions   # 不装 settings.local.json(Claude Code 权限白名单)
```

## 环境要求

- macOS + zsh + Node 20+(建议 24)。先 `brew install node`,再跑 install.sh(registry 会自动切 npmmirror,直连 npmjs 在此网络环境会挂起)
- 版本锁定:codex 0.147.0、claude-code 2.1.239、oh-my-codex 0.19.1

## 需要的 API Key(新机安装时隐藏输入;值从旧机抄,不要写进任何文件)

| Key | 旧机位置(示例) |
|---|---|
| DEEPSEEK_API_KEY | `~/.zshrc` 或旧机 launchd plist |
| QWEN_API_KEY | 旧机 launchd plist(旧版)或 `~/.zshrc` |
| APIROUTER_API_KEY | `~/.zshrc` 或旧机 launchd plist |

可选:GEMINI_API_KEY / OPENAI_API_KEY(留空安全)。DEEPSEEK_PROXY_API_KEY 用默认 `sk-proxy-local` 即可(shell-snippet 已写入)。

## 首次运行注意

1. MCP 与 hooks 已全部移除:install.sh 在 omx setup 之后会删掉其重建的 `~/.codex/hooks.json`,
   配置模板已关闭 `features.hooks`——不会有 hooks 信任询问,也没有每轮工具调用的钩子开销
2. Claude Code 首次启动若报 "native binary not installed":wrapper 会自动自愈(内部走 npm 补装),稍等重试即可
3. 无需任何官方 OAuth 登录:Claude Code 走 `CLAUDE_CODE_OAUTH_DISABLED` + API key;codex 走自定义 provider
4. 遇到 502:检查 `NO_PROXY` 是否含 `127.0.0.1,localhost,::1`(shell-snippet 已写入 ~/.zshrc)
5. 模型切换:codex 用 `codex -m deepseek-v4-pro` / `-m gpt-5.5`;claude 用 `/model` 或 `--model`。当前默认 `gpt-5.6-luna`

## 维护命令

- 状态:`curl http://127.0.0.1:4000/health`、`launchctl list com.omx-claude-router`
- 改 proxy.mjs 后重启:`launchctl kickstart -k gui/$(id -u)/com.omx-claude-router`
- 日志:`tail -f ~/.config/omx-claude-router/proxy.log`
- 改密钥:编辑 `~/.config/omx-claude-router/secrets.env` 后重启路由

## 设计取舍(与旧版差异)

- 路由目录统一为 `~/.config/omx-claude-router/`,密钥外置 secrets.env,launchd plist 不内嵌任何 key
- launchd label 使用通用名 `com.omx-claude-router`(不含用户名)
- 不再全局导出 DEEPSEEK_API_KEY / APIROUTER_API_KEY(由 run-router.sh source secrets.env)
- MCP/hooks 外挂全移除:hooks.json 不安装、`features.hooks` 关闭、`omx setup` 带 `--mcp none`
- 剔除 marketplace 本地源路径(新机首次运行自动重建官方 bundled marketplace)

中文引导词见 [PROMPT-迁移.md](PROMPT-迁移.md)。
