# Local multi-model router for OMX and Claude Code

**English** · [简体中文](README.md) · [Engineering evolution](docs/EVOLUTION.md)

Run OMX/Codex and Claude Code against one loopback endpoint on macOS. The router accepts Responses and Messages requests, selects an upstream provider by model prefix, and runs as a per-user launchd service. This repository packages the router, client configuration, installer and verifier.

| Model prefix | Upstream configured by this package | Client examples |
| --- | --- | --- |
| `deepseek-*` | DeepSeek API | Codex, Claude Code |
| `qwen*` | Alibaba Cloud Bailian Token Plan | Claude Code |
| `gpt-*` | Configured API aggregator | Codex |

## Architecture

```mermaid
flowchart LR
    Install["install.sh"] --> Config["Client configuration and local keys"]
    Install --> Launch["launchd → run-router.sh"]
    Config --> Clients["OMX / Codex and Claude Code"]
    Launch --> Router["proxy.mjs<br/>127.0.0.1:4000"]
    Clients -->|"/v1/responses or /v1/messages"| Router
    Router -->|"Select upstream by model prefix and protocol"| Providers["DeepSeek / Bailian / GPT gateway"]
    Providers -->|"Return inference response"| Router
    Router -->|"Relay status and response stream"| Clients
    Verify["verify.sh"] -->|"/health and /v1/models"| Router
```

| Stage | Entry point and calls | Output or dependency |
|---|---|---|
| Install | [install.sh](install.sh) backs up existing settings, installs pinned clients and OMX, and renders local settings. By default, it registers a [LaunchAgent](files/launchd/com.omx-claude-router.plist.template), which invokes [run-router.sh](files/router/run-router.sh.template) to load local keys and start the Node process. | Client configuration, local key file, LaunchAgent, and router log |
| Route requests | Codex and Claude Code send requests to the loopback address. [proxy.mjs](files/router/proxy.mjs) selects the provider from the model prefix, sets the endpoint and authentication header from the request path, and relays the upstream response to the client. | The router depends on macOS, launchd, and Node.js. Inference also requires a provider key, internet access, and upstream protocol support. |
| Verify | [verify.sh](verify.sh) checks command availability, router syntax, the LaunchAgent, the local health endpoint, and the model list. | Results appear in the terminal. Verify upstream credentials and inference with a client request. |

## Install on a Mac

Use macOS, zsh and Node.js 20 or newer. Review the [installer](install.sh) before applying it to an existing setup. It backs up client configurations, configures npm, installs the pinned CLI packages, writes portable client settings, and registers the router with launchd. The installed configuration omits OMX lifecycle hooks and MCP servers. The installer also adds shell aliases. The package pins and included files are listed in the [manifest](manifest.json).

```sh
git clone https://github.com/KAMCHIU-LAB/omx-claude-router.git ~/omx-claude-router
cd ~/omx-claude-router
./install.sh
source ~/.zshrc
./verify.sh
```

The installer prompts privately for the provider keys. Real keys belong in the machine-local `~/.config/omx-claude-router/secrets.env` with mode 600. The clients talk to the router at `127.0.0.1:4000`. Keep localhost in the proxy bypass settings when using a system proxy.

| Installer option | Effect |
| --- | --- |
| `--skip-npm` | Use already-installed CLI packages. |
| `--skip-setup` | Skip the OMX setup command. |
| `--skip-router` | Skip router service setup. |
| `--no-local-permissions` | Leave out the packaged Claude Code local permission list. |

## Use and verify

```sh
omx
codex -m deepseek-v4-pro
claude-deepseek
claude-qwen
```

Use the command appropriate to the client and provider you want. The model names in the configuration are examples tied to the package version and require access through the corresponding provider. The verifier checks the installed tools, router syntax, health endpoint, model list, launchd job and rendered paths without making a paid model request.

```sh
./verify.sh
curl http://127.0.0.1:4000/health
launchctl list com.omx-claude-router
```

## Move to another Mac or diagnose a failure

Clone the repository on the new machine, install Node, rerun the installer, enter the keys there, reload zsh and run the verifier. Templates render the new user's home, npm prefix and Node path. The installer stores the per-user service definition on that Mac. [Detailed migration notes in Chinese](docs/MIGRATION.md)

- For a 502, first check whether localhost is routed through an HTTP proxy, then inspect `~/.config/omx-claude-router/proxy.log`.
- For a model missing from a client menu, select it by its configured name on the command line.
- To reload after changing a provider key or router configuration, run `launchctl kickstart -k "gui/$(id -u)/com.omx-claude-router"`.
- For a new installation, verify the local secrets file with `stat -f "%Lp" ~/.config/omx-claude-router/secrets.env`. Report suspected credential exposure privately and rotate the affected key.

[Installer](install.sh) · [Verifier](verify.sh) · [MIT license](LICENSE)
