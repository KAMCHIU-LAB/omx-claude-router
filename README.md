# OMX + Claude Code 本地多模型路由

[English](README.en.md) · **简体中文**

> **omx-claude-router** — A zero-config local LLM router at `127.0.0.1:4000` for macOS: route DeepSeek / Qwen / GPT through one entry, shared by oh-my-codex and Claude Code, managed by launchd, installed and migrated with one command.

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Node.js 20+](https://img.shields.io/badge/node-20%2B-green.svg)](#环境要求)
[![Platform: macOS](https://img.shields.io/badge/platform-macOS-lightgrey.svg)](#环境要求)
[![Top: claude-code](https://img.shields.io/badge/topics-claude--code%20%7C%20codex%20%7C%20llm--router-9cf.svg)](#)

一个 **127.0.0.1:4000 的本地 LLM 路由器** + **oh-my-codex / Claude Code 双客户端配置包**:按模型前缀自动分流 `deepseek-*` → DeepSeek 官方、`qwen*` → 阿里云百炼、`gpt-*` → 聚合代理,同时兼容 `/v1/messages`(Anthropic 协议)与 `/v1/responses`(OpenAI 协议),launchd 托管开机自启。`./install.sh` 一键装好全部配置,`./verify.sh` 一键体检,换新 Mac 直接用 `docs/MIGRATION.md` 流程迁移。

## ✨ 特性

- **一个入口,三家模型**:omx(codex CLI)与 Claude Code 共享同一个本地路由器,按模型名前缀分流,不用改客户端
- **双协议**:Anthropic `/v1/messages` + OpenAI `/v1/responses`,Claude Code 和 codex 各走各的
- **launchd 托管**:KeepAlive + RunAtLoad,崩溃自动拉起,日志落 `~/.config/omx-claude-router/proxy.log`
- **密钥外置**:全部 key 只存在于 `~/.config/omx-claude-router/secrets.env`(600 权限),plist/配置里零明文密钥,本仓库零密钥
- **零外挂**:已移除 omx 的 MCP/hooks 生命周期钩子(每次工具调用都会拉起 node 进程),启动即原生速度
- **可移植模板**:所有配置用 `__HOME__` / `__NPM_PREFIX__` / `__NODE__` 占位符渲染,换用户名换机器不残留旧路径
- **一键迁移**:`install.sh` 自动备份旧配置、锁定版本安装、隐藏录入密钥、注册 LaunchAgent;`verify.sh` 全链路体检(不发任何付费请求)

## 🧭 架构

```mermaid
flowchart LR
    subgraph 客户端
        OMX[oh-my-codex<br/>codex CLI]
        CC[Claude Code<br/>claude-deepseek / claude-qwen]
    end
    R[127.0.0.1:4000<br/>proxy.mjs<br/>launchd KeepAlive]
    D[DeepSeek 官方 API]
    Q[阿里云百炼<br/>qwen*]
    G[聚合代理<br/>gpt-*]
    OMX -->|/v1/responses| R
    CC -->|/v1/messages| R
    R -->|deepseek-*| D
    R -->|qwen*| Q
    R -->|gpt-*| G
```

## 环境要求

macOS、zsh、Node.js 20 或更高版本。默认安装流程需要 npm 和对应上游服务的密钥。

## 🚀 快速开始

```bash
git clone https://github.com/KAMCHIU-LAB/omx-claude-router.git ~/omx-claude-router   # 或下载 zip 解压
cd ~/omx-claude-router
./install.sh            # 设置 npm(npmmirror + prefix)→ 锁版本装 codex/claude-code/oh-my-codex → 恢复配置 → 隐藏录入密钥 → 注册 LaunchAgent
source ~/.zshrc
./verify.sh             # 全链路体检:版本/路由语法/健康检查/模型列表/LaunchAgent/路径可移植性
```

选项:`./install.sh --skip-npm`(已装好三个包)、`--skip-router`(不建路由)、`--no-local-permissions`(不装 Claude Code 权限白名单)。

安装完成后即可:

```bash
omx                            # codex 壳,默认模型 gpt-5.6-luna
codex -m deepseek-v4-pro       # 同 provider 内换模型(自定义 provider 不出现在 /model 选择器,用 -m 切)
claude-deepseek                # Claude Code 走 DeepSeek(alias claude 已指向它)
claude-qwen                    # Claude Code 走千问
```

## 🗺️ 模型路由表

| 前缀 | 目标 | 客户端 | 默认模型 |
|---|---|---|---|
| `deepseek-*` | DeepSeek 官方 API | codex / claude | `deepseek-v4-pro` |
| `qwen*` | 阿里云百炼 Token Plan | claude | `qwen3.8-max` |
| `gpt-*` | 聚合代理(co.yes.vg) | codex | `gpt-5.6-luna` |

codex 侧 provider `local-router` 列出 `deepseek-v4-pro/-flash/reasoner` 与 `gpt-5.5/5.4/5.6-luna/sol/terra`。

## 📁 目录结构

```
omx-claude-router/
├── install.sh                  # 一键安装(备份→装包→渲染→密钥→LaunchAgent)
├── verify.sh                   # 安装后体检,零付费请求
├── shell-snippet.zsh           # PATH/NO_PROXY/密钥 source/alias,追加到 ~/.zshrc
├── secrets.env.example         # 需要的密钥名字列表(值请勿入库)
├── manifest.json               # 包内容清单
├── files/
│   ├── codex/                  # config.toml 模板 + 22 agents + 37 prompts + 29 skills + rules
│   ├── claude/                 # settings/权限白名单 + 8 个 wrapper + deepeval skills
│   ├── router/                 # proxy.mjs 路由本体 + run-router.sh
│   ├── launchd/                # com.omx-claude-router.plist.template
│   └── omx/                    # hud-config.json + setup-scope.json
└── docs/
    ├── MIGRATION.md            # 换新 Mac 完整迁移手册
    └── PROMPT-迁移.md          # 给新机 AI 的引导词
```

## 🔐 安全说明

- 本仓库**不含任何真实密钥**:所有 `sk-` 字样只有 `sk-proxy-local`,它是本地路由器与客户端之间的本地约定 key,仅对 127.0.0.1 有意义,可放心保留
- 真实密钥在安装时由 `install.sh` 隐藏输入,只写入本机 `~/.config/omx-claude-router/secrets.env`(600)
- 建议:`~/.zshrc` 里的 `NO_PROXY` 已含 `127.0.0.1,localhost,::1`,防止 ClashX 等系统代理劫持本地请求
- 更多见 [SECURITY.md](SECURITY.md)

## ❓ FAQ

- **请求 502?** 大概率是 ClashX 等系统代理劫持了 localhost 请求。检查 `echo $NO_PROXY` 是否含 `127.0.0.1`,或在代理软件里排除本机地址
- **codex 的 /model 里看不到本地模型?** codex ≥0.144 的 /model 选择器只列 OpenAI 内置目录,自定义 provider 用 `codex -m <model>` 切换
- **omx doctor 提示 hooks 缺失?** 预期内——本包有意移除了 omx 的 MCP/hooks 外挂(见上文),warning 可忽略
- **`omx setup` 或 omx 升级后 hooks 又回来了?** omx 会在 setup 时重建 `~/.codex/hooks.json` 并打开 `features.hooks`,手动清一次:`rm -f ~/.codex/hooks.json` + 从 `~/.codex/config.toml` 删掉 `hooks = true`
- **Claude Code 首次报 native binary 缺失?** wrapper 会自动走 npm 补装,稍等重试即可

## 📦 迁移到新 Mac

见 [docs/MIGRATION.md](docs/MIGRATION.md):装 Node → `./install.sh` → `source ~/.zshrc` → `./verify.sh`,密钥隐藏录入,全程无需任何官方 OAuth 登录。

## 📄 License

[MIT](LICENSE) © 2026 omx-claude-router contributors

---

**Topics(建议仓库标签)**:`claude-code` `codex` `oh-my-codex` `deepseek` `qwen` `llm-router` `ai-tools` `local-llm` `api-gateway` `macos` `launchd` `developer-tools` `productivity`
